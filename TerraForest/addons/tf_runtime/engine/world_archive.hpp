#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
namespace terraforest {
class NativeWorldArchive : public godot::RefCounted {
    GDCLASS(NativeWorldArchive,godot::RefCounted)
    void *lease_ = nullptr;
    godot::String leased_path_;
    bool readonly_=false;
protected:
    static void _bind_methods();
public:
    // The legacy world already occupies128 sections including terrain. Reserve
    // bounded addon-table space without changing any archive byte-size limit.
    enum { MAX_SECTIONS = 4096 };
    godot::PackedStringArray process_arguments() const;
    ~NativeWorldArchive();
    bool acquire(const godot::String &absolute_path,bool readonly=false);
    void release();
    bool validate_sections(const godot::Dictionary &sections) const;
    godot::PackedByteArray encode(const godot::Dictionary &sections) const;
    godot::Dictionary decode(const godot::PackedByteArray &bytes) const;
    godot::PackedByteArray read(const godot::String &absolute_path) const;
    int64_t publish(const godot::String &absolute_path, const godot::PackedByteArray &bytes) const;
};
}
