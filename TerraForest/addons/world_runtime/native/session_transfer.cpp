// SPDX-License-Identifier: 0BSD
#include "session_transfer.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>

namespace terraforest {
using namespace godot;
void NativeSessionTransfer::_bind_methods(){
    BIND_CONSTANT(WINDOW_BYTES);BIND_CONSTANT(RECORD_WINDOW);BIND_CONSTANT(BATCH_BYTES);BIND_CONSTANT(BATCH_MESSAGES);
    ClassDB::bind_method(D_METHOD("configure_sender","source","nonce"),&NativeSessionTransfer::configure_sender);
    ClassDB::bind_method(D_METHOD("select_regional","identity"),&NativeSessionTransfer::select_regional);
    ClassDB::bind_method(D_METHOD("configure_receiver","cache_directory","offer","nonce","cache_budget"),&NativeSessionTransfer::configure_receiver);
    ClassDB::bind_method(D_METHOD("configure_input_window","maximum_jobs","maximum_bytes"),&NativeSessionTransfer::configure_input_window);
    ClassDB::bind_method(D_METHOD("offer"),&NativeSessionTransfer::offer);
    ClassDB::bind_method(D_METHOD("receive","message"),&NativeSessionTransfer::receive);
    ClassDB::bind_method(D_METHOD("drain"),&NativeSessionTransfer::drain);
    ClassDB::bind_method(D_METHOD("request_background"),&NativeSessionTransfer::request_background);
    ClassDB::bind_method(D_METHOD("cache"),&NativeSessionTransfer::cache);
    ClassDB::bind_method(D_METHOD("handoff_cache"),&NativeSessionTransfer::handoff_cache);
    ClassDB::bind_method(D_METHOD("state"),&NativeSessionTransfer::state);
    ClassDB::bind_method(D_METHOD("close"),&NativeSessionTransfer::close);
}
bool NativeSessionTransfer::fail(const String &reason){if(error_.is_empty())error_=reason;return false;}
bool NativeSessionTransfer::configure_sender(const Ref<NativeSessionWorld> &source,const Bytes &nonce){
    if(configured_||source.is_null())return false;
    const Bytes manifest=source->source_manifest();const Dictionary description=source->inspect_manifest(manifest);
    if(!bool(description.get("ok",false))||source->frame_message(NativeSessionWorld::RECORD_ACK,nonce,description["identity"],0,{}).is_empty())return false;
    owner_=source;nonce_=nonce;manifest_=manifest;manifest_size_=manifest.size();offer_=description;offer_["manifest_bytes"]=manifest_size_;identity_=description["identity"];
    const Bytes regional=source->regional_manifest();
    if(!regional.is_empty()){
        const Dictionary view=source->inspect_manifest(regional);
        if(regional.size()!=manifest_size_||!bool(view.get("ok",false))||int64_t(view["critical_bytes"])>=int64_t(description["critical_bytes"]))return false;
        offer_["regional_v1"]=view["identity"];offer_["regional_bytes"]=view["critical_bytes"];
        offer_["small_records_v1"]=view["identity"];
    }
    configured_=sender_=true;return true;
}
bool NativeSessionTransfer::select_regional(const Bytes &identity){
    if(!configured_||!sender_||sent_||received_||!error_.is_empty()||identity.size()!=32||
       !offer_.has("regional_v1")||Bytes(offer_["regional_v1"])!=identity)return false;
    const Bytes regional=owner_->regional_manifest();
    if(regional.size()!=manifest_size_)return false;
    manifest_=regional;identity_=identity;offer_["identity"]=identity;small_records_=true;
    offer_["critical_bytes"]=offer_["regional_bytes"];
    offer_.erase("regional_v1");offer_.erase("regional_bytes");
    return true;
}
bool NativeSessionTransfer::configure_receiver(const String &directory,const Dictionary &offer,const Bytes &nonce,int64_t budget){
    if(configured_||offer.size()>16||!directory.is_absolute_path()||!directory.replace("\\","/").simplify_path().ends_with(".session-cache")||budget<1024||budget>512ll*1024*1024)return false;
    for(const char *key:{"profile","epoch","watermark","count","bytes","critical_bytes","manifest_bytes"})if(!offer.has(key)||offer[key].get_type()!=Variant::INT)return false;
    for(const char *key:{"world","identity","root_digest"})if(!offer.has(key)||offer[key].get_type()!=Variant::PACKED_BYTE_ARRAY)return false;
    const int64_t size=offer["manifest_bytes"],count=offer["count"],critical=offer["critical_bytes"],total=offer["bytes"];
    const Bytes world=offer["world"],id=offer["identity"],root=offer["root_digest"];
    Ref<NativeSessionWorld> codec;codec.instantiate();
    if(int64_t(offer["profile"])!=NativeSessionWorld::PROFILE||int64_t(offer["epoch"])<=0||int64_t(offer["watermark"])<0||count<1||count>NativeSessionWorld::MAX_RECORDS||size<112||size>NativeSessionWorld::MAX_MANIFEST_BYTES||critical<1||critical>budget||total<critical||total>512ll*1024*1024||world.size()!=32||root.size()!=32||codec->frame_message(NativeSessionWorld::RECORD_ACK,nonce,id,0,{}).is_empty())return false;
    small_records_=offer.has("small_records_v1")&&offer["small_records_v1"].get_type()==Variant::PACKED_BYTE_ARRAY&&Bytes(offer["small_records_v1"])==id;
    owner_=codec;offer_=offer.duplicate();directory_=directory;nonce_=nonce;identity_=id;manifest_size_=size;budget_=budget;configured_=true;return true;
}
Dictionary NativeSessionTransfer::offer() const{return offer_.duplicate();}
bool NativeSessionTransfer::configure_input_window(int64_t jobs,int64_t bytes){
    if(!configured_||sent_||received_||frame_window_||jobs<2*BATCH_MESSAGES||jobs>RECORD_WINDOW||bytes<BATCH_BYTES||bytes>WINDOW_BYTES)return false;
    // Data frames enter the receiver; requests/completions enter the sender.
    // They do not share an input queue. Keep each direction inside its own
    // job/byte ceiling, with half as many outstanding product requests below.
    frame_window_=jobs;wire_window_=bytes;return true;
}
int64_t NativeSessionTransfer::pending_frames() const {
    auto spans=[](int64_t bytes){return (bytes+NativeSessionWorld::MAX_SPAN_BYTES-1)/NativeSessionWorld::MAX_SPAN_BYTES;};
    int64_t frames=spans(manifest_sent_-manifest_acked_);
    // The final data span also carries completion. Retain at least its one
    // frame credit until verified COMMITTED, even after a full byte ACK.
    for(const auto &[id,p]:products_)frames+=std::max<int64_t>(spans(p.sent-p.acked),p.ended?1:0);
    return frames;
}
void NativeSessionTransfer::remember(const String &id,int64_t size){
    if(!history_.count(id))history_order_.push_back(id);history_[id]=size;
    while(history_order_.size()>2*RECORD_WINDOW){history_.erase(history_order_.front());history_order_.pop_front();}
}
bool NativeSessionTransfer::fill_window(){
    if(sender_||manifest_sent_!=manifest_size_||!error_.is_empty())return false;
    if(scan_pending_)return true;
    // A completed product can produce both a completion and a replacement
    // request. Together these fit the sender's unchanged incoming job ceiling.
    const int64_t requests=frame_window_?std::min<int64_t>(RECORD_WINDOW,frame_window_/2):RECORD_WINDOW;
    while(products_.size()<requests){
        const int64_t limit=std::min<int64_t>(RECORD_WINDOW,(requests-products_.size())*(small_records_?NativeSessionWorld::SMALL_LIMIT:1));
        const Dictionary missing=owner_->missing_window(limit,!background_,&scheduled_);
        if(!bool(missing.get("ok",false)))return fail("Cache enumeration refused");
        const Array rows=missing["records"];
        if(rows.is_empty())break;
        std::set<String> hits;
        verified_+=owner_->probe_window(rows,hits);
        Product *group=nullptr;
        for(int i=0;i<rows.size();++i){
            const Dictionary row=rows[i];const Bytes hash=row["digest"];const String id=row["id"];
            if(hits.count(id))continue;
            const int64_t size=row["bytes"];
            if(group&&(group->size+size>NativeSessionWorld::MAX_SPAN_BYTES||group->members.size()>=NativeSessionWorld::SMALL_LIMIT))group=nullptr;
            if(!group&&products_.size()>=requests)break;
            // Avoid two missing-file opens per new product. Actual writes
            // still require begin_record and verified atomic publication.
            int64_t start=0;
            if(bool(row["known_absent"]))++known_absent_;
            else {
                const Dictionary progress=owner_->probe_record(hash);if(!bool(progress.get("ok",false)))return fail("Cached product cannot be validated");
                if(bool(progress["ready"])){verified_+=size;continue;}
                start=progress["offset"];
            }
            if(group&&!start){
                if(group->members.empty())group->members.push_back({group->digest,group->size});
                group->members.push_back({hash,size});group->tail.append_array(hash);group->size+=size;
            }else{
                if(products_.size()>=requests)break;
                Product &product=products_[id];product.digest=hash;product.start=product.sent=product.acked=start;product.size=size;
                requests_.push_back(id);
                group=small_records_&&!start&&size<NativeSessionWorld::MAX_SPAN_BYTES?&product:nullptr;
            }
            scheduled_.insert(id);
        }
        // A mostly cached world used to scan the entire disk inventory before
        // sending even the first miss. Yield to outgoing frames and new demand.
        if(frame_window_&&!hits.empty()&&products_.size()<requests){
            scan_pending_=true;
            break;
        }
    }return true;
}
bool NativeSessionTransfer::admit_small(Product &product,const Bytes &tail){
    if(!small_records_||product.start||product.size>=NativeSessionWorld::MAX_SPAN_BYTES)return fail("Small record request refused");
    std::set<String> unique{product.digest.hex_encode()};
    product.members.push_back({product.digest,product.size});
    for(int64_t at=0;at<tail.size();at+=32){
        const Bytes hash=tail.slice(at,at+32);
        const int64_t size=owner_->source_record_size(hash);
        if(size<1||product.size+size>NativeSessionWorld::MAX_SPAN_BYTES||!unique.insert(hash.hex_encode()).second)return fail("Invalid small record set");
        product.members.push_back({hash,size});product.size+=size;
    }
    product.tail=tail;return true;
}
bool NativeSessionTransfer::publish_small(const Product &product,const Bytes &body){
    // Keep at most one member open. A failed transfer can re-probe each
    // already verified file without any persistent grouping or conversion.
    int64_t at=0;
    for(const auto &member:product.members){
        const Dictionary start=owner_->begin_record(member.digest);
        if(!bool(start.get("ok",false))||bool(start.get("ready",false))||int64_t(start["offset"])!=0)return fail("Small record admission refused");
        if(!owner_->append_span(member.digest,0,body.slice(at,at+member.size))||!owner_->finish_record(member.digest)){
            owner_->discard_record(member.digest);return fail("Small record verification failed");
        }
        verified_+=member.size;at+=member.size;scheduled_.erase(member.digest.hex_encode());
    }
    ++grouped_frames_;grouped_records_+=product.members.size();return true;
}
bool NativeSessionTransfer::receive(const Bytes &message){
    if(!configured_||!error_.is_empty())return false;
    const Dictionary frame=owner_->unframe_message(message);if(!bool(frame.get("ok",false))||Bytes(frame["nonce"])!=nonce_)return fail("Invalid world-transfer message or nonce");
    const int kind=frame["kind"];const Bytes hash=frame["digest"],body=frame["body"];const String id=hash.hex_encode();const int64_t offset=frame["offset"];
    received_+=message.size();
    if(sender_){
        if(kind==NativeSessionWorld::RECORD_COMMITTED){
            auto found=products_.find(id);if(found==products_.end())return history_.count(id)&&history_[id]==offset?true:fail("Unknown product completion");
            auto &product=found->second;if(!product.ended||product.sent!=product.size||offset!=product.size)return fail("Premature product completion");
            inflight_-=product.size-product.acked;remember(id,product.size);products_.erase(found);return true;
        }
        if(kind==NativeSessionWorld::RECORD_ACK){
            if(hash==identity_){if(offset>manifest_sent_)return fail("Future manifest acknowledgement");if(offset>manifest_acked_){inflight_-=offset-manifest_acked_;manifest_acked_=offset;}return true;}
            auto found=products_.find(id);if(found==products_.end())return history_.count(id)&&history_[id]==offset?true:fail("Unknown product acknowledgement");
            auto &product=found->second;if(offset>product.sent)return fail("Future product acknowledgement");if(offset>product.acked){inflight_-=offset-product.acked;product.acked=offset;}
            return true; // End-frame credit belongs to the verified commit ACK.
        }
        if((kind!=NativeSessionWorld::REQUEST_RECORD&&kind!=NativeSessionWorld::REQUEST_SMALL)||manifest_sent_!=manifest_size_)return fail("Unexpected world source request");
        if(products_.count(id))return offset==products_[id].start&&body==products_[id].tail?true:fail("Conflicting product resume");
        if(history_.count(id))return true;
        if(products_.size()>=RECORD_WINDOW)return fail("World request window exhausted");
        // Authorize metadata before scheduling. Payload is read and verified
        // once when its turn reaches the bounded I/O worker's send cursor.
        const int64_t size=owner_->source_record_size(hash);if(size<1||offset>size)return fail("Unadvertised source product");
        Product product;product.digest=hash;product.start=product.sent=product.acked=offset;product.size=size;
        if(kind==NativeSessionWorld::REQUEST_SMALL&&!admit_small(product,body))return false;
        products_[id]=std::move(product);order_.push_back(id);
        return true;
    }
    if(kind==NativeSessionWorld::MANIFEST_PART){
        if(hash!=identity_||offset>manifest_.size()||body.size()>manifest_size_-offset)return fail("Invalid manifest span");
        if(offset<manifest_.size()){
            if(offset+body.size()>manifest_.size()||manifest_.slice(offset,offset+body.size())!=body)return fail("Conflicting manifest retry");
        }else manifest_.append_array(body);
        manifest_sent_=manifest_.size();acknowledgements_[id]=manifest_sent_;
        if(manifest_sent_==manifest_size_&&!bool(owner_->state()["open"])){
            const Dictionary actual=owner_->inspect_manifest(manifest_);if(!bool(actual.get("ok",false)))return fail("Manifest hash or structure refused");
            for(const char *key:{"profile","world","epoch","watermark","identity","root_digest","count","bytes","critical_bytes"})if(actual[key]!=offer_[key])return fail("Manifest differs from negotiated public view");
            if(!owner_->open_cache(directory_,manifest_,budget_))return fail("Owned session cache admission refused");
            return fill_window();
        }return true;
    }
    auto found=products_.find(id);
    if(found==products_.end()){
        if(kind==NativeSessionWorld::RECORD_END&&history_.count(id)&&history_[id]==offset){completions_[id]=offset;return true;}
        return fail("Unrequested product data");
    }
    auto &product=found->second;
    if(!product.members.empty()){
        if(kind!=NativeSessionWorld::RECORD_PART||offset||body.size()!=product.size)return fail("Invalid small record span");
        if(!publish_small(product,body))return false;
        completions_[id]=product.size;remember(id,product.size);products_.erase(found);return fill_window();
    }
    if(kind==NativeSessionWorld::RECORD_PART){
        const Dictionary start=owner_->begin_record(hash);if(!bool(start.get("ok",false))||bool(start.get("ready",false))||offset>product.sent||body.size()>product.size-offset||!owner_->append_span(hash,offset,body))return fail("Product span refused");
        product.sent=std::max(product.sent,offset+body.size());
        if(product.sent<product.size){acknowledgements_[id]=product.sent;return true;}
        // Wire3: exact advertised length completes through the same full hash
        // and atomic cache publication below, without another end frame.
    }else if(kind!=NativeSessionWorld::RECORD_END||offset!=product.size||product.sent!=product.size)return fail("Incomplete product completion");
    const Dictionary pending=owner_->begin_record(hash);
    if(!bool(pending.get("ok",false)))return fail("Product completion admission refused");
    if(!owner_->finish_record(hash)){owner_->discard_record(hash);return fail("Corrupt product completion; unpublished prefix retired for clean retry");}
    verified_+=product.size;acknowledgements_.erase(id);completions_[id]=product.size;remember(id,product.size);scheduled_.erase(id);products_.erase(found);return fill_window();
}
Array NativeSessionTransfer::drain(){
    Array output;if(!configured_||!error_.is_empty())return output;int64_t bytes=0;
    auto push=[&](int kind,const Bytes &hash,int64_t offset,const Bytes &body){const Bytes message=owner_->frame_message(kind,nonce_,hash,offset,body);if(message.is_empty()||bytes+message.size()>BATCH_BYTES||output.size()>=BATCH_MESSAGES)return false;
        if(sender_&&frame_window_){const int64_t frames=pending_frames();if(frames>=frame_window_||inflight_+frames*NativeSessionWorld::MESSAGE_HEADER+message.size()>wire_window_)return false;}
        output.push_back(message);bytes+=message.size();sent_+=message.size();return true;};
    if(!sender_){
        if(scan_pending_&&completions_.empty()&&acknowledgements_.empty()&&requests_.empty()){
            scan_pending_=false;
            if(!fill_window())return output;
        }
        while(!completions_.empty()&&output.size()<BATCH_MESSAGES){const auto it=completions_.begin();const Bytes hash=it->first.hex_decode();if(!push(NativeSessionWorld::RECORD_COMMITTED,hash,it->second,{}))break;completions_.erase(it);}
        while(!acknowledgements_.empty()&&output.size()<BATCH_MESSAGES){const auto it=acknowledgements_.begin();const Bytes hash=it->first.hex_decode();if(!push(NativeSessionWorld::RECORD_ACK,hash,it->second,{}))break;acknowledgements_.erase(it);}
        while(!requests_.empty()&&output.size()<BATCH_MESSAGES){
            const String id=requests_.front();const auto &product=products_.at(id);
            if(!push(product.members.empty()?NativeSessionWorld::REQUEST_RECORD:NativeSessionWorld::REQUEST_SMALL,product.digest,product.start,product.tail))break;
            requests_.pop_front();
        }
        return output;
    }
    while(output.size()<BATCH_MESSAGES){
        if(manifest_sent_<manifest_size_){const int64_t count=std::min<int64_t>({NativeSessionWorld::MAX_SPAN_BYTES,manifest_size_-manifest_sent_,WINDOW_BYTES-inflight_});if(count<=0||!push(NativeSessionWorld::MANIFEST_PART,identity_,manifest_sent_,manifest_.slice(manifest_sent_,manifest_sent_+count)))break;manifest_sent_+=count;inflight_+=count;continue;}
        if(order_.empty())break;const String id=order_.front();auto found=products_.find(id);if(found==products_.end()){order_.pop_front();current_.clear();continue;}auto &product=found->second;
        if(product.sent==product.size){if(!push(NativeSessionWorld::RECORD_END,product.digest,product.size,{}))break;product.ended=true;order_.pop_front();current_.clear();continue;}
        const int64_t count=std::min<int64_t>({NativeSessionWorld::MAX_SPAN_BYTES,product.size-product.sent,WINDOW_BYTES-inflight_});if(count<=0)break;
        if(!product.members.empty()&&count!=product.size)break;
        if(current_.is_empty()){
            if(product.members.empty())current_=owner_->read_source_record(product.digest);
            else for(const auto &member:product.members)current_.append_array(owner_->read_source_record(member.digest));
            if(current_.size()!=product.size){fail("Pinned source changed during transfer");break;}
        }
        if(!push(NativeSessionWorld::RECORD_PART,product.digest,product.sent,current_.slice(product.sent,product.sent+count)))break;product.sent+=count;inflight_+=count;
        if(product.sent==product.size){product.ended=true;order_.pop_front();current_.clear();}
    }return output;
}
bool NativeSessionTransfer::request_background(){if(!configured_||sender_||!error_.is_empty()||!bool(owner_->state()["critical_ready"]))return false;background_=true;return fill_window();}
Ref<NativeSessionWorld> NativeSessionTransfer::cache() const{return configured_&&!sender_&&error_.is_empty()&&bool(owner_->state()["critical_ready"])?owner_:Ref<NativeSessionWorld>();}
Ref<NativeSessionWorld> NativeSessionTransfer::handoff_cache(){
    if(cache_detached_)return {};
    const auto view=cache();if(view.is_valid())cache_detached_=true;return view;
}
Dictionary NativeSessionTransfer::state() const{
    Dictionary result;result["configured"]=configured_;result["sender"]=sender_;result["error"]=error_;result["inflight_bytes"]=inflight_;result["pending_records"]=int64_t(products_.size());result["received_bytes"]=received_;result["sent_bytes"]=sent_;result["verified_bytes"]=verified_;result["manifest_received"]=manifest_sent_;result["manifest_bytes"]=manifest_size_;
    result["input_frame_window"]=frame_window_;result["input_wire_window"]=wire_window_;
    result["grouped_frames"]=grouped_frames_;result["grouped_records"]=grouped_records_;result["known_absent"]=known_absent_;
    result["cache_detached"]=cache_detached_;
    result["scan_pending"]=scan_pending_;
    const Dictionary cache_state=configured_&&!sender_?owner_->state():Dictionary();
    result["ready"]=configured_&&!sender_&&error_.is_empty()&&bool(cache_state["critical_ready"]);result["cache"]=cache_state;return result;
}
void NativeSessionTransfer::close(){scan_pending_=false;if(!sender_&&owner_.is_valid()){if(cache_detached_)owner_->pause_records();else owner_->close();}owner_.unref();nonce_.clear();manifest_.clear();identity_.clear();current_.clear();offer_.clear();directory_=String();error_=String();products_.clear();scheduled_.clear();small_records_=false;grouped_frames_=grouped_records_=known_absent_=0;order_.clear();requests_.clear();acknowledgements_.clear();completions_.clear();history_.clear();history_order_.clear();manifest_size_=manifest_sent_=manifest_acked_=budget_=inflight_=received_=sent_=verified_=frame_window_=wire_window_=0;configured_=sender_=background_=cache_detached_=false;}
}
