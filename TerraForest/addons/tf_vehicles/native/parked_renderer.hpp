// SPDX-License-Identifier: 0BSD
#pragma once
#include "fleet.hpp"
#include "vehicle_horizon.hpp"
#include <godot_cpp/classes/multi_mesh_instance3d.hpp>
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <vector>
#include <godot_cpp/classes/shape3d.hpp>
namespace terraforest {
class NativeParkedVehicleRenderer : public godot::Node3D {
 GDCLASS(NativeParkedVehicleRenderer,godot::Node3D)
 struct Part {uint64_t node;godot::Ref<godot::MultiMesh> mesh;godot::Transform3D local;godot::PackedFloat32Array buffer;};
 godot::Ref<NativeVehicleFleet> fleet_;
 std::vector<Part> parts_;
 int capacity_=0;
 godot::String kind_=NativeVehicleStorage::default_kind();
 godot::Ref<godot::Shape3D> collision_shape_;
 godot::Transform3D collision_local_;
 std::vector<godot::RID> bodies_;
 std::vector<godot::Transform3D> body_poses_;
 std::vector<bool> body_enabled_;
 godot::PackedInt64Array visible_ids_;
 NativeVehicleHorizon *horizon_=nullptr;
 void hide_all();
 void sync_horizon(const godot::PackedInt64Array &excluded);
protected: static void _bind_methods();
 void _notification(int what);
public:
 godot::PackedByteArray definition_identity() const;
 static godot::PackedByteArray collision_identity(const godot::String &kind,const godot::Ref<godot::Shape3D> &shape,const godot::Transform3D &local);
 ~NativeParkedVehicleRenderer();
 int64_t identity_for_body(godot::RID body) const;
 bool configure_collision_only(const godot::Ref<NativeVehicleFleet> &fleet,int capacity,const godot::String &kind,const godot::Ref<godot::Shape3D> &shape,const godot::Transform3D &local);
 bool configure_collision(const godot::Ref<godot::Shape3D> &shape,const godot::Transform3D &local);
 bool configure(const godot::Ref<NativeVehicleFleet> &fleet,const godot::Array &parts,int capacity,const godot::String &kind);
 bool enable_horizon(const godot::Array &parts);
 godot::Dictionary horizon_statistics() const;
 godot::Dictionary refresh(const godot::Vector3 &center,double radius,const godot::PackedInt64Array &excluded,int budget);
};
}
