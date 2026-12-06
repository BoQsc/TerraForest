// SPDX-License-Identifier: 0BSD
#include "session_players.hpp"
#include <godot_cpp/classes/crypto.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <cstring>
#include <climits>
#include "../../tf_runtime/api/replication_records.hpp"
namespace terraforest {
using namespace godot;
namespace {
constexpr uint32_t magic=0x50534654; // TFSP
constexpr int header=64,row_header=64,digest_bytes=32;
bool main_thread(){return OS::get_singleton()->get_thread_caller_id()==OS::get_singleton()->get_main_thread_id();}
PackedByteArray hash(const PackedByteArray &data){Ref<HashingContext> h;h.instantiate();if(h->start(HashingContext::HASH_SHA256)!=OK||h->update(data)!=OK)return {};return h->finish();}
bool equal_secret(const PackedByteArray &a,const PackedByteArray &b){if(a.size()!=32||b.size()!=32)return false;uint8_t difference=0;for(int i=0;i<32;++i)difference|=a[i]^b[i];return difference==0;}
Dictionary fail(){Dictionary r;r["ok"]=false;return r;}
}
void NativeSessionPlayers::_bind_methods(){
    ClassDB::bind_method(D_METHOD("world_identity"),&NativeSessionPlayers::world_identity);
    ClassDB::bind_method(D_METHOD("configure","world","schema","progression","starter","archive"),&NativeSessionPlayers::configure);
    ClassDB::bind_method(D_METHOD("set_host_owners","inventory","rewards","progression"),&NativeSessionPlayers::set_host_owners);
    ClassDB::bind_method(D_METHOD("bind_live_schema","inventory"),&NativeSessionPlayers::bind_live_schema);
    ClassDB::bind_method(D_METHOD("register_component","name","create","host"),&NativeSessionPlayers::register_component);
    ClassDB::bind_method(D_METHOD("create_profile","actor"),&NativeSessionPlayers::create_profile);
    ClassDB::bind_method(D_METHOD("bind_host","actor"),&NativeSessionPlayers::bind_host);
    ClassDB::bind_method(D_METHOD("authenticate","actor","credential"),&NativeSessionPlayers::authenticate);
    ClassDB::bind_method(D_METHOD("release","actor"),&NativeSessionPlayers::release);
    ClassDB::bind_method(D_METHOD("profile_for","actor"),&NativeSessionPlayers::profile_for);
    ClassDB::bind_method(D_METHOD("owners","actor"),&NativeSessionPlayers::owners);
    ClassDB::bind_method(D_METHOD("private_record","actor"),&NativeSessionPlayers::private_record);
    ClassDB::bind_method(D_METHOD("set_private_record","actor","data"),&NativeSessionPlayers::set_private_record);
    ClassDB::bind_method(D_METHOD("capture_storage_snapshot"),&NativeSessionPlayers::capture_storage_snapshot);
    ClassDB::bind_method(D_METHOD("validate_snapshot","data"),&NativeSessionPlayers::validate_snapshot);
    ClassDB::bind_method(D_METHOD("restore_storage_snapshot","data"),&NativeSessionPlayers::restore_storage_snapshot);
    ClassDB::bind_method(D_METHOD("statistics"),&NativeSessionPlayers::statistics);
    BIND_CONSTANT(VERSION);BIND_CONSTANT(MAX_PROFILES);BIND_CONSTANT(MAX_ACTIVE);BIND_CONSTANT(MAX_PRIVATE_BYTES);BIND_CONSTANT(MAX_SNAPSHOT_BYTES);
}
bool NativeSessionPlayers::configure(const PackedByteArray &world,const Ref<NativePlayerInventory> &schema,const Ref<NativePlayerProgression> &progression,const PackedByteArray &starter,const Ref<RefCounted> &archive){
    if(!main_thread()||!world_.is_empty()||world.size()!=32||schema.is_null()||progression.is_null()||archive.is_null()||archive->get_script().get_type()!=Variant::NIL||!archive->is_class("NativeWorldArchive")||!schema->validate_snapshot(starter)||!progression->count)return false;
    world_=world;schema_=schema;progression_=progression;starter_=starter;archive_=archive;return true;
}
bool NativeSessionPlayers::set_host_owners(const Ref<NativePlayerInventory> &inventory,const Ref<NativeRewardInbox> &rewards,const Ref<NativePlayerProgression> &progression){
    if(!main_thread()||world_.is_empty()||!actors_.empty()||host_inventory_.is_valid()||inventory.is_null()||rewards.is_null()||progression.is_null()||!schema_->validate_snapshot(inventory->capture_storage_snapshot())||!progression_->validate_snapshot(progression->capture_storage_snapshot()))return false;
    host_inventory_=inventory;host_rewards_=rewards;host_progression_=progression;return true;
}
NativeSessionPlayers::Profile NativeSessionPlayers::empty_profile() const{
    Profile p;p.inventory=schema_->snapshot_view(starter_,0);p.rewards.instantiate();p.progression.instantiate();
    p.progression->skills=progression_->skills;p.progression->count=progression_->count;
    for(auto &skill:p.progression->skills)skill.rank=0;
    for(const auto &[name,type]:component_types_){auto value=create_component(type);if(value.is_null()){p.inventory.unref();return p;}p.components.emplace(name,value);}
    return p;
}
Ref<RefCounted> NativeSessionPlayers::create_component(const Component &type) const{
    const Variant made=type.create.call();if(made.get_type()!=Variant::OBJECT)return {};
    Ref<RefCounted> value=made;
    if(value.is_null()||value==type.host||value->get_script().get_type()!=Variant::NIL||value->get_class()!=type.host->get_class()||!value->has_method("capture_storage_snapshot")||!value->has_method("validate_snapshot")||!value->has_method("restore_storage_snapshot"))return {};
    const Variant bytes=value->call("capture_storage_snapshot");if(bytes.get_type()!=Variant::PACKED_BYTE_ARRAY||PackedByteArray(bytes).is_empty()||PackedByteArray(bytes).size()>MAX_PRIVATE_BYTES||!bool(type.host->call("validate_snapshot",bytes)))return {};
    return value;
}
bool NativeSessionPlayers::register_component(const String &name,const Callable &create,const Ref<RefCounted> &host){
    if(!main_thread()||world_.is_empty()||!profiles_.empty()||component_types_.size()>=8||name.is_empty()||name.length()>40||component_types_.count(name)||!create.is_valid()||host.is_null()||host->get_script().get_type()!=Variant::NIL||!host->has_method("capture_storage_snapshot")||!host->has_method("validate_snapshot")||!host->has_method("restore_storage_snapshot"))return false;
    for(int i=0;i<name.length();++i)if(!((name[i]>='a'&&name[i]<='z')||(name[i]>='0'&&name[i]<='9')||name[i]=='_'))return false;
    if(name=="inventory"||name=="rewards"||name=="progression"||name=="ok"||name=="profile")return false;
    Component type{create,host};if(create_component(type).is_null())return false;
    component_types_.emplace(name,std::move(type));return true;
}
PackedByteArray NativeSessionPlayers::capture_extra(const Profile &profile) const{
    if(profile.host||profile.components.empty())return profile.extra;
    Dictionary sections;
    if(!profile.extra.is_empty()){const Dictionary decoded=archive_->call("decode",profile.extra);if(!bool(decoded.get("ok",false)))return {};sections=decoded["sections"];}
    // The existing archive requires its empty terrain sentinel even for opaque
    // private records. Preserve that codec contract without adding world data.
    if(!sections.has("terrain"))sections["terrain"]=PackedByteArray();
    for(const auto &[name,value]:profile.components){const Variant bytes=value->call("capture_storage_snapshot");if(bytes.get_type()!=Variant::PACKED_BYTE_ARRAY||!bool(component_types_.at(name).host->call("validate_snapshot",bytes)))return {};sections[String("profile_")+name]=bytes;}
    const PackedByteArray bytes=archive_->call("encode",sections);return bytes.size()<=MAX_PRIVATE_BYTES?bytes:PackedByteArray();
}
bool NativeSessionPlayers::restore_components(Profile &profile) const{
    if(profile.host){for(const auto &[name,type]:component_types_)profile.components[name]=type.host;return true;}
    Dictionary sections;
    if(!profile.extra.is_empty()){const Dictionary decoded=archive_->call("decode",profile.extra);if(!bool(decoded.get("ok",false)))return false;sections=decoded["sections"];}
    for(const auto &[name,value]:profile.components){const String key=String("profile_")+name;if(!sections.has(key))continue;const Variant bytes=sections[key];if(bytes.get_type()!=Variant::PACKED_BYTE_ARRAY||!bool(value->call("validate_snapshot",bytes))||!bool(value->call("restore_storage_snapshot",bytes)))return false;}
    return true;
}
bool NativeSessionPlayers::bind_live_schema(const Ref<NativePlayerInventory> &inventory){
    if(!main_thread()||inventory.is_null()||inventory!=host_inventory_)return false;
    if(schema_==inventory)return true;
    if(!inventory->validate_snapshot(starter_))return false;
    for(const auto &[id,p]:profiles_)if(!inventory->validate_snapshot(p.inventory->capture_storage_snapshot()))return false;
    // Historical validation factories and their existing containers share this
    // schema root. Validate every immutable contract before linking that root
    // to the live catalog, so later additions reach all dependent views too.
    Ref<NativePlayerInventory> historical=schema_,live=inventory;
    while(historical->catalog_owner.is_valid())historical=historical->catalog_owner;
    while(live->catalog_owner.is_valid())live=live->catalog_owner;
    for(const auto &[id,limit]:historical->limits){
        auto found=live->limits.find(id);
        if(found==live->limits.end()||found->second!=limit||historical->max_durability(id)!=live->max_durability(id))return false;
    }
    // Nothing changes before every live owner validates. Subsequent additive
    // item contracts are visible through this single canonical catalog owner.
    if(historical!=live)historical->catalog_owner=live;
    for(auto &[id,p]:profiles_)if(!p.host)p.inventory->catalog_owner=inventory;
    schema_=inventory;return true;
}
PackedByteArray NativeSessionPlayers::verifier(const PackedByteArray &credential) const{if(credential.size()!=40)return {};auto bytes=world_;bytes.append_array(credential);return hash(bytes);}
Dictionary NativeSessionPlayers::issue(int64_t actor,bool host){
    if(!main_thread()||world_.is_empty()||actor<=0||actors_.count(actor)||actors_.size()>=MAX_ACTIVE||profiles_.size()>=MAX_PROFILES||(host&&(profiles_.count(1)||host_inventory_.is_null()))||next_>=uint64_t(INT64_MAX))return fail();
    Ref<Crypto> crypto;crypto.instantiate();auto secret=crypto->generate_random_bytes(32);if(secret.size()!=32)return fail();
    const uint64_t id=host?1:next_;PackedByteArray credential;credential.resize(8);credential.encode_u64(0,id);credential.append_array(secret);
    Profile p=empty_profile();if(p.inventory.is_null())return fail();p.host=host;p.verifier=verifier(credential);if(p.verifier.size()!=32)return fail();
    if(host){p.inventory=host_inventory_;p.rewards=host_rewards_;p.progression=host_progression_;for(const auto &[name,type]:component_types_)p.components[name]=type.host;}
    profiles_.emplace(id,std::move(p));actors_.emplace(actor,id);if(!host)++next_;
    Dictionary result;result["ok"]=true;result["profile"]=int64_t(id);result["credential"]=credential;return result;
}
Dictionary NativeSessionPlayers::bind_host(int64_t actor){
    if(!main_thread())return fail();
    if(!profiles_.count(1))return issue(actor,true);
    if(!main_thread()||actor<=0||actors_.count(actor)||actors_.size()>=MAX_ACTIVE||host_inventory_.is_null())return fail();
    for(const auto &[principal,id]:actors_)if(id==1)return fail();
    actors_.emplace(actor,1);Dictionary r;r["ok"]=true;r["profile"]=int64_t(1);r["credential"]=PackedByteArray();return r;
}
Dictionary NativeSessionPlayers::authenticate(int64_t actor,const PackedByteArray &credential){
    if(!main_thread()||world_.is_empty()||actor<=0||credential.size()!=40||actors_.count(actor)||actors_.size()>=MAX_ACTIVE)return fail();
    const uint64_t id=credential.decode_u64(0);auto found=profiles_.find(id);if(found==profiles_.end()||!equal_secret(found->second.verifier,verifier(credential)))return fail();
    for(const auto &[principal,bound]:actors_)if(bound==id)return fail();
    actors_.emplace(actor,id);Dictionary r;r["ok"]=true;r["profile"]=int64_t(id);return r;
}
bool NativeSessionPlayers::release(int64_t actor){return main_thread()&&actors_.erase(actor)>0;}
int64_t NativeSessionPlayers::profile_for(int64_t actor) const{const auto it=actors_.find(actor);return it==actors_.end()?0:int64_t(it->second);}
Dictionary NativeSessionPlayers::owners(int64_t actor) const{
    auto it=profiles_.find(profile_for(actor));if(it==profiles_.end())return fail();
    Dictionary r;r["ok"]=true;r["profile"]=profile_for(actor);r["inventory"]=it->second.inventory;r["rewards"]=it->second.rewards;r["progression"]=it->second.progression;for(const auto &[name,value]:it->second.components)r[name]=value;return r;
}
PackedByteArray NativeSessionPlayers::private_record(int64_t actor) const{if(!main_thread())return {};auto it=profiles_.find(profile_for(actor));return it==profiles_.end()?PackedByteArray():capture_extra(it->second);}
bool NativeSessionPlayers::valid_extra(const PackedByteArray &data) const{
    if(data.is_empty())return true;if(data.size()>MAX_PRIVATE_BYTES||archive_.is_null())return false;
    const Dictionary decoded=archive_->call("decode",data);return bool(decoded.get("ok",false));
}
bool NativeSessionPlayers::set_private_record(int64_t actor,const PackedByteArray &data){
    if(!main_thread()||!valid_extra(data))return false;auto it=profiles_.find(profile_for(actor));if(it==profiles_.end())return false;it->second.extra=data;return true;
}
PackedByteArray NativeSessionPlayers::capture_storage_snapshot() const{
    if(!main_thread()||world_.is_empty())return {};
    PackedByteArray out;out.resize(header);out.fill(0);out.encode_u32(0,magic);out.encode_u32(4,1);std::memcpy(out.ptrw()+8,world_.ptr(),32);out.encode_u32(40,profiles_.size());out.encode_u64(48,next_);
    for(const auto &[id,p]:profiles_){
        const auto extra=capture_extra(p);if(!p.host&&!p.components.empty()&&extra.is_empty())return {};
        const auto inv=p.host?PackedByteArray():p.inventory->capture_storage_snapshot(),reward=p.host?PackedByteArray():p.rewards->capture_storage_snapshot(),progress=p.host?PackedByteArray():p.progression->capture_storage_snapshot();
        const int64_t at=out.size();if(at+row_header+inv.size()+reward.size()+progress.size()+extra.size()+digest_bytes>MAX_SNAPSHOT_BYTES||out.resize(at+row_header)!=OK)return {};
        std::memset(out.ptrw()+at,0,row_header);out.encode_u64(at,id);out.encode_u32(at+8,p.host?3:2);out.encode_u32(at+12,inv.size());out.encode_u32(at+16,reward.size());out.encode_u32(at+20,progress.size());out.encode_u32(at+24,extra.size());std::memcpy(out.ptrw()+at+32,p.verifier.ptr(),32);
        out.append_array(inv);out.append_array(reward);out.append_array(progress);out.append_array(extra);
    }
    out.encode_u32(56,out.size()-header);const auto checksum=hash(out);if(checksum.size()!=32)return {};out.append_array(checksum);return out;
}
bool NativeSessionPlayers::decode(const PackedByteArray &data,std::map<uint64_t,Profile> &staged,uint64_t &next) const{
    if(world_.is_empty()||data.size()<header+digest_bytes||data.size()>MAX_SNAPSHOT_BYTES||data.decode_u32(0)!=magic||data.decode_u32(4)!=1||data.slice(8,40)!=world_||data.decode_u32(44)||data.decode_u32(60)||data.decode_u32(40)>MAX_PROFILES||uint64_t(data.decode_u32(56))+header+digest_bytes!=uint64_t(data.size())||!equal_secret(hash(data.slice(0,data.size()-32)),data.slice(data.size()-32)))return false;
    next=data.decode_u64(48);if(next<2||next>=uint64_t(INT64_MAX))return false;int64_t at=header;uint64_t previous=0;
    for(uint32_t n=0;n<data.decode_u32(40);++n){
        if(at+row_header>data.size()-32)return false;const uint64_t id=data.decode_u64(at);const uint32_t flags=data.decode_u32(at+8),a=data.decode_u32(at+12),b=data.decode_u32(at+16),c=data.decode_u32(at+20),e=data.decode_u32(at+24);
        if(!id||id<=previous||id>=next||flags!=(id==1?3u:2u)||data.decode_u32(at+28)||e>MAX_PRIVATE_BYTES||uint64_t(at)+row_header+a+b+c+e>uint64_t(data.size()-32))return false;
        previous=id;Profile p=empty_profile();p.host=id==1;p.verifier=data.slice(at+32,at+64);at+=row_header;
        if(p.host){if(a||b||c||host_inventory_.is_null())return false;p.inventory=host_inventory_;p.rewards=host_rewards_;p.progression=host_progression_;}
        else{
            if(p.inventory.is_null()||!p.inventory->restore_storage_snapshot(data.slice(at,at+a))||!p.rewards->restore_storage_snapshot(data.slice(at+a,at+a+b))||!p.progression->restore_storage_snapshot(data.slice(at+a+b,at+a+b+c)))return false;
        }
        at+=a+b+c;p.extra=data.slice(at,at+e);if(!valid_extra(p.extra)||!restore_components(p))return false;at+=e;staged.emplace(id,std::move(p));
    }
    return at==data.size()-32;
}
bool NativeSessionPlayers::validate_snapshot(const PackedByteArray &data) const{if(!component_types_.empty()&&!main_thread())return false;std::map<uint64_t,Profile> staged;uint64_t next;return decode(data,staged,next);}
bool NativeSessionPlayers::restore_storage_snapshot(const PackedByteArray &data){
    if(!main_thread()||!actors_.empty())return false;std::map<uint64_t,Profile> staged;uint64_t next;if(!decode(data,staged,next))return false;profiles_.swap(staged);next_=next;return true;
}
Dictionary NativeSessionPlayers::statistics() const{Dictionary r;r["profiles"]=int64_t(profiles_.size());r["active"]=int64_t(actors_.size());r["next"]=int64_t(next_);return r;}
void NativeSessionInventory::_bind_methods(){
    ClassDB::bind_method(D_METHOD("bind_owner","profile","inventory"),&NativeSessionInventory::bind_owner);
    ClassDB::bind_method(D_METHOD("unbind_owner","profile"),&NativeSessionInventory::unbind_owner);
    ClassDB::bind_method(D_METHOD("bind_receiver","profile","inventory"),&NativeSessionInventory::bind_receiver);
    ClassDB::bind_method(D_METHOD("replication_description"),&NativeSessionInventory::replication_description);
    ClassDB::bind_method(D_METHOD("replication_baseline"),&NativeSessionInventory::replication_baseline);
    ClassDB::bind_method(D_METHOD("drain_records"),&NativeSessionInventory::drain_records);
    ClassDB::bind_method(D_METHOD("apply_records","bytes"),&NativeSessionInventory::apply_records);
    BIND_CONSTANT(VERSION);BIND_CONSTANT(RECORD_BYTES);
}
bool NativeSessionInventory::bind_owner(int64_t profile,const Ref<NativePlayerInventory> &inventory){
    if(!main_thread()||profile<=0||inventory.is_null()||receiver_.is_valid()||inventory->capture_storage_snapshot().size()!=RECORD_BYTES-replication::HEADER+8)return false;
    auto found=owners_.find(profile);if(found!=owners_.end())return found->second.inventory==inventory;
    if(owners_.size()>=NativeSessionPlayers::MAX_ACTIVE)return false;
    for(const auto &[id,owner]:owners_)if(owner.inventory==inventory)return false;
    owners_.emplace(uint64_t(profile),Owner{inventory,-1});return true;
}
bool NativeSessionInventory::bind_receiver(int64_t profile,const Ref<NativePlayerInventory> &inventory){
    if(!main_thread()||profile<=0||inventory.is_null()||receiver_.is_valid()||!owners_.empty())return false;
    auto snapshot=inventory->capture_storage_snapshot();if(snapshot.size()!=RECORD_BYTES-replication::HEADER+8)return false;
    receiver_=inventory;expected_=uint64_t(profile);header_=snapshot.slice(0,8);return true;
}
bool NativeSessionInventory::unbind_owner(int64_t profile){return main_thread()&&profile>0&&owners_.erase(uint64_t(profile))>0;}
Dictionary NativeSessionInventory::replication_description() const{
    Dictionary d;d["codec"]=String("native_session_inventory");d["version"]=VERSION;d["record_bytes"]=RECORD_BYTES;d["owner_private"]=true;return d;
}
PackedByteArray NativeSessionInventory::record(uint64_t id,const Ref<NativePlayerInventory> &inventory) const{
    if(inventory->revision<0||uint64_t(inventory->revision)>UINT32_MAX)return {};
    auto body=inventory->capture_storage_snapshot();if(body.size()!=RECORD_BYTES-replication::HEADER+8)return {};
    PackedByteArray out;out.resize(replication::HEADER);out.fill(0);out.encode_u64(0,id);out.encode_u32(8,1);out.encode_u32(12,uint32_t(inventory->revision));out.encode_u32(28,replication::ALIVE);out.append_array(body.slice(8));return out;
}
PackedByteArray NativeSessionInventory::replication_baseline() const{
    PackedByteArray out;for(const auto &[id,owner]:owners_){auto bytes=record(id,owner.inventory);if(bytes.is_empty())return {};out.append_array(bytes);}return out;
}
PackedByteArray NativeSessionInventory::drain_records(){
    if(!main_thread()||receiver_.is_valid())return {};
    PackedByteArray out;for(auto &[id,owner]:owners_)if(owner.published!=owner.inventory->revision){auto bytes=record(id,owner.inventory);if(bytes.is_empty())continue;out.append_array(bytes);owner.published=owner.inventory->revision;}return out;
}
bool NativeSessionInventory::apply_records(const PackedByteArray &bytes){
    if(!main_thread()||receiver_.is_null()||bytes.size()!=RECORD_BYTES)return false;
    auto *p=bytes.ptr();const uint32_t revision=replication::u32(p+12);
    if(!replication::header_valid(p)||replication::u64(p)!=expected_||replication::u32(p+8)!=1||replication::u32(p+28)!=replication::ALIVE||replication::vector(p+16)!=Vector3()||(has_received_&&!replication::newer(revision,received_)))return false;
    auto snapshot=header_;snapshot.append_array(bytes.slice(replication::HEADER));
    if(!receiver_->validate_snapshot(snapshot)||!receiver_->restore_storage_snapshot(snapshot))return false;
    receiver_->revision=revision;received_=revision;has_received_=true;return true;
}
}
