#include "structure_queries.hpp"
#include "block_world.hpp"
#include "static_batch.hpp"
#include "region_world_archive.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/os.hpp>
#include <cmath>
#include <chrono>
namespace terraforest {
using namespace godot;
void NativeStructureQueries::_bind_methods() {
    ClassDB::bind_method(D_METHOD("nearby_models","models","center","radius","limit"),&NativeStructureQueries::nearby_models);
    ClassDB::bind_method(D_METHOD("capture_models","blocks","models","origin","size"),&NativeStructureQueries::capture_models);
    ClassDB::bind_method(D_METHOD("is_collision_region_ready","blocks","models","world_bounds"),&NativeStructureQueries::is_collision_region_ready);
    ClassDB::bind_method(D_METHOD("is_collision_region_ready_shared_frame","blocks","models","world_bounds"),&NativeStructureQueries::is_collision_region_ready_shared_frame);
    ClassDB::bind_method(D_METHOD("is_collision_region_ready_reference","blocks","models","world_bounds"),&NativeStructureQueries::is_collision_region_ready_reference);
    ClassDB::bind_method(D_METHOD("overlap_mask","blocks","models","transforms","prototype_bounds"),&NativeStructureQueries::overlap_mask);
    ClassDB::bind_method(D_METHOD("configure_archive","archive","checkpoint"),&NativeStructureQueries::configure_archive);
    ClassDB::bind_method(D_METHOD("clear_exclusion_cache"),&NativeStructureQueries::clear_exclusion_cache);
    ClassDB::bind_method(D_METHOD("exclusion_stats"),&NativeStructureQueries::exclusion_stats);
    ClassDB::bind_method(D_METHOD("set_readiness_profiling","enabled"),&NativeStructureQueries::set_readiness_profiling);
    ClassDB::bind_method(D_METHOD("take_readiness_profile"),&NativeStructureQueries::take_readiness_profile);
    ClassDB::bind_method(D_METHOD("readiness_model_profile"),&NativeStructureQueries::readiness_model_profile);
    ClassDB::bind_method(D_METHOD("set_readiness_cache_enabled","enabled"),&NativeStructureQueries::set_readiness_cache_enabled);
    ClassDB::bind_method(D_METHOD("readiness_cache_stats"),&NativeStructureQueries::readiness_cache_stats);
    ClassDB::bind_method(D_METHOD("is_collision_region_ready_cached","blocks","models","world_bounds"),&NativeStructureQueries::is_collision_region_ready_cached);
}
Dictionary NativeStructureQueries::capture_models(NativeBlockWorld *blocks,const Array &models,Vector3i origin,Vector3i size) const {
    Dictionary result;result["ok"]=false;result["reason"]="Invalid capture region or model collection";
    if(!blocks||models.size()>256||size.x<=0||size.y<=0||size.z<=0||size.x>256||size.y>256||size.z>256||int64_t(size.x)*size.y*size.z>262144)return result;
    Transform3D frame=blocks->is_inside_tree()?blocks->get_global_transform():blocks->get_transform();
    if(!frame.is_finite()||std::abs(frame.basis.determinant())<1e-12)return result;
    const AABB region{Vector3(origin),Vector3(size)};
    Array attachments;
    for(int i=0;i<models.size();++i){
        if(models[i].get_type()!=Variant::OBJECT)return result;
        Object *object=models[i];auto *batch=Object::cast_to<NativeStaticBatch>(object);
        if(!batch||batch->source_mesh.is_null())return result;
        if(batch->admission){result["reason"]="Wait for model streaming before capturing";return result;}
        Transform3D model_frame=batch->is_inside_tree()?batch->get_global_transform():batch->get_transform();
        Transform3D relative=frame.affine_inverse()*model_frame;
        if(!relative.is_finite()||std::abs(relative.basis.determinant())<1e-12)return result;
        for(const auto &entry:batch->unloaded_regions)if(relative.xform(entry.second.bounds).intersects(region)){
            result["reason"]="Load all selected model regions before capturing";return result;
        }
        for(const auto &entry:batch->render_bounds){
            if(!relative.xform(entry.second).intersects(region))continue;
            auto group=batch->groups.find(entry.first);if(group==batch->groups.end())continue;
            for(int64_t id:group->second){
                Transform3D pose=relative*batch->placement_transform(batch->placements.at(id));
                AABB bounds=pose.xform(batch->source_mesh->get_aabb());
                if(!bounds.intersects(region))continue;
                if(!region.grow(0.0001).encloses(bounds)){result["reason"]="Expand the selection to include each whole object";return result;}
                if(attachments.size()>=4096){result["reason"]="Capture exceeds 4096 attached objects";return result;}
                pose.origin-=Vector3(origin);
                Dictionary item;item["model"]=batch->asset_id;item["transform"]=pose;attachments.append(item);
            }
        }
    }
    result["ok"]=true;result["reason"]="";result["attachments"]=attachments;return result;
}
bool NativeStructureQueries::is_collision_region_ready(NativeBlockWorld *blocks,const Array &models,const AABB &bounds) const {
    if(readiness_profiling)return profile_collision_readiness(blocks,models,bounds);
    if(readiness_cache_enabled)return is_collision_region_ready_cached(blocks,models,bounds);
    return is_collision_region_ready_shared_frame(blocks,models,bounds);
}
void NativeStructureQueries::clear_ready_proofs()const{
    cached_epoch=0;cached_scope.clear();cached_models.clear();cached_frames.clear();ready_proofs.clear();
}
void NativeStructureQueries::set_readiness_cache_enabled(bool enabled){readiness_cache_enabled=enabled;clear_ready_proofs();}
Dictionary NativeStructureQueries::readiness_cache_stats()const{
    Dictionary out;out["enabled"]=readiness_cache_enabled;out["hits"]=int64_t(ready_hits);out["misses"]=int64_t(ready_misses);
    out["invalidations"]=int64_t(ready_invalidations);out["frame_checks"]=int64_t(ready_frame_checks);out["proofs"]=int64_t(ready_proofs.size());
    out["frame_groups"]=int64_t(cached_frames.size());out["models"]=int64_t(cached_models.size());
    out["proof_limit"]=128;out["frame_group_limit"]=16;out["application_reservation_bytes"]=256*1024;
    out["profiling_bypasses_cache"]=readiness_profiling;return out;
}
bool NativeStructureQueries::is_collision_region_ready_cached(NativeBlockWorld *blocks,const Array &models,const AABB &bounds)const{
    // Blocks always get a fresh query: their mesh/ticket/settlement state is
    // independent of model collider publication and cannot share this proof.
    if(!blocks||models.size()>256||!blocks->is_collision_region_ready(bounds))return false;
    return cached_models_ready(models,bounds);
}
static bool enclosed_exactly(const AABB &outer,const AABB &inner){
    const Vector3 outer_end=outer.get_end(),inner_end=inner.get_end();
    for(int axis=0;axis<3;++axis)
        if(inner.position[axis]<outer.position[axis]||inner_end[axis]>outer_end[axis]||
           double(inner.position[axis])+inner.size[axis]>double(outer.position[axis])+outer.size[axis])return false;
    return true;
}
bool NativeStructureQueries::cached_models_ready(const Array &models,const AABB &bounds,bool broaden)const{
    const uint64_t epoch=NativeStaticBatch::collision_readiness_epoch.load(std::memory_order_relaxed);
    // A private Array duplicate compares every identity, not merely a hash or
    // mutable Array alias. The epoch guards retained raw pointers on deletion.
    bool valid=cached_epoch==epoch&&models==cached_scope;
    if(valid)for(const auto &owner:cached_models){
        const auto frame=owner.model->is_inside_tree()?owner.model->get_global_transform():owner.model->get_transform();
        ++ready_frame_checks;
        if(frame!=cached_frames[owner.frame].frame||NativeStaticBatch::collision_readiness_epoch.load(std::memory_order_relaxed)!=epoch){valid=false;break;}
    }
    if(!valid&&!ready_proofs.empty()){++ready_invalidations;clear_ready_proofs();}
    if(valid&&!ready_proofs.empty()){
        std::vector<AABB> local;bool prepared=false;
        for(auto proof=ready_proofs.rbegin();proof!=ready_proofs.rend();++proof){
            if(!enclosed_exactly(proof->world,bounds))continue;
            if(!prepared){
                for(const auto &frame:cached_frames)local.push_back(frame.inverse.xform(bounds));
                prepared=true;
            }
            bool enclosed=true;
            for(size_t index=0;index<local.size();++index)if(!enclosed_exactly(proof->local[index],local[index])){enclosed=false;break;}
            if(enclosed){++ready_hits;return true;}
        }
    }
    ++ready_misses;
    // Misses execute the existing exact test. Keep at most sixteen coordinate
    // frames; exotic multi-frame scopes remain on the uncached path.
    // Prove a modest movement envelope, rather than only the actor's exact
    // moving box. An unavailable envelope retries the original exact query;
    // no false answer or collider requirement is relaxed. Epoch and transform
    // checks still protect every reuse, including within a physics step.
    static const bool envelopes=OS::get_singleton()->get_cmdline_user_args().has("--model-readiness-envelope");
    const AABB tested=envelopes&&broaden?bounds.grow(2.0):bounds;
    std::vector<CachedModel> owners;std::vector<CachedFrame> frames;ReadyProof proof;proof.world=tested;
    NativeStaticBatch::CollisionQueryFrame prepared;bool cacheable=true;
    for(int index=0;index<models.size();++index){
        Variant value=models[index];if(value.get_type()!=Variant::OBJECT){clear_ready_proofs();return false;}
        Object *object=value;auto *model=Object::cast_to<NativeStaticBatch>(object);
        if(!model||!model->collision_region_in_frame(tested,prepared)){
            if(model&&envelopes&&broaden)return cached_models_ready(models,bounds,false);
            clear_ready_proofs();return false;
        }
        if(!cacheable||model->proxy_parts.empty()||(model->placements.empty()&&model->unloaded_regions.empty()))continue;
        int group=0;while(group<int(frames.size())&&frames[group].frame!=prepared.frame)++group;
        if(group==int(frames.size())){
            if(frames.size()>=16){cacheable=false;continue;}
            frames.push_back({prepared.frame,prepared.frame.affine_inverse()});proof.local.push_back(prepared.local);
        }
        owners.push_back({model,group});
    }
    if(!cacheable||NativeStaticBatch::collision_readiness_epoch.load(std::memory_order_relaxed)!=epoch){clear_ready_proofs();return true;}
    if(!valid){cached_scope=models.duplicate();cached_models=std::move(owners);cached_frames=std::move(frames);cached_epoch=epoch;}
    // With equal scope, frames and epoch, the frame groups retain their order.
    if(ready_proofs.size()>=128)ready_proofs.pop_front();ready_proofs.push_back(std::move(proof));return true;
}
bool NativeStructureQueries::is_collision_region_ready_reference(NativeBlockWorld *blocks,const Array &models,const AABB &bounds) const {
    if(!blocks||models.size()>256||!blocks->is_collision_region_ready(bounds))return false;
    for(int i=0;i<models.size();i++) {
        Variant value=models[i];if(value.get_type()!=Variant::OBJECT)return false;
        Object *object=value;auto *model=Object::cast_to<NativeStaticBatch>(object);
        if(!model||!model->is_collision_region_ready(bounds))return false;
    }
    return true;
}
void NativeStructureQueries::set_readiness_profiling(bool enabled){readiness_profiling=enabled;readiness_frame={};readiness_owners.clear();}
bool NativeStructureQueries::is_collision_region_ready_shared_frame(NativeBlockWorld *blocks,const Array &models,const AABB &bounds)const{
    if(!blocks||models.size()>256||!blocks->is_collision_region_ready(bounds))return false;
    NativeStaticBatch::CollisionQueryFrame prepared;
    for(int i=0;i<models.size();++i){
        Variant value=models[i];if(value.get_type()!=Variant::OBJECT)return false;
        Object *object=value;auto *model=Object::cast_to<NativeStaticBatch>(object);
        if(!model||!model->collision_region_in_frame(bounds,prepared))return false;
    }
    return true;
}
Dictionary NativeStructureQueries::take_readiness_profile(){
    Dictionary out;
    if(readiness_profiling){
        out["queries"]=int64_t(readiness_frame.queries);out["blocks_us"]=readiness_frame.blocks_ns/1000.0;
        out["dispatch_us"]=readiness_frame.dispatch_ns/1000.0;out["models_us"]=readiness_frame.models_ns/1000.0;
        out["model_calls"]=int64_t(readiness_frame.model_calls);
    }
    readiness_frame={};return out;
}
Array NativeStructureQueries::readiness_model_profile()const{
    Array out;
    static const char *names[]={"queries","certified","unloaded_nodes","placements","bounds_tests","dirty_queries","complete_queries","published_queries"};
    for(const auto &entry:readiness_owners){
        Dictionary row;row["asset"]=entry.second.asset;row["query_us"]=entry.second.ns/1000.0;
        for(int i=0;i<8;++i)row[names[i]]=int64_t(entry.second.counters[i]);
        out.append(row);
    }
    return out;
}
bool NativeStructureQueries::profile_collision_readiness(NativeBlockWorld *blocks,const Array &models,const AABB &bounds)const{
    using Clock=std::chrono::steady_clock;
    const auto elapsed=[](Clock::time_point began){return uint64_t(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-began).count());};
    ++readiness_frame.queries;
    auto began=Clock::now();
    const bool ready=blocks&&models.size()<=256&&blocks->is_collision_region_ready(bounds);
    readiness_frame.blocks_ns+=elapsed(began);if(!ready)return false;
    NativeStaticBatch::CollisionQueryFrame prepared;
    for(int i=0;i<models.size();++i){
        began=Clock::now();Variant value=models[i];
        if(value.get_type()!=Variant::OBJECT){readiness_frame.dispatch_ns+=elapsed(began);return false;}
        Object *object=value;auto *model=Object::cast_to<NativeStaticBatch>(object);
        readiness_frame.dispatch_ns+=elapsed(began);if(!model)return false;
        const uint64_t identity=model->get_instance_id();
        // Diagnostic identities never grow without bound if collections churn.
        if(!readiness_owners.count(identity)&&readiness_owners.size()>=256)readiness_owners.clear();
        auto &owner=readiness_owners[identity];if(owner.asset.is_empty())owner.asset=model->asset_id;
        began=Clock::now();const bool model_ready=model->profile_collision_region(bounds,owner.counters,&prepared);
        const uint64_t ns=elapsed(began);owner.ns+=ns;readiness_frame.models_ns+=ns;++readiness_frame.model_calls;
        if(!model_ready)return false;
    }
    return true;
}
}
