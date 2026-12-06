// SPDX-License-Identifier: 0BSD
#pragma once
#include "entity_store.hpp"
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <array>
#include <map>
#include <set>
#include <vector>
namespace terraforest {
// Derived, interest-bounded public views. The original entity/container owners
// keep persistence and physics. A receiver creates no physical bodies.
class NativePickupReplica : public godot::RefCounted {
    GDCLASS(NativePickupReplica,godot::RefCounted)
    using Key=std::pair<int64_t,int64_t>;
    struct Sample {Key key;godot::Vector3 point,velocity;std::array<uint8_t,16> slot{};double distance=0;};
    struct Batch {godot::Ref<NativeEntityStore> store;godot::Ref<godot::RefCounted> stacks;uint64_t spatial=UINT64_MAX;int64_t revision=-1;std::vector<Sample> cache;};
    struct Entry {bool used=false;godot::PackedByteArray bytes;};
    std::map<int64_t,Batch> batches_;
    std::array<Entry,1024> entries_{};
    std::map<Key,int> live_;
    std::set<int> dirty_;
    godot::PackedVector3Array interest_;
    godot::Transform3D world_;
    bool configured_=false,authority_=false,interest_changed_=true,healthy_=true;
    uint64_t queries_=0,visited_=0,refreshes_=0,reused_=0;
    bool refresh();
    godot::PackedByteArray encode(int index,uint32_t generation,uint32_t revision,const Sample &,uint32_t flags) const;
    void remove_view(int index);
protected:static void _bind_methods();
public:
    enum {VERSION=1,RECORD_BYTES=80,MAX_VISIBLE=1024,MAX_BATCHES=128};
    bool configure(bool authority,const godot::Transform3D &world);
    bool bind_batch(int64_t batch,const godot::Ref<NativeEntityStore> &store,const godot::Ref<godot::RefCounted> &stacks);
    bool set_interest(const godot::PackedVector3Array &points);
    godot::Dictionary replication_description() const;
    godot::PackedByteArray replication_baseline() const;
    godot::PackedByteArray drain_records();
    bool apply_records(const godot::PackedByteArray &bytes);
    godot::Dictionary statistics() const;
};
}
