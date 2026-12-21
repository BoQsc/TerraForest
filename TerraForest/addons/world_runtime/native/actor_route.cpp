// SPDX-License-Identifier: 0BSD
#include "actor_route.hpp"
#include <godot_cpp/classes/box_shape3d.hpp>
#include <godot_cpp/classes/physics_server3d.hpp>
#include <godot_cpp/classes/static_body3d.hpp>
#include <cmath>
#include <algorithm>
#include <chrono>
#include <functional>
using namespace godot;
namespace terraforest {
namespace {
// A walking edge can have many vertical samples on the same flat
// box. A single overlap must prove that the footprint is strictly inside
// that face and that no other shape can supply any of those samples.
// Keep the result only for the current edge, before hazard callbacks.
struct FloorSpan {
    Vector3 center;
    RID floor_body;
    struct Sample {real_t top,bottom,height;};
    Sample samples[2];
    int count=0;
    bool tested=false;

    bool inside(const Vector3 &from,real_t low)const {
        return std::abs(from.x-center.x)<.32 && std::abs(from.z-center.z)<.32 &&
            low>center.y-.8 && low<center.y && from.y>center.y && from.y<center.y+.8;
    }

    bool lookup(const Vector3 &from,real_t low,real_t &height)const {
        if(!count || !inside(from,low))return false;
        // Jolt rounds the same horizontal face differently for different ray
        // endpoints. Only reuse actual answers for an identical Y interval.
        for(int i=0;i<count;++i) {
            if(samples[i].top==from.y && samples[i].bottom==low) {
                height=samples[i].height;
                return true;
            }
        }
        return false;
    }

