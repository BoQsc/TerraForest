// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/classes/character_body3d.hpp>
#include <godot_cpp/classes/kinematic_collision3d.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/physics_ray_query_parameters3d.hpp>
#include <godot_cpp/classes/collision_shape3d.hpp>
#include <godot_cpp/classes/capsule_shape3d.hpp>
#include <godot_cpp/classes/physics_shape_query_parameters3d.hpp>
#include <cmath>
#include <algorithm>
namespace terraforest {
// Velocity policy and bounded stair queries, called by the scene's physics tick.
class NativePlayerMovement : public godot::RefCounted {
    GDCLASS(NativePlayerMovement,godot::RefCounted)
    godot::Ref<godot::KinematicCollision3D> step_collision_;
    uint64_t step_frame_=0;
    godot::ObjectID step_body_;
    godot::Ref<godot::PhysicsRayQueryParameters3D> step_support_;
    godot::Ref<godot::PhysicsRayQueryParameters3D> ladder_probe_;
    godot::ObjectID ladder_collection_;
    double ladder_detach_=0;
    double step_radius_=.34;
    godot::ObjectID stance_body_,stance_collider_;
    godot::Ref<godot::CapsuleShape3D> standing_shape_;
    godot::Ref<godot::PhysicsShapeQueryParameters3D> stance_query_;
    godot::Vector3 standing_center_;
    double standing_height_=1.8;
    bool crouched_=false;
    int64_t simulation_tick_=-1;
    bool restored_floor_valid_=false,restored_floor_=false;
    bool prepared_=false,prepared_slide_=false;
    godot::ObjectID prepared_body_;
    uint64_t motion_frame() const;
    bool grounded(godot::CharacterBody3D *body) const {return restored_floor_valid_?restored_floor_:body->is_on_floor();}
    static bool valid(double delta,const godot::Vector3 &v) {
        return std::isfinite(delta)&&delta>0&&delta<=0.25&&v.is_finite();
    }
protected:
    static void _bind_methods();
public:
    bool is_crouched() const { return crouched_; }
    struct Motion {godot::Vector3 position,velocity;float yaw=0;uint32_t flags=0;};
    static bool decode_motion(const godot::PackedByteArray &bytes,Motion &motion);
    bool configure_body(godot::CharacterBody3D *body);
    // Physics policy stays here. Both offline and network drivers prepare the
    // same velocity, apply their collision-readiness fence, then integrate once.
    bool prepare_movement(godot::CharacterBody3D *body,godot::Vector3 direction,double delta,bool sprint,bool jump,double depth=0,double vertical=0);
    bool integrate_prepared(godot::CharacterBody3D *body,double delta);
    bool set_simulation_tick(int64_t tick);
    godot::PackedByteArray capture_motion(godot::CharacterBody3D *body) const;
    bool restore_motion(godot::CharacterBody3D *body,const godot::PackedByteArray &state);
    bool refresh_contacts(godot::CharacterBody3D *body);
    static godot::Dictionary motion_description();
    static godot::Dictionary inspect_motion(const godot::PackedByteArray &state);
    void set_step_radius(double radius){if(std::isfinite(radius)&&radius>=.1&&radius<=.75)step_radius_=radius;}
    void configure_ladders(godot::Node3D *collection);
    bool ladder_velocity(godot::CharacterBody3D *body,godot::Vector3 direction,double delta,bool jump);
    bool move_grounded(godot::CharacterBody3D *body,double delta);
    bool update_crouch(godot::CharacterBody3D *body,bool requested);
    godot::Vector3 swimming_velocity(godot::Vector3 direction,godot::Vector3 previous,double vertical,double depth,double delta,bool sprint) const {
        if(!valid(delta,direction)||!previous.is_finite()||!std::isfinite(vertical)||!std::isfinite(depth)||depth<=0)return {};
        direction.y=0;
        if(direction.length_squared()>1)direction.normalize();
        const double speed=sprint?4.5:3.0;
        vertical=std::clamp(vertical,-1.0,1.0);
        // Relax toward a bounded swim velocity. Passive buoyancy keeps the
        // chest sample just below the surface without bypassing collision.
        const double rise=vertical!=0?vertical*speed:std::clamp((depth-0.15)*2.0,-0.5,1.0);
        godot::Vector3 target(direction.x*speed,rise,direction.z*speed);
        if(target.length_squared()>speed*speed)target=target.normalized()*godot::real_t(speed);
        return previous.lerp(target,godot::real_t(1.0-std::exp(-8.0*delta)));
    }
    godot::Vector3 walking_velocity(godot::Vector3 direction,godot::Vector3 previous,double delta,bool sprint,bool grounded,bool jump,bool crouched=false) const {
        if(!valid(delta,direction)||!previous.is_finite())return {};
        direction.y=0;
        if(direction.length_squared()>1)direction.normalize();
        const double speed=crouched?2.6:(sprint?9.9:5.5);
        return {godot::real_t(direction.x*speed),godot::real_t(grounded?(jump&&!crouched?7.0:0.0):previous.y-20.0*delta),godot::real_t(direction.z*speed)};
    }
    godot::Vector3 flight_displacement(godot::Vector3 direction,double vertical,double delta,bool sprint) const {
        if(!valid(delta,direction)||!std::isfinite(vertical))return {};
        direction.y+=godot::real_t(vertical<-1?-1:(vertical>1?1:vertical));
        return direction.normalized()*godot::real_t((sprint?40.0:14.0)*delta);
    }
};
}
