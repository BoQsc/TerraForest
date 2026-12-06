// SPDX-License-Identifier: 0BSD
#include "replication.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#include <cstring>
namespace terraforest {
using namespace godot;
static constexpr uint32_t SESSION_MAGIC=0x32534654; // TFS2
static bool lane_kind(int64_t kind,int64_t lane,int64_t domain) {
    return (kind==NativeReplication::SESSION&&lane==NativeReplication::CONTROL&&domain==0)||
        (kind==NativeReplication::INTENT&&lane==NativeReplication::INPUT&&domain>0)||
        (kind==NativeReplication::STATE&&lane==NativeReplication::MOTION&&domain>0)||
        (kind==NativeReplication::DOMAIN&&(lane==NativeReplication::CONTROL||lane==NativeReplication::BULK)&&domain>0);
}
void NativeReplication::_bind_methods() {
    BIND_CONSTANT(VERSION);BIND_CONSTANT(HEADER);BIND_CONSTANT(MOTION_BYTES);
    BIND_CONSTANT(MAX_FRAME_BYTES);BIND_CONSTANT(MAX_QUEUED_BYTES);BIND_CONSTANT(MAX_PEER_BYTES);BIND_CONSTANT(BANDWIDTH);
    BIND_CONSTANT(CONTROL);BIND_CONSTANT(INPUT);BIND_CONSTANT(MOTION);BIND_CONSTANT(BULK);
    BIND_CONSTANT(SESSION);BIND_CONSTANT(INTENT);BIND_CONSTANT(STATE);BIND_CONSTANT(DOMAIN);
    ClassDB::bind_method(D_METHOD("configure","peer_capacity","bytes_per_second"),&NativeReplication::configure,DEFVAL(int64_t(16)),DEFVAL(int64_t(BANDWIDTH)));
    ClassDB::bind_method(D_METHOD("configure_credit_window","peer_bytes","global_bytes"),&NativeReplication::configure_credit_window);
    ClassDB::bind_method(D_METHOD("frame","kind","lane","domain","epoch","sequence","body"),&NativeReplication::frame);
    ClassDB::bind_method(D_METHOD("unframe","bytes"),&NativeReplication::unframe);
    ClassDB::bind_method(D_METHOD("enqueue","peer","lane","bytes","coalesce_key"),&NativeReplication::enqueue,DEFVAL(int64_t(0)));
    ClassDB::bind_method(D_METHOD("drain","now_usec","max_packets"),&NativeReplication::drain,DEFVAL(int64_t(32)));
    ClassDB::bind_method(D_METHOD("remove_peer","peer"),&NativeReplication::remove_peer);
    ClassDB::bind_method(D_METHOD("clear"),&NativeReplication::clear);
    ClassDB::bind_method(D_METHOD("stats"),&NativeReplication::stats);
}
bool NativeReplication::configure(int64_t capacity,int64_t bandwidth) {
    if(configured_||capacity<1||capacity>128||bandwidth<16384||bandwidth>64*1024*1024)return false;
    capacity_=capacity;bandwidth_=bandwidth;configured_=true;return true;
}
bool NativeReplication::configure_credit_window(int64_t peer,int64_t global) {
    if(!configured_||custom_burst_||!peers_.empty()||peer<12288||peer>MAX_PEER_BYTES||global<24576||global<peer||global>MAX_QUEUED_BYTES)return false;
    peer_burst_=double(peer);global_burst_=double(global);global_tokens_=global_burst_;custom_burst_=true;return true;
}
PackedByteArray NativeReplication::frame(int64_t kind,int64_t lane,int64_t domain,int64_t epoch,int64_t sequence,const PackedByteArray &body) const {
    if(kind<SESSION||kind>DOMAIN||lane<CONTROL||lane>BULK||domain<0||domain>65535||epoch<=0||sequence<0||sequence>0xffffffffll||!lane_kind(kind,lane,domain))return {};
    const int64_t limit=(lane==INPUT||lane==MOTION)?MOTION_BYTES:MAX_FRAME_BYTES;
    if(body.size()>limit-HEADER)return {};
    PackedByteArray out;if(out.resize(HEADER+body.size())!=OK)return {};
    out.encode_u32(0,SESSION_MAGIC);out.encode_u16(4,VERSION);out.set(6,uint8_t(kind));out.set(7,uint8_t(lane));
    out.encode_s64(8,epoch);out.encode_u32(16,uint32_t(sequence));out.encode_u16(20,uint16_t(domain));out.encode_u16(22,0);
    out.encode_u32(24,uint32_t(body.size()));out.encode_u32(28,0);
    if(body.size())std::memcpy(out.ptrw()+HEADER,body.ptr(),size_t(body.size()));
    return out;
}
Dictionary NativeReplication::unframe(const PackedByteArray &bytes) const {
    Dictionary out;out["ok"]=false;
    if(bytes.size()<HEADER||bytes.size()>MAX_FRAME_BYTES||bytes.decode_u32(0)!=SESSION_MAGIC||bytes.decode_u16(4)!=VERSION||bytes.decode_u16(22)||bytes.decode_u32(28))return out;
    const int64_t kind=bytes[6],lane=bytes[7],domain=bytes.decode_u16(20),epoch=bytes.decode_s64(8);
    if(epoch<=0||!lane_kind(kind,lane,domain)||bytes.decode_u32(24)!=uint32_t(bytes.size()-HEADER)||
       ((lane==INPUT||lane==MOTION)&&bytes.size()>MOTION_BYTES))return out;
    out["ok"]=true;out["kind"]=kind;out["lane"]=lane;out["domain"]=domain;
    out["epoch"]=epoch;out["sequence"]=int64_t(bytes.decode_u32(16));out["body"]=bytes.slice(HEADER);return out;
}
bool NativeReplication::enqueue(int64_t peer,int64_t lane,const PackedByteArray &bytes,int64_t key) {
    if(!configured_||peer<1||peer>0x7fffffff||lane<CONTROL||lane>BULK||bytes.is_empty()||bytes.size()>MAX_FRAME_BYTES||
       ((lane==INPUT||lane==MOTION)&&bytes.size()>MOTION_BYTES)||key<0||(key>0&&lane!=INPUT&&lane!=MOTION)){++rejected_;return false;}
    // A caller supplies only locally encoded or already verified session frames.
    // Validate the fixed header without allocating a decoded packet dictionary.
    if(bytes.size()<HEADER||bytes.decode_u32(0)!=SESSION_MAGIC||bytes.decode_u16(4)!=VERSION||bytes[7]!=lane||
       bytes.decode_u16(22)||bytes.decode_u32(28)||bytes.decode_u32(24)!=uint32_t(bytes.size()-HEADER)||
       bytes.decode_s64(8)<=0||!lane_kind(bytes[6],lane,bytes.decode_u16(20))){++rejected_;return false;}
    auto found=peers_.find(peer);
    if(found==peers_.end()&&peers_.size()>=size_t(capacity_)){++rejected_;return false;}
    if(found==peers_.end()){found=peers_.emplace(peer,Peer{}).first;found->second.tokens=peer_burst_;}
    Peer &target=found->second;auto &queue=target.lanes[size_t(lane)];
    Packet *replace=nullptr;
    if(key)for(auto &packet:queue)if(packet.key==key&&packet.bytes.decode_u16(20)==bytes.decode_u16(20)&&packet.bytes.decode_s64(8)==bytes.decode_s64(8)&&packet.bytes[6]==bytes[6]){replace=&packet;break;}
    const int64_t delta=bytes.size()-(replace?replace->bytes.size():0);
    if(bytes_+delta>MAX_QUEUED_BYTES||target.bytes+delta>MAX_PEER_BYTES||
       (!replace&&queue.size()>=256)){++rejected_;return false;}
    if(replace){replace->bytes=bytes;++coalesced_;}
    else queue.push_back(Packet{bytes,key});
    bytes_+=delta;target.bytes+=delta;peak_=std::max(peak_,bytes_);return true;
}
Array NativeReplication::drain(int64_t now,int64_t max_packets) {
    Array result;if(!configured_||now<0||max_packets<1||max_packets>32||peers_.empty())return result;
    if(global_updated_&&uint64_t(now)<global_updated_){++rejected_;return result;}
    if(global_updated_)global_tokens_=std::min(global_burst_,global_tokens_+double(uint64_t(now)-global_updated_)*double(bandwidth_)/1000000.);
    global_updated_=uint64_t(now);
    for(auto &entry:peers_) {
        auto &peer=entry.second;
        if(peer.updated&&uint64_t(now)<peer.updated){++rejected_;return result;}
        if(peer.updated)peer.tokens=std::min(peer_burst_,peer.tokens+double(uint64_t(now)-peer.updated)*double(bandwidth_)/1000000.);
        peer.updated=uint64_t(now);
    }
    const int order[]={INPUT,CONTROL,MOTION,INPUT,CONTROL,MOTION,BULK};
    while(result.size()<max_packets) {
        bool progressed=false;auto current=peers_.upper_bound(last_peer_);
        for(size_t count=0;count<peers_.size()&&result.size()<max_packets;count++) {
            if(current==peers_.end())current=peers_.begin();
            const auto next=std::next(current);auto &peer=current->second;
            for(int attempt=0;attempt<7;attempt++) {
                const int slot=(peer.lane_cursor+attempt)%7,lane=order[slot];
                auto &queue=peer.lanes[size_t(lane)];if(queue.empty())continue;
                const int64_t length=queue.front().bytes.size();
                // Charge conservative framing/fragment headroom in addition to
                // application bytes. Bulk cannot consume fast-lane reservations.
                const int64_t charged=length+64*((length+999)/1000);
                if(peer.tokens<double(charged)+(lane==BULK?double(MAX_FRAME_BYTES):0.)||global_tokens_<double(charged)+(lane==BULK?2.*double(MAX_FRAME_BYTES):0.))continue;
                Dictionary packet;packet["peer"]=current->first;packet["lane"]=lane;packet["bytes"]=queue.front().bytes;
                result.push_back(packet);queue.pop_front();peer.tokens-=double(charged);global_tokens_-=double(charged);peer.bytes-=length;bytes_-=length;++drained_;
                progressed=true;last_peer_=current->first;peer.lane_cursor=(slot+1)%7;break;
            }
            current=next;
        }
        if(!progressed)break;
    }
    return result;
}
void NativeReplication::remove_peer(int64_t peer) {
    const auto found=peers_.find(peer);if(found==peers_.end())return;
    bytes_-=found->second.bytes;peers_.erase(found);
}
void NativeReplication::clear(){peers_.clear();bytes_=0;last_peer_=0;global_tokens_=global_burst_;global_updated_=0;}
Dictionary NativeReplication::stats() const {
    Dictionary out;out["configured"]=configured_;out["bytes_per_second"]=bandwidth_;out["peers"]=int64_t(peers_.size());out["queued_bytes"]=bytes_;
    out["peer_credit_bytes"]=int64_t(peer_burst_);out["global_credit_bytes"]=int64_t(global_burst_);
    out["peak_bytes"]=peak_;out["coalesced"]=coalesced_;out["rejected"]=rejected_;out["drained_packets"]=drained_;return out;
}
}
