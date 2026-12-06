// SPDX-License-Identifier: 0BSD
#include "session_catchup.hpp"
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
namespace terraforest {
using namespace godot;
namespace {
PackedByteArray sha(const PackedByteArray &bytes){Ref<HashingContext> hash;hash.instantiate();if(hash->start(HashingContext::HASH_SHA256)!=OK||hash->update(bytes)!=OK)return {};return hash->finish();}
}
void NativeSessionCatchup::_bind_methods(){
    BIND_CONSTANT(WINDOW_BYTES);BIND_CONSTANT(BATCH_BYTES);BIND_CONSTANT(BATCH_MESSAGES);
    ClassDB::bind_method(D_METHOD("configure_sender","journal","nonce","cursor"),&NativeSessionCatchup::configure_sender);
    ClassDB::bind_method(D_METHOD("configure_receiver","world","epoch","nonce","cursor"),&NativeSessionCatchup::configure_receiver);
    ClassDB::bind_method(D_METHOD("receive","frame"),&NativeSessionCatchup::receive);
    ClassDB::bind_method(D_METHOD("drain"),&NativeSessionCatchup::drain);
    ClassDB::bind_method(D_METHOD("pending"),&NativeSessionCatchup::pending);
    ClassDB::bind_method(D_METHOD("acknowledge_applied","through"),&NativeSessionCatchup::acknowledge_applied);
    ClassDB::bind_method(D_METHOD("state"),&NativeSessionCatchup::state);
    ClassDB::bind_method(D_METHOD("close"),&NativeSessionCatchup::close);
}
bool NativeSessionCatchup::fail(const char *reason){if(error_.is_empty())error_=reason;return false;}
bool NativeSessionCatchup::configure_sender(const Ref<NativeSessionJournal> &journal,const Bytes &nonce,int64_t cursor){
    if(configured_||journal.is_null()||cursor<0)return false;const Dictionary description=journal->state();
    if(!bool(description.get("configured",false))||cursor>int64_t(description["sequence"]))return false;
    wire_.instantiate();
    if(wire_->frame_message(NativeSessionWorld::RECORD_ACK,nonce,description["world"],0,{}).is_empty()){wire_.unref();return false;}
    journal_=journal;nonce_=nonce;cursor_=cursor;configured_=sender_=true;return true;
}
bool NativeSessionCatchup::configure_receiver(const Bytes &world,int64_t epoch,const Bytes &nonce,int64_t cursor){
    if(configured_||cursor<0)return false;wire_.instantiate();decoder_.instantiate();
    if(!decoder_->configure(world,epoch)||wire_->frame_message(NativeSessionWorld::RECORD_ACK,nonce,world,0,{}).is_empty()){wire_.unref();decoder_.unref();return false;}
    nonce_=nonce;cursor_=cursor;configured_=true;return true;
}
bool NativeSessionCatchup::next_batch(){
    if(!batch_.is_empty())return true;const Dictionary current=journal_->state();
    if(int64_t(current["sequence"])==cursor_)return true;
    const Dictionary encoded=journal_->encode_after(cursor_,16,NativeSessionJournal::MAX_BATCH_BYTES);
    if(!bool(encoded.get("ok",false)))return fail("Fresh world baseline required; committed history is unavailable");
    batch_=encoded["bytes"];digest_=sha(batch_);through_=encoded["through"];total_=batch_.size();sent_=acked_=0;begun_=opened_=ended_=false;
    return digest_.size()==32;
}
bool NativeSessionCatchup::receive(const Bytes &message){
    if(!configured_||!error_.is_empty())return false;const Dictionary frame=wire_->unframe_message(message);
    if(!bool(frame.get("ok",false))||frame["nonce"]!=nonce_)return fail("Invalid catch-up envelope");
    const int kind=frame["kind"];const Bytes hash=frame["digest"],body=frame["body"];const int64_t offset=frame["offset"];
    if(sender_){
        if(kind!=NativeSessionWorld::RECORD_ACK)return fail("Unexpected catch-up source message");
        if(hash==previous_digest_&&offset==previous_size_)return true;
        if(batch_.is_empty()||hash!=digest_)return true; // An obsolete batch cannot advance current credit.
        if(!begun_||offset>sent_)return fail("Unsent catch-up acknowledgement");
        opened_=true;acked_=std::max(acked_,offset);
        if(ended_&&acked_==total_){cursor_=through_;previous_digest_=digest_;previous_size_=total_;batch_=Bytes();digest_=Bytes();total_=sent_=acked_=0;begun_=opened_=ended_=false;}
        return true;
    }
    if(kind==NativeSessionWorld::REQUEST_RECORD){
        if(offset<NativeSessionJournal::HEADER_BYTES+NativeSessionJournal::DIGEST_BYTES||offset>NativeSessionJournal::MAX_BATCH_BYTES)return fail("Invalid catch-up batch size");
        if(hash==previous_digest_&&offset==previous_size_){previous_ack_=true;return true;}
        if(begun_)return hash!=digest_||offset==total_?true:fail("Conflicting catch-up batch size");
        digest_=hash;total_=offset;received_=0;begun_=true;batch_=Bytes();pending_.clear();ack_due_=0;return true;
    }
    if(hash==previous_digest_&&kind==NativeSessionWorld::RECORD_END&&offset==previous_size_){previous_ack_=true;return true;}
    if(!begun_||hash!=digest_)return true; // Discard retired data; never enqueue or apply it.
    if(kind==NativeSessionWorld::RECORD_PART){
        if(offset>received_||body.size()>total_-offset)return fail("Discontinuous catch-up data");
        if(offset<received_){if(offset+body.size()>received_||batch_.slice(offset,offset+body.size())!=body)return fail("Conflicting catch-up retry");}
        else{batch_.append_array(body);received_+=body.size();}
        ack_due_=received_==total_?total_-1:received_;return true;
    }
    if(kind!=NativeSessionWorld::RECORD_END||offset!=total_||received_!=total_||sha(batch_)!=digest_)return fail("Incomplete or corrupt catch-up batch");
    if(!pending_.is_empty())return true;
    const Dictionary validated=decoder_->decode_batch(batch_,cursor_);
    if(!bool(validated.get("ok",false)))return fail("Invalid catch-up lineage, epoch or cursor");
    pending_=validated;
    through_=pending_["through"];return true;
}
Array NativeSessionCatchup::drain(){
    Array output;if(!configured_||!error_.is_empty())return output;
    if(!sender_){
        if(previous_ack_){output.append(wire_->frame_message(NativeSessionWorld::RECORD_ACK,nonce_,previous_digest_,previous_size_,{}));previous_ack_=false;}
        if(ack_due_>=0){output.append(wire_->frame_message(NativeSessionWorld::RECORD_ACK,nonce_,digest_,ack_due_,{}));ack_due_=-1;}return output;
    }
    if(!next_batch()||batch_.is_empty())return output;
    if(!begun_){output.append(wire_->frame_message(NativeSessionWorld::REQUEST_RECORD,nonce_,digest_,total_,{}));begun_=true;return output;}
    if(!opened_)return output;int64_t bytes=0;
    while(sent_<total_&&output.size()<BATCH_MESSAGES){
        const int64_t count=std::min<int64_t>({NativeSessionWorld::MAX_SPAN_BYTES,total_-sent_,WINDOW_BYTES-(sent_-acked_)});
        if(count<=0||bytes+count+NativeSessionWorld::MESSAGE_HEADER>BATCH_BYTES)break;
        output.append(wire_->frame_message(NativeSessionWorld::RECORD_PART,nonce_,digest_,sent_,batch_.slice(sent_,sent_+count)));bytes+=count+NativeSessionWorld::MESSAGE_HEADER;sent_+=count;
    }
    if(sent_==total_&&!ended_&&output.size()<BATCH_MESSAGES&&bytes+NativeSessionWorld::MESSAGE_HEADER<=BATCH_BYTES){output.append(wire_->frame_message(NativeSessionWorld::RECORD_END,nonce_,digest_,total_,{}));ended_=true;}
    return output;
}
Dictionary NativeSessionCatchup::pending() const{return pending_.duplicate(true);}
bool NativeSessionCatchup::acknowledge_applied(int64_t through){
    if(!configured_||sender_||pending_.is_empty()||!error_.is_empty()||through!=through_||through<=cursor_)return false;
    cursor_=through;previous_digest_=digest_;previous_size_=total_;ack_due_=total_;batch_=Bytes();pending_.clear();begun_=false;received_=0;return true;
}
Dictionary NativeSessionCatchup::state() const{
    Dictionary result;result["configured"]=configured_;result["sender"]=sender_;result["error"]=error_;result["cursor"]=cursor_;result["through"]=through_;
    result["pending"]=!pending_.is_empty();result["inflight_bytes"]=sent_-acked_;result["buffered_bytes"]=batch_.size();result["received_bytes"]=received_;
    result["current"]=sender_&&journal_.is_valid()?int64_t(journal_->state().get("sequence",0)):cursor_;return result;
}
void NativeSessionCatchup::close(){journal_.unref();decoder_.unref();wire_.unref();nonce_=Bytes();batch_=Bytes();digest_=Bytes();previous_digest_=Bytes();pending_.clear();error_=String();cursor_=through_=total_=sent_=acked_=received_=previous_size_=0;ack_due_=-1;configured_=sender_=begun_=opened_=ended_=previous_ack_=false;}
}
