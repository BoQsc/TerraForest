// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <map>
#include <set>
#include <tuple>
#include <vector>
#include "../api/replication_records.hpp"
namespace terraforest {
class NativeReplicationRegistry : public godot::RefCounted {
    GDCLASS(NativeReplicationRegistry,godot::RefCounted)
    using Key=std::pair<int64_t,uint64_t>;
    using Cell=std::tuple<int,int,int>;
    struct Record {godot::PackedByteArray bytes;Cell cell;uint64_t age=0;};
    struct Family {godot::ObjectID owner;int bytes=0;godot::Dictionary description;godot::PackedByteArray pending;uint32_t received=0;bool has_received=false,owner_private=false;};
    struct Receipt {uint32_t generation=0,revision=0,flags=0;uint64_t sent=0;};
    struct Peer {godot::Vector3 position;double radius=128;std::map<Key,Receipt> seen;std::set<Key> visible;std::map<int64_t,uint64_t> private_interest;};
    std::map<int64_t,Family> families_;
    std::map<Key,Record> records_;
    std::map<Cell,std::set<Key>> cells_;
    std::map<int64_t,Peer> peers_;
    std::set<int64_t> used_;
    uint64_t clock_=0,candidates_=0,published_=0,rejected_=0;
    static Cell cell(godot::Vector3 p);
    bool publish(int64_t family,const godot::PackedByteArray &bytes);
protected:static void _bind_methods();
public:
    bool register_source(int64_t family,godot::Object *owner);
    bool unregister_source(int64_t family);
    bool refresh_sources();
    godot::Dictionary descriptions() const;
    bool set_interest(int64_t peer,godot::Vector3 position,double radius=128);
    bool set_private_interest(int64_t peer,int64_t family,int64_t entity);
    void remove_peer(int64_t peer);
    godot::PackedByteArray collect(int64_t peer,int64_t family,int64_t max_bytes=replication::MAX_PACKET);
    bool acknowledge(int64_t peer,int64_t family,const godot::PackedByteArray &receipt);
    bool receive(int64_t family,const godot::PackedByteArray &bytes,int64_t sequence);
    godot::PackedByteArray receipt(int64_t family,const godot::PackedByteArray &bytes) const;
    godot::Dictionary stats() const;
};
// Canonical small typed values for lightweight addons. This is the data owner,
// not a mirror of another component. The binary codec remains entirely native.
class NativeReplicatedValues : public godot::RefCounted {
    GDCLASS(NativeReplicatedValues,godot::RefCounted)
    struct Value {godot::PackedByteArray bytes;godot::Variant value;};
    std::map<uint64_t,Value> values_;
    std::set<uint64_t> dirty_;
protected:static void _bind_methods();
public:
    godot::Dictionary replication_description() const;
    bool set_value(int64_t entity,int64_t generation,godot::Vector3 position,const godot::Variant &value);
    bool erase_value(int64_t entity,int64_t generation);
    godot::Dictionary get_value(int64_t entity) const;
    godot::PackedByteArray drain_records();
    godot::PackedByteArray replication_baseline() const;
    bool apply_records(const godot::PackedByteArray &bytes);
    godot::PackedByteArray capture_storage_snapshot() const;
    bool validate_storage_snapshot(const godot::PackedByteArray &bytes) const;
    bool restore_storage_snapshot(const godot::PackedByteArray &bytes);
};
}
