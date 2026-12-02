#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/aabb.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <memory>
#include <map>
#include <array>
namespace terraforest {
class NativeBlockWorld;
class NativeRegionWorldArchive;
struct StructureExclusionCache;
class NativeStructureQueries : public godot::RefCounted {
    GDCLASS(NativeStructureQueries,godot::RefCounted)
    std::unique_ptr<StructureExclusionCache> exclusion;
    bool readiness_profiling=false;
    struct ReadinessFrame {uint64_t queries=0,blocks_ns=0,dispatch_ns=0,models_ns=0,model_calls=0;};
    struct ReadinessOwner {godot::String asset;uint64_t ns=0;std::array<uint64_t,8> counters{};};
    mutable ReadinessFrame readiness_frame;
    mutable std::map<uint64_t,ReadinessOwner> readiness_owners;
    bool profile_collision_readiness(NativeBlockWorld *,const godot::Array &,const godot::AABB &)const;
protected:
    static void _bind_methods();
public:
    NativeStructureQueries();
    ~NativeStructureQueries();
    void configure_archive(const godot::Ref<NativeRegionWorldArchive> &archive,const godot::PackedByteArray &checkpoint);
    void clear_exclusion_cache();
    godot::Dictionary exclusion_stats() const;
    void set_readiness_profiling(bool enabled);
    godot::Dictionary take_readiness_profile();
    godot::Array readiness_model_profile()const;
    godot::Dictionary nearby_models(const godot::Array &models,godot::Vector3 center,double radius,int limit) const;
    godot::Dictionary capture_models(NativeBlockWorld *blocks,const godot::Array &models,godot::Vector3i origin,godot::Vector3i size) const;
    bool is_collision_region_ready(NativeBlockWorld *blocks,const godot::Array &models,const godot::AABB &bounds) const;
    bool is_collision_region_ready_shared_frame(NativeBlockWorld *blocks,const godot::Array &models,const godot::AABB &bounds) const;
    bool is_collision_region_ready_reference(NativeBlockWorld *blocks,const godot::Array &models,const godot::AABB &bounds) const;
    godot::PackedByteArray overlap_mask(NativeBlockWorld *blocks,const godot::Array &models,const godot::TypedArray<godot::Transform3D> &transforms,const godot::AABB &bounds);
};
}
