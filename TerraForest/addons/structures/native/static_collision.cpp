#include "static_batch.hpp"
#include <godot_cpp/classes/physics_server3d.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <algorithm>
#include <cmath>

namespace terraforest {
template<bool Measured>
bool NativeStaticBatch::query_collision_region(const AABB &world_bounds,std::array<uint64_t,8> *profile,CollisionQueryFrame *prepared) const {
    if constexpr(Measured)++(*profile)[0];
    if(!world_bounds.position.is_finite()||!world_bounds.size.is_finite()||
       world_bounds.size.x<=0||world_bounds.size.y<=0||world_bounds.size.z<=0)return false;
    // Assets without collision metadata are intentionally decorative.
    if(proxy_parts.empty()||(placements.empty()&&unloaded_regions.empty()))return true;
    Transform3D current=is_inside_tree()?get_global_transform():get_transform();
    AABB local;
    if(prepared&&prepared->valid&&prepared->frame==current)local=prepared->local;
    else {
        double determinant=current.basis.determinant();
        if(!current.is_finite()||!std::isfinite(determinant)||std::abs(determinant)<1e-9)return false;
        local=current.affine_inverse().xform(world_bounds);
        if(!local.position.is_finite()||!local.size.is_finite()||!local.get_end().is_finite())return false;
        if(prepared){prepared->valid=true;prepared->frame=current;prepared->local=local;}
    }
    return check_local_collision<Measured>(local,is_inside_tree()&&proxy_radius>0&&current==collision_transform,profile);
}
bool NativeStaticBatch::cached_local_collision(const AABB &local,bool published)const{
    return check_local_collision<false>(local,published,nullptr);
}
template<bool Measured>
bool NativeStaticBatch::check_local_collision(const AABB &local,bool published,std::array<uint64_t,8> *profile) const {
    const auto overlaps=[&](const auto &self,const ModelBoundsIndex::Node *node)->bool {
        if constexpr(Measured)if(node)++(*profile)[2];
        if(!node||!node->bounds.intersects(local))return false;
        return (node->box.intersects(local)&&unloaded_regions.at(node->key).count)||self(self,node->left.get())||self(self,node->right.get());
    };
    if(overlaps(overlaps,unloaded_bounds.root()))return false;
    if constexpr(Measured) {
        (*profile)[5]+=collision_dirty;(*profile)[6]+=size_t(proxy_candidates)==collision_bodies.size()&&collision_pending.empty();
        (*profile)[7]+=published;
    }
    // A completed, untruncated selection already proves that every placement
    // whose proxy bounds enter its radius has a body. Reuse that coverage proof
    // for enclosed queries instead of transforming every nearby placement on
    // every actor's readiness check. Unloaded regions were checked above.
    // Retirement excludes a locked region from selection, so it cannot certify
    // coverage until that transaction has finished. Dirty/moving/partial states
    // always use the exact per-placement fallback below.
    if(published&&!collision_dirty&&(!admission||!admission->retiring)&&
       collision_pending.empty()&&size_t(proxy_candidates)==collision_bodies.size()) {
        double far_squared=0;
        const Vector3 end=local.get_end();
        for(int axis=0;axis<3;++axis) {
            const double lo=double(local.position[axis])-selection_focus[axis];
            const double hi=double(local.position[axis])+local.size[axis]-selection_focus[axis];
            const double rounded_hi=double(end[axis])-selection_focus[axis];
            const double far=std::max({std::abs(lo),std::abs(hi),std::abs(rounded_hi)});
            far_squared+=far*far;
        }
        // Stay conservatively inside the floating-point selection boundary.
        const double radius=proxy_radius+4-.01;
        if(far_squared<radius*radius){if constexpr(Measured)++(*profile)[1];return true;}
    }
    // Bounds include full transformed proxy extents, even beyond origin groups.
    return !collision_index.any_intersection(local,[&](BlockKey key) {
        for(auto id:groups.at(key)) {
            if constexpr(Measured)++(*profile)[3];
            // A live body's parts cannot make this query unavailable. Avoid
            // rebuilding their transformed AABBs in partially resident regions.
            if(published&&collision_bodies.count(id))continue;
            if constexpr(Measured)++(*profile)[4];
            auto placement=placement_transform(placements.at(id));
            if(!placement.xform(proxy_box).intersects(local))continue;
            bool overlap=false;
            for(const auto &part:proxy_parts) {
                if(placement.xform(part).intersects(local)) {overlap=true;break;}
            }
            if(!overlap)continue;
            return true;
        }
        return false;
    });
}
bool NativeStaticBatch::is_collision_region_ready(const AABB &bounds)const{return query_collision_region<false>(bounds,nullptr);}
bool NativeStaticBatch::collision_region_in_frame(const AABB &bounds,CollisionQueryFrame &frame)const{return query_collision_region<false>(bounds,nullptr,&frame);}
bool NativeStaticBatch::profile_collision_region(const AABB &bounds,std::array<uint64_t,8> &profile,CollisionQueryFrame *frame)const{return query_collision_region<true>(bounds,&profile,frame);}
Transform3D NativeStaticBatch::placement_transform(const Placement &p) {
    return Transform3D(Basis(p[0],p[1],p[2],p[4],p[5],p[6],p[8],p[9],p[10]),Vector3(p[3],p[7],p[11]));
}
NativeStaticBatch::ProxyBasis NativeStaticBatch::proxy_basis(const Basis &basis) {
    ProxyBasis key{};
    for(int row=0;row<3;++row)for(int col=0;col<3;++col)key[row*3+col]=basis[row][col];
    return key;
}
void NativeStaticBatch::release_proxy_geometry(const ProxyBody &body) {
    if(body.shared) {
        auto found=proxy_geometry.find(body.basis);
        if(--found->second.users)return;
        proxy_geometry.erase(found);
    }
    for(auto shape:body.shapes)PhysicsServer3D::get_singleton()->free_rid(shape);
}
void NativeStaticBatch::release_proxy(int64_t id) {
    auto it=collision_bodies.find(id);if(it==collision_bodies.end())return;
    invalidate_collision_readiness();
    auto *server=PhysicsServer3D::get_singleton();
    body_ids.erase(it->second.body);
    server->free_rid(it->second.body);
    release_proxy_geometry(it->second);
    collision_bodies.erase(it);proxy_evictions++;
}
void NativeStaticBatch::clear_proxies() {
    invalidate_collision_readiness();
    while(!collision_bodies.empty())release_proxy(collision_bodies.begin()->first);
    collision_pending.clear();proxy_candidates=0;
}
NativeStaticBatch::~NativeStaticBatch() {clear_proxies();}
void NativeStaticBatch::_notification(int what) {
    if(what==NOTIFICATION_TRANSFORM_CHANGED)publish_exclusion();
    if(what==NOTIFICATION_EXIT_TREE||what==NOTIFICATION_EXIT_WORLD) {clear_proxies();collision_dirty=true;}
    if(what==NOTIFICATION_ENTER_TREE||what==NOTIFICATION_ENTER_WORLD) {
        invalidate_collision_readiness();
        collision_dirty=true;
    }
    if(what==NOTIFICATION_EXIT_TREE&&render_streaming) {
        while(!batches.empty())release_batch(batches.begin()->first);
        render_pending.clear();render_dirty=true;
    }
    if(what==NOTIFICATION_ENTER_TREE)render_dirty=true;
}
bool NativeStaticBatch::configure_collision(const AABB &box,double radius,int64_t instance_limit,int64_t builds_per_tick) {
    TypedArray<AABB> boxes;boxes.push_back(box);
    return configure_compound_collision(boxes,radius,instance_limit,builds_per_tick,4096,64);
}
bool NativeStaticBatch::configure_compound_collision(const TypedArray<AABB> &boxes,double radius,int64_t instance_limit,int64_t builds_per_tick,int64_t shape_limit,int64_t shapes_per_tick) {
    if(admission||!unloaded_regions.empty())return false; // Retained bounds use the current prototype.
    if(boxes.is_empty()||boxes.size()>32||!std::isfinite(radius)||radius<0||radius>512||
       instance_limit<1||instance_limit>4096||builds_per_tick<1||builds_per_tick>64||
       shape_limit<boxes.size()||shape_limit>16384||shapes_per_tick<boxes.size()||shapes_per_tick>256)return false;
    std::vector<AABB> parts;AABB combined;
    for(int i=0;i<boxes.size();i++) {
        AABB box=boxes[i];
        if(!box.position.is_finite()||!box.size.is_finite()||box.size.x<=0||box.size.y<=0||box.size.z<=0||
       box.size.x>4096||box.size.y>4096||box.size.z>4096||
       std::abs(box.position.x)>4096||std::abs(box.position.y)>4096||std::abs(box.position.z)>4096)return false;
        combined=i?combined.merge(box):box;parts.push_back(box);
    }
    // Proxy geometry is application-owned asset metadata, not untrusted save data.
    clear_proxies();collision_bounds.clear();collision_index.clear();proxy_box=combined;proxy_parts=std::move(parts);proxy_radius=radius;
    proxy_shape_limit=int(shape_limit);proxy_shapes_per_tick=int(shapes_per_tick);
    proxy_limit=int(instance_limit);proxy_build_limit=int(builds_per_tick);collision_dirty=true;
    std::set<BlockKey> keys;for(auto &e:groups)keys.insert(e.first);refresh_collision_bounds(keys);
    set_physics_process(radius>0);publish_exclusion();return true;
}
void NativeStaticBatch::set_collision_focus(Vector3 p) {
    if(!p.is_finite())return;
    collision_focus=p;
    if(p.distance_squared_to(selection_focus)>=16)collision_dirty=true;
}
bool NativeStaticBatch::set_navigation_interest(const PackedVector3Array &points){
    if(points.size()>8)return false;
    const Transform3D frame=is_inside_tree()?get_global_transform():get_transform();
    if(!frame.is_finite()||std::abs(frame.basis.determinant())<1e-9)return false;
    std::vector<Vector3> next;for(int i=0;i<points.size();++i){if(!points[i].is_finite())return false;next.push_back(frame.affine_inverse().xform(points[i]));}
    if(next!=navigation_interest){navigation_interest=std::move(next);collision_dirty=true;}
    return true;
}
void NativeStaticBatch::invalidate_proxy(int64_t id) {release_proxy(id);collision_dirty=true;}
void NativeStaticBatch::move_proxy(int64_t id,const Transform3D &pose) {
    auto found=collision_bodies.find(id);if(found==collision_bodies.end())return;
    invalidate_collision_readiness();
    // Keep the body throughout a hinge swing. Detach shared shapes only once;
    // subsequent ticks mutate this body's private shapes without rebuilding it.
    const Transform3D world=(is_inside_tree()?get_global_transform():get_transform())*pose;
    auto *server=PhysicsServer3D::get_singleton();
    bool clone=false;
    if(found->second.shared) {
        auto geometry=proxy_geometry.find(found->second.basis);
        if(geometry->second.users>1) {
            --geometry->second.users;clone=true;
        } else proxy_geometry.erase(geometry); // Transfer the last user's RIDs.
        found->second.shared=false;
    }
    for(size_t i=0;i<proxy_parts.size();++i) {
        PackedVector3Array points;points.resize(8);
        for(int corner=0;corner<8;++corner)points.set(corner,world.basis.xform(proxy_parts[i].get_endpoint(corner)));
        RID shape=clone?server->convex_polygon_shape_create():found->second.shapes[i];
        server->shape_set_data(shape,points);
        if(clone) {
            server->body_set_shape(found->second.body,int(i),shape);
            found->second.shapes[i]=shape;++proxy_shape_builds;
        }
    }
    server->body_set_state(found->second.body,PhysicsServer3D::BODY_STATE_TRANSFORM,Transform3D(Basis(),world.origin));
}
void NativeStaticBatch::refresh_collision_bounds(const std::set<BlockKey> &keys,bool retain_visible) {
    if(source_mesh.is_null())return;
    const AABB prototype=proxy_parts.empty()?source_mesh->get_aabb():proxy_box;
    const AABB visual=source_mesh->get_aabb();
    for(auto key:keys) {
        auto group=groups.find(key);collision_bounds.erase(key);
        render_bounds.erase(key);
        if(group==groups.end()) {collision_index.erase(key);render_ids.erase(key);render_layout.erase(key);continue;}
        if(!render_ids.count(key))render_ids[key].assign(group->second.begin(),group->second.end());
        rebuild_render_layout(key,retain_visible);
        bool first=true;AABB box,render_box;
        for(auto id:group->second) {
            Transform3D transform=placement_transform(placements.at(id));
            AABB next=transform.xform(prototype),render_next=transform.xform(visual);
            render_box=first?render_next:render_box.merge(render_next);
            box=first?next:box.merge(next);first=false;
        }
        collision_bounds.emplace(key,box);
        collision_index.insert(key,box);
        render_bounds.emplace(key,render_box);
    }
    if(!keys.empty()) {collision_dirty=true;render_dirty=true;}
}
static double box_distance_squared(const AABB &box,const Vector3 &point) {
    Vector3 end=box.position+box.size;
    Vector3 nearest(std::clamp(point.x,box.position.x,end.x),std::clamp(point.y,box.position.y,end.y),std::clamp(point.z,box.position.z,end.z));
    return nearest.distance_squared_to(point);
}
// A dense, registered layout may use spare capacity within the native
// hard limits. Keep the prototype's normal budgets intact. Count shapes
// separately: a multi-part prop can hit that ceiling before the body cap.
struct CollisionCapacity {
    int bodies,shapes;
    int limit(int parts) const {return parts?std::min(bodies,shapes/parts):bodies;}
};
static CollisionCapacity layout_capacity(const NativeStaticBatch &batch,bool registered,
        int candidates,int parts,CollisionCapacity normal) {
    if(!registered||candidates<=normal.limit(parts)||!batch.has_meta("dense_layout_collision")||
        !bool(batch.get_meta("dense_layout_collision")))return normal;
    const int bodies=std::max(normal.bodies,std::min(2048,candidates));
    return {bodies,std::max(normal.shapes,std::min(16384,bodies*parts))};
}
void NativeStaticBatch::select_proxies() {
    collision_dirty=false;selection_focus=collision_focus;proxy_queries++;invalid_proxies=0;
    std::vector<std::pair<double,int64_t>> candidates;
    double range=(proxy_radius+4)*(proxy_radius+4);
    auto near_interest=[&](const AABB &box){double d=1e30;for(const auto &point:navigation_interest)d=std::min(d,box_distance_squared(box,point));return d;};
    // Prune distant subtrees using the existing revision-maintained bounds
    // hierarchy, rather than revisiting every world region for every asset.
    const auto visit=[&](const auto &self,const ModelBoundsIndex::Node *node)->void {
        if(!node)return;
        ++proxy_selection_visits;
        if(box_distance_squared(node->bounds,collision_focus)>range&&near_interest(node->bounds)>16*16)return;
        if(!retirement_locks(node->key)&&(box_distance_squared(node->box,collision_focus)<=range||near_interest(node->box)<=16*16))for(auto id:groups.at(node->key)) {
            double distance=box_distance_squared(placement_transform(placements.at(id)).xform(proxy_box),collision_focus);
            if(distance<=range)candidates.emplace_back(distance,id);
            else {const double other=near_interest(placement_transform(placements.at(id)).xform(proxy_box));if(other<=16*16)candidates.emplace_back(range+other,id);}
        }
        self(self,node->left.get());self(self,node->right.get());
    };
    visit(visit,collision_index.root());
    proxy_candidates=int(candidates.size());
    auto capacity=layout_capacity(*this,asset_locked,proxy_candidates,int(proxy_parts.size()),{proxy_limit,proxy_shape_limit});
    size_t count=std::min(candidates.size(),size_t(capacity.limit(int(proxy_parts.size()))));
    // A fully covered move or edit needs no priority sort or body churn.
    // Comparing identities also handles equal-sized sets across a seam.
    if(count==candidates.size()&&count==collision_bodies.size()&&
       std::all_of(candidates.begin(),candidates.end(),[&](const auto &item){return collision_bodies.count(item.second);})) {
        collision_pending.clear();
        return;
    }
    std::partial_sort(candidates.begin(),candidates.begin()+count,candidates.end());candidates.resize(count);
    std::set<int64_t> wanted;for(auto &e:candidates)wanted.insert(e.second);
    std::vector<int64_t> remove;for(auto &e:collision_bodies)if(!wanted.count(e.first))remove.push_back(e.first);
    for(auto id:remove)release_proxy(id);
    collision_pending.clear();
    // Reverse order allows constant-time pop_back with nearest-first publication.
    for(auto it=candidates.rbegin();it!=candidates.rend();++it)if(!collision_bodies.count(it->second))collision_pending.push_back(it->second);
}
void NativeStaticBatch::_physics_process(double) {
    if(proxy_radius<=0||!is_inside_tree())return;
    Transform3D current=get_global_transform();
    double determinant=current.basis.determinant();
    proxy_transform_valid=current.is_finite()&&std::isfinite(determinant)&&std::abs(determinant)>=1e-9;
    if(!proxy_transform_valid) {clear_proxies();collision_dirty=true;return;}
    const int build_limit=std::min(proxy_build_limit,proxy_shapes_per_tick/int(proxy_parts.size()));
    // A translation invalidates every body but leaves the local hulls exact.
    // Pin at most one turn's worth of bases until selection has registered
    // the new bodies. Private hinge shapes never enter proxy_geometry.
    std::vector<decltype(proxy_geometry)::iterator> held;
    if(current!=collision_transform) {
        if(current.basis==collision_transform.basis) {
            const size_t limit=std::min(proxy_geometry.size(),size_t(build_limit));
            held.reserve(limit);
            auto it=proxy_geometry.begin();
            for(size_t i=0;i<limit;++i,++it) {
                ++it->second.users;
                held.push_back(it);
            }
        }
        clear_proxies();collision_transform=current;collision_dirty=true;
    }
    if(collision_dirty)select_proxies();
    auto *server=PhysicsServer3D::get_singleton();
    for(int i=0;i<build_limit&&!collision_pending.empty();i++) {
        int64_t id=collision_pending.back();collision_pending.pop_back();
        auto pending=placements.find(id);
        if(pending==placements.end()||retirement_locks(group_for(pending->second)))continue;
        Transform3D world=current*placement_transform(pending->second);
        if(!world.is_finite()) {invalid_proxies++;continue;}
        const auto basis=proxy_basis(world.basis);
        auto geometry=proxy_geometry.find(basis);
        std::vector<PackedVector3Array> hulls;
        bool finite=true;
        if(geometry==proxy_geometry.end())for(const AABB &part:proxy_parts) {
            PackedVector3Array points;points.resize(8);
            for(int corner=0;corner<8;corner++) {
                Vector3 point=world.basis.xform(part.get_endpoint(corner));finite=finite&&point.is_finite();points.set(corner,point);
            }
            hulls.push_back(points);
        }
        if(!finite) {invalid_proxies++;continue;}
        RID body=server->body_create();server->body_set_mode(body,PhysicsServer3D::BODY_MODE_STATIC);
        if(geometry==proxy_geometry.end()) {
            ProxyGeometry built;
            for(auto &points:hulls) {
                RID shape=server->convex_polygon_shape_create();server->shape_set_data(shape,points);
                built.shapes.push_back(shape);++proxy_shape_builds;
            }
            geometry=proxy_geometry.emplace(basis,std::move(built)).first;
        } else proxy_shape_reuses+=geometry->second.shapes.size();
        ++geometry->second.users;
        for(auto shape:geometry->second.shapes) {
            server->body_add_shape(body,shape);
        }
        server->body_set_collision_layer(body,2);server->body_set_collision_mask(body,0);
        server->body_attach_object_instance_id(body,get_instance_id());
        server->body_set_state(body,PhysicsServer3D::BODY_STATE_TRANSFORM,Transform3D(Basis(),world.origin));
        server->body_set_space(body,get_world_3d()->get_space());
        // A newly published collider can only add readiness. Existing positive
        // proofs stay true; geometry edits, retirement and movement invalidate
        // them independently before changing availability. Keep the original
        // policy available for the full-world paired control.
        static const bool envelopes=OS::get_singleton()->get_cmdline_user_args().has("--model-readiness-envelope");
        if(!envelopes)invalidate_collision_readiness();
        collision_bodies.emplace(id,ProxyBody{body,geometry->second.shapes,basis});body_ids.emplace(body,id);proxy_builds++;
    }
    for(auto it:held) {
        if(--it->second.users)continue;
        for(auto shape:it->second.shapes)server->free_rid(shape);
        proxy_geometry.erase(it);
    }
}
int64_t NativeStaticBatch::placement_for_body(RID body) const {
    auto it=body_ids.find(body);return it==body_ids.end()?0:it->second;
}
RID NativeStaticBatch::collision_body_for(int64_t identity)const{auto it=collision_bodies.find(identity);return it==collision_bodies.end()?RID():it->second.body;}
PackedInt64Array NativeStaticBatch::collision_identities()const{PackedInt64Array ids;for(const auto &entry:collision_bodies)ids.push_back(entry.first);return ids;}
Dictionary NativeStaticBatch::collision_stats() const {
    auto capacity=layout_capacity(*this,asset_locked,proxy_candidates,int(proxy_parts.size()),{proxy_limit,proxy_shape_limit});
    Dictionary d;d["enabled"]=proxy_radius>0;d["radius"]=proxy_radius;d["instance_limit"]=capacity.bodies;d["builds_per_tick"]=proxy_build_limit;
    d["resident_bodies"]=int(collision_bodies.size());d["pending_bodies"]=int(collision_pending.size());d["candidate_bodies"]=proxy_candidates;
    int effective_limit=capacity.limit(int(proxy_parts.size()));
    d["budget_deferred"]=std::max(0,proxy_candidates-effective_limit);d["selection_pending"]=collision_dirty;d["transform_valid"]=proxy_transform_valid;
    d["parts_per_body"]=int(proxy_parts.size());d["resident_shapes"]=int(collision_bodies.size()*proxy_parts.size());
    d["shape_limit"]=capacity.shapes;d["shapes_per_tick"]=proxy_shapes_per_tick;
    d["invalid_proxies"]=invalid_proxies;
    d["geometry_variants"]=int(proxy_geometry.size());d["shape_builds"]=int64_t(proxy_shape_builds);
    d["shape_reuses"]=int64_t(proxy_shape_reuses);d["selection_node_visits"]=int64_t(proxy_selection_visits);
    d["body_builds"]=int64_t(proxy_builds);d["body_evictions"]=int64_t(proxy_evictions);d["selection_queries"]=int64_t(proxy_queries);return d;
}
}
