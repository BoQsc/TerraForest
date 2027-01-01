// SPDX-License-Identifier: 0BSD
// Optical arm linkage for the local Survivor. Strokes, contacts and clocks
// belong to the shared presentation scripts. No persistent scene pointers.
#include <godot_cpp/classes/mesh_instance3d.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#include <cmath>

namespace terraforest {
using namespace godot;

class NativeSurvivorArms : public RefCounted {
    GDCLASS(NativeSurvivorArms, RefCounted)

    const StringName turn{"joint_turn"}, end{"joint_end"};
    static Vector4 uniform(const Quaternion &q) { return {q.x,q.y,q.z,q.w}; }

    static Basis frame(const Vector3 &v) {
        const Vector3 y=v.normalized();
        Vector3 x=Vector3(1,0,0).slide(y).normalized();
        if (x.length_squared()<.5f) x=Vector3(0,0,1).slide(y).normalized();
        return Basis(x,y,x.cross(y));
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("fit","eye","top","hand","pole","dimensions",
            "sleeve","forearm","palm"),&NativeSurvivorArms::fit);
        ClassDB::bind_method(D_METHOD("slide","eye","right","left","hand","offset","axis",
            "socket","settings","parts"),&NativeSurvivorArms::slide);
    }

    const StringName upper_r{"UpperArmR"}, fore_r{"ForearmR"}, hand_r{"HandR"};
    const StringName upper_l{"UpperArmL"}, fore_l{"ForearmL"}, hand_l{"HandL"};

    static real_t shortfall(Vector3 v, real_t reach) {
        return -v.z-std::sqrt(std::max(real_t(0),reach*reach-v.x*v.x-v.y*v.y));
    }

public:
    // ButtGrip.fit_pair for the rolling grip. Move both palms along the
    // view axis by the smallest common reach correction, then roll the
    // lower hand about the shaft within its own reach sphere.
    void slide(Transform3D eye, Vector3 right, Vector3 left, Transform3D hand,
               Transform3D offset, Vector3 axis, Vector3 socket, Vector4 settings,
               const Dictionary &parts) {
        const real_t a=settings.x,b=settings.y,reach=a+b-.003f;
        const Vector3 lead=Vector3(.66f+settings.z*1.27f,-1,.04f)-hand.basis.get_column(1)*.56f;
        Transform3D other=hand*offset;
        const real_t dz=std::max(real_t(0),std::max(shortfall(hand.origin-right,reach),
                                                     shortfall(other.origin-left,reach)));
        hand.origin.z+=dz;
        other.origin.z+=dz;
        const Vector3 radius=other.basis.xform(socket);
        const Vector3 pivot=other.origin+radius;
        const Vector3 arm=pivot-left;
        Basis turn_axis(axis,settings.w);
        if ((arm-turn_axis.xform(radius)).length_squared()>reach*reach) {
            const Vector3 out=radius.slide(axis),centre=arm.slide(axis);
            const real_t scale=2*out.length()*centre.length();
            if (scale<.000001f) turn_axis=Basis();
            else {
                const real_t bound=(arm.length_squared()+radius.length_squared()-reach*reach
                                   -2*arm.dot(axis)*radius.dot(axis))/scale;
                const real_t arc=std::acos(std::clamp(bound,real_t(-1),real_t(1)));
                const real_t mid=out.signed_angle_to(centre,axis);
                turn_axis=Basis(axis,std::clamp(settings.w,mid-arc,mid+arc));
            }
        }
        other.basis=turn_axis*other.basis;
        other.origin=pivot-other.basis.xform(socket);
        const Vector3 pole=Vector3(.18f,-.46f,0)-other.basis.get_column(1);
        fit(eye,right,hand,lead,Vector3(a,b,1),Object::cast_to<MeshInstance3D>(parts[upper_r]),Object::cast_to<MeshInstance3D>(parts[fore_r]),Object::cast_to<MeshInstance3D>(parts[hand_r]));
        fit(eye,left,other,pole,Vector3(a,b,-1),Object::cast_to<MeshInstance3D>(parts[upper_l]),Object::cast_to<MeshInstance3D>(parts[fore_l]),Object::cast_to<MeshInstance3D>(parts[hand_l]));
    }

    // Same construction as mannequin.hinge and _fit_arm. Work entirely
    // in the optical frame, before the common camera rotation cancels
    // out of the joint quaternions. dimensions = upper, forearm, side.
    void fit(Transform3D eye, Vector3 top, Transform3D hand, Vector3 pole,
             Vector3 dimensions, MeshInstance3D *sleeve, Node3D *forearm, MeshInstance3D *palm) {
        if (!sleeve || !forearm || !palm) return;
        const real_t a=dimensions.x,b=dimensions.y,s=dimensions.z;
        if (a<=0 || b<=0 || std::abs(s)!=1) return;
        const Vector3 line=(hand.origin-top).limit_length(a+b-.001f);
        hand.origin=top+line;
        const real_t d=std::clamp(line.length(),std::abs(a-b)+.0001f,a+b-.0001f);
        const Vector3 axis=line.normalized();
        Vector3 side=pole.slide(axis).normalized();
        if (side.length_squared()<.2f) side=Vector3(1,0,0).slide(axis).normalized();
        const real_t along=(d*d+a*a-b*b)/(2*d);
        const Vector3 elbow=top+axis*along+side*std::sqrt(std::max(real_t(0),a*a-along*along));
        const Basis upper=frame(elbow-top);
        const Basis lower=frame(hand.origin-elbow);
        sleeve->set_transform(eye*Transform3D(upper,top));
        forearm->set_transform(eye*Transform3D(lower,elbow));
        palm->set_transform(eye*hand);
        const Vector3 up(0,1,0);
        const Basis shoulder=upper.transposed()*Basis(Vector3(0,0,s),Vector3(s,0,0),up);
        const Quaternion cuff=shoulder.get_rotation_quaternion();
        const Basis inverse=hand.basis.transposed();
        const Vector3 wrist=inverse.xform(lower.get_column(1));
        const Quaternion fore(up,wrist);
        sleeve->set_instance_shader_parameter(turn,uniform(cuff));
        sleeve->set_instance_shader_parameter(end,uniform(Quaternion(shoulder.get_column(1),up)*cuff));
        palm->set_instance_shader_parameter(turn,uniform(fore));
        palm->set_instance_shader_parameter(end,uniform(Quaternion(wrist,inverse.xform(upper.get_column(1)))*fore));
    }
};

void register_survivor_arms() { GDREGISTER_CLASS(NativeSurvivorArms); }
}
