// SPDX-License-Identifier: 0BSD
#pragma once
#include "inventory.hpp"
#include "reward_inbox.hpp"
#include "progression.hpp"
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/string.hpp>
#include <map>
#include <unordered_map>
namespace terraforest {
// Durable world-local identities. Connection principals and secrets are never
// persisted. Existing native owners remain the sole gameplay-state owners.
class NativeSessionPlayers : public godot::RefCounted {
    GDCLASS(NativeSessionPlayers,godot::RefCounted)
    struct Profile {
        bool host=false;
        godot::PackedByteArray verifier,extra;
        godot::Ref<NativePlayerInventory> inventory;
        godot::Ref<NativeRewardInbox> rewards;
        godot::Ref<NativePlayerProgression> progression;
        std::map<godot::String,godot::Ref<godot::RefCounted>> components;
    };
    std::map<uint64_t,Profile> profiles_;
    std::unordered_map<int64_t,uint64_t> actors_;
    godot::PackedByteArray world_,starter_;
    godot::Ref<NativePlayerInventory> schema_,host_inventory_;
    godot::Ref<NativeRewardInbox> host_rewards_;
    godot::Ref<NativePlayerProgression> progression_,host_progression_;
    godot::Ref<godot::RefCounted> archive_;
    struct Component {godot::Callable create;godot::Ref<godot::RefCounted> host;};
    std::map<godot::String,Component> component_types_;
    uint64_t next_=2;
    Profile empty_profile() const;
    godot::Dictionary issue(int64_t actor,bool host);
    godot::PackedByteArray verifier(const godot::PackedByteArray &credential) const;
    bool decode(const godot::PackedByteArray &,std::map<uint64_t,Profile> &,uint64_t &) const;
    bool valid_extra(const godot::PackedByteArray &) const;
    godot::Ref<godot::RefCounted> create_component(const Component &) const;
    godot::PackedByteArray capture_extra(const Profile &) const;
    bool restore_components(Profile &) const;
protected:
    static void _bind_methods();
public:
    enum {VERSION=1,MAX_PROFILES=1024,MAX_ACTIVE=128,MAX_PRIVATE_BYTES=16384,MAX_SNAPSHOT_BYTES=24*1024*1024};
    godot::PackedByteArray world_identity() const{return world_;}
    bool configure(const godot::PackedByteArray &world,const godot::Ref<NativePlayerInventory> &schema,const godot::Ref<NativePlayerProgression> &progression,const godot::PackedByteArray &starter,const godot::Ref<godot::RefCounted> &archive);
    bool set_host_owners(const godot::Ref<NativePlayerInventory> &,const godot::Ref<NativeRewardInbox> &,const godot::Ref<NativePlayerProgression> &);
    bool bind_live_schema(const godot::Ref<NativePlayerInventory> &inventory);
    bool register_component(const godot::String &name,const godot::Callable &create,const godot::Ref<godot::RefCounted> &host);
    godot::Dictionary create_profile(int64_t actor){return issue(actor,false);}
    godot::Dictionary bind_host(int64_t actor);
    godot::Dictionary authenticate(int64_t actor,const godot::PackedByteArray &credential);
    bool release(int64_t actor);
    int64_t profile_for(int64_t actor) const;
    godot::Dictionary owners(int64_t actor) const;
    godot::PackedByteArray private_record(int64_t actor) const;
    bool set_private_record(int64_t actor,const godot::PackedByteArray &data);
    godot::PackedByteArray capture_storage_snapshot() const;
    bool validate_snapshot(const godot::PackedByteArray &) const;
    bool restore_storage_snapshot(const godot::PackedByteArray &);
    godot::Dictionary statistics() const;
};
// One private family backed by the actual inventory codec and owners. There is
// no secondary slot model, item allowlist or per-player replication family.
class NativeSessionInventory : public godot::RefCounted {
    GDCLASS(NativeSessionInventory,godot::RefCounted)
    struct Owner {godot::Ref<NativePlayerInventory> inventory;int64_t published=-1;};
    std::map<uint64_t,Owner> owners_;
    godot::Ref<NativePlayerInventory> receiver_;
    godot::PackedByteArray header_;
    uint64_t expected_=0;
    uint32_t received_=0;
    bool has_received_=false;
    godot::PackedByteArray record(uint64_t,const godot::Ref<NativePlayerInventory> &) const;
protected:static void _bind_methods();
public:
    enum {VERSION=1,RECORD_BYTES=544};
    bool bind_owner(int64_t profile,const godot::Ref<NativePlayerInventory> &inventory);
    bool unbind_owner(int64_t profile);
    bool bind_receiver(int64_t profile,const godot::Ref<NativePlayerInventory> &inventory);
    godot::Dictionary replication_description() const;
    godot::PackedByteArray replication_baseline() const;
    godot::PackedByteArray drain_records();
    bool apply_records(const godot::PackedByteArray &bytes);
};
}
