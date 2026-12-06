// SPDX-License-Identifier: 0BSD
#include "snapshot_replica.hpp"
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <climits>
#include <cstring>
#include <vector>
namespace terraforest {
using namespace godot;
namespace {
bool main_thread(){return OS::get_singleton()->get_thread_caller_id()==OS::get_singleton()->get_main_thread_id();}
bool methods(const Ref<RefCounted> &value,const StringName &revision){return value.is_valid()&&value->has_method("capture_storage_snapshot")&&value->has_method("validate_snapshot")&&value->has_method("restore_storage_snapshot")&&value->has_method(revision);}
bool accepted(const Ref<RefCounted> &owner,const StringName &method,const PackedByteArray &bytes){const Variant result=owner->call(method,bytes);return result.get_type()==Variant::BOOL&&bool(result);}
}
void NativeSnapshotReplica::_bind_methods(){
    ClassDB::bind_method(D_METHOD("configure","schema","revision_method"),&NativeSnapshotReplica::configure,DEFVAL("snapshot"));
    ClassDB::bind_method(D_METHOD("bind_owner","entity","owner"),&NativeSnapshotReplica::bind_owner);
    ClassDB::bind_method(D_METHOD("unbind_owner","entity"),&NativeSnapshotReplica::unbind_owner);
    ClassDB::bind_method(D_METHOD("bind_receiver","entity","owner"),&NativeSnapshotReplica::bind_receiver);
    ClassDB::bind_method(D_METHOD("replication_description"),&NativeSnapshotReplica::replication_description);
    ClassDB::bind_method(D_METHOD("replication_baseline"),&NativeSnapshotReplica::replication_baseline);
    ClassDB::bind_method(D_METHOD("drain_records"),&NativeSnapshotReplica::drain_records);
    ClassDB::bind_method(D_METHOD("apply_records","bytes"),&NativeSnapshotReplica::apply_records);
    ClassDB::bind_method(D_METHOD("authority_revision","expected_local_revision"),&NativeSnapshotReplica::authority_revision);
    BIND_CONSTANT(VERSION);BIND_CONSTANT(MAX_OWNERS);BIND_CONSTANT(RECORD_BYTES);BIND_CONSTANT(MAX_INLINE_BYTES);BIND_CONSTANT(MAX_SNAPSHOT_BYTES);
}
bool NativeSnapshotReplica::capture(const Ref<RefCounted> &value,PackedByteArray &bytes,int64_t &revision,bool check_fit) const {
    if(!main_thread()||!methods(value,revision_method_)||(schema_.is_valid()&&value->get_class()!=schema_->get_class()))return false;
    const Variant data=value->call("capture_storage_snapshot"),state=value->call(revision_method_);
    if(data.get_type()!=Variant::PACKED_BYTE_ARRAY||state.get_type()!=Variant::DICTIONARY)return false;
    bytes=data;const Dictionary metadata=state;const Variant stamp=metadata.get("revision",Variant());
    if(bytes.is_empty()||bytes.size()>MAX_SNAPSHOT_BYTES||stamp.get_type()!=Variant::INT||int64_t(stamp)<0)return false;
    if(check_fit&&bytes.size()>MAX_INLINE_BYTES){const auto packed=bytes.compress(FileAccess::COMPRESSION_ZSTD);if(packed.is_empty()||packed.size()>MAX_INLINE_BYTES)return false;}
    revision=stamp;return accepted(value,"validate_snapshot",bytes)&&(schema_.is_null()||accepted(schema_,"validate_snapshot",bytes));
}
bool NativeSnapshotReplica::configure(const Ref<RefCounted> &schema,const StringName &revision_method){
    if(!main_thread()||schema_.is_valid())return false;
    if(revision_method.is_empty()||String(revision_method).begins_with("_"))return false;revision_method_=revision_method;
    PackedByteArray bytes;int64_t revision;if(!capture(schema,bytes,revision))return false;
    schema_=schema;return true;
}
bool NativeSnapshotReplica::bind_owner(int64_t entity,const Ref<RefCounted> &value){
    if(!main_thread()||schema_.is_null()||receiver_.is_valid()||entity<=0)return false;
    auto found=owners_.find(entity);if(found!=owners_.end())return found->second.value==value;
    if(owners_.size()>=MAX_OWNERS||next_generation_>UINT32_MAX)return false;
    for(const auto &[id,owner]:owners_)if(owner.value==value)return false;
    PackedByteArray bytes;int64_t revision;if(!capture(value,bytes,revision))return false;
    Owner owner;owner.value=value;owner.generation=uint32_t(next_generation_++);owners_.emplace(uint64_t(entity),std::move(owner));return true;
}
bool NativeSnapshotReplica::unbind_owner(int64_t entity){return main_thread()&&entity>0&&owners_.erase(uint64_t(entity));}
bool NativeSnapshotReplica::bind_receiver(int64_t entity,const Ref<RefCounted> &value){
    if(!main_thread()||schema_.is_null()||entity<=0||receiver_.is_valid()||!owners_.empty())return false;
    PackedByteArray bytes;int64_t revision;if(!capture(value,bytes,revision))return false;
    receiver_=value;expected_=uint64_t(entity);return true;
}
Dictionary NativeSnapshotReplica::replication_description() const {
    Dictionary result;result["codec"]=String("native_snapshot.")+(schema_.is_valid()?String(schema_->get_class()).to_snake_case():String("unconfigured"));
    result["version"]=VERSION;result["record_bytes"]=RECORD_BYTES;result["owner_private"]=true;return result;
}
PackedByteArray NativeSnapshotReplica::collect(bool all){
    if(!main_thread()||schema_.is_null()||receiver_.is_valid())return {};
    struct Pending {uint64_t entity;PackedByteArray bytes,encoded;int64_t revision;bool changed;};std::vector<Pending> staged;
    for(const auto &[entity,owner]:owners_){
        Pending next;next.entity=entity;if(!capture(owner.value,next.bytes,next.revision,false))return {};
        next.changed=next.revision!=owner.revision||next.bytes!=owner.snapshot;
        if(next.changed&&owner.publication==UINT32_MAX)return {};
        if(next.changed){next.encoded=next.bytes.size()>MAX_INLINE_BYTES?next.bytes.compress(FileAccess::COMPRESSION_ZSTD):next.bytes;if(next.encoded.is_empty()||next.encoded.size()>MAX_INLINE_BYTES)return {};}
        staged.push_back(std::move(next));
    }
    int count=0;for(const auto &next:staged)count+=all||next.changed;
    PackedByteArray output;if(output.resize(count*RECORD_BYTES)!=OK)return {};output.fill(0);int offset=0;
    for(auto &next:staged){
        auto &owner=owners_.at(next.entity);
        if(next.changed){owner.snapshot=std::move(next.bytes);owner.encoded=std::move(next.encoded);owner.revision=next.revision;++owner.publication;}
        if(!all&&!next.changed)continue;
        auto *p=output.ptrw()+offset;offset+=RECORD_BYTES;replication::header(p,next.entity,owner.generation,owner.publication,Vector3(),replication::ALIVE);
        const auto &packed=owner.encoded;
        replication::u32(p+32,packed.size());replication::u32(p+36,owner.snapshot.size()>MAX_INLINE_BYTES?owner.snapshot.size():0);replication::u64(p+40,uint64_t(owner.revision));
        std::memcpy(p+48,packed.ptr(),packed.size());
    }
    return output;
}
bool NativeSnapshotReplica::apply_records(const PackedByteArray &bytes){
    if(!main_thread()||receiver_.is_null()||bytes.size()!=RECORD_BYTES)return false;
    const auto *p=bytes.ptr();const uint32_t generation=replication::u32(p+8),publication=replication::u32(p+12),size=replication::u32(p+32);
    const uint32_t original_size=replication::u32(p+36);
    if(!replication::header_valid(p)||replication::u64(p)!=expected_||replication::u32(p+28)!=replication::ALIVE||replication::vector(p+16)!=Vector3()||!publication||!size||size>MAX_INLINE_BYTES||(original_size&&(original_size<=MAX_INLINE_BYTES||original_size>MAX_SNAPSHOT_BYTES))||replication::u64(p+40)>INT64_MAX)return false;
    if(received_generation_&&(generation<received_generation_||(generation==received_generation_&&!replication::newer(publication,received_publication_))))return false;
    for(int at=48+size;at<RECORD_BYTES;++at)if(p[at])return false;
    const auto encoded=bytes.slice(48,48+size);const auto snapshot=original_size?encoded.decompress(original_size,FileAccess::COMPRESSION_ZSTD):encoded;
    if(snapshot.is_empty()||(original_size&&snapshot.size()!=original_size))return false;
    if(!accepted(schema_,"validate_snapshot",snapshot)||!accepted(receiver_,"validate_snapshot",snapshot)||!accepted(receiver_,"restore_storage_snapshot",snapshot))return false;
    const Variant state=receiver_->call(revision_method_);if(state.get_type()!=Variant::DICTIONARY)return false;
    const Variant revision=Dictionary(state).get("revision",Variant());if(revision.get_type()!=Variant::INT||int64_t(revision)<0)return false;
    local_revision_=revision;authority_revision_=int64_t(replication::u64(p+40));received_generation_=generation;received_publication_=publication;return true;
}
int64_t NativeSnapshotReplica::authority_revision(int64_t expected_local_revision) const {
    if(!main_thread()||receiver_.is_null()||!received_generation_||expected_local_revision!=local_revision_)return -1;
    const Variant state=receiver_->call(revision_method_);if(state.get_type()!=Variant::DICTIONARY)return -1;
    const Variant revision=Dictionary(state).get("revision",Variant());return revision.get_type()==Variant::INT&&int64_t(revision)==local_revision_?authority_revision_:-1;
}
}
