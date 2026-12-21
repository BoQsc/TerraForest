// SPDX-License-Identifier: 0BSD
#pragma once
#include "actor_route.hpp"
#include "regional_navigation.hpp"
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
namespace terraforest {
// Routes for externally owned character bodies. No duplicate actor or store tick.
class NativeActorNavigator : public godot::Node3D {
    GDCLASS(NativeActorNavigator,godot::Node3D)
    struct Agent {
        int64_t id=0;int profile=0;bool active=false,regional=false,continuing=false;
        godot::Vector3 continuation;
        godot::Vector3 continuation_progress;
        double continuation_stuck=0;
        double age=1;godot::Vector3 position,goal,requested,aimed,planned_from;
        ActorRoute route;
        const char *motion_rejection="none";
        RegionalRoute journey;
        godot::Ref<godot::PhysicsRayQueryParameters3D> ray;
        godot::Ref<godot::PhysicsShapeQueryParameters3D> shape;
        godot::Ref<godot::PhysicsRayQueryParameters3D> motion_ray;
        godot::Ref<godot::PhysicsShapeQueryParameters3D> motion_shape;
    };
    std::vector<Agent> agents_;
    int capacity_=0;size_t cursor_=0;
    godot::Callable readiness_,admission_;
    godot::Callable water_depth_;
    godot::Callable water_footprint_;
    godot::TypedArray<godot::RID> exclusions_;
    godot::TypedArray<godot::RID> interactions_;
    std::map<godot::RID,godot::AABB> interaction_bounds_;
    bool interaction_bounds_known_=false;
    void update_query_exclusions();
    RegionalGraph graph_;
    ActorRoute::ReadinessCache readiness_cache_;
    bool query_profiling_=false;
    ActorRoute::QueryProfile motion_profile_;
    uint64_t motion_us_=0,motion_allowed_=0,motion_rejected_=0;
    bool support_cache_enabled_=true;
    ActorRoute::SupportCache support_cache_;
    uint64_t invalidation_us_=0,invalidation_queries_=0;
    uint64_t invalidation_count_=0,invalidation_global_count_=0,invalidation_total_us_=0,invalidation_max_us_=0;
    bool invalidation_global_=false;
    Agent *find(int64_t id);
protected:
    static void _bind_methods();
public:
    bool configure(int capacity);
    void set_query_profiling(bool enabled){query_profiling_=enabled;motion_profile_={};motion_us_=motion_allowed_=motion_rejected_=0;}
    godot::Dictionary take_motion_profile();
    void set_support_cache_enabled(bool enabled){support_cache_enabled_=enabled;}
    void set_exclusions(const godot::TypedArray<godot::RID> &ids);
    void set_interactions(const godot::TypedArray<godot::RID> &ids);
    bool set_interactions_scoped(const godot::TypedArray<godot::RID> &ids,const godot::TypedArray<godot::AABB> &bounds);
    void set_water_depth(const godot::Callable &depth,const godot::Callable &footprint=godot::Callable());
    bool set_agent(int64_t id,const godot::Vector3 &feet,const godot::Vector3 &goal,int profile,bool active);
    void remove_agent(int64_t id);
    void clear();
    void invalidate(const godot::AABB &bounds=godot::AABB());
    godot::Dictionary invalidation_stats()const;
    godot::Dictionary advance(double delta,const godot::Callable &readiness,const godot::Callable &admission);
    godot::Vector3 steering_target(int64_t id);
    godot::PackedVector3Array crowd_steering(const godot::PackedVector3Array &positions,
        const godot::PackedVector3Array &goals,const godot::PackedByteArray &alive) const;
    bool guard_motion(int64_t id,const godot::Vector3 &direction,double travel);
    godot::Dictionary status(int64_t id);
    godot::String state(int64_t id);
    godot::PackedVector3Array interest_points()const;
    godot::PackedVector3Array route_points(int64_t id);
};
}
