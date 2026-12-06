// SPDX-License-Identifier: 0BSD
#include "pickup_replica.hpp"
#include "../../tf_runtime/api/replication_records.hpp"
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#include <climits>
#include <cstring>
namespace terraforest {
using namespace godot;
namespace {bool main_thread(){return OS::get_singleton()->get_thread_caller_id()==OS::get_singleton()->get_main_thread_id();}}
void NativePickupReplica::_bind_methods(){
    ClassDB::bind_method(D_METHOD("configure","authority","world"),&NativePickupReplica::configure);
    ClassDB::bind_method(D_METHOD("bind_batch","batch","entities","stacks"),&NativePickupReplica::bind_batch);
    ClassDB::bind_method(D_METHOD("set_interest","points"),&NativePickupReplica::set_interest);
    ClassDB::bind_method(D_METHOD("replication_description"),&NativePickupReplica::replication_description);
    ClassDB::bind_method(D_METHOD("replication_baseline"),&NativePickupReplica::replication_baseline);
    ClassDB::bind_method(D_METHOD("drain_records"),&NativePickupReplica::drain_records);
    ClassDB::bind_method(D_METHOD("apply_records","bytes"),&NativePickupReplica::apply_records);
    ClassDB::bind_method(D_METHOD("statistics"),&NativePickupReplica::statistics);
    BIND_CONSTANT(VERSION);BIND_CONSTANT(RECORD_BYTES);BIND_CONSTANT(MAX_VISIBLE);BIND_CONSTANT(MAX_BATCHES);
}
bool NativePickupReplica::configure(bool authority,const Transform3D &world){
    if(!main_thread()||configured_||!world.is_finite()||std::abs(world.basis.determinant())<.000001)return false;
    world_=world;authority_=authority;configured_=true;return true;
}
bool NativePickupReplica::bind_batch(int64_t batch,const Ref<NativeEntityStore> &store,const Ref<RefCounted> &stacks){
    if(!main_thread()||!configured_||batch<0||batch>INT32_MAX||store.is_null()||stacks.is_null()||batches_.count(batch)||batches_.size()>=MAX_BATCHES||!live_.empty())return false;
    if(!stacks->has_method("capture_pickup_slots")||!stacks->has_method("validate_pickup_slots")||!stacks->has_method("apply_pickup_slot")||!stacks->has_method("erase_pickup_slot"))return false;
    for(const auto &[id,old]:batches_)if(old.store==store||old.stacks==stacks)return false;
    if(!authority_&&store->count_!=0)return false;
    Batch value;value.store=store;value.stacks=stacks;batches_.emplace(batch,std::move(value));return true;
}
bool NativePickupReplica::set_interest(const PackedVector3Array &points){
    if(!main_thread()||!configured_||!authority_||points.size()>128)return false;
    PackedVector3Array snapped;for(const auto &point:points){if(!point.is_finite()||point.length_squared()>=1e14)return false;snapped.append(point.snapped(Vector3(2,2,2)));}
    if(snapped!=interest_){interest_=snapped;interest_changed_=true;}return true;
}
Dictionary NativePickupReplica::replication_description() const {Dictionary d;d["codec"]="terraforest.public_pickup";d["version"]=VERSION;d["record_bytes"]=RECORD_BYTES;return d;}
PackedByteArray NativePickupReplica::encode(int index,uint32_t generation,uint32_t revision,const Sample &sample,uint32_t flags) const {
    PackedByteArray out;out.resize(RECORD_BYTES);out.fill(0);auto *p=out.ptrw();replication::header(p,index+1,generation,revision,sample.point,flags);
    replication::u32(p+32,uint32_t(sample.key.first));replication::u64(p+40,uint64_t(sample.key.second));std::memcpy(p+48,sample.slot.data(),16);replication::vector(p+64,sample.velocity);return out;
}
bool NativePickupReplica::refresh(){
    bool changed=interest_changed_;std::vector<const Sample *> candidates;
    for(auto &[batch,row]:batches_){
        Dictionary state=row.stacks->call("container_patch_state");const int64_t revision=state.get("revision",-1);
        if(interest_changed_||row.spatial!=row.store->spatial_revision()||row.revision!=revision){
            changed=true;std::map<int64_t,double> found;const auto inverse=world_.affine_inverse();
            for(const auto &point:interest_){
                Dictionary query=row.store->query_sphere_nearest(inverse.xform(point),64,MAX_VISIBLE,16384);++queries_;visited_+=int64_t(query.get("visited",0));
                if(!bool(query.get("ok",false))||!bool(query.get("selection_complete",false)))return false;
                PackedInt64Array ids=query["ids"];
                for(int64_t handle:ids){const auto *slot=row.store->resolve(handle);if(!slot)return false;double distance=world_.xform(slot->position).distance_squared_to(point);auto it=found.find(handle);if(it==found.end()||distance<it->second)found[handle]=distance;}
            }
            PackedInt64Array identities;std::vector<Sample> staged;staged.reserve(found.size());
            for(auto [handle,distance]:found){const auto *slot=row.store->resolve(handle);if(!slot)return false;identities.append(slot->persistent_id);Sample sample;sample.key={batch,int64_t(slot->persistent_id)};sample.point=world_.xform(slot->position);sample.velocity=world_.basis.xform(slot->velocity);sample.distance=distance;staged.push_back(sample);}
            if(!staged.empty()){
                PackedByteArray slots=row.stacks->call("capture_pickup_slots",identities,batch);if(slots.size()!=int64_t(staged.size())*16)return false;
                for(size_t at=0;at<staged.size();++at)std::memcpy(staged[at].slot.data(),slots.ptr()+at*16,16);
            }
            row.cache.swap(staged);row.spatial=row.store->spatial_revision();row.revision=revision;
        }
        for(const auto &sample:row.cache)candidates.push_back(&sample);
    }
    if(!changed)return true;
    std::sort(candidates.begin(),candidates.end(),[](auto a,auto b){return a->distance<b->distance||(a->distance==b->distance&&a->key<b->key);});
    if(candidates.size()>MAX_VISIBLE)candidates.resize(MAX_VISIBLE);
    std::map<Key,const Sample *> desired;for(auto sample:candidates)desired[sample->key]=sample;
    for(auto it=live_.begin();it!=live_.end();){
        if(desired.count(it->first)){++it;continue;}
        auto &entry=entries_[it->second];auto *p=entry.bytes.ptrw();replication::u32(p+12,replication::u32(p+12)+1);replication::u32(p+28,0);dirty_.insert(it->second);it=live_.erase(it);
    }
    for(const auto &[key,sample]:desired){
        auto found=live_.find(key);int index=-1;uint32_t generation=1,revision=1;
        if(found!=live_.end()){index=found->second;auto *p=entries_[index].bytes.ptr();generation=replication::u32(p+8);revision=replication::u32(p+12);auto same=encode(index,generation,revision,*sample,replication::ALIVE);if(same==entries_[index].bytes)continue;++revision;}
        else{
            for(int i=0;i<MAX_VISIBLE;++i)if(!entries_[i].used||replication::u32(entries_[i].bytes.ptr()+28)==0){index=i;break;}
            if(index<0)return false;
            if(entries_[index].used){generation=replication::u32(entries_[index].bytes.ptr()+8)+1;if(!generation)return false;++reused_;}
            live_[key]=index;
        }
        entries_[index].used=true;entries_[index].bytes=encode(index,generation,revision,*sample,replication::ALIVE);dirty_.insert(index);
    }
    interest_changed_=false;++refreshes_;return true;
}
PackedByteArray NativePickupReplica::replication_baseline() const {PackedByteArray out;for(const auto &entry:entries_)if(entry.used)out.append_array(entry.bytes);return out;}
PackedByteArray NativePickupReplica::drain_records(){
    if(!main_thread()||!configured_||!authority_)return {};healthy_=refresh();if(!healthy_)return {};
    PackedByteArray out;for(int index:dirty_)out.append_array(entries_[index].bytes);dirty_.clear();return out;
}
void NativePickupReplica::remove_view(int index){
    if(!entries_[index].used)return;auto *p=entries_[index].bytes.ptr();if(replication::u32(p+28)!=replication::ALIVE)return;
    Key key{replication::u32(p+32),int64_t(replication::u64(p+40))};auto batch=batches_.find(key.first);if(batch==batches_.end())return;
    auto handle=batch->second.store->resolve_identity(key.second);if(handle)batch->second.store->despawn(handle);batch->second.stacks->call("erase_pickup_slot",key.second);live_.erase(key);
}
bool NativePickupReplica::apply_records(const PackedByteArray &bytes){
    if(!main_thread()||!configured_||authority_||bytes.is_empty()||bytes.size()>replication::MAX_PACKET||bytes.size()%RECORD_BYTES)return false;
    std::map<int,PackedByteArray> staged;std::map<int64_t,PackedByteArray> metadata;auto projected=live_;
    for(int at=0;at<bytes.size();at+=RECORD_BYTES){
        const auto *p=bytes.ptr()+at;const uint64_t identity=replication::u64(p);const uint32_t flags=replication::u32(p+28);
        if(!replication::header_valid(p)||identity<1||identity>MAX_VISIBLE||flags==3||replication::u32(p+36)||replication::u32(p+76)||!replication::vector(p+64).is_finite())return false;
        const int index=int(identity)-1;Key key{replication::u32(p+32),int64_t(replication::u64(p+40))};if(!batches_.count(key.first)||key.second<=0||staged.count(index))return false;
        if(entries_[index].used){
            if(entries_[index].bytes==bytes.slice(at,at+RECORD_BYTES))continue;
            auto *old=entries_[index].bytes.ptr();const auto generation=replication::u32(p+8),prior=replication::u32(old+8),revision=replication::u32(p+12),previous=replication::u32(old+12);
            if(generation<prior||(generation==prior&&(revision!=previous&&!replication::newer(revision,previous))))continue;
            if(generation==prior&&flags==replication::ALIVE&&replication::u32(old+28)==0)continue;
            projected.erase({replication::u32(old+32),int64_t(replication::u64(old+40))});
        }
        staged[index]=bytes.slice(at,at+RECORD_BYTES);if(flags==replication::ALIVE)metadata[key.first].append_array(bytes.slice(at+48,at+64));
    }
    for(const auto &[index,record]:staged){auto *p=record.ptr();if(replication::u32(p+28)!=replication::ALIVE)continue;Key key{replication::u32(p+32),int64_t(replication::u64(p+40))};if(!projected.emplace(key,index).second)return false;}
    for(auto &[batch,slots]:metadata)if(!bool(batches_.at(batch).stacks->call("validate_pickup_slots",slots)))return false;
    std::map<int64_t,int64_t> counts;for(const auto &[key,index]:projected)++counts[key.first];
    for(auto [batch,count]:counts)if(count>batches_.at(batch).store->capacity_)return false;
    for(const auto &[index,record]:staged)remove_view(index);
    for(const auto &[index,record]:staged){
        auto *p=record.ptr();Key key{replication::u32(p+32),int64_t(replication::u64(p+40))};auto &batch=batches_.at(key.first);
        if(replication::u32(p+28)==replication::ALIVE){
            auto handle=batch.store->spawn_unchecked(world_.affine_inverse().xform(replication::vector(p+16)),world_.basis.inverse().xform(replication::vector(p+64)),key.second);
            if(!handle||!bool(batch.stacks->call("apply_pickup_slot",key.second,record.slice(48,64))))return false;live_[key]=index;
        }
        entries_[index].used=true;entries_[index].bytes=record;
    }
    return true;
}
Dictionary NativePickupReplica::statistics() const {Dictionary d;d["ok"]=healthy_;d["live"]=int64_t(live_.size());d["queries"]=int64_t(queries_);d["visited"]=int64_t(visited_);d["refreshes"]=int64_t(refreshes_);d["reused_slots"]=int64_t(reused_);d["capacity"]=MAX_VISIBLE;return d;}
}
