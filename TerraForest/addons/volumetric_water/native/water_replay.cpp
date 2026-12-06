// SPDX-License-Identifier: 0BSD
#include "regional_water.hpp"
#include "lake_catalog.hpp"
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#include <set>
#include <cstring>
namespace terraforest {
using namespace godot;
namespace {
constexpr int header=32,checksum_bytes=32,maximum_packet=1024*1024,maximum_expanded=32*1024*1024,maximum_regions=2048;
constexpr uint32_t magic=0x44574654; // TFWD
PackedByteArray checksum(const PackedByteArray &data){Ref<HashingContext> hash;hash.instantiate();if(hash->start(HashingContext::HASH_SHA256)!=OK||hash->update(data)!=OK)return {};return hash->finish();}
}
void NativeWaterReplay::_bind_methods(){
    ClassDB::bind_method(D_METHOD("can_commit"),&NativeWaterReplay::can_commit);
    ClassDB::bind_method(D_METHOD("commit"),&NativeWaterReplay::commit);
}
void NativeRegionalWater::note_replay_region(Key k){
    if(!replay_capture||replay_overflow)return;
    if(replay_regions.size()>=maximum_regions&&!replay_regions.count(k)){replay_overflow=true;return;}
    replay_regions.insert(k);
}
Ref<NativeWaterSnapshot> NativeRegionalWater::freeze_replay_delta(const PackedInt32Array &coordinates){
    if(replay_overflow||fill.running||batch_active||publish_pending||coordinates.size()%3||coordinates.size()>maximum_regions*3)return {};
    Ref<NativeRegionalWater> copy;copy.instantiate();std::set<Key> selected;uint64_t retained=64;
    for(int i=0;i<coordinates.size();i+=3){
        const Vector3i point(coordinates[i],coordinates[i+1],coordinates[i+2]);
        if(point.x<0||point.x>=500||point.y<0||point.y>=64||point.z<0||point.z>=500)return {};
        const auto identity=key(point);if(!selected.insert(identity).second)return {};
    }
    selected.insert(replay_regions.begin(),replay_regions.end());if(selected.size()>maximum_regions)return {};
    for(auto identity:selected){
        const auto found=regions.find(identity);
        if(found==regions.end()||!found->second.valid||!found->second.has_density)return {};
        const auto &region=found->second;
        retained+=sizeof(Region)+Region::payload_bytes+64+region.vacancies.capacity()*sizeof(uint32_t);
        if(region.contacts)retained+=region.contacts->bytes;
        if(region.structures)retained+=region.structures->bytes;
        if(retained>MAX_FROZEN_BYTES)return {};
        copy->regions.emplace(identity,region);
    }
    uint64_t previous=NativeWaterSnapshot::pending_bytes.load();
    do{if(previous>MAX_FROZEN_BYTES-retained)return {};}
    while(!NativeWaterSnapshot::pending_bytes.compare_exchange_weak(previous,previous+retained));
    Ref<NativeWaterSnapshot> result;result.instantiate();result->reserved_bytes=retained;
    result->frozen=copy;Ref<NativeLakeCatalog> catalog;catalog.instantiate();result->catalog=catalog->encode(Array());
    result->replay=true;result->replay_flags=uint32_t(western_ocean)|(uint32_t(surrounding_ocean)<<1);result->replay_regions=selected.size();replay_regions.clear();return result;
}
PackedByteArray NativeWaterSnapshot::serialize_replay_delta(){
    if(!replay)return {};
    const auto raw=serialize_snapshot();
    if(raw.is_empty()||raw.size()>maximum_expanded)return {};
    const auto packed=raw.compress(FileAccess::COMPRESSION_DEFLATE);
    if(packed.is_empty()||packed.size()>maximum_packet-header-checksum_bytes)return {};
    PackedByteArray result;if(result.resize(header)!=OK)return {};result.fill(0);
    result.encode_u32(0,magic);result.encode_u32(4,1);result.encode_u32(8,replay_flags);result.encode_u32(12,replay_regions);result.encode_u32(16,raw.size());result.encode_u32(20,packed.size());
    result.append_array(packed);const auto digest=checksum(result);if(digest.size()!=checksum_bytes)return {};result.append_array(digest);return result;
}
PackedByteArray NativeRegionalWater::capture_replay_delta(const PackedInt32Array &coordinates) const{
    if(fill.running||coordinates.size()%3||coordinates.size()>maximum_regions*3)return {};
    Ref<NativeRegionalWater> copy;copy.instantiate();std::set<Key> selected;
    for(int i=0;i<coordinates.size();i+=3){
        const Vector3i point(coordinates[i],coordinates[i+1],coordinates[i+2]);
        if(point.x<0||point.x>=500||point.y<0||point.y>=64||point.z<0||point.z>=500)return {};
        const Key identity=key(point);if(!selected.insert(identity).second)return {};
        const auto found=regions.find(identity);
        if(found==regions.end()||!found->second.valid||!found->second.has_density)return {};
        copy->regions.emplace(identity,found->second);
        for(auto amount:found->second.water)copy->total+=amount;
    }
    Ref<NativeLakeCatalog> catalog;catalog.instantiate();
    const PackedByteArray raw=copy->capture_snapshot(catalog->encode(Array()));
    if(raw.is_empty()||raw.size()>maximum_expanded)return {};
    const auto packed=raw.compress(FileAccess::COMPRESSION_DEFLATE);
    if(packed.is_empty()||packed.size()>maximum_packet-header-checksum_bytes)return {};
    PackedByteArray result;if(result.resize(header)!=OK)return {};result.fill(0);
    result.encode_u32(0,magic);result.encode_u32(4,1);result.encode_u32(8,uint32_t(western_ocean)|(uint32_t(surrounding_ocean)<<1));
    result.encode_u32(12,selected.size());result.encode_u32(16,raw.size());result.encode_u32(20,packed.size());
    result.append_array(packed);const auto digest=checksum(result);if(digest.size()!=checksum_bytes)return {};result.append_array(digest);return result;
}
Ref<NativeWaterReplay> NativeRegionalWater::prepare_replay_delta(const PackedByteArray &data){
    if(fill.running||batch_active||publish_pending||data.size()<header+checksum_bytes||data.size()>maximum_packet||data.decode_u32(0)!=magic||data.decode_u32(4)!=1||data.decode_u64(24))return {};
    const uint32_t flags=data.decode_u32(8),count=data.decode_u32(12),expanded=data.decode_u32(16),packed=data.decode_u32(20);
    if(flags!=(uint32_t(western_ocean)|(uint32_t(surrounding_ocean)<<1))||count>maximum_regions||expanded<32||expanded>maximum_expanded||int64_t(packed)+header+checksum_bytes!=data.size()||checksum(data.slice(0,data.size()-checksum_bytes))!=data.slice(data.size()-checksum_bytes))return {};
    const auto raw=data.slice(header,data.size()-checksum_bytes).decompress(expanded,FileAccess::COMPRESSION_DEFLATE);
    Ref<NativeRegionalWater> incoming;incoming.instantiate();
    if(raw.size()!=expanded||!incoming->decode(raw,true,false)||incoming->regions.size()!=count)return {};
    Ref<NativeLakeCatalog> catalog;catalog.instantiate();if(incoming->snapshot_catalog(raw)!=catalog->encode(Array()))return {};
    uint64_t removed=0,old_solids=0;size_t additions=0;
    for(const auto &[identity,region]:incoming->regions){
        if(!region.valid||!region.has_density)return {};
        const auto old=regions.find(identity);
        if(old==regions.end())++additions;
        else{
            for(auto amount:static_cast<const Region &>(old->second).water)removed+=amount;
            if(old->second.structures)old_solids+=old->second.structures->bytes;
        }
    }
    if(removed>total||incoming->total>MAX_TOTAL-(total-removed)||regions.size()+additions>MAX_REGIONS||old_solids>solid_cache_bytes||incoming->solid_cache_bytes>64*1024*1024-(solid_cache_bytes-old_solids))return {};
    Ref<NativeWaterReplay> replay;replay.instantiate();replay->owner=Ref<NativeRegionalWater>(this);replay->staged=incoming;
    replay->revision=map_revision;replay->survey=survey_revision;replay->publication=batch_id;
    replay->quantity=total-removed+incoming->total;replay->solid_bytes=solid_cache_bytes-old_solids+incoming->solid_cache_bytes;return replay;
}
bool NativeWaterReplay::can_commit() const{
    return !consumed&&owner.is_valid()&&staged.is_valid()&&owner->map_revision==revision&&owner->survey_revision==survey&&owner->batch_id==publication&&!owner->fill.running&&!owner->batch_active&&!owner->publish_pending;
}
Dictionary NativeWaterReplay::commit(){
    Dictionary result;result["ok"]=false;if(!can_commit())return result;
    consumed=true;std::set<NativeRegionalWater::Key> dirty;PackedInt32Array coordinates;AABB bounds;bool have_bounds=false;
    for(const auto &[identity,region]:staged->regions){
        const auto p=owner->position(identity);for(int axis=0;axis<3;++axis)coordinates.push_back(p[axis]);
        const AABB area(Vector3(p)*4,Vector3(4,4,4));bounds=have_bounds?bounds.merge(area):area;have_bounds=true;
        owner->preserve_mesh_region(identity);owner->regions.erase(identity);owner->restored_cache.erase(identity);owner->request_set.erase(identity);owner->settling_set.erase(identity);
        // A verified newer authority product supersedes the immutable baseline
        // reference and any regenerable pristine cache. Neither contributes to
        // resident totals; install once, then invalidate delayed old reads via
        // the ordinary revision fence below. Preparation never mutates them.
        owner->deferred_regions.erase(identity);
        const auto cached=owner->ocean_cache.find(identity);
        if(cached!=owner->ocean_cache.end()){
            owner->ocean_cache_bytes-=cached->second.bytes;owner->ocean_cache.erase(cached);
        }
        for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){const auto q=p+Vector3i(x,y,z);if(q.x>=0&&q.x<500&&q.y>=0&&q.y<64&&q.z>=0&&q.z<500)dirty.insert(owner->key(q));}
    }
    const auto count=staged->regions.size();owner->regions.merge(staged->regions);owner->total=quantity;owner->solid_cache_bytes=solid_bytes;
    owner->requests.erase(std::remove_if(owner->requests.begin(),owner->requests.end(),[&](auto k){return !owner->request_set.count(k);}),owner->requests.end());
    owner->settling.erase(std::remove_if(owner->settling.begin(),owner->settling.end(),[&](auto k){return !owner->settling_set.count(k);}),owner->settling.end());
    if(count){owner->invalidate_snapshot();for(auto identity:dirty){owner->urgent_meshes.insert(identity);if(owner->mesh_set.insert(identity).second)owner->meshes.push_back(identity);}}
    result["ok"]=true;result["coordinates"]=coordinates;result["bounds"]=bounds;result["regions"]=int64_t(count);result["revision"]=int64_t(owner->map_revision);
    staged.unref();owner.unref();return result;
}
}
