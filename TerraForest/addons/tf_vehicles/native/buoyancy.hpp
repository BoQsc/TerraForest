// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
namespace terraforest {
// Immutable per-hull configuration; water observation and body integration are
// external owners. No scene, game world, provider callback or per-tick state.
class NativeVehicleBuoyancy : public godot::RefCounted {
    GDCLASS(NativeVehicleBuoyancy,godot::RefCounted)
    godot::PackedVector3Array probes_;
    double mass_=0,draft_=0,gravity_=0,lift_=0,drag_=0,angular_drag_=0,radius_squared_=0;
protected:
    static void _bind_methods();
public:
    bool configure(const godot::PackedVector3Array &probes,double mass,double draft,
        double gravity=9.8,double lift=1.5,double drag=2,double angular_drag=1);
    godot::PackedVector3Array sample_points(const godot::Transform3D &pose) const;
    // Two vectors on success: world force and torque about pose.origin. Empty
    // means unavailable input, never a partially evaluated hull. Depth is water
    // height above each probe (zero is dry), obtained from one coherent query.
    godot::PackedVector3Array solve(const godot::Transform3D &pose,
        const godot::Vector3 &linear_velocity,const godot::Vector3 &angular_velocity,
        const godot::PackedFloat64Array &depths) const;
};
}