    void consider(PhysicsDirectSpaceState3D *space,const Ref<PhysicsRayQueryParameters3D> &ray,
            Ref<PhysicsShapeQueryParameters3D> &volume,ActorRoute::QueryProfile *profile,
            const Dictionary &hit,const Vector3 &midpoint,const Vector3 &from,real_t low,
            const Vector3 &normal,real_t height) {
        if(normal!=Vector3(0,1,0) || !std::isfinite(height)){tested=true;return;}
        if(tested) {
            if(count==1 && inside(from,low) && RID(hit["rid"])==floor_body)
                samples[count++]={from.y,low,height};
            return;
        }
        tested=true;
        if(ray->is_collide_with_areas_enabled() || !ray->is_collide_with_bodies_enabled())return;
        auto *floor=Object::cast_to<StaticBody3D>((Object *)hit["collider"]);
        if(!floor)return;
        auto *server=PhysicsServer3D::get_singleton();
        const RID body=hit["rid"];
        if(floor->get_rid()!=body || server->body_get_mode(body)!=PhysicsServer3D::BODY_MODE_STATIC ||
                server->body_get_shape_count(body)!=1)return;
        const RID shape=server->body_get_shape(body,0);
        if(server->shape_get_type(shape)!=PhysicsServer3D::SHAPE_BOX)return;
        const Transform3D world=server->body_get_state(body,PhysicsServer3D::BODY_STATE_TRANSFORM);
        const Transform3D local=server->body_get_shape_transform(body,0);
        if(world.basis!=Basis() || local.basis!=Basis())return;
        const Vector3 origin=world.origin+local.origin;
        const Vector3 extent=server->shape_get_data(shape);
        center=Vector3(midpoint.x,origin.y+extent.y,midpoint.z);
        const real_t pad=real_t(.4)+server->shape_get_margin(shape);
        if(!center.is_finite() || !extent.is_finite() || !inside(from,low) ||
                !(std::abs(center.x-origin.x)+pad<extent.x && std::abs(center.z-origin.z)+pad<extent.z))return;

        if(volume.is_null()) {
            Ref<BoxShape3D> box;box.instantiate();box->set_size(Vector3(.8,1.8,.8));box->set_margin(0);
            volume.instantiate();volume->set_shape(box);volume->set_margin(0);
        }
        volume->set_transform(Transform3D(Basis(),center));
        volume->set_exclude(ray->get_exclude());
        volume->set_collision_mask(ray->get_collision_mask());
        if(profile)++profile->support_overlaps;
        const TypedArray<Dictionary> overlaps=space->intersect_shape(volume,2);
        if(overlaps.size()!=1)return;
        const Dictionary only=overlaps[0];
        if(RID(only["rid"])!=body || int64_t(only["shape"])!=0)return;
        floor_body=body;
        samples[count++]={from.y,low,height};
    }
};
struct QueryTimer {
    uint64_t *total;
    std::chrono::steady_clock::time_point began;
    explicit QueryTimer(uint64_t *value):total(value){if(total)began=std::chrono::steady_clock::now();}
    ~QueryTimer(){if(total)*total+=std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-began).count();}
};
}
size_t ActorRoute::SupportCache::slot(const Vector3 &from,real_t to_y)const{
    // Equality below checks all components; collisions replace one entry and
    // only reduce hit rate. +/-zero hash identically, as they compare equal.
    size_t key=0;
    for(real_t value:{from.x,from.y,from.z,to_y})key^=std::hash<real_t>{}(value)+size_t(0x9e3779b97f4a7c15ULL)+(key<<6)+(key>>2);
    key^=key>>30;key*=size_t(0xbf58476d1ce4e5b9ULL);key^=key>>27;key*=size_t(0x94d049bb133111ebULL);key^=key>>31;
    return key&(LIMIT-1);
}
static double horizontal(const Vector3 &a,const Vector3 &b){Vector3 d=a-b;d.y=0;return d.length();}
void ActorRoute::include(const AABB &b){bounds_=has_bounds_?bounds_.merge(b):b;has_bounds_=true;}
bool ActorRoute::collision_ready(const AABB &bounds,const Callable &readiness){
    QueryTimer measured(query_profile?&query_profile->readiness_ns:nullptr);
    auto query=[&](const AABB &region){
        if(readiness_cache)++readiness_cache->probes;
        Variant value=readiness.call(region);return value.get_type()==Variant::BOOL&&bool(value);
    };
    // Only the synchronous planning pass opts in. Motion guards always ask the
    // live providers, after any subsequent collision publication/retirement.
    if(!readiness_cache)return query(bounds);
    const Vector3 a=bounds.position,b=a+bounds.size;
    if(!a.is_finite()||!b.is_finite())return false;
    if(a.abs().length()>1000000||b.abs().length()>1000000)return query(bounds);
    const int x=int(std::floor(a.x/4)),y=int(std::floor(a.y/4)),z=int(std::floor(a.z/4));
    const int u=int(std::ceil(b.x/4)),v=int(std::ceil(b.y/4)),w=int(std::ceil(b.z/4));
    const auto key=std::make_tuple(x,y,z,u,v,w);
    auto found=readiness_cache->regions.find(key);
    const bool reused=found!=readiness_cache->regions.end();
    if(found==readiness_cache->regions.end()){
        if(readiness_cache->regions.size()>=128)return query(bounds);
        const bool ready=query(AABB(Vector3(x*4,y*4,z*4),Vector3((u-x)*4,(v-y)*4,(w-z)*4)));
        found=readiness_cache->regions.emplace(key,ready).first;
    }
    if(found->second){if(reused)++readiness_cache->hits;return true;}
    // An expanded box may contain unrelated missing proxies. Preserve exact
    // readiness semantics instead of treating that conservative miss as a wall.
    return query(bounds);
}
void ActorRoute::start(const Vector3 &position,const Vector3 &goal){
    nodes_.clear();lookup_.clear();open_={};path_.clear();waypoint_=0;
    expanding_=-1;neighbour_=0;limited_=unknown_=false;has_bounds_=false;expansions=0;
    direct_=true;path_.push_back(position);
    origin_=expected_=position;goal_=goal;retry_=stuck_=0;state=PLANNING;
    nodes_.push_back({position,0,0,-1,0});lookup_[{0,0,0}]=0;
    open_.push({horizontal(position,goal),0});
    if(std::abs(goal.x-position.x)>16 || std::abs(goal.z-position.z)>16)state=SEARCH_LIMIT;
}
void ActorRoute::prepare(const Vector3 &position,const Vector3 &goal,double delta){
    retry_-=delta;
    if(goal.distance_to(goal_)>.01 || position.distance_to(expected_)>.35){stalls_=0;start(position,goal);}
    else if(state==IDLE || (state==UNAVAILABLE && retry_<=0))start(position,goal);
    if(horizontal(position,goal)<.16 && std::abs(position.y-goal.y)<.3)state=ARRIVED;
}
bool ActorRoute::edge(PhysicsDirectSpaceState3D *space,const Vector3 &from,Vector3 &to,
    const Callable &readiness,const Callable &admission,const Ref<PhysicsRayQueryParameters3D> &ray,
    const Ref<PhysicsShapeQueryParameters3D> &shape,bool allow_span){
    edge_unavailable_=false;edge_failure_="unavailable";edge_obstacle_=RID();
    if(query_profile)++query_profile->edges;
    // Include the full capsule, support rays and bounded stair clearance.
    Ref<CapsuleShape3D> capsule=shape->get_shape();
    const real_t radius=capsule.is_valid()?std::max(real_t(.4),capsule->get_radius()+real_t(.05)):real_t(.4);
    AABB region(from-Vector3(radius,1.9,radius),Vector3(radius*2,3.7,radius*2));
    region=region.merge(AABB(to-Vector3(radius,1.9,radius),Vector3(radius*2,3.7,radius*2)));edge_bounds_=region;
    // Publish once on every success/failure exit, rather than merging the
    // entire query envelope for each of the dense support samples.
    struct PublishBounds {ActorRoute &owner;~PublishBounds(){owner.include(owner.edge_bounds_);}} publish{*this};
    if(!collision_ready(region,readiness)){unknown_=true;edge_unavailable_=true;return false;}
    // Validate individual treads in travel order. Testing the midpoint first
    // merges two legal risers when a ray on their shared edge selects the upper
    // face (e.g. the tower's 25cm treads at an aligned half-metre waypoint).
    // Dense support sampling must establish each riser before coarse capsule
    // poses are used; it does not increase the physical step-height allowance.
    Vector3 middle=(from+to)*.5;
    FloorSpan floor;
    floor.tested=!allow_span || !use_support_spans || horizontal(from,to)<.15;
    auto support=[&](Vector3 &point,real_t base)->bool {
        if(query_profile)++query_profile->support_rays;
        const Vector3 from(point.x,base-.28,point.z);const real_t to_y=base-1.5;
        // Interpolated X/Z already lie inside the initial edge envelope.
        // Only the support ray's adaptive vertical interval can expand it.
        const real_t low=std::min(edge_bounds_.position.y,to_y);
        const real_t high=std::max(edge_bounds_.position.y+edge_bounds_.size.y,from.y);
        edge_bounds_.position.y=low;edge_bounds_.size.y=high-low;
        edge_failure_="missing_support";
        SupportCache::Entry *cached=support_cache?&support_cache->entries[support_cache->slot(from,to_y)]:nullptr;
        bool hit=false;Vector3 normal;real_t height=0;
        if(cached&&cached->revision==support_cache->revision&&cached->from==from&&cached->to_y==to_y){
            ++support_cache->hits;hit=cached->hit;normal=cached->normal;height=cached->height;
        }else{
            if(floor.lookup(from,to_y,height)){
                if(query_profile)++query_profile->support_span_hits;
                if(support_cache)++support_cache->hits;
                hit=true;normal=Vector3(0,1,0);
            }else{
                if(support_cache)++support_cache->misses;
                ray->set_from(from);ray->set_to(Vector3(point.x,to_y,point.z));
                Dictionary result=space->intersect_ray(ray);hit=!result.is_empty();
                if(hit){
                    normal=result["normal"];height=Vector3(result["position"]).y;
                    if(!floor.tested || floor.count==1)floor.consider(space,ray,support_volume_,query_profile,
                            result,middle,from,to_y,normal,height);
                }
            }
            if(cached){cached->from=from;cached->to_y=to_y;cached->hit=hit;cached->normal=normal;cached->height=height;cached->revision=support_cache->revision;}
        }
        if(!hit)return false;
        edge_failure_="steep_support";if(normal.y<minimum_floor_normal)return false;
        point.y=height+.93;return true;
    };
    {
        QueryTimer measured(query_profile?&query_profile->support_ns:nullptr);
        Vector3 supports[3]={from,middle,to};
        for(int half=0;half<2;++half){
            const Vector3 &begin=supports[half],&end=supports[half+1];
            const int intervals=std::max(1,int(std::ceil(horizontal(begin,end)/.025)));
            Vector3 previous=begin;
            for(int sample=1;sample<=intervals;++sample){
                Vector3 point=begin.lerp(end,double(sample)/intervals);
                if(!support(point,previous.y))return false;
                edge_failure_="step_height";if(std::abs(point.y-previous.y)>maximum_step+(half==0&&sample==1?.03:.001))return false;
                previous=point;
            }
            supports[half+1]=previous;
        }
        middle=supports[1];to=supports[2];
    }
    // Supported heights can differ from the nominal endpoint. Include the
    // complete footprint before a hazard callback can reject this candidate.
    include_edge(AABB(middle-Vector3(radius,1.9,radius),Vector3(radius*2,3.8,radius*2)));
    include_edge(AABB(to-Vector3(radius,1.9,radius),Vector3(radius*2,3.8,radius*2)));
    if(admission.is_valid()||water_depth.is_valid()){
        QueryTimer measured(query_profile?&query_profile->hazard_ns:nullptr);
        edge_failure_="hazard";
        // The optional pure provider evaluates this exact footprint natively.
        // Custom admission keeps the original interleaved point-call order.
        const bool batched=water_depth.is_valid()&&water_footprint.is_valid()&&!admission.is_valid();
        if(batched){
            if(query_profile)++query_profile->water_batches;
            Variant dry=water_footprint.call(from,middle,to,double(radius),-.83);
            if(dry.get_type()!=Variant::BOOL||!bool(dry))return false;
        }
        // Conservative square footprint, including segment interiors. Endpoint
        // and midpoint-only tests can skip a shoreline corner which the smaller
        // actual movement guard then rejects, stranding the body on its route.
        static const Vector3 offsets[]={Vector3(),Vector3(1,0,0),Vector3(-1,0,0),
            Vector3(0,0,1),Vector3(0,0,-1),Vector3(1,0,1),
            Vector3(-1,0,1),Vector3(1,0,-1),Vector3(-1,0,-1)};
        const int segments=std::max(1,int(std::ceil(horizontal(from,to)/.1)));
        for(int i=0;!batched&&i<=segments;++i){
            const double t=double(i)/segments;
            const Vector3 point=t<=.5?from.lerp(middle,t*2):middle.lerp(to,(t-.5)*2);
            for(const Vector3 &offset:offsets){
                if(water_depth.is_valid()){
                    if(query_profile)++query_profile->water_queries;
                    // Query the native water owner directly. Preserve the same
                    // feet+10cm footprint policy without per-sample script glue.
                    Variant depth=water_depth.call(point+offset*radius-Vector3(0,.83,0));
                    if((depth.get_type()!=Variant::FLOAT&&depth.get_type()!=Variant::INT)||!std::isfinite(double(depth))||double(depth)>0)return false;
                }
                if(admission.is_valid()){
                    if(query_profile)++query_profile->admission_queries;
                    Variant allowed=admission.call(point+offset*radius);
                    if(allowed.get_type()!=Variant::BOOL || !bool(allowed))return false;
                }
            }
        }
    }
    QueryTimer measured(query_profile?&query_profile->clearance_ns:nullptr);
    auto clear=[&](const Vector3 &point)->bool {
        include_edge(AABB(point-Vector3(radius,1.9,radius),Vector3(radius*2,3.8,radius*2)));
        if(query_profile)++query_profile->shape_queries;
        shape->set_transform(Transform3D(Basis(),point));shape->set_motion(Vector3());
        const TypedArray<Dictionary> contacts=space->intersect_shape(shape,1);
        if(contacts.is_empty())return true;
        const Dictionary contact=contacts[0];edge_obstacle_=contact.get("rid",RID());return false;
    };
    auto sweep=[&](const Vector3 &a,const Vector3 &b)->bool {
        include_edge(AABB(a-Vector3(radius,1.9,radius),Vector3(radius*2,3.8,radius*2)).merge(
            AABB(b-Vector3(radius,1.9,radius),Vector3(radius*2,3.8,radius*2))));
        if(query_profile)++query_profile->sweeps;
        shape->set_transform(Transform3D(Basis(),a));shape->set_motion(b-a);
        PackedFloat32Array travel=space->cast_motion(shape);return travel.size()==2 && travel[0]>.999;
    };
    // Flat/open edges retain the cheap path. Riser corners require extra capsule
    // clearance; sample it instead of treating the actor as a point on the tread.
    if(std::abs(to.y-from.y)<.16 && clear(to) && sweep(from+Vector3(0,.03,0),to+Vector3(0,.03,0))){edge_failure_="none";return true;}
    edge_failure_="capsule_clearance";
    Vector3 poses[3]={from,middle,to};
    for(auto &pose:poses){
        // A capsule may already stand above the centre's tread ray while its
        // rounded foot rides a riser. Clearance starts at the body's current
        // elevation, rather than spending its step allowance recovering that
        // height. Support/step limits above still validate the actual treads.
        pose.y=std::max(pose.y,from.y);
        bool valid=false;
        for(int lift=0;lift<=6 && lift*.05<=maximum_step+.0001;++lift){Vector3 raised=pose+Vector3(0,lift*.05,0);if(clear(raised)){pose=raised;valid=true;break;}}
        if(!valid)return false;
    }
    for(int i=0;i<2;++i){
        edge_failure_="capsule_sweep";
        Vector3 a=poses[i],b=poses[i+1];
        if(sweep(a,b))continue;
        Vector3 up=a;up.y=std::max(a.y,b.y)+.001;
        Vector3 over=b;over.y=up.y;
        if(!sweep(a,up) || !sweep(up,over) || !sweep(over,b))return false;
    }
    edge_failure_="none";return true;
}
void ActorRoute::step(PhysicsDirectSpaceState3D *space,const Callable &readiness,const Callable &admission,
    const Ref<PhysicsRayQueryParameters3D> &ray,const Ref<PhysicsShapeQueryParameters3D> &shape){
    if(state!=PLANNING || !space)return;
    // Validate a straight corridor incrementally before exploring a grid. Each
    // segment uses the identical support, clearance and readiness contract and
    // consumes one shared scheduler unit. Failed candidates fall back to A*.
    if(direct_){
        const Vector3 from=path_.back();
        const double remaining=horizontal(from,goal_);
        Vector3 next=goal_;next.y=from.y;
        if(remaining>.5)next=from+(next-from)*(.5/remaining);
        const bool final_segment=remaining<=.5;
        // A single short order cannot amortize construction of a new overlap query.
        const bool span=!final_segment || support_volume_.is_valid();
        if(edge(space,from,next,readiness,admission,ray,shape,span) &&
            (!final_segment || std::abs(next.y-goal_.y)<.3)){
            path_.push_back(next);
            if(final_segment){waypoint_=1;state=FOLLOWING;}
            return;
        }
        direct_=false;path_.clear();
        return;
    }
    if(expanding_<0){
        // Bound stale priority-queue cleanup as well as physics work.
        int stale=0;
        while(!open_.empty() && nodes_[open_.top().index].closed){open_.pop();if(++stale==12)return;}
        if(open_.empty()){state=unknown_?UNAVAILABLE:(limited_?SEARCH_LIMIT:BLOCKED);retry_=.5;return;}
        expanding_=open_.top().index;open_.pop();nodes_[expanding_].closed=true;neighbour_=-1;++expansions;
    }
    const int parent=expanding_;const Node current=nodes_[parent];
    if(neighbour_==-1){
        neighbour_=0;
        if(horizontal(current.p,goal_)<.72 && std::abs(current.p.y-goal_.y)<.3){
            Vector3 end=goal_;
            if(edge(space,current.p,end,readiness,admission,ray,shape)){
                path_.push_back(end);for(int n=expanding_;n>=0;n=nodes_[n].parent)path_.push_back(nodes_[n].p);
                std::reverse(path_.begin(),path_.end());waypoint_=1;state=FOLLOWING;return;
            }
        }
        return;
    }
    static constexpr int dx[8]={1,0,-1,0,1,-1,-1,1},dz[8]={0,1,0,-1,1,1,-1,-1};
    const int direction=neighbour_++,x=current.x+dx[direction],z=current.z+dz[direction];
    if(neighbour_==8)expanding_=-1;
    if(std::abs(x)>32 || std::abs(z)>32){limited_=true;return;}
    Vector3 next=origin_+Vector3(x*.5,0,z*.5);next.y=current.p.y;
    if(!edge(space,current.p,next,readiness,admission,ray,shape))return;
    const double g=current.g+horizontal(current.p,next);
    auto key=std::make_tuple(x,z,int(std::round((next.y-origin_.y)*10)));auto found=lookup_.find(key);
    if(found!=lookup_.end()){
        Node &old=nodes_[found->second];if(old.closed || old.g<=g)return;
        old.g=g;
        // Parent is the cell just expanded, even after advancing to the next one.
        old.parent=parent;
        open_.push({g+horizontal(next,goal_),found->second});return;
    }
    if(nodes_.size()>=2048){state=SEARCH_LIMIT;return;}
    int index=int(nodes_.size());nodes_.push_back({next,x,z,parent,g});lookup_[key]=index;
    open_.push({g+horizontal(next,goal_),index});
}
Vector3 ActorRoute::target(const Vector3 &position){
    if(state!=FOLLOWING)return position;
    while(waypoint_<path_.size()){
        const Vector3 point=path_[waypoint_];
        bool reached=horizontal(position,point)<.04;
        // Avoidance can carry a walker past a sample without entering its tiny
        // point radius. Advance only along straight, level intermediate edges;
        // retain exact corner/stair targets and the separate final arrival rule.
        if(!reached && waypoint_>0 && waypoint_+1<path_.size()){
            Vector3 incoming=point-path_[waypoint_-1],outgoing=path_[waypoint_+1]-point;
            if(std::abs(incoming.y)<.05 && std::abs(outgoing.y)<.05 && std::abs(position.y-point.y)<.1){
                incoming.y=outgoing.y=0;
                if(incoming.length_squared()>.0001 && outgoing.length_squared()>.0001 && incoming.normalized().dot(outgoing.normalized())>.999){
                    Vector3 offset=position-point;offset.y=0;
                    const Vector3 direction=incoming.normalized();
                    const real_t along=offset.dot(direction);
                    reached=offset.length()<.15 || (along>=0 && along<.5 && (offset-direction*along).length()<.35);
                }
            }
        }
        if(!reached)break;
        ++waypoint_;
    }
    if(waypoint_==path_.size()){state=ARRIVED;return position;}
    return path_[waypoint_];
}
void ActorRoute::moved(const Vector3 &position,double delta){
    if(state==FOLLOWING){
        stuck_=horizontal(position,expected_)<.001?stuck_+delta:0;
        if(stuck_>1){if(++stalls_<=2)invalidate();else state=BLOCKED;}
    }
    expected_=position;
}
Dictionary ActorRoute::status() const {
    static const char *names[]={"idle","planning","following","arrived","blocked","unavailable","search_limit"};
    Dictionary out;out["state"]=names[state];out["nodes"]=int(nodes_.size());out["expansions"]=expansions;
    out["waypoints"]=int(path_.size());out["waypoint_index"]=int(waypoint_);
    if(waypoint_<path_.size())out["waypoint_target"]=path_[waypoint_];
    out["stuck_seconds"]=stuck_;out["replans"]=stalls_;
    out["node_limit"]=2048;out["radius_m"]=16;return out;
}
}
