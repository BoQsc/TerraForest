// SPDX-License-Identifier: 0BSD
#include "replication_records.hpp"
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#include <cstring>
namespace terraforest {
using namespace godot;
using namespace replication;
void NativeReplicationRegistry::_bind_methods(){
    ClassDB::bind_method(D_METHOD("register_source","family","owner"),&NativeReplicationRegistry::register_source);
    ClassDB::bind_method(D_METHOD("unregister_source","family"),&NativeReplicationRegistry::unregister_source);
    ClassDB::bind_method(D_METHOD("refresh_sources"),&NativeReplicationRegistry::refresh_sources);
    ClassDB::bind_method(D_METHOD("descriptions"),&NativeReplicationRegistry::descriptions);
    ClassDB::bind_method(D_METHOD("set_interest","peer","position","radius"),&NativeReplicationRegistry::set_interest,DEFVAL(128.));
    ClassDB::bind_method(D_METHOD("set_private_interest","peer","family","entity"),&NativeReplicationRegistry::set_private_interest);
    ClassDB::bind_method(D_METHOD("remove_peer","peer"),&NativeReplicationRegistry::remove_peer);
    ClassDB::bind_method(D_METHOD("collect","peer","family","max_bytes"),&NativeReplicationRegistry::collect,DEFVAL(MAX_PACKET));
    ClassDB::bind_method(D_METHOD("acknowledge","peer","family","receipt"),&NativeReplicationRegistry::acknowledge);
    ClassDB::bind_method(D_METHOD("receive","family","bytes","sequence"),&NativeReplicationRegistry::receive);
    ClassDB::bind_method(D_METHOD("receipt","family","bytes"),&NativeReplicationRegistry::receipt);
    ClassDB::bind_method(D_METHOD("stats"),&NativeReplicationRegistry::stats);
}
NativeReplicationRegistry::Cell NativeReplicationRegistry::cell(Vector3 p){return {int(std::floor(p.x/64)),int(std::floor(p.y/64)),int(std::floor(p.z/64))};}
bool NativeReplicationRegistry::register_source(int64_t family,Object *owner){
    if(family<1||family>65535||used_.count(family)||families_.size()>=32||!owner||!owner->has_method("replication_description")||!owner->has_method("drain_records")||!owner->has_method("apply_records"))return false;
    Variant value=owner->call("replication_description");if(value.get_type()!=Variant::DICTIONARY)return false;
    Dictionary d=value;Variant size=d.get("record_bytes",Variant()),version=d.get("version",Variant()),codec=d.get("codec",Variant());
    if(size.get_type()!=Variant::INT||version.get_type()!=Variant::INT||codec.get_type()!=Variant::STRING)return false;
    int bytes=int64_t(size);String name=codec;
    if(bytes<HEADER||bytes>HEADER+MAX_BODY||int64_t(version)<1||name.is_empty()||name.length()>128)return false;
    Variant privacy=d.get("owner_private",false);if(privacy.get_type()!=Variant::BOOL)return false;
    auto &source=families_[family];const ObjectID identity(owner->get_instance_id());source.owner=identity;source.bytes=bytes;source.description=d.duplicate(true);source.owner_private=privacy;used_.insert(family);
    // A new epoch/registry needs complete current state even when another
    // registry already drained the canonical owner's dirty notifications.
    if(owner->has_method("replication_baseline")){
        Ref<NativeReplicationRegistry> keep(this);Ref<RefCounted> lifetime(Object::cast_to<RefCounted>(owner));
        Variant baseline=owner->call("replication_baseline");auto found=families_.find(family);
        if(found==families_.end()||found->second.owner!=identity)return false;
        if(baseline.get_type()!=Variant::PACKED_BYTE_ARRAY||!publish(family,baseline)){unregister_source(family);return false;}
    }
    return true;
}
bool NativeReplicationRegistry::unregister_source(int64_t family){
    if(!families_.erase(family))return false;
    for(auto i=records_.begin();i!=records_.end();)if(i->first.first==family){auto c=cells_.find(i->second.cell);if(c!=cells_.end()){c->second.erase(i->first);if(c->second.empty())cells_.erase(c);}i=records_.erase(i);}else ++i;
    for(auto &peer:peers_){peer.second.private_interest.erase(family);for(auto i=peer.second.seen.begin();i!=peer.second.seen.end();)if(i->first.first==family)i=peer.second.seen.erase(i);else ++i;for(auto i=peer.second.visible.begin();i!=peer.second.visible.end();)if(i->first==family)i=peer.second.visible.erase(i);else ++i;}
    return true;
}
bool NativeReplicationRegistry::publish(int64_t family,const PackedByteArray &bytes){
    auto f=families_.find(family);if(f==families_.end()||bytes.size()%f->second.bytes||bytes.size()/f->second.bytes>MAX_RECORDS)return false;
    std::set<uint64_t> batch;int added=0;
    for(int offset=0;offset<bytes.size();offset+=f->second.bytes){auto *p=bytes.ptr()+offset;if(!header_valid(p)||u32(p+28)==HIDDEN||u32(p+28)==3||!batch.insert(u64(p)).second)return false;if(!records_.count({family,u64(p)}))++added;}
    if(records_.size()+added>MAX_RECORDS)return false;
    for(int offset=0;offset<bytes.size();offset+=f->second.bytes){auto *p=bytes.ptr()+offset;Key key{family,u64(p)};auto prior=records_.find(key);
        if(prior!=records_.end()){
            auto *old=prior->second.bytes.ptr();if(u32(p+8)<u32(old+8)||(u32(p+8)==u32(old+8)&&!newer(u32(p+12),u32(old+12))))continue;
            auto c=cells_.find(prior->second.cell);if(c!=cells_.end()){c->second.erase(key);if(c->second.empty())cells_.erase(c);}
        }
        auto where=cell(vector(p+16));records_[key]={bytes.slice(offset,offset+f->second.bytes),where,++clock_};if(u32(p+28)&ALIVE)cells_[where].insert(key);++published_;
    }
    return true;
}
bool NativeReplicationRegistry::refresh_sources(){
    Ref<NativeReplicationRegistry> keep(this);
    std::vector<int64_t> selected;for(const auto &entry:families_)selected.push_back(entry.first);
    bool ok=true;for(auto id:selected){auto found=families_.find(id);if(found==families_.end())continue;
        const ObjectID identity=found->second.owner;auto *owner=ObjectDB::get_instance(identity);if(!owner){ok=false;continue;}
        Ref<RefCounted> lifetime(Object::cast_to<RefCounted>(owner));
        if(found->second.pending.is_empty()){
            Variant bytes=owner->call("drain_records");
            // A component callback may retire this or another optional source.
            // Never retain an iterator/reference across a foreign method call.
            found=families_.find(id);if(found==families_.end()||found->second.owner!=identity)continue;
            if(bytes.get_type()!=Variant::PACKED_BYTE_ARRAY){++rejected_;ok=false;continue;}found->second.pending=bytes;
        }
        if(publish(id,found->second.pending))found->second.pending.clear();else{++rejected_;ok=false;}}
    return ok;
}
Dictionary NativeReplicationRegistry::descriptions() const {Dictionary result;for(auto &entry:families_)result[entry.first]=entry.second.description.duplicate(true);return result;}
bool NativeReplicationRegistry::set_interest(int64_t peer,Vector3 position,double radius){
    if(peer<=0||!position.is_finite()||position.length_squared()>=1e14||!std::isfinite(radius)||radius<1||radius>512||(!peers_.count(peer)&&peers_.size()>=128))return false;
    auto &view=peers_[peer];view.position=position;view.radius=radius;return true;
}
void NativeReplicationRegistry::remove_peer(int64_t peer){peers_.erase(peer);}
bool NativeReplicationRegistry::set_private_interest(int64_t peer,int64_t family,int64_t entity){
    auto p=peers_.find(peer);auto f=families_.find(family);
    if(p==peers_.end()||f==families_.end()||!f->second.owner_private||entity<0)return false;
    // Revocation drops receipts as well as visibility. A hide packet must not
    // contain the old private payload after authorization changes.
    for(auto i=p->second.seen.begin();i!=p->second.seen.end();)if(i->first.first==family)i=p->second.seen.erase(i);else ++i;
    for(auto i=p->second.visible.begin();i!=p->second.visible.end();)if(i->first==family)i=p->second.visible.erase(i);else ++i;
    if(entity)p->second.private_interest[family]=uint64_t(entity);else p->second.private_interest.erase(family);
    return true;
}
PackedByteArray NativeReplicationRegistry::collect(int64_t peer,int64_t family,int64_t max_bytes){
    PackedByteArray output;auto p=peers_.find(peer);auto f=families_.find(family);if(p==peers_.end()||f==families_.end()||max_bytes<f->second.bytes||max_bytes>MAX_PACKET)return output;
    auto &view=p->second;std::set<Key> visible;auto low=cell(view.position-Vector3(1,1,1)*real_t(view.radius)),high=cell(view.position+Vector3(1,1,1)*real_t(view.radius));
    if(f->second.owner_private){
        auto access=view.private_interest.find(family);
        if(access==view.private_interest.end())return output;
        Key key{family,access->second};auto record=records_.find(key);++candidates_;
        if(record!=records_.end())visible.insert(key);
    }else for(int x=std::get<0>(low);x<=std::get<0>(high);x++)for(int y=std::get<1>(low);y<=std::get<1>(high);y++)for(int z=std::get<2>(low);z<=std::get<2>(high);z++){
        auto c=cells_.find({x,y,z});if(c==cells_.end())continue;
        for(auto &key:c->second){if(key.first!=family)continue;++candidates_;auto r=records_.find(key);if(r!=records_.end()&&vector(r->second.bytes.ptr()+16).distance_squared_to(view.position)<=view.radius*view.radius)visible.insert(key);}
    }
    std::set<Key> selected=visible;for(auto &key:view.visible)if(key.first==family)selected.insert(key);
    struct Pending{Key key;uint64_t sent;uint32_t flags;};std::vector<Pending> pending;
    for(auto &key:selected){auto r=records_.find(key);if(r==records_.end())continue;auto *b=r->second.bytes.ptr();uint32_t flags=u32(b+28);if((flags&ALIVE)&&!visible.count(key))flags=HIDDEN;
        auto &seen=view.seen[key];if(seen.generation!=u32(b+8)||seen.revision!=u32(b+12)||seen.flags!=flags)pending.push_back({key,seen.sent,flags});
    }
    std::sort(pending.begin(),pending.end(),[](auto &a,auto &b){return a.sent!=b.sent?a.sent<b.sent:a.key<b.key;});
    for(auto &entry:pending){if(output.size()+f->second.bytes>max_bytes)break;auto bytes=records_.at(entry.key).bytes;u32(bytes.ptrw()+28,entry.flags);output.append_array(bytes);view.seen[entry.key].sent=++clock_;if(entry.flags&ALIVE)view.visible.insert(entry.key);}
    return output;
}
PackedByteArray NativeReplicationRegistry::receipt(int64_t family,const PackedByteArray &bytes) const {
    PackedByteArray result;auto f=families_.find(family);if(f==families_.end()||bytes.is_empty()||bytes.size()>MAX_PACKET||bytes.size()%f->second.bytes)return result;
    for(int offset=0;offset<bytes.size();offset+=f->second.bytes){auto *p=bytes.ptr()+offset;if(!header_valid(p)||u32(p+28)==3)return {};int at=result.size();result.resize(at+20);auto *r=result.ptrw()+at;std::memcpy(r,p,16);u32(r+16,u32(p+28));}return result;
}
bool NativeReplicationRegistry::acknowledge(int64_t peer,int64_t family,const PackedByteArray &receipt){
    auto p=peers_.find(peer);if(p==peers_.end()||!families_.count(family)||receipt.is_empty()||receipt.size()%20||receipt.size()>MAX_PACKET)return false;
    for(int at=0;at<receipt.size();at+=20){auto *b=receipt.ptr()+at;Key key{family,u64(b)};auto r=records_.find(key);auto s=p->second.seen.find(key);if(r==records_.end()||s==p->second.seen.end())continue;
        auto *current=r->second.bytes.ptr();auto generation=u32(b+8),revision=u32(b+12),flags=u32(b+16);
        if(generation!=u32(current+8)||flags>HIDDEN||(revision!=u32(current+12)&&!newer(u32(current+12),revision)))continue;
        if(s->second.generation==generation&&s->second.revision!=revision&&!newer(revision,s->second.revision))continue;
        s->second.generation=generation;s->second.revision=revision;s->second.flags=flags;if(!(flags&ALIVE))p->second.visible.erase(key);
    }return true;
}
bool NativeReplicationRegistry::receive(int64_t family,const PackedByteArray &bytes,int64_t sequence){
    Ref<NativeReplicationRegistry> keep(this);
    if(sequence<0||sequence>UINT32_MAX||receipt(family,bytes).is_empty())return false;
    auto found=families_.find(family);const ObjectID identity=found->second.owner;
    if(found->second.has_received&&!newer(uint32_t(sequence),found->second.received))return false;
    auto *owner=ObjectDB::get_instance(identity);if(!owner)return false;
    Ref<RefCounted> lifetime(Object::cast_to<RefCounted>(owner));
    if(!bool(owner->call("apply_records",bytes)))return false;
    found=families_.find(family);if(found==families_.end()||found->second.owner!=identity)return false;
    found->second.received=uint32_t(sequence);found->second.has_received=true;return true;
}
Dictionary NativeReplicationRegistry::stats() const {Dictionary d;d["families"]=int64_t(families_.size());d["records"]=int64_t(records_.size());d["cells"]=int64_t(cells_.size());d["peers"]=int64_t(peers_.size());d["candidates"]=int64_t(candidates_);d["published"]=int64_t(published_);d["rejected"]=int64_t(rejected_);d["record_limit"]=MAX_RECORDS;return d;}

namespace {
constexpr int VALUE_BYTES=HEADER+24;
constexpr uint32_t VALUE_STORAGE_MAGIC=0x31564654;
PackedByteArray value_hash(const PackedByteArray &bytes){Ref<HashingContext> hash;hash.instantiate();if(hash->start(HashingContext::HASH_SHA256)!=OK||hash->update(bytes)!=OK)return {};return hash->finish();}
bool encode_value(uint8_t *p,const Variant &value){
    std::memset(p,0,24);u32(p,uint32_t(value.get_type()));
    switch(value.get_type()){
        case Variant::BOOL:u32(p+4,bool(value)?1:0);return true;
        case Variant::INT:u64(p+4,uint64_t(int64_t(value)));return true;
        case Variant::FLOAT:{double v=value;if(!std::isfinite(v))return false;uint64_t bits;std::memcpy(&bits,&v,8);u64(p+4,bits);return true;}
        case Variant::VECTOR3:{Vector3 v=value;if(!v.is_finite())return false;vector(p+4,v);return true;}
        case Variant::COLOR:{Color c=value;if(!std::isfinite(c.r)||!std::isfinite(c.g)||!std::isfinite(c.b)||!std::isfinite(c.a))return false;f32(p+4,c.r);f32(p+8,c.g);f32(p+12,c.b);f32(p+16,c.a);return true;}
        default:return false;
    }
}
bool decode_value(const uint8_t *p,Variant &value){
    switch(u32(p)){
        case Variant::BOOL:if(u32(p+4)>1)return false;value=bool(u32(p+4));break;
        case Variant::INT:value=int64_t(u64(p+4));break;
        case Variant::FLOAT:{uint64_t bits=u64(p+4);double v;std::memcpy(&v,&bits,8);value=v;break;}
        case Variant::VECTOR3:value=vector(p+4);break;
        case Variant::COLOR:value=Color(f32(p+4),f32(p+8),f32(p+12),f32(p+16));break;
        default:return false;
    }
    uint8_t canonical[24];return encode_value(canonical,value)&&std::memcmp(canonical,p,24)==0;
}
}
void NativeReplicatedValues::_bind_methods(){
    ClassDB::bind_method(D_METHOD("replication_baseline"),&NativeReplicatedValues::replication_baseline);
    ADD_SIGNAL(MethodInfo("changed"));
    ClassDB::bind_method(D_METHOD("capture_storage_snapshot"),&NativeReplicatedValues::capture_storage_snapshot);
    ClassDB::bind_method(D_METHOD("validate_storage_snapshot","bytes"),&NativeReplicatedValues::validate_storage_snapshot);
    ClassDB::bind_method(D_METHOD("restore_storage_snapshot","bytes"),&NativeReplicatedValues::restore_storage_snapshot);
    ClassDB::bind_method(D_METHOD("replication_description"),&NativeReplicatedValues::replication_description);
    ClassDB::bind_method(D_METHOD("set_value","entity","generation","position","value"),&NativeReplicatedValues::set_value);
    ClassDB::bind_method(D_METHOD("erase_value","entity","generation"),&NativeReplicatedValues::erase_value);
    ClassDB::bind_method(D_METHOD("get_value","entity"),&NativeReplicatedValues::get_value);
    ClassDB::bind_method(D_METHOD("drain_records"),&NativeReplicatedValues::drain_records);
    ClassDB::bind_method(D_METHOD("apply_records","bytes"),&NativeReplicatedValues::apply_records);
}
Dictionary NativeReplicatedValues::replication_description() const {Dictionary d;d["codec"]="terraforest.typed_value";d["version"]=1;d["record_bytes"]=VALUE_BYTES;d["record_header_bytes"]=HEADER;d["types"]=PackedStringArray({"bool","int64","float64","Vector3","Color"});return d;}
bool NativeReplicatedValues::set_value(int64_t entity,int64_t generation,Vector3 position,const Variant &value){
    if(entity<=0||generation<1||generation>UINT32_MAX||!position.is_finite()||position.length_squared()>=1e14)return false;
    auto old=values_.find(entity);if(old==values_.end()&&values_.size()>=MAX_RECORDS)return false;
    PackedByteArray bytes;bytes.resize(VALUE_BYTES);auto *p=bytes.ptrw();if(!encode_value(p+HEADER,value))return false;
    uint32_t revision=1;if(old!=values_.end()){auto *prior=old->second.bytes.ptr();if(generation<u32(prior+8)||(generation==u32(prior+8)&&!(u32(prior+28)&ALIVE)))return false;revision=u32(prior+12)+1;}
    header(p,entity,uint32_t(generation),revision,position,ALIVE);values_[entity]={bytes,value};dirty_.insert(entity);emit_signal("changed");return true;
}
bool NativeReplicatedValues::erase_value(int64_t entity,int64_t generation){auto i=values_.find(entity);if(i==values_.end()||generation!=u32(i->second.bytes.ptr()+8))return false;auto *p=i->second.bytes.ptrw();if(!(u32(p+28)&ALIVE))return true;u32(p+12,u32(p+12)+1);u32(p+28,0);dirty_.insert(entity);emit_signal("changed");return true;}
Dictionary NativeReplicatedValues::get_value(int64_t entity) const {Dictionary d;auto i=values_.find(entity);d["ok"]=i!=values_.end()&&bool(u32(i->second.bytes.ptr()+28)&ALIVE);if(bool(d["ok"])){auto *p=i->second.bytes.ptr();d["generation"]=int64_t(u32(p+8));d["revision"]=int64_t(u32(p+12));d["position"]=vector(p+16);d["value"]=i->second.value;}return d;}
PackedByteArray NativeReplicatedValues::drain_records(){PackedByteArray result;for(auto id:dirty_)result.append_array(values_.at(id).bytes);dirty_.clear();return result;}
PackedByteArray NativeReplicatedValues::replication_baseline() const {PackedByteArray result;for(const auto &entry:values_)result.append_array(entry.second.bytes);return result;}
PackedByteArray NativeReplicatedValues::capture_storage_snapshot() const {
    PackedByteArray bytes;bytes.resize(8);u32(bytes.ptrw(),VALUE_STORAGE_MAGIC);u32(bytes.ptrw()+4,uint32_t(values_.size()));for(auto &entry:values_)bytes.append_array(entry.second.bytes);auto digest=value_hash(bytes);if(digest.size()!=32)return {};bytes.append_array(digest);return bytes;
}
bool NativeReplicatedValues::validate_storage_snapshot(const PackedByteArray &bytes) const {
    if(bytes.size()<40||bytes.size()>MAX_RECORDS*VALUE_BYTES+40||u32(bytes.ptr())!=VALUE_STORAGE_MAGIC)return false;auto count=u32(bytes.ptr()+4);if(count>MAX_RECORDS||bytes.size()!=40+int64_t(count)*VALUE_BYTES||value_hash(bytes.slice(0,bytes.size()-32))!=bytes.slice(bytes.size()-32))return false;
    std::set<uint64_t> ids;for(int at=8;at<bytes.size()-32;at+=VALUE_BYTES){auto *p=bytes.ptr()+at;Variant value;if(!header_valid(p)||u32(p+28)>ALIVE||!decode_value(p+HEADER,value)||!ids.insert(u64(p)).second)return false;}return true;
}
bool NativeReplicatedValues::restore_storage_snapshot(const PackedByteArray &bytes){
    if(!validate_storage_snapshot(bytes))return false;values_.clear();dirty_.clear();
    for(int at=8;at<bytes.size()-32;at+=VALUE_BYTES){auto *p=bytes.ptr()+at;Variant value;decode_value(p+HEADER,value);values_[u64(p)]={bytes.slice(at,at+VALUE_BYTES),value};dirty_.insert(u64(p));}emit_signal("changed");return true;
}
bool NativeReplicatedValues::apply_records(const PackedByteArray &bytes){
    if(bytes.is_empty()||bytes.size()>MAX_PACKET||bytes.size()%VALUE_BYTES)return false;
    std::map<uint64_t,Value> staged;
    for(int at=0;at<bytes.size();at+=VALUE_BYTES){auto *p=bytes.ptr()+at;Variant value;if(!header_valid(p)||u32(p+28)==3||!decode_value(p+HEADER,value)||staged.count(u64(p)))return false;staged[u64(p)]={bytes.slice(at,at+VALUE_BYTES),value};}
    int added=0;for(auto &entry:staged)if(!values_.count(entry.first))++added;if(values_.size()+added>MAX_RECORDS)return false;
    bool changed=false;
    for(auto &entry:staged){auto old=values_.find(entry.first);auto *p=entry.second.bytes.ptr();if(old!=values_.end()){auto *prior=old->second.bytes.ptr();if(old->second.bytes==entry.second.bytes||u32(p+8)<u32(prior+8)||(u32(p+8)==u32(prior+8)&&(u32(prior+28)==0||(u32(p+12)!=u32(prior+12)&&!newer(u32(p+12),u32(prior+12))))))continue;}values_[entry.first]=std::move(entry.second);changed=true;}
    if(changed)emit_signal("changed");return true;
}
}
