#include "static_batch.hpp"
#include "model_horizon.hpp"
#include "model_map_region.hpp"
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <cmath>
#include <cstring>
namespace terraforest {
std::atomic<uint64_t> NativeStaticBatch::collision_readiness_epoch{1};
NativeStaticBatch::NativeStaticBatch() {set_notify_transform(true);}
void NativeStaticBatch::_bind_methods() {
    // Enumerate origins, not visual or collision bounds. Group keys are 32 m
    // cells in the local frame. Callers must acquire cold neighbours first.
    ClassDB::bind_static_method("NativeStaticBatch",D_METHOD("origins_in_radius","batch","center","radius"),
        +[](NativeStaticBatch *batch,Vector3 center,double radius)->PackedInt64Array {
            PackedInt64Array ids;
            if(!batch||!center.is_finite()||!std::isfinite(radius)||radius<=0||radius>64)return ids;
            const Transform3D frame=batch->is_inside_tree()?batch->get_global_transform():batch->get_transform();
            if(!frame.is_finite()||std::abs(frame.basis.determinant())<1e-9)return ids;
            const Vector3 extent(radius,radius,radius);
            const AABB local=frame.affine_inverse().xform(AABB(center-extent,extent*2));
            const Vector3 low=local.position.floor(),high=local.get_end().ceil();
            auto visit=[&](const auto &group){
                if(batch->unloaded_regions.count(group.first))return;
                for(int64_t id:group.second) {
                    const auto &p=batch->placements.at(id);
                    if(frame.xform(Vector3(p[3],p[7],p[11])).distance_squared_to(center)<radius*radius)
                        ids.push_back(id);
                }
            };
            if(!low.is_finite()||!high.is_finite()||low.length_squared()>1e13||high.length_squared()>1e13||local.size.length_squared()>1e5) {
                for(const auto &group:batch->groups)visit(group);
            } else {
                const Vector3i a=(low/32).floor(),b=(high/32).floor();
                for(int z=a.z;z<=b.z;++z)for(int y=a.y;y<=b.y;++y)for(int x=a.x;x<=b.x;++x) {
                    auto group=batch->groups.find({x,y,z});
                    if(group!=batch->groups.end())visit(*group);
                }
            }
            ids.sort();return ids;
        });
    ClassDB::bind_method(D_METHOD("definition_identity"),&NativeStaticBatch::definition_identity);
    ClassDB::bind_method(D_METHOD("placement_patch_state"),&NativeStaticBatch::placement_patch_state);
    ClassDB::bind_method(D_METHOD("capture_placement_patch","origin","size","expected_revision","expected_owner"),&NativeStaticBatch::capture_placement_patch);
    ClassDB::bind_method(D_METHOD("capture_changed_placement_patch","bounds"),&NativeStaticBatch::capture_changed_placement_patch);
    ClassDB::bind_method(D_METHOD("validate_placement_patch","bytes"),&NativeStaticBatch::validate_placement_patch);
    ClassDB::bind_method(D_METHOD("placement_patch_members","bytes"),&NativeStaticBatch::placement_patch_members);
    ClassDB::bind_method(D_METHOD("restore_placement_patch","bytes","expected_revision","expected_owner"),&NativeStaticBatch::restore_placement_patch);
    ClassDB::bind_method(D_METHOD("survey_prototype_bounds"),&NativeStaticBatch::survey_prototype_bounds);
    ClassDB::bind_method(D_METHOD("survey_cache_identity"),&NativeStaticBatch::survey_cache_identity);
    ClassDB::bind_method(D_METHOD("survey_index"),&NativeStaticBatch::survey_index);
    ClassDB::bind_method(D_METHOD("survey_revision_id"),&NativeStaticBatch::survey_revision_id);
    ClassDB::bind_method(D_METHOD("survey_bounds","region","after_id","expected_revision"),&NativeStaticBatch::survey_bounds);
    ClassDB::bind_method(D_METHOD("set_removal_protected","id","enabled"),&NativeStaticBatch::set_removal_protected);
    ClassDB::bind_method(D_METHOD("is_removal_protected","id"),&NativeStaticBatch::is_removal_protected);
    ClassDB::bind_method(D_METHOD("begin_region_retirement","bytes"),&NativeStaticBatch::begin_region_retirement);
    ClassDB::bind_method(D_METHOD("advance_region_retirement","max_records","max_hash_bytes","max_usec"),&NativeStaticBatch::advance_region_retirement);
    ClassDB::bind_method(D_METHOD("cancel_region_retirement"),&NativeStaticBatch::cancel_region_retirement);
    ClassDB::bind_method(D_METHOD("begin_region_admission","bytes"),&NativeStaticBatch::begin_region_admission);
    ClassDB::bind_method(D_METHOD("advance_region_admission","max_records","max_hash_bytes","max_usec"),&NativeStaticBatch::advance_region_admission);
    ClassDB::bind_method(D_METHOD("cancel_region_admission"),&NativeStaticBatch::cancel_region_admission);
    ClassDB::bind_method(D_METHOD("region_admission_stats"),&NativeStaticBatch::region_admission_stats);
    ClassDB::bind_method(D_METHOD("capture_storage_state"),&NativeStaticBatch::capture_storage_state);
    ClassDB::bind_method(D_METHOD("capture_region","region"),&NativeStaticBatch::capture_region);
    ClassDB::bind_method(D_METHOD("validate_region_snapshot","bytes"),&NativeStaticBatch::validate_region_snapshot);
    ClassDB::bind_method(D_METHOD("unload_region","expected_snapshot"),&NativeStaticBatch::unload_region);
    ClassDB::bind_method(D_METHOD("restore_region","bytes"),&NativeStaticBatch::restore_region);
    ClassDB::bind_method(D_METHOD("is_region_loaded","region"),&NativeStaticBatch::is_region_loaded);
    ClassDB::bind_method(D_METHOD("region_stats"),&NativeStaticBatch::region_stats);
    ClassDB::bind_method(D_METHOD("configure_collision_only"),&NativeStaticBatch::configure_collision_only);
    ClassDB::bind_method(D_METHOD("upsert_transforms","ids","transforms"),&NativeStaticBatch::upsert_transforms);
    ClassDB::bind_method(D_METHOD("overlap_mask","transforms","prototype_bounds"),&NativeStaticBatch::overlap_mask);
    ClassDB::bind_method(D_METHOD("can_insert_instance","transform","protected_bounds"),&NativeStaticBatch::can_insert_instance,DEFVAL(AABB()));
    ClassDB::bind_method(D_METHOD("insert_instance","transform","protected_bounds"),&NativeStaticBatch::insert_instance,DEFVAL(AABB()));
    ClassDB::bind_method(D_METHOD("set_instances","mesh","transforms"),&NativeStaticBatch::set_instances);
    ClassDB::bind_method(D_METHOD("configure_asset","asset_id","mesh"),&NativeStaticBatch::configure_asset);
    ClassDB::bind_method(D_METHOD("lock_asset_identity"),&NativeStaticBatch::lock_asset_identity);
    ClassDB::bind_method(D_METHOD("upsert_instances","ids","transforms"),&NativeStaticBatch::upsert_instances);
    ClassDB::bind_method(D_METHOD("set_instance_visual_hidden","id","hidden"),&NativeStaticBatch::set_instance_visual_hidden);
    ClassDB::bind_method(D_METHOD("is_instance_visual_hidden","id"),&NativeStaticBatch::is_instance_visual_hidden);
    ClassDB::bind_method(D_METHOD("remove_instances","ids"),&NativeStaticBatch::remove_instances);
    ClassDB::bind_method(D_METHOD("clear_instances"),&NativeStaticBatch::clear_instances);
    ClassDB::bind_method(D_METHOD("begin_transient_clear"),&NativeStaticBatch::begin_transient_clear);
    ClassDB::bind_method(D_METHOD("advance_transient_clear","max_records","max_usec"),&NativeStaticBatch::advance_transient_clear);
    ClassDB::bind_method(D_METHOD("get_instance","id"),&NativeStaticBatch::get_instance);
    ClassDB::bind_method(D_METHOD("get_ids","include_paged_out"),&NativeStaticBatch::get_ids,DEFVAL(false));
    ClassDB::bind_method(D_METHOD("capture_snapshot"),&NativeStaticBatch::capture_snapshot);
    ClassDB::bind_method(D_METHOD("validate_snapshot","bytes"),&NativeStaticBatch::validate_snapshot);
    ClassDB::bind_method(D_METHOD("restore_snapshot","bytes"),&NativeStaticBatch::restore_snapshot);
    ClassDB::bind_method(D_METHOD("validate_metadata","bytes"),&NativeStaticBatch::validate_metadata);
    ClassDB::bind_method(D_METHOD("restore_metadata","bytes"),&NativeStaticBatch::restore_metadata);
    ClassDB::bind_method(D_METHOD("stats"),&NativeStaticBatch::stats);
    ClassDB::bind_method(D_METHOD("configure_render_streaming","enabled","radius","batch_limit","byte_limit","uploads_per_tick","bytes_per_tick"),&NativeStaticBatch::configure_render_streaming);
    ClassDB::bind_method(D_METHOD("set_render_focus","focus"),&NativeStaticBatch::set_render_focus);
    ClassDB::bind_method(D_METHOD("configure_surface_lod","near_mesh","far_mesh","error"),&NativeStaticBatch::configure_surface_lod);
    ClassDB::bind_method(D_METHOD("update_surface_lod"),&NativeStaticBatch::update_surface_lod);
    ClassDB::bind_method(D_METHOD("set_render_radius","radius"),&NativeStaticBatch::set_render_radius);
    ClassDB::bind_method(D_METHOD("set_minimum_paging_radius","radius"),&NativeStaticBatch::set_minimum_paging_radius);
    ClassDB::bind_method(D_METHOD("placement_neighborhood_ready","world_point","radius"),&NativeStaticBatch::placement_neighborhood_ready);
    ClassDB::bind_method(D_METHOD("is_instance_paged_out","id"),&NativeStaticBatch::is_instance_paged_out);
    ClassDB::bind_method(D_METHOD("render_stats"),&NativeStaticBatch::render_stats);
    ClassDB::bind_method(D_METHOD("render_frame_profile"),&NativeStaticBatch::render_frame_profile);
    ClassDB::bind_method(D_METHOD("is_render_region_ready","world_bounds"),&NativeStaticBatch::is_render_region_ready);
    ClassDB::bind_method(D_METHOD("configure_appearance_fade"),&NativeStaticBatch::configure_appearance_fade);
    ClassDB::bind_method(D_METHOD("configure_render_partitions","subdivisions","bounds_padding"),&NativeStaticBatch::configure_render_partitions);
    ClassDB::bind_method(D_METHOD("set_casts_shadows","enabled"),&NativeStaticBatch::set_casts_shadows);
    ClassDB::bind_method(D_METHOD("set_shadow_distance","radius"),&NativeStaticBatch::set_shadow_distance);
    ClassDB::bind_method(D_METHOD("configure_collision","box","radius","instance_limit","builds_per_tick"),&NativeStaticBatch::configure_collision);
    ClassDB::bind_method(D_METHOD("configure_compound_collision","boxes","radius","instance_limit","builds_per_tick","shape_limit","shapes_per_tick"),&NativeStaticBatch::configure_compound_collision);
    ClassDB::bind_method(D_METHOD("set_collision_focus","focus"),&NativeStaticBatch::set_collision_focus);
    ClassDB::bind_method(D_METHOD("collision_body_for","identity"),&NativeStaticBatch::collision_body_for);
    ClassDB::bind_method(D_METHOD("collision_identities"),&NativeStaticBatch::collision_identities);
    ClassDB::bind_method(D_METHOD("set_navigation_interest","points"),&NativeStaticBatch::set_navigation_interest);
    ClassDB::bind_method(D_METHOD("collision_stats"),&NativeStaticBatch::collision_stats);
    ClassDB::bind_method(D_METHOD("is_collision_region_ready","world_bounds"),&NativeStaticBatch::is_collision_region_ready);
    ClassDB::bind_method(D_METHOD("placement_for_body","body"),&NativeStaticBatch::placement_for_body);
    ADD_SIGNAL(MethodInfo("changed"));
    ADD_SIGNAL(MethodInfo("exclusion_changed"));
    ADD_SIGNAL(MethodInfo("exclusion_region_changed",PropertyInfo(Variant::AABB,"bounds")));
    ADD_SIGNAL(MethodInfo("obstacles_changed",PropertyInfo(Variant::AABB,"bounds")));
    ClassDB::bind_method(D_METHOD("instance_obstacle_bounds","identity"),&NativeStaticBatch::instance_obstacle_bounds);
}
bool NativeStaticBatch::valid_transform(const float *t) {
    for(int j=0;j<12;j++)if(!std::isfinite(t[j])||std::abs(t[j])>1048575)return false;
    double determinant=t[0]*(double(t[5])*t[10]-double(t[6])*t[9])-t[1]*(double(t[4])*t[10]-double(t[6])*t[8])+t[2]*(double(t[4])*t[9]-double(t[5])*t[8]);
    return std::abs(determinant)>=1e-9;
}
bool NativeStaticBatch::placement_clear(const PackedFloat32Array &transform,const AABB &protection) const {
    if(source_mesh.is_null()||transform.size()!=12||!valid_transform(transform.ptr())||!protection.position.is_finite()||!protection.size.is_finite()||
       protection.size.x<0||protection.size.y<0||protection.size.z<0)return false;
    Placement p;std::copy(transform.ptr(),transform.ptr()+12,p.begin());
    if(unloaded_regions.count(group_for(p))||retirement_locks(group_for(p)))return false;
    if(protection.size.x>0&&protection.size.y>0&&protection.size.z>0) {
        Transform3D frame=is_inside_tree()?get_global_transform():get_transform();
        if(!frame.is_finite()||std::abs(frame.basis.determinant())<1e-12)return false;
        Transform3D world=frame*placement_transform(p);
        if(!world.is_finite())return false;
        if(proxy_parts.empty())return !world.xform(source_mesh->get_aabb()).intersects(protection);
        for(const auto &part:proxy_parts)if(world.xform(part).intersects(protection))return false;
    }
    return true;
}
bool NativeStaticBatch::can_insert_instance(const PackedFloat32Array &transform,const AABB &protection) const {
    if(!placement_clear(transform,protection)||placements.size()+unloaded_ids.size()>=100000||
       (!placements.empty()&&placements.rbegin()->first==INT64_MAX)||
       (!unloaded_ids.empty()&&*unloaded_ids.rbegin()==INT64_MAX))return false;
    Placement p;std::copy(transform.ptr(),transform.ptr()+12,p.begin());
    return groups.count(group_for(p))||groups.size()+unloaded_regions.size()<4096;
}
int64_t NativeStaticBatch::insert_instance(const PackedFloat32Array &transform,const AABB &protection) {
    if(!can_insert_instance(transform,protection))return 0;
    int64_t id=placements.empty()?0:placements.rbegin()->first;
    if(!unloaded_ids.empty())id=std::max(id,*unloaded_ids.rbegin());
    ++id;
    PackedInt64Array ids;ids.push_back(id);
    return upsert_instances(ids,transform)?id:0;
}
BlockKey NativeStaticBatch::group_for(const Placement &p) {return {int(std::floor(p[3]/32)),int(std::floor(p[7]/32)),int(std::floor(p[11]/32))};}
bool NativeStaticBatch::valid_asset(const String &id) {
    if(id.is_empty()||id.length()>128)return false;
    for(int i=0;i<id.length();i++)if(id[i]<33||id[i]>126)return false;
    return true;
}
PackedByteArray NativeStaticBatch::definition_identity() const {
    if(source_mesh.is_null()||asset_id.is_empty())return {};
    Ref<HashingContext> hash;hash.instantiate();
    if(hash->start(HashingContext::HASH_SHA256)!=OK)return {};
    auto feed=[&](const Variant &value){return hash->update(UtilityFunctions::var_to_bytes(value))==OK;};
    // Actual configured geometry, not paths, process IDs, placements, render
    // residency or a second author-maintained list of collision definitions.
    if(!feed(String("TF-model-definition-1"))||!feed(asset_id)||!feed(proxy_box)||!feed(int64_t(proxy_parts.size()))||!feed(source_mesh->get_surface_count()))return {};
    for(const auto &part:proxy_parts)if(!feed(part))return {};
    for(int surface=0;surface<source_mesh->get_surface_count();++surface){
        Array arrays=source_mesh->surface_get_arrays(surface);
        if(arrays.size()!=Mesh::ARRAY_MAX||!feed(arrays[Mesh::ARRAY_VERTEX])||!feed(arrays[Mesh::ARRAY_INDEX]))return {};
    }
    return hash->finish();
}
bool NativeStaticBatch::configure_asset(const String &id,const Ref<Mesh> &mesh) {
    if(admission)return false;
    if(!unloaded_regions.empty()&&(id!=asset_id||mesh!=source_mesh))return false;
    if(!valid_asset(id)||mesh.is_null()||((asset_locked||!placements.empty())&&!asset_id.is_empty()&&asset_id!=id))return false;
    bool changed=asset_id!=id||source_mesh!=mesh;
    if(changed){surface_lod_near.unref();surface_lod_far.unref();surface_lod_error=0;}
    asset_id=id;source_mesh=mesh;
    std::set<BlockKey> keys;for(auto &e:groups)keys.insert(e.first);refresh_collision_bounds(keys);
    for(auto &e:batches){auto multi=e.second->get_multimesh();multi->set_mesh(mesh);update_render_bounds(e.first,multi);}
    // Invalidate journals before either notification can call back into editing.
    if(changed){++edit_revision;survey_saved_identity=String();reset_world_render();}
    publish_exclusion();
    if(changed&&!defer_change_signal)emit_signal("changed");return true;
}
bool NativeStaticBatch::lock_asset_identity() {if(!valid_asset(asset_id)||source_mesh.is_null())return false;asset_locked=true;return true;}
bool NativeStaticBatch::configure_collision_only(){
    if(world_render_owner)return false;
    if(!placements.empty()||!unloaded_regions.empty()||!batches.empty())return false;
    collision_only=true;set_process(false);return true;
}
bool NativeStaticBatch::upsert_transforms(const PackedInt64Array &ids,const TypedArray<Transform3D> &transforms){
    if(ids.size()!=transforms.size()||ids.size()>100000)return false;
    PackedFloat32Array packed;packed.resize(ids.size()*12);float *out=packed.ptrw();
    for(int64_t i=0;i<ids.size();++i){
        Transform3D t=transforms[i];
        for(int row=0;row<3;++row){
            for(int column=0;column<3;++column)out[i*12+row*4+column]=t.basis[row][column];
            out[i*12+row*4+3]=t.origin[row];
        }
    }
    return upsert_instances(ids,packed);
}
void NativeStaticBatch::rebuild(const std::set<BlockKey> &keys,bool continuous) {
    if(continuous&&render_streaming&&appearance_fade&&!collision_only) {
        // Live cover edits retain compact slots. Remove by swapping the tail,
        // append new identities, and republish only changed resident pages in
        // this call. Unchanged neighbours never wait in the admission queue.
        for(auto key:keys) {
            auto &ordered=render_ids[key];auto group=groups.find(key);
            const std::set<int64_t> empty;
            const auto &members=group==groups.end()?empty:group->second;
            size_t at=0;
            while(at<ordered.size()) {
                if(members.count(ordered[at])){++at;continue;}
                ordered[at]=ordered.back();ordered.pop_back();
            }
            std::set<int64_t> indexed(ordered.begin(),ordered.end());
            for(auto id:members)if(!indexed.count(id))ordered.push_back(id);
        }
        refresh_collision_bounds(keys,true);
        if(render_partitions>1){reconcile_partition_pages(keys);return;}
        std::map<RenderKey,uint64_t> changed;
        for(auto key:keys) {
            auto page=batches.lower_bound({key,0});
            for(;page!=batches.end()&&!(key<page->first.first)&&!(page->first.first<key);++page) {
                const auto draw=page->first;const auto &old=resident_ids.at(draw);
                const uint64_t count=std::min(uint64_t(old.size()),render_page_size(draw));
                bool same=count==old.size();
                if(same&&count) {
                    const auto &ordered=render_ids.at(key);
                    same=std::equal(old.begin(),old.end(),ordered.begin()+render_span(draw).start);
                }
                if(!same)changed.emplace(draw,count);
            }
        }
        // Cross-group moves cannot let an old page erase a newly assigned slot.
        for(const auto &page:changed)release_batch(page.first);
        for(const auto &page:changed)if(page.second)upload_batch(page.first,page.second);
        // Appends may grow a partial page. Keep its old members visible until
        // selection admits that extra payload under the normal upload budgets.
        return;
    }
    // Membership changes invalidate page offsets. Ordinary same-group transform
    // edits bypass this path and retain the ordered index allocation.
    for(auto key:keys)render_ids.erase(key);
    refresh_collision_bounds(keys);
    // Release all old memberships before assigning slots in their new groups.
    for(auto k:keys)release_group(k);
    if(collision_only||world_render_owner)return;
    if(render_streaming) {if(!keys.empty())render_dirty=true;return;}
    for(auto k:keys)if(groups.count(k))upload_batch({k,0});
}
bool NativeStaticBatch::upsert_instances(const PackedInt64Array &ids,const PackedFloat32Array &transforms) {
    return upsert_instances_impl(ids,transforms,false);
}
bool NativeStaticBatch::upsert_instances_impl(const PackedInt64Array &ids,const PackedFloat32Array &transforms,bool motion) {
    if(source_mesh.is_null()||ids.size()>100000||transforms.size()!=ids.size()*12)return false;
    std::map<int64_t,Placement> staged;
    std::map<BlockKey,int> counts;
    int added=0;
    auto delta=[&](BlockKey k,int n){auto it=counts.find(k);if(it==counts.end()){auto g=groups.find(k);it=counts.emplace(k,g==groups.end()?0:int(g->second.size())).first;}it->second+=n;};
    for(int64_t i=0;i<ids.size();i++) {
        int64_t id=ids[i];const float *t=transforms.ptr()+i*12;
        if(id<=0||staged.count(id)||unloaded_ids.count(id)||!valid_transform(t))return false;
        Placement p;std::copy(t,t+12,p.begin());staged.emplace(id,p);
        if(unloaded_regions.count(group_for(p))||retirement_locks(group_for(p)))return false;
        auto old=placements.find(id);
        if(old!=placements.end()) {if(unloaded_regions.count(group_for(old->second))||retirement_locks(group_for(old->second)))return false;delta(group_for(old->second),-1);}else added++;
        delta(group_for(p),1);
    }
    if(placements.size()+unloaded_ids.size()+added>100000)return false;
    int group_count=int(groups.size());for(auto &e:counts)group_count+=(e.second>0)-(groups.count(e.first)>0);
    if(group_count+unloaded_regions.size()>4096)return false;
    std::set<BlockKey> touched;
    std::map<BlockKey,std::vector<int64_t>> local_updates;
    AABB changed_bounds;bool has_bounds=false;
    for(auto &e:staged) {
        auto old=placements.find(e.first);
        if(old!=placements.end()&&old->second==e.second)continue;
        AABB bounds=placement_obstacle_bounds(e.second);
        if(old!=placements.end())bounds=bounds.merge(placement_obstacle_bounds(old->second));
        changed_bounds=has_bounds?changed_bounds.merge(bounds):bounds;has_bounds=true;
        if(motion)move_proxy(e.first,placement_transform(e.second));else invalidate_proxy(e.first);
        if(old!=placements.end()) {
            auto a=group_for(old->second),b=group_for(e.second);
            if(!(a<b)&&!(b<a)) {
                old->second=e.second;local_updates[a].push_back(e.first);continue;
            }
        }
        if(old!=placements.end()) {
            auto k=group_for(old->second);auto &g=groups.at(k);g.erase(e.first);if(g.empty())groups.erase(k);touched.insert(k);
        }
        auto k=group_for(e.second);placements[e.first]=e.second;groups[k].insert(e.first);touched.insert(k);
    }
    // Crossing a draw partition changes derived ranges, not storage ownership.
    if(render_partitions>1)for(const auto &entry:local_updates)touched.insert(entry.first);
    // A few moves inside an existing group update GPU slots directly. Large
    // edits use one buffer upload instead of thousands of renderer API calls.
    for(auto &e:local_updates)if(!render_streaming&&e.second.size()>64)touched.insert(e.first);
    rebuild(touched,true);
    std::set<BlockKey> locally_changed;for(auto &e:local_updates)if(!touched.count(e.first))locally_changed.insert(e.first);
    refresh_collision_bounds(locally_changed);
    for(auto &e:local_updates)if(!touched.count(e.first)||(render_streaming&&appearance_fade)) {
        if(collision_only||world_render_owner)continue;
        if(render_streaming) {
            // Same-group transforms preserve compact membership. Rebuild only
            // their draw pages; untouched pages retain both nodes and buffers.
            const auto &ordered=render_ids.at(e.first);std::set<uint32_t> pages;
            for(auto id:e.second) {
                auto index=std::find(ordered.begin(),ordered.end(),id)-ordered.begin();
                pages.insert(render_page_at(e.first,uint64_t(index)));
            }
            for(auto page:pages) {
                RenderKey draw{e.first,page};
                auto resident=resident_ids.find(draw);
                const uint64_t count=resident==resident_ids.end()?0:resident->second.size();
                release_batch(draw);
                if(appearance_fade&&count)upload_batch(draw,count);
            }
            continue;
        }
        if(!batches.count({e.first,0}))continue;
        auto multi=batches.at({e.first,0})->get_multimesh();
        for(auto id:e.second) {
            auto p=placements.at(id);mask_visual(id,p.data());Basis basis(p[0],p[1],p[2],p[4],p[5],p[6],p[8],p[9],p[10]);
            multi->set_instance_transform(slots.at(id),Transform3D(basis,Vector3(p[3]-e.first.x*32,p[7]-e.first.y*32,p[11]-e.first.z*32)));instance_updates++;
        }
    }
    if(!touched.empty()||!local_updates.empty()){for(const auto &entry:staged)change_world_render(entry.first);publish_change(false,!motion,changed_bounds);}return true;
}
bool NativeStaticBatch::set_instance_visual_hidden(int64_t id,bool hidden) {
    if((visual_hidden.count(id)!=0)==hidden)return true;
    auto found=placements.find(id);
    if(hidden&&(found==placements.end()||(!visual_hidden.count(id)&&visual_hidden.size()>=32)))return false;
    if(hidden)visual_hidden.insert(id);else visual_hidden.erase(id);
    if(world_render_owner) {
        auto *owner=Object::cast_to<NativeModelHorizon>(ObjectDB::get_instance(world_render_owner));
        if(owner)owner->refresh_instance_visual(this,id);
    } else {
        if(found==placements.end())return true;
        const auto key=group_for(found->second);auto slot=slots.find(id);
        if(slot!=slots.end())for(auto page=batches.lower_bound({key,0});page!=batches.end()&&!(key<page->first.first)&&!(page->first.first<key);++page) {
            const auto &ids=resident_ids.at(page->first);
            if(slot->second>=0&&size_t(slot->second)<ids.size()&&ids[slot->second]==id) {
                auto pose=found->second;mask_visual(id,pose.data());auto transform=placement_transform(pose);transform.origin-=Vector3(key.x,key.y,key.z)*32;
                page->second->get_multimesh()->set_instance_transform(slot->second,transform);
            }
        }
    }
    return true;
}
bool NativeStaticBatch::set_removal_protected(int64_t id,bool enabled) {
    if(admission||id<=0)return false;
    if(!enabled){removal_protected.erase(id);return true;}
    if(!placements.count(id)&&!unloaded_ids.count(id))return false;
    removal_protected.insert(id);return true;
}
bool NativeStaticBatch::begin_transient_clear() {
    if(world_render_owner)return false;
    if(collection_retirement||admission||paging_checkpoint||!unloaded_regions.empty()||!removal_protected.empty()||
       !render_streaming||!proxy_parts.empty()||!collision_bodies.empty())return false;
    if(placements.empty())return true;
    auto retired=std::make_unique<CollectionRetirement>();
    retired->render_bytes=render_bytes;retired->stride_bytes=render_stride_bytes();
    retired->units=placements.size()*2+groups.size()+batches.size()+slots.size()+appearance_birth.size()+
        resident_ids.size()+render_ids.size()+render_layout.size()+render_bounds.size()+collision_bounds.size();
    retired->old_placements.swap(placements);retired->old_groups.swap(groups);retired->old_batches.swap(batches);
    retired->old_slots.swap(slots);retired->old_birth.swap(appearance_birth);retired->old_resident.swap(resident_ids);
    retired->old_render.swap(render_ids);retired->old_layout.swap(render_layout);retired->old_bounds.swap(render_bounds);retired->old_collision_bounds.swap(collision_bounds);
    std::swap(retired->old_collision_index,collision_index);
    for(auto &entry:retired->old_batches)entry.second->set_visible(false);
    render_pending.clear();render_bytes=0;render_candidates=0;render_blocked=0;render_dirty=true;collision_dirty=true;
    visual_hidden.clear();collection_retirement=std::move(retired);publish_change();return true;
}
Dictionary NativeStaticBatch::advance_transient_clear(int64_t max_records,int64_t max_usec) {
    Dictionary result;result["ok"]=false;result["complete"]=false;
    if(max_records<1||max_records>16384||max_usec<1||max_usec>10000)return result;
    const auto began=Time::get_singleton()->get_ticks_usec();int64_t processed=0;
    drain_render_retirement(uint64_t(max_usec));
    auto erase_one=[](auto &values){if(values.empty())return false;values.erase(values.begin());return true;};
    while(collection_retirement&&processed<max_records&&(processed==0||Time::get_singleton()->get_ticks_usec()-began<uint64_t(max_usec))) {
        auto &r=*collection_retirement;
        if(!r.old_batches.empty()) {
            auto it=r.old_batches.begin();auto ids=r.old_resident.find(it->first);
            if(ids!=r.old_resident.end())r.render_bytes-=ids->second.size()*r.stride_bytes;
            memdelete(it->second);r.old_batches.erase(it);++render_evictions;
        }
        else if(erase_one(r.old_placements)){}
        else if(!r.old_groups.empty()) {
            auto it=r.old_groups.begin();if(it->second.empty())r.old_groups.erase(it);else it->second.erase(it->second.begin());
        }
        else if(erase_one(r.old_slots)||erase_one(r.old_birth)||erase_one(r.old_resident)||erase_one(r.old_render)||erase_one(r.old_layout)||erase_one(r.old_bounds)){}
        else if(!r.old_collision_bounds.empty()) {r.old_collision_index.erase(r.old_collision_bounds.begin()->first);erase_one(r.old_collision_bounds);}
        else {collection_retirement.reset();break;}
        --r.units;++processed;
        if(!r.units)collection_retirement.reset();
    }
    result["ok"]=true;result["complete"]=!collection_retirement&&retired_render_pages.empty();result["processed"]=processed;
    result["remaining"]=int64_t((collection_retirement?collection_retirement->units:0)+retired_render_pages.size());
    result["elapsed_us"]=int64_t(Time::get_singleton()->get_ticks_usec()-began);return result;
}
bool NativeStaticBatch::clear_instances() {
    // Whole transient collection reset. Do not bypass persistence ownership,
    // an in-flight region transfer, or protected object contents.
    if(collection_retirement||admission||paging_checkpoint||!unloaded_regions.empty()||!removal_protected.empty())return false;
    drain_render_retirement(0);
    for(auto *instance:render_pool)memdelete(instance);render_pool.clear();
    if(placements.empty())return true;
    // No surviving slots need repair when every page is being removed.
    // Avoid release_batch's per-instance tree lookups for this whole reset.
    render_evictions+=batches.size();
    for(auto &entry:batches)memdelete(entry.second);
    batches.clear();render_bytes=0;render_candidates=0;render_blocked=0;
    clear_proxies();visual_hidden.clear();placements.clear();groups.clear();slots.clear();appearance_birth.clear();
    resident_ids.clear();render_ids.clear();render_layout.clear();render_bounds.clear();render_pending.clear();
    collision_bounds.clear();collision_index.clear();collision_dirty=true;render_dirty=true;
    reset_world_render();publish_change();return true;
}
bool NativeStaticBatch::remove_instances(const PackedInt64Array &ids) {
    auto began=Time::get_singleton()->get_ticks_usec();
    if(ids.size()>100000)return false;
    if(ids.is_empty())return true;
    std::vector<int64_t> unique(ids.ptr(),ids.ptr()+ids.size());std::sort(unique.begin(),unique.end());
    if(std::adjacent_find(unique.begin(),unique.end())!=unique.end())return false;
    std::vector<decltype(placements)::iterator> records;records.reserve(unique.size());
    std::set<BlockKey> touched;
    std::map<BlockKey,size_t> removed_counts;
    for(int64_t identity:unique) {
        auto record=placements.find(identity);
        if(identity<=0||removal_protected.count(identity)||record==placements.end())return false;
        auto key=group_for(record->second);
        if(touched.insert(key).second&&(unloaded_regions.count(key)||retirement_locks(key)))return false;
        ++removed_counts[key];
        records.push_back(record);
    }
    AABB changed_bounds;bool has_bounds=false;
    for(auto record:records){const AABB bounds=placement_obstacle_bounds(record->second);changed_bounds=has_bounds?changed_bounds.merge(bounds):bounds;has_bounds=true;}
    auto validated=Time::get_singleton()->get_ticks_usec();removal_validation_us+=validated-began;
    // Interactive single removal swaps the final member into the vacated slot.
    // Only two bounded pages can change; never retire a whole visible group.
    if(render_partitions==1&&render_streaming&&!collision_only&&unique.size()==1) {
        const auto id=*unique.begin();const auto key=group_for(placements.at(id));
        auto &ordered=render_ids.at(key);
        auto found=std::find(ordered.begin(),ordered.end(),id);
        if(found==ordered.end())return false;
        const uint32_t page=uint32_t((found-ordered.begin())/render_page_capacity());
        const uint32_t tail=uint32_t((ordered.size()-1)/render_page_capacity());
        std::set<RenderKey> resident;
        for(auto index:{page,tail})if(batches.count({key,index}))resident.insert({key,index});
        // Retire affected pages within this call, then republish before a frame.
        // Release before assigning new slots (the tail may move to another page).
        for(auto draw:resident)release_batch(draw);
        // Deleting one covered member of a complete, stable selection cannot
        // expose a waiting candidate. Keep the remaining coverage proof.
        const bool covered=!collision_dirty&&collision_pending.empty()&&
            size_t(proxy_candidates)==collision_bodies.size()&&collision_bodies.count(id);
        *found=ordered.back();ordered.pop_back();
        invalidate_proxy(id);placements.erase(id);visual_hidden.erase(id);slots.erase(id);appearance_birth.erase(id);
        auto &members=groups.at(key);members.erase(id);if(members.empty())groups.erase(key);
        refresh_collision_bounds({key});
        if(covered){--proxy_candidates;collision_dirty=false;}
        for(auto draw:resident)if(render_page_size(draw))upload_batch(draw);
        change_world_render(id);publish_change(false,true,changed_bounds);return true;
    }
    for(const auto &entry:removed_counts) {
        auto group=groups.find(entry.first);
        if(group->second.size()==entry.second)groups.erase(group);
    }
    for(auto record:records) {
        int64_t identity=record->first;auto key=group_for(record->second);
        invalidate_proxy(identity);
        auto group=groups.find(key);if(group!=groups.end())group->second.erase(identity);
        placements.erase(record);slots.erase(identity);appearance_birth.erase(identity);
    }
    auto erased=Time::get_singleton()->get_ticks_usec();removal_records_us+=erased-validated;
    if(render_streaming&&appearance_fade&&!collision_only)remove_render_members(touched);
    else rebuild(touched,true);
    removal_render_us+=Time::get_singleton()->get_ticks_usec()-erased;
    if(!touched.empty()){for(auto identity:unique)change_world_render(identity);publish_change(false,true,changed_bounds);}return true;
}
bool NativeStaticBatch::set_instances(const Ref<Mesh> &mesh,const PackedFloat32Array &transforms) {
    if(admission||!unloaded_regions.empty()||!removal_protected.empty())return false;
    if(mesh.is_null()||transforms.size()%12||transforms.size()>1200000)return false;
    std::map<int64_t,Placement> staged;std::map<BlockKey,std::set<int64_t>> staged_groups;
    for(int64_t i=0;i<transforms.size()/12;i++) {
        const float *t=transforms.ptr()+i*12;if(!valid_transform(t))return false;
        Placement p;std::copy(t,t+12,p.begin());auto k=group_for(p);
        if(!staged_groups.count(k)&&staged_groups.size()>=4096)return false;
        staged[i+1]=p;staged_groups[k].insert(i+1);
    }
    std::set<BlockKey> touched;for(auto &e:groups)touched.insert(e.first);for(auto &e:staged_groups)touched.insert(e.first);
    clear_proxies();visual_hidden.clear();collision_bounds.clear();collision_index.clear();collision_dirty=true;
    placements=std::move(staged);groups=std::move(staged_groups);slots.clear();
    if(source_mesh!=mesh){surface_lod_near.unref();surface_lod_far.unref();surface_lod_error=0;}
    source_mesh=mesh;
    for(auto &e:batches)e.second->get_multimesh()->set_mesh(mesh);
    rebuild(touched);reset_world_render();publish_change();return true;
}
PackedFloat32Array NativeStaticBatch::get_instance(int64_t id) const {
    PackedFloat32Array result;auto it=placements.find(id);if(it==placements.end()||unloaded_regions.count(group_for(it->second)))return result;
    result.resize(12);std::copy(it->second.begin(),it->second.end(),result.ptrw());return result;
}
PackedInt64Array NativeStaticBatch::get_ids(bool include_paged_out) const {
    PackedInt64Array out;
    out.resize(include_paged_out?placements.size()+unloaded_ids.size():placements.size()-hidden_record_count());
    int i=0;
    for(const auto &entry:placements)
        if(include_paged_out||!unloaded_regions.count(group_for(entry.second)))out.set(i++,entry.first);
    if(include_paged_out)for(auto id:unloaded_ids)out.set(i++,id);
    return out;
}
static PackedByteArray checksum(const PackedByteArray &bytes) {Ref<HashingContext> h;h.instantiate();h->start(HashingContext::HASH_SHA256);h->update(bytes);return h->finish();}
PackedByteArray NativeStaticBatch::capture_snapshot() const {
    if(!unloaded_regions.empty())return {};
    return encode_placements(asset_id,placements);
}
PackedByteArray NativeStaticBatch::encode_placements(const String &id,const std::map<int64_t,Placement> &values) {
    PackedByteArray result;if(!valid_asset(id))return result;
    std::vector<uint8_t> data={'T','F','S','I',1,0,0,0};
    auto write=[&](uint64_t n,int size){for(int i=0;i<size;i++)data.push_back(uint8_t(n>>(i*8)));};
    auto asset=id.to_utf8_buffer();write(asset.size(),4);write(values.size(),4);
    data.insert(data.end(),asset.ptr(),asset.ptr()+asset.size());
    for(auto &e:values) {write(uint64_t(e.first),8);for(float v:e.second){uint32_t bits;std::memcpy(&bits,&v,4);write(bits,4);}}
    result.resize(data.size());std::memcpy(result.ptrw(),data.data(),data.size());result.append_array(checksum(result));return result;
}
bool NativeStaticBatch::parse(const PackedByteArray &bytes,String &asset,std::map<int64_t,Placement> *out,std::vector<ModelPlacementRecord> *compact) {
    if(bytes.size()<49||bytes.size()>5600176||std::memcmp(bytes.ptr(),"TFSI\1\0\0\0",8))return false;
    auto payload=bytes.slice(0,bytes.size()-32);if(checksum(payload)!=bytes.slice(bytes.size()-32))return false;
    const uint8_t *data=payload.ptr();size_t p=8;
    auto read=[&](int size){uint64_t v=0;for(int i=0;i<size;i++)v|=uint64_t(data[p++])<<(i*8);return v;};
    uint32_t length=uint32_t(read(4)),count=uint32_t(read(4));
    if(!length||length>128||count>100000||uint64_t(payload.size())!=16+uint64_t(length)+uint64_t(count)*56)return false;
    for(uint32_t i=0;i<length;i++)if(data[p+i]<33||data[p+i]>126)return false;
    asset=String::utf8(reinterpret_cast<const char*>(data+p),length);p+=length;
    if(compact)compact->reserve(count);
    std::set<BlockKey> keys;int64_t previous=0;
    for(uint32_t i=0;i<count;i++) {
        uint64_t raw=read(8);if(raw>uint64_t(INT64_MAX)||int64_t(raw)<=previous)return false;previous=int64_t(raw);
        Placement t;for(auto &v:t){uint32_t bits=uint32_t(read(4));std::memcpy(&v,&bits,4);}
        if(!valid_transform(t.data()))return false;
        keys.insert(group_for(t));if(keys.size()>4096)return false;
        if(out)out->emplace(previous,t);
        if(compact)compact->push_back({previous,t});
    }
    return true;
}
bool NativeStaticBatch::validate_snapshot(const PackedByteArray &bytes) const {String asset;return parse(bytes,asset,nullptr);}
bool NativeStaticBatch::restore_snapshot(const PackedByteArray &bytes) {
    if(admission||!removal_protected.empty())return false;
    String asset;std::map<int64_t,Placement> restored;
    if(!parse(bytes,asset,&restored)||asset!=asset_id||source_mesh.is_null())return false;
    unloaded_regions.clear();unloaded_bounds.clear();unloaded_ids.clear();
    std::set<BlockKey> touched;for(auto &e:groups)touched.insert(e.first);
    clear_proxies();visual_hidden.clear();collision_bounds.clear();collision_index.clear();collision_dirty=true;
    placements=std::move(restored);groups.clear();slots.clear();for(auto &e:placements){auto k=group_for(e.second);groups[k].insert(e.first);touched.insert(k);}
    survey_saved_identity="snapshot-v1|"+bytes.slice(bytes.size()-32).hex_encode();
    rebuild(touched);reset_world_render();publish_change(true);return true;
}
Dictionary NativeStaticBatch::stats() const {
    // Retirement is excluded from live placements but remains explicitly accounted.
    Dictionary d;d["removal_protected"]=int(removal_protected.size());d["instances"]=int(placements.size()-hidden_record_count());d["staged_instances"]=int(admission_retiring?0:hidden_record_count());d["retiring_instances"]=int(admission_retiring?hidden_record_count():0);d["spatial_batches"]=int(batches.size());d["transform_bytes"]=int(placements.size())*48;
    // Stable upper identity includes paged-out records; admission order is not identity.
    d["last_identity"]=std::max(placements.empty()?int64_t(0):placements.rbegin()->first,unloaded_ids.empty()?int64_t(0):*unloaded_ids.rbegin());
    d["retired_collection_units"]=int64_t(collection_retirement?collection_retirement->units:0);
    d["retired_transform_bytes"]=int64_t(collection_retirement?collection_retirement->old_placements.size()*48:0);
    d["asset_id"]=asset_id;d["batch_uploads"]=int64_t(uploads);d["instance_updates"]=int64_t(instance_updates);d["slot_entries"]=int(slots.size());return d;
}
}
