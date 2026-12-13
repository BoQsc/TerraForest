// SPDX-License-Identifier: 0BSD
#pragma once
#include "movement.hpp"
#include "../../tf_runtime/api/replication_records.hpp"
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <array>
#include <deque>
#include <map>
#include <set>
namespace terraforest {
class NativePlayerReplica : public godot::RefCounted {
    GDCLASS(NativePlayerReplica,godot::RefCounted)
    struct Input {uint32_t sequence=0,flags=0,view=0;godot::Vector3 direction;float yaw=0,pitch=0,vertical=0;};
    struct History {bool valid=false;uint32_t sequence=0;uint64_t tick=0,view=0;Input input;godot::PackedByteArray state;};
    struct Sample {uint32_t tick;godot::PackedByteArray state;float pitch;};
    struct Actor {
        uint32_t generation=0,revision=0,received_revision=0,server_tick=0,ack=0,missing=0;
        int mode=0;godot::ObjectID node,view_pivot,visual,pose;godot::Ref<NativePlayerMovement> motor;
        godot::Vector3 visual_scale=godot::Vector3(1,1,1);
        godot::Vector3 visual_offset;
        bool started=false,has_sequence=false,has_receipt=false,has_snapshot=false,retired=false,refresh_contacts=false;
        uint32_t next=0,head=0;uint64_t motor_tick=0,view=0;
        Input held;std::map<uint32_t,Input> pending;std::array<History,128> history;
        bool replaying=false;uint32_t replay_next=0;godot::PackedByteArray replay_state;
        std::deque<Sample> samples;godot::PackedByteArray record;float pitch=0;
    };
    std::map<uint64_t,Actor> actors_;
    std::set<uint64_t> dirty_;
    godot::Callable ready_,water_,spawn_,retire_;
    godot::ObjectID ladders_;
    bool configured_=false;
    bool needs_resync_=false;
    bool has_view_=false;uint32_t expected_view_=0;
    int64_t presentation_sample_=-1;
    bool has_authority_tick_=false;uint32_t authority_tick_=0;
    uint64_t rejected_=0,steps_=0,replays_=0,missing_=0,peak_pending_=0;
    uint64_t corrections_=0;double largest_correction_=0;
    static bool decode_input(const godot::PackedByteArray &bytes,Input &input,int offset=0);
    static godot::PackedByteArray encode_input(const Input &input);
    bool ready(godot::CharacterBody3D *body,double delta) const;
    godot::Dictionary place_on_support(godot::CharacterBody3D *body,godot::Vector3 origin,bool returning);
    bool step(Actor &actor,const Input &input,uint64_t tick,uint64_t view);
    static void cache_presentation(Actor &actor,godot::Node3D *root);
    static void present_pose(Actor &actor,double pitch,bool crouched,godot::Vector3 velocity,bool grounded);
    void correct_visual(Actor &actor,godot::Vector3 before,godot::Vector3 after);
    void record(uint64_t id,Actor &actor);
    bool restore_replay(Actor &actor,int budget);
    bool reconcile(Actor &actor,const uint8_t *record);
    static bool valid_records(const godot::PackedByteArray &bytes);
    bool existing_remote(const uint8_t *record) const;
protected:static void _bind_methods();
public:
    bool resynchronization_required() const { return needs_resync_; }
    enum Mode {AUTHORITY=0,PREDICTED=1,REMOTE=2};
    enum Flags {SPRINT=1,JUMP=2,CROUCH=4};
    enum {INPUT_BYTES=32,HISTORY=128,PENDING=64,REPLAY_STEPS=8,RECORD_BYTES=104,BODY_LAYER=1<<19,WORLD_MASK=7};
    bool configure(const godot::Callable &ready,const godot::Callable &water,godot::Node3D *ladders=nullptr);
    bool configure_presentation(const godot::Callable &spawn,const godot::Callable &retire);
    godot::Dictionary prepare_spawn(godot::CharacterBody3D *body,godot::Vector3 origin);
    bool respawn_actor(int64_t entity,int64_t generation);
    bool attach(int64_t entity,int64_t generation,godot::Node3D *body,int64_t mode,const godot::Ref<NativePlayerMovement> &motor=godot::Ref<NativePlayerMovement>());
    bool detach(int64_t entity,int64_t generation);
    bool resume_input(int64_t entity,int64_t generation);
    bool reset_prediction(int64_t entity,int64_t generation);
    bool set_view(int64_t view);
    static godot::PackedByteArray make_input(int64_t sequence,godot::Vector3 direction,double yaw,double pitch,int64_t flags,double vertical=0,int64_t view=0);
    bool submit_input(int64_t entity,int64_t generation,const godot::PackedByteArray &packet);
    godot::PackedByteArray input_packet(int64_t entity) const;
    bool predict(int64_t entity,const godot::PackedByteArray &input,int64_t view);
    bool authority_tick(int64_t tick,int64_t view);
    void present(double server_tick);
    godot::Vector3 presentation_offset(int64_t entity,double delta);
    godot::Dictionary actor_state(int64_t entity) const;
    godot::Dictionary action_pose(int64_t entity,int64_t generation) const;
    godot::PackedVector3Array physical_positions() const;
    godot::Dictionary replication_description() const;
    godot::PackedByteArray drain_records();
    godot::PackedByteArray view_records(const godot::PackedByteArray &bytes,bool collision_ready) const;
    int64_t presentation_sample() const { return presentation_sample_; }
    bool apply_records(const godot::PackedByteArray &bytes);
    godot::Dictionary stats() const;
};
}
VARIANT_ENUM_CAST(terraforest::NativePlayerReplica::Mode);
VARIANT_ENUM_CAST(terraforest::NativePlayerReplica::Flags);
