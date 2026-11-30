// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
namespace terraforest {
class NativeWorldPublication : public godot::RefCounted {
    GDCLASS(NativeWorldPublication, godot::RefCounted)
protected:
    static void _bind_methods();
public:
    godot::Dictionary clone_world(const godot::String &absolute_root, const godot::String &source,
        const godot::String &destination, int64_t test_stop_after=-1, bool retire_source=false) const;
    godot::Dictionary recover_world(const godot::String &absolute_root, const godot::String &destination) const;
};
}
