// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
namespace terraforest {
// Paired canonical world products. Validation/reservation precedes the field
// write; quantities install on the same owner-thread call before view release.
class NativeWorldReplay : public godot::RefCounted {
    GDCLASS(NativeWorldReplay,godot::RefCounted)
    godot::Ref<godot::RefCounted> terrain_,water_,archive_;
protected: static void _bind_methods();
public:
    enum {VERSION=1};
    bool configure(const godot::Ref<godot::RefCounted> &terrain,const godot::Ref<godot::RefCounted> &water,const godot::Ref<godot::RefCounted> &archive);
    godot::PackedByteArray pack(const godot::PackedByteArray &terrain,const godot::PackedByteArray &water) const;
    godot::Dictionary inspect(const godot::PackedByteArray &product) const;
    godot::Dictionary apply(const godot::PackedByteArray &product);
    void close();
};
}
