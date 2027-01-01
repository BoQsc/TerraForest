// SPDX-License-Identifier: 0BSD
#include "entity_actor.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <cmath>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/world3d.hpp>
#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/classes/physics_direct_space_state3d.hpp>
using namespace godot;
namespace terraforest {
void NativeEntityActor::_bind_methods() {
    ClassDB::bind_method(D_METHOD("bind_entity","store","handle"),&NativeEntityActor::bind_entity);
    ClassDB::bind_method(D_METHOD("tick","target","delta","collision_ready"),&NativeEntityActor::tick);
    ClassDB::bind_method(D_METHOD("entity_handle","store"),&NativeEntityActor::entity_handle);
    ClassDB::bind_method(D_METHOD("request_door_push","direction"),&NativeEntityActor::request_door_push);
    ClassDB::bind_method(D_METHOD("_avoidance_velocity","velocity"),&NativeEntityActor::avoidance_velocity);
}
void NativeEntityActor::set_crowd_active(bool active) {
    if(active==crowd_active_)return;
    crowd_active_=active;safe_valid_=false;safe_velocity_=Vector3();crowd_moving_=false;
    if(active && !avoidance_){
        avoidance_=memnew(NavigationAgent3D);
        avoidance_->set_radius(.4);avoidance_->set_height(1.8);
        avoidance_->set_neighbor_distance(4);avoidance_->set_max_neighbors(16);
        avoidance_->set_time_horizon_agents(1.0);avoidance_->set_max_speed(2.5);
        avoidance_->set_use_3d_avoidance(false);
        add_child(avoidance_);
        avoidance_->connect("velocity_computed",Callable(this,"_avoidance_velocity"));
    }
    if(avoidance_){
        avoidance_->set_avoidance_priority(1.0);
        // Godot gates velocity submission on a target having been assigned.
        // We never request its path: the existing terrain route remains owner.
        if(active)avoidance_->set_target_position(get_global_position());
        avoidance_->set_velocity(Vector3());avoidance_->set_velocity_forced(Vector3());
        avoidance_->set_avoidance_enabled(active);
    }
}
void NativeEntityActor::avoidance_velocity(const Vector3 &velocity) {
    if(!crowd_active_ || !velocity.is_finite())return;
    safe_velocity_=velocity;safe_velocity_.y=0;
    safe_frame_=Engine::get_singleton()->get_physics_frames();safe_valid_=true;
}
int64_t NativeEntityActor::entity_handle(const Ref<NativeEntityStore> &store) const {
    // The hit proxy already owns identity. Never infer it from position or
    // expose a recycled handle, detached proxy or another world's store.
    return is_inside_tree() && store_.is_valid() && store==store_ &&
        store_->contains(handle_) ? handle_ : 0;
}
bool NativeEntityActor::bind_entity(const Ref<NativeEntityStore> &store,int64_t handle) {
    if(!is_inside_tree()||store.is_null()||!store->contains(handle))return false;
    bound_frame_=Engine::get_singleton()->get_physics_frames();
    door_push_=Vector3();
    stepped_before_=false;safe_valid_=false;store_=store;handle_=handle;set_global_position(store_->get_position(handle));
    set_velocity(Vector3());store_->set_velocity(handle_,Vector3());return true;
}
// Same bounded up/forward/landing policy as player movement, adapted to a
// capsule-centred body (player bodies use feet origins). No velocity teleport
// through an obstacle: all three parts and the landing normal are checked.
bool NativeEntityActor::step_grounded(const Vector3 &velocity,double delta){
    const Vector3 horizontal=Vector3(velocity.x,0,velocity.z)*real_t(delta);
    const uint64_t frame=Engine::get_singleton()->get_physics_frames();
    const bool recent_step=stepped_before_ && frame>=step_frame_ && frame-step_frame_<=1;
    if(!stairs_enabled || (!is_on_floor() && !recent_step) || velocity.y>0 || horizontal.length_squared()<.000001 || horizontal.length()>.5)return false;
    const Transform3D start=get_global_transform();const float margin=get_safe_margin();
    if(!test_move(start,horizontal,{},margin) || test_move(start,Vector3(0,.3,0),{},margin))return false;
    Transform3D raised=start;raised.origin.y+=.3;
    if(test_move(raised,horizontal,{},margin))return false;
    raised.origin+=horizontal;
    if(step_collision_.is_null())step_collision_.instantiate();
    if(!test_move(raised,Vector3(0,-.35,0),step_collision_,margin))return false;
    bool supported=step_collision_->get_normal().y>=.85;
    if(!supported && step_collision_->get_normal().y>0){
        if(step_support_.is_null())step_support_.instantiate();
        Vector3 probe=raised.origin-Vector3(0,.9,0)+horizontal.normalized()*.35;
        step_support_->set_from(probe);step_support_->set_to(probe-Vector3(0,.35,0));
        step_support_->set_collision_mask(get_collision_mask());
        TypedArray<RID> exclude;exclude.push_back(get_rid());step_support_->set_exclude(exclude);
        Dictionary hit=get_world_3d()->get_direct_space_state()->intersect_ray(step_support_);
        supported=hit.has("normal") && Vector3(hit["normal"]).y>=.85;
    }
    Vector3 landing=raised.origin+step_collision_->get_travel();real_t rise=landing.y-start.origin.y;
    if(!supported || rise<=.001 || rise>.301)return false;
    raised.origin=landing;set_global_transform(raised);set_velocity(Vector3(0,-1,0));move_and_slide();
    set_velocity(Vector3(velocity.x,get_velocity().y,velocity.z));step_frame_=frame;stepped_before_=true;return true;
}
void NativeEntityActor::request_door_push(const Vector3 &direction){
    if(!direction.is_finite() || !is_inside_tree())return;
    door_push_=Vector3(direction.x,0,direction.z).normalized();
    push_frame_=Engine::get_singleton()->get_physics_frames();
}
bool NativeEntityActor::tick(const Vector3 &target,double delta,bool collision_ready) {
    transform_us=motion_us=store_us=0;
    if(!is_inside_tree()||store_.is_null()||!store_->contains(handle_)||!target.is_finite()||
       !std::isfinite(delta)||delta<=0||delta>0.1)return false;
    // Reused proxies can change owners/positions in this physics step. Let
    // PhysicsServer synchronize the entire activation batch before any body
    // queries or integrates against its peers at their previous transforms.
    if(Engine::get_singleton()->get_physics_frames()<=bound_frame_)return false;
    if(!collision_ready){
        door_push_=Vector3();
        set_velocity(Vector3());safe_valid_=false;
        if(avoidance_){
            avoidance_->set_velocity(Vector3());
            if(crowd_moving_){crowd_moving_=false;avoidance_->set_avoidance_priority(1.0);avoidance_->set_velocity_forced(Vector3());}
        }
        return false;
    }
    // External authority corrections must be reflected before the next collision step.
    const uint64_t correction_begin=profile_tick?Time::get_singleton()->get_ticks_usec():0;
    const Vector3 authoritative=store_->get_position(handle_);
    if(get_global_position()!=authoritative){
        door_push_=Vector3();
        set_global_position(authoritative);safe_valid_=false;
        if(avoidance_)avoidance_->set_velocity_forced(Vector3());
    }
    if(profile_tick)transform_us=Time::get_singleton()->get_ticks_usec()-correction_begin;
    Vector3 direction=target-get_global_position();direction.y=0;
    const real_t distance=direction.length();
    Vector3 velocity;
    if(distance>arrival_distance)velocity=direction/distance*real_t(std::min(2.5,double(distance)/delta));
    if(crowd_active_){
        const bool moving=distance>arrival_distance;
        if(moving!=crowd_moving_){
            crowd_moving_=moving;
            // A stopped actor cannot share avoidance responsibility. Moving
            // actors yield to it rather than expecting it to leave its order.
            avoidance_->set_avoidance_priority(moving?.5:1.0);
        }
        avoidance_->set_velocity(velocity);
        const uint64_t frame=Engine::get_singleton()->get_physics_frames();
        // A missing/stale asynchronous result holds horizontal motion. Terrain
        // readiness is still checked synchronously before any body integration.
        if(distance<=arrival_distance){
            // An arrived, blocked or planning route requests no movement.
            // RVO may still return a separating velocity; executing it would
            // drift an arrived actor without an active route to bring it back.
            if(get_velocity().x!=0 || get_velocity().z!=0)avoidance_->set_velocity_forced(Vector3());
            velocity=Vector3();safe_valid_=false;
        }else velocity=safe_valid_ && frame>=safe_frame_ && frame-safe_frame_<=2 ? safe_velocity_ : Vector3();
    }
    // Consume contact in the normal collision step and publish once to the store.
    bool pushed=false;
    if(!door_push_.is_zero_approx()){
        if(Engine::get_singleton()->get_physics_frames()<=push_frame_+1){
            velocity=door_push_*real_t(std::min(2.5,.075/delta));
            pushed=true;
        }
        door_push_=Vector3();
    }
    velocity.y=is_on_floor()?0:get_velocity().y-real_t(20.0*delta);
    const uint64_t motion_begin=profile_tick?Time::get_singleton()->get_ticks_usec():0;
    set_velocity(velocity);
    const bool approaching_step=target.y-get_global_position().y>.08 || is_on_wall();
    if(pushed || !approaching_step || !step_grounded(velocity,delta))move_and_slide();
    const uint64_t motion_done=profile_tick?Time::get_singleton()->get_ticks_usec():0;
    if(profile_tick)motion_us=motion_done-motion_begin;
    // The body owns integration while active, preventing a second kinematic store tick.
    const bool updated=store_->set_position(handle_,get_global_position());
    if(profile_tick)store_us=Time::get_singleton()->get_ticks_usec()-motion_done;
    return updated;
}
}
