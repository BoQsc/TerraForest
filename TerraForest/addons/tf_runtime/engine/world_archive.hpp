#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
namespace terraforest {
class NativeWorldArchive : public godot::RefCounted {
    GDCLASS(NativeWorldArchive,godot::RefCounted)
    void *lease_ = nullptr;
    godot::String leased_path_;
    bool readonly_=false;
    bool generation_open_=false;
    godot::PackedByteArray generation_bytes_,generation_identity_;
    godot::PackedByteArray overlay_bytes_;
protected:
    static void _bind_methods();
public:
    // The legacy world already occupies128 sections including terrain. Reserve
    // bounded addon-table space without changing any archive byte-size limit.
    enum { MAX_SECTIONS = 4096 };
    godot::PackedStringArray process_arguments() const;
    ~NativeWorldArchive();
    bool acquire(const godot::String &absolute_path,bool readonly=false);
    // Explicit immutable generation; the legacy acquire/lease contract is unchanged.
    bool acquire_view(const godot::String &absolute_path,const godot::PackedByteArray &expected=godot::PackedByteArray());
    bool acquire_source(const godot::Ref<NativeWorldArchive> &owner,const godot::PackedByteArray &expected=godot::PackedByteArray());
    // Trusted local regression/editor fork. Initial root shares immutable COW
    // memory with a verified base; only real new saves publish to the owned path.
    bool acquire_overlay(const godot::String &absolute_path,const godot::Ref<NativeWorldArchive> &base);
    bool has_snapshot(const godot::String &absolute_path) const;
    godot::PackedByteArray checkpoint_identity() const;
    void release();
    bool validate_sections(const godot::Dictionary &sections) const;
    godot::PackedByteArray encode(const godot::Dictionary &sections) const;
    godot::Dictionary decode(const godot::PackedByteArray &bytes) const;
    godot::PackedByteArray read(const godot::String &absolute_path) const;
    int64_t publish(const godot::String &absolute_path, const godot::PackedByteArray &bytes) const;
};
}
