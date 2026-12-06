// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <map>
#include "../api/replication_records.hpp"
namespace terraforest {
// Small canonical state owners retain their own codec and mutation rules. This
// adapter adds private routing, bounded envelopes and revision correspondence.
class NativeSnapshotReplica : public godot::RefCounted {
    GDCLASS(NativeSnapshotReplica,godot::RefCounted)
    struct Owner {
        godot::Ref<godot::RefCounted> value;
        godot::PackedByteArray snapshot,encoded;
        int64_t revision=-1;
        uint32_t generation=0,publication=0;
    };
    godot::Ref<godot::RefCounted> schema_,receiver_;
    godot::StringName revision_method_="snapshot";
    std::map<uint64_t,Owner> owners_;
    uint64_t expected_=0,next_generation_=1;
    uint32_t received_generation_=0,received_publication_=0;
    int64_t authority_revision_=-1,local_revision_=-1;
    bool capture(const godot::Ref<godot::RefCounted> &,godot::PackedByteArray &,int64_t &,bool check_fit=true) const;
    godot::PackedByteArray collect(bool all);
protected: static void _bind_methods();
public:
    enum {VERSION=2,MAX_OWNERS=128,RECORD_BYTES=replication::HEADER+replication::MAX_BODY,MAX_INLINE_BYTES=replication::MAX_BODY-16,MAX_SNAPSHOT_BYTES=16*1024};
    bool configure(const godot::Ref<godot::RefCounted> &schema,const godot::StringName &revision_method="snapshot");
    bool bind_owner(int64_t entity,const godot::Ref<godot::RefCounted> &owner);
    bool unbind_owner(int64_t entity);
    bool bind_receiver(int64_t entity,const godot::Ref<godot::RefCounted> &owner);
    godot::Dictionary replication_description() const;
    godot::PackedByteArray replication_baseline(){return collect(true);}
    godot::PackedByteArray drain_records(){return collect(false);}
    bool apply_records(const godot::PackedByteArray &bytes);
    int64_t authority_revision(int64_t expected_local_revision) const;
};
}
