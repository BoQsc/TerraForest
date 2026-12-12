// SPDX-License-Identifier: 0BSD
#pragma once
#include "session_world.hpp"
#include <godot_cpp/classes/ref.hpp>
#include <deque>

namespace terraforest {
// Transport-independent bootstrap state. A single I/O worker owns every call;
// no scene, socket, filesystem path from a peer, clock or recurring work here.
class NativeSessionTransfer : public godot::RefCounted {
    GDCLASS(NativeSessionTransfer,godot::RefCounted)
    using Bytes=godot::PackedByteArray;
    struct Member {Bytes digest;int64_t size;};
    // A request owns one wire credit. Only uninterrupted whole products can
    // share it. The first digest identifies the request, never a new CAS key.
    struct Product {
        Bytes digest;
        int64_t start=0,sent=0,acked=0,size=0;
        bool ended=false;
        std::vector<Member> members;
        Bytes tail;
    };
    godot::Ref<NativeSessionWorld> owner_;
    Bytes nonce_,manifest_,identity_,current_;
    godot::Dictionary offer_;
    godot::String directory_,error_;
    std::map<godot::String,Product> products_;
    std::set<godot::String> scheduled_;
    std::deque<godot::String> order_,requests_,history_order_;
    std::map<godot::String,int64_t> acknowledgements_,completions_,history_;
    int64_t manifest_size_=0,manifest_sent_=0,manifest_acked_=0,budget_=0,inflight_=0,received_=0,sent_=0,verified_=0;
    bool configured_=false,sender_=false,background_=false;
    bool cache_detached_=false,small_records_=false;
    bool scan_pending_=false;
    int64_t grouped_frames_=0,grouped_records_=0,known_absent_=0;
    int64_t frame_window_=0,wire_window_=0;
    int64_t pending_frames() const;
    bool fail(const godot::String &reason);
    bool fill_window();
    bool publish_small(const Product &product,const Bytes &body);
    bool admit_small(Product &product,const Bytes &tail);
    void remember(const godot::String &key,int64_t bytes);
protected:
    static void _bind_methods();
public:
    enum {WINDOW_BYTES=256*1024,RECORD_WINDOW=64,BATCH_BYTES=64*1024,BATCH_MESSAGES=16};
    bool configure_sender(const godot::Ref<NativeSessionWorld> &source,const Bytes &nonce);
    bool select_regional(const Bytes &identity);
    bool configure_receiver(const godot::String &cache_directory,const godot::Dictionary &offer,const Bytes &nonce,int64_t cache_budget);
    bool configure_input_window(int64_t maximum_jobs,int64_t maximum_bytes);
    godot::Dictionary offer() const;
    bool receive(const Bytes &message);
    godot::Array drain();
    bool request_background();
    godot::Ref<NativeSessionWorld> cache() const;
    godot::Ref<NativeSessionWorld> handoff_cache();
    godot::Dictionary state() const;
    void close();
};
}
