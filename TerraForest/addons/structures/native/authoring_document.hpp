// SPDX-License-Identifier: 0BSD
#pragma once
#include "block_prefab.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <vector>

namespace terraforest {
class NativeBlockWorld;
// Detached native prefab storage, with one bounded journal of compound deltas.
// Resources returned to clients are copies. UI worlds are derived projections.
class NativeAuthoringDocument : public RefCounted {
    GDCLASS(NativeAuthoringDocument,RefCounted)
    static constexpr int STATE_LIMIT=1024*1024,HISTORY_LIMIT=2*1024*1024,STEPS=128;
    struct Entry {std::vector<uint8_t> bytes;};
    Ref<NativeBlockPrefab> asset_,pending_;
    Dictionary source_,pending_source_;
    PackedByteArray blocks_,pending_blocks_;
    std::vector<Entry> history_;
    int cursor_=0;
    uint64_t revision_=0,pending_revision_=0;
    AABB selection_;
    PackedInt32Array selected_models_;
    static Dictionary description(const Ref<NativeBlockPrefab> &asset,const Dictionary &source);
    static PackedByteArray encode(const Ref<NativeBlockPrefab> &asset,const Dictionary &source,bool validate=true);
    static bool decode(const PackedByteArray &bytes,Ref<NativeBlockPrefab> &asset,Dictionary &source);
    static bool block_snapshot(const Ref<NativeBlockPrefab> &asset,PackedByteArray &out);
    static bool dependencies(const Ref<NativeBlockPrefab> &asset,const Dictionary &source);
    static Ref<NativeBlockPrefab> rebuild(const Ref<NativeBlockPrefab> &base,const PackedInt32Array &cells,const Array &models,AABB envelope);
    Dictionary result(bool ok,const String &reason=String(),bool changed=false) const;
    Dictionary replay(bool backwards,int64_t expected_revision);
    Dictionary publish(const Ref<NativeBlockPrefab> &candidate,const PackedByteArray &delta,bool remember,const Dictionary &next_source);
    uint64_t history_bytes() const;
protected:
    static void _bind_methods();
public:
    NativeAuthoringDocument();
    Dictionary stage_open(const Ref<NativeBlockPrefab> &asset,const Dictionary &source);
    Dictionary commit_open();
    bool cancel_open();
    Dictionary open_source(const Ref<NativeBlockPrefab> &asset,const Dictionary &source);
    Ref<NativeBlockPrefab> capture_asset() const;
    PackedByteArray capture_state() const;
    bool validate_state(const PackedByteArray &bytes) const;
    bool restore_state(const PackedByteArray &bytes);
    PackedByteArray capture_blocks() const {return blocks_;}
    Dictionary source_identity() const {return source_.duplicate(true);}
    int64_t revision() const {return int64_t(revision_);}
    Dictionary apply(const PackedInt32Array &cells,const Array &model_edits,int64_t expected_revision=-1,const Dictionary &definitions=Dictionary());
    Dictionary select(AABB cells,const PackedInt32Array &models);
    Dictionary selection() const;
    Dictionary transform_selection(Vector3i offset,int turns,bool duplicate,bool erase,int64_t expected_revision=-1);
    Dictionary undo(int64_t expected_revision=-1) {return replay(true,expected_revision);}
    Dictionary redo(int64_t expected_revision=-1) {return replay(false,expected_revision);}
    Dictionary model_buffers() const;
    Dictionary pick_model(Vector3 from,Vector3 to) const;
    Dictionary stats() const;
};
}
