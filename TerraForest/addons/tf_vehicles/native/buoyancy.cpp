// SPDX-License-Identifier: 0BSD
#include "buoyancy.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#include <cmath>
using namespace godot;
namespace terraforest {
namespace {
bool rigid_pose(const Transform3D &pose){
    if(!pose.is_finite())return false;
    for(int i=0;i<3;i++){
        if(std::abs(double(pose.basis.get_column(i).length_squared())-1)>.001)return false;
        for(int j=0;j<i;j++)if(std::abs(double(pose.basis.get_column(i).dot(pose.basis.get_column(j))))>.001)return false;
    }
    return pose.basis.determinant()>0;
}
bool finite_between(double value,double low,double high){return std::isfinite(value)&&value>=low&&value<=high;}
}
void NativeVehicleBuoyancy::_bind_methods(){
    ClassDB::bind_method(D_METHOD("configure","probes","mass","draft","gravity","lift","drag","angular_drag"),
        &NativeVehicleBuoyancy::configure,DEFVAL(9.8),DEFVAL(1.5),DEFVAL(2.0),DEFVAL(1.0));
    ClassDB::bind_method(D_METHOD("sample_points","pose"),&NativeVehicleBuoyancy::sample_points);
    ClassDB::bind_method(D_METHOD("solve","pose","linear_velocity","angular_velocity","depths"),&NativeVehicleBuoyancy::solve);
}
bool NativeVehicleBuoyancy::configure(const PackedVector3Array &probes,double mass,double draft,double gravity,double lift,double drag,double angular_drag){
    if(probes.is_empty()||probes.size()>16||!finite_between(mass,1,100000)||!finite_between(draft,.01,8)
        ||!finite_between(gravity,.01,100)||!finite_between(lift,1,4)||!finite_between(drag,0,20)||!finite_between(angular_drag,0,20))return false;
    double radius=0;
    for(int i=0;i<probes.size();i++){
        const auto point=probes[i];
        if(!point.is_finite()||point.length_squared()>32*32)return false;
        radius+=point.length_squared();
    }
    probes_=probes;mass_=mass;draft_=draft;gravity_=gravity;lift_=lift;drag_=drag;angular_drag_=angular_drag;
    radius_squared_=std::max(radius/probes.size(),.01);return true;
}
PackedVector3Array NativeVehicleBuoyancy::sample_points(const Transform3D &pose) const {
    PackedVector3Array output;
    if(probes_.is_empty()||!rigid_pose(pose))return output;
    output.resize(probes_.size());auto *points=output.ptrw();
    for(int i=0;i<probes_.size();i++)points[i]=pose.xform(probes_[i]);
    return output;
}
PackedVector3Array NativeVehicleBuoyancy::solve(const Transform3D &pose,const Vector3 &linear,const Vector3 &angular,const PackedFloat64Array &depths) const {
    PackedVector3Array output;
    if(probes_.is_empty()||depths.size()!=probes_.size()||!rigid_pose(pose)||!linear.is_finite()||!angular.is_finite()
        ||linear.length_squared()>200*200||angular.length_squared()>64*64)return output;
    // Validate the whole water observation before evaluating any force.
    for(int i=0;i<depths.size();i++)if(!finite_between(depths[i],0,256))return output;
    Vector3 force,torque;double fraction_sum=0;
    const double point_mass=mass_/probes_.size();
    for(int i=0;i<probes_.size();i++){
        const double fraction=std::clamp(depths[i]/draft_,0.0,1.0);fraction_sum+=fraction;
        if(fraction==0)continue;
        const Vector3 offset=pose.basis.xform(probes_[i]);
        const Vector3 velocity=linear+angular.cross(offset);
        const Vector3 applied=Vector3(0,real_t(point_mass*gravity_*lift_*fraction),0)-velocity*real_t(point_mass*drag_*fraction);
        force+=applied;torque+=offset.cross(applied);
    }
    torque-=angular*real_t(mass_*angular_drag_*radius_squared_*fraction_sum/probes_.size());
    if(!force.is_finite()||!torque.is_finite())return output;
    output.resize(2);auto *vectors=output.ptrw();vectors[0]=force;vectors[1]=torque;
    return output;
}
}
