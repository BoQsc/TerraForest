// SPDX-License-Identifier: 0BSD
#include "block_world.hpp"
#include <godot_cpp/classes/hashing_context.hpp>
#include <climits>

namespace terraforest {
namespace {
constexpr int patch_header=36,patch_trailer=32,patch_sample_limit=262144;
constexpr uint32_t patch_magic=0x31504254;
bool patch_bounds(Vector3i origin,Vector3i size){
    int64_t samples=1;
    for(int axis=0;axis<3;++axis){
        if(size[axis]<1||size[axis]>128||origin[axis]<-1048575||int64_t(origin[axis])+size[axis]-1>1048575)return false;
        samples*=size[axis];
    }
    return samples<=patch_sample_limit;
}
PackedByteArray patch_digest(const PackedByteArray &bytes){
    Ref<HashingContext> hash;hash.instantiate();
    if(hash.is_null()||hash->start(HashingContext::HASH_SHA256)!=OK||hash->update(bytes.slice(0,bytes.size()-patch_trailer))!=OK)return {};
    return hash->finish();
}
bool decode_patch(const PackedByteArray &bytes,Vector3i &origin,Vector3i &size){
    if(bytes.size()<patch_header+patch_trailer+2||bytes.size()>patch_header+patch_trailer+patch_sample_limit*2||
        bytes.decode_u32(0)!=patch_magic||bytes.decode_u32(4)!=1)return false;
    for(int axis=0;axis<3;++axis){origin[axis]=bytes.decode_s32(8+axis*4);size[axis]=bytes.decode_s32(20+axis*4);}
    if(!patch_bounds(origin,size))return false;
    const int count=size.x*size.y*size.z;
    if(bytes.decode_u32(32)!=uint32_t(count)||bytes.size()!=patch_header+patch_trailer+count*2)return false;
    if(patch_digest(bytes)!=bytes.slice(bytes.size()-patch_trailer))return false;
    for(int index=0;index<count;++index)if(!valid_block_word(bytes.decode_u16(patch_header+index*2)))return false;
    return true;
}
}
Dictionary NativeBlockWorld::cell_patch_state() const {
    Dictionary result;result["epoch"]=int64_t(storage_epoch);result["revision"]=int64_t(content_revision);return result;
}
bool NativeBlockWorld::validate_cell_patch(const PackedByteArray &bytes) const {
    Vector3i origin,size;return decode_patch(bytes,origin,size);
}
PackedByteArray NativeBlockWorld::capture_cell_patch(Vector3i origin,Vector3i size,int64_t expected_revision,int64_t expected_epoch) const {
    if(expected_revision<0||uint64_t(expected_revision)!=content_revision||expected_epoch<0||uint64_t(expected_epoch)!=storage_epoch||
        !patch_bounds(origin,size)||unavailable_region(AABB(Vector3(origin),Vector3(size))))return {};
    const int count=size.x*size.y*size.z;PackedByteArray result;
    if(result.resize(patch_header+patch_trailer+count*2)!=OK)return {};
    result.encode_u32(0,patch_magic);result.encode_u32(4,1);
    for(int axis=0;axis<3;++axis){result.encode_s32(8+axis*4,origin[axis]);result.encode_s32(20+axis*4,size[axis]);}
    result.encode_u32(32,count);int index=0;
    for(int z=0;z<size.z;++z)for(int y=0;y<size.y;++y)for(int x=0;x<size.x;++x)
        result.encode_u16(patch_header+2*index++,cell(origin.x+x,origin.y+y,origin.z+z));
    const PackedByteArray digest=patch_digest(result);if(digest.size()!=patch_trailer)return {};
    for(int offset=0;offset<patch_trailer;++offset)result.set(result.size()-patch_trailer+offset,digest[offset]);
    return result;
}
Dictionary NativeBlockWorld::restore_cell_patch(const PackedByteArray &bytes,int64_t expected_revision,int64_t expected_epoch){
    Dictionary result;result["ok"]=false;result["changes"]=0;result["epoch"]=int64_t(storage_epoch);result["revision"]=int64_t(content_revision);
    result["bounds"]=AABB();
    Vector3i origin,size;
    if(expected_revision<0||uint64_t(expected_revision)!=content_revision||expected_epoch<0||uint64_t(expected_epoch)!=storage_epoch||
        content_revision>=uint64_t(INT64_MAX)||!decode_patch(bytes,origin,size)||unavailable_region(AABB(Vector3(origin),Vector3(size))))return result;
    const int count=size.x*size.y*size.z;PackedInt32Array records;
    if(records.resize(count*4)!=OK)return result;
    int index=0,changes=0;
    for(int z=0;z<size.z;++z)for(int y=0;y<size.y;++y)for(int x=0;x<size.x;++x){
        const int word=bytes.decode_u16(patch_header+2*index++);
        if(word==cell(origin.x+x,origin.y+y,origin.z+z))continue;
        const int offset=changes++*4;
        records.set(offset,origin.x+x);records.set(offset+1,origin.y+y);records.set(offset+2,origin.z+z);records.set(offset+3,word);
    }
    if(records.resize(changes*4)!=OK)return result;
    bool changed=false;AABB changed_bounds;
    if(changes&&!apply_cells(records,false,changed,&changed_bounds))return result;
    result["ok"]=true;result["changes"]=changes;result["revision"]=int64_t(content_revision);result["bounds"]=changed_bounds;
    if(changed){emit_signal("cells_changed",changed_bounds);emit_signal("changed");}
    return result;
}
// Coordinated replication uses the same validated packet codec, staging only
// touched chunks. No whole-world clone or per-cell bridge loop is required.
bool NativeBlockWorld::prepare_cell_patch(const PackedByteArray &bytes,CellPatchPlan &plan) const {
    Vector3i origin,size;
    if(!decode_patch(bytes,origin,size)||size.x>64||size.y>64||size.z>64)return false;
    plan.bounds=AABB(Vector3(origin),Vector3(size));
    if(unavailable_region(plan.bounds))return false;
    int index_in_packet=0;
    for(int z=0;z<size.z;++z)for(int y=0;y<size.y;++y)for(int x=0;x<size.x;++x){
        const int px=origin.x+x,py=origin.y+y,pz=origin.z+z;
        const auto desired=uint16_t(bytes.decode_u16(patch_header+2*index_in_packet++));
        if(desired==cell(px,py,pz))continue;
        const auto key=key_for(px,py,pz);auto candidate=plan.chunks.find(key);
        if(candidate==plan.chunks.end()){
            auto old=chunks.find(key);
            candidate=plan.chunks.emplace(key,old==chunks.end()?BlockChunk():old->second).first;
            for(const auto &neighbor:std::initializer_list<BlockKey>{key,{key.x-1,key.y,key.z},{key.x+1,key.y,key.z},{key.x,key.y-1,key.z},{key.x,key.y+1,key.z},{key.x,key.y,key.z-1},{key.x,key.y,key.z+1}})plan.invalidations.insert(neighbor);
        }
        auto &chunk=candidate->second;auto &word=chunk.cells[index(px,py,pz)];
        chunk.count+=int(desired!=0)-int(word!=0);word=desired;
        auto &column=chunk.columns[(px&15)+16*(pz&15)];const uint16_t bit=uint16_t(1u<<(py&15));
        column=word?uint16_t(column|bit):uint16_t(column&~bit);
        const AABB changed(Vector3(px,py,pz),Vector3(1,1,1));
        plan.changed_bounds=plan.changes?plan.changed_bounds.merge(changed):changed;++plan.changes;
    }
    int final_count=int(chunks.size());
    for(const auto &entry:plan.chunks)final_count+=int(entry.second.count>0)-int(chunks.count(entry.first)>0);
    return final_count<=2048;
}
void NativeBlockWorld::install_cell_patch(CellPatchPlan &plan) {
    for(auto it=plan.chunks.begin();it!=plan.chunks.end();){
        auto old=chunks.find(it->first);
        if(!it->second.count){if(old!=chunks.end())chunks.erase(old);it=plan.chunks.erase(it);}
        else if(old!=chunks.end()){old->second=std::move(it->second);it=plan.chunks.erase(it);}
        else {auto next=it++;chunks.insert(plan.chunks.extract(next));}
    }
    if(!plan.changes)return;
    ++mutation_revision;++content_revision;survey_saved_identity=String();clear_history();
    for(const auto &key:plan.invalidations)invalidate(key);
    set_process(true);
}
}
