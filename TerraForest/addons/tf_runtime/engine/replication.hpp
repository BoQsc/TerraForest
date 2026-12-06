// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <array>
#include <deque>
#include <map>
namespace terraforest {
// Data-only session framing and fair bounded output. No socket, timer, scene
// scan, gameplay schema or recurring work is created by this object.
class NativeReplication : public godot::RefCounted {
    GDCLASS(NativeReplication,godot::RefCounted)
    struct Packet {godot::PackedByteArray bytes;int64_t key=0;};
    struct Peer {
        std::array<std::deque<Packet>,4> lanes;
        int64_t bytes=0;
        double tokens=12288.;
        int lane_cursor=0;
        uint64_t updated=0;
    };
    std::map<int64_t,Peer> peers_;
    int64_t capacity_=16,bytes_=0,peak_=0,last_peer_=0;
    int64_t coalesced_=0,rejected_=0,drained_=0;
    double global_tokens_=24576.;
    double peer_burst_=12288.,global_burst_=24576.;
    bool custom_burst_=false;
    int64_t bandwidth_=128*1024;
    uint64_t global_updated_=0;
    bool configured_=false;
protected:
    static void _bind_methods();
public:
    enum {VERSION=2,HEADER=32,MOTION_BYTES=1200,MAX_FRAME_BYTES=4224,
        MAX_QUEUED_BYTES=4*1024*1024,MAX_PEER_BYTES=128*1024,BANDWIDTH=128*1024};
    enum Lane {CONTROL=0,INPUT=1,MOTION=2,BULK=3};
    enum Kind {SESSION=1,INTENT=2,STATE=3,DOMAIN=4};
    bool configure(int64_t peer_capacity=16,int64_t bytes_per_second=BANDWIDTH);
    // Explicit bootstrap profile, frozen before the first peer is queued.
    // Defaults, lane reservations and queue limits remain unchanged.
    bool configure_credit_window(int64_t peer_bytes,int64_t global_bytes);
    godot::PackedByteArray frame(int64_t kind,int64_t lane,int64_t domain,int64_t epoch,int64_t sequence,const godot::PackedByteArray &body) const;
    godot::Dictionary unframe(const godot::PackedByteArray &bytes) const;
    bool enqueue(int64_t peer,int64_t lane,const godot::PackedByteArray &bytes,int64_t coalesce_key=0);
    godot::Array drain(int64_t now_usec,int64_t max_packets=32);
    void remove_peer(int64_t peer);
    void clear();
    godot::Dictionary stats() const;
};
}
