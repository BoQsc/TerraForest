// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <deque>
#include <map>
#include <mutex>
#include <vector>

namespace terraforest {
// Committed public owner products only. No scene traversal, paths, clock,
// transport, private state discovery or mutation of the component owners.
// Call publish only after the actual owner's coherent publication succeeds.
class NativeSessionJournal : public godot::RefCounted {
    GDCLASS(NativeSessionJournal,godot::RefCounted)
    using Bytes=godot::PackedByteArray;
    struct Change {godot::String key,codec;int64_t version=0,expected=0,revision=0;bool removed=false;Bytes payload;};
    struct Commit {int64_t sequence=0,bytes=0;std::vector<Change> changes;};
    struct Head {godot::String codec;int64_t version=0,revision=0;};
    mutable std::mutex mutex_;
    Bytes world_;
    int64_t epoch_=0,sequence_=0,floor_=0,bytes_=0;
    std::deque<Commit> history_;
    std::map<godot::String,Head> heads_;
    static bool valid_name(const godot::String &value,int maximum);
    static godot::Dictionary describe(const Change &change);
protected:
    static void _bind_methods();
public:
    enum {MAX_KEYS=16384,MAX_CHANGES=64,MAX_COMMITS=256,MAX_PAYLOAD=1024*1024,
          MAX_COMMIT_BYTES=4*1024*1024,MAX_HISTORY_BYTES=16*1024*1024,
          MAX_BATCH_BYTES=4*1024*1024,HEADER_BYTES=80,DIGEST_BYTES=32};
    bool configure(const Bytes &world,int64_t epoch);
    godot::Dictionary publish(const godot::Array &changes);
    godot::Dictionary state() const;
    godot::Dictionary encode_after(int64_t sequence,int64_t maximum_commits=16,int64_t maximum_bytes=MAX_BATCH_BYTES) const;
    godot::Dictionary decode_batch(const Bytes &bytes,int64_t expected_sequence) const;
    void close();
};
}
