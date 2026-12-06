// SPDX-License-Identifier: 0BSD
#pragma once
#include "session_journal.hpp"
#include "session_world.hpp"
#include <godot_cpp/classes/ref.hpp>
namespace terraforest {
// One sleeping worker owns this stream. Journal producers may publish on their
// normal owner thread. The receiver's final byte credit belongs to the actual
// applied scene/collider fence, not arrival of a valid network packet.
class NativeSessionCatchup : public godot::RefCounted {
    GDCLASS(NativeSessionCatchup,godot::RefCounted)
    using Bytes=godot::PackedByteArray;
    godot::Ref<NativeSessionJournal> journal_,decoder_;
    godot::Ref<NativeSessionWorld> wire_;
    Bytes nonce_,batch_,digest_,previous_digest_;
    godot::Dictionary pending_;
    godot::String error_;
    int64_t cursor_=0,through_=0,total_=0,sent_=0,acked_=0,received_=0,ack_due_=-1,previous_size_=0;
    bool configured_=false,sender_=false,begun_=false,opened_=false,ended_=false;
    bool previous_ack_=false;
    bool fail(const char *reason);
    bool next_batch();
protected: static void _bind_methods();
public:
    enum {WINDOW_BYTES=64*1024,BATCH_BYTES=64*1024,BATCH_MESSAGES=16};
    bool configure_sender(const godot::Ref<NativeSessionJournal> &journal,const Bytes &nonce,int64_t cursor);
    bool configure_receiver(const Bytes &world,int64_t epoch,const Bytes &nonce,int64_t cursor);
    bool receive(const Bytes &frame);
    godot::Array drain();
    godot::Dictionary pending() const;
    bool acknowledge_applied(int64_t through);
    godot::Dictionary state() const;
    void close();
};
}
