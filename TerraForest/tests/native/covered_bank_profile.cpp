// SPDX-License-Identifier: 0BSD
// Test-only adapter for the exact TerrainCore object linked by the bank trial.
// Inputs are length-checked generation packets from Godot receipts.
#include "core.h"
#include "../../addons/tf_runtime/api/thread_work.hpp"
#include <algorithm>
#include <chrono>
#include <cstddef>
#include <cstdlib>
#include <cstring>
#include <memory>

namespace {
struct Ledger {
    int64_t requests=0,total=0,current=0,peak=0;
};
Ledger ledger;
struct alignas(std::max_align_t) Header {size_t size;};
void *track_resize(void *p,size_t n){
    Header *old=p?static_cast<Header*>(p)-1:nullptr;
    const size_t previous=old?old->size:0;
    Header *h=static_cast<Header*>(std::realloc(old,sizeof(Header)+n));
    if(!h)return nullptr;
    h->size=n;
    ++ledger.requests;ledger.total+=n;
    ledger.current+=int64_t(n)-int64_t(previous);
    ledger.peak=std::max(ledger.peak,ledger.current);
    return h+1;
}
void *track_alloc(size_t n){return track_resize(nullptr,n);}
void track_free(void *p){
    if(!p)return;
    auto h=static_cast<Header*>(p)-1;
    ledger.current-=h->size;
    std::free(h);
}
}

// One newly initialized field per call. Instrument allocator traffic on a
// separate pass so the CPU and cycle measurements use the actual allocator.
extern "C" __declspec(dllexport) int bank_sample(const u8 *data,int bytes,int staged,int tracking,
                                                 int64_t *result,u8 *field,int capacity){
    if(!data||!result||!field||bytes<=0||bytes>4*1024*1024||capacity<1)return -1;
    const bool region=bytes>16384;
    const u8 *requests[6399];int lengths[6399];int cursor=0,count=0;
    for(int i=0;i<6399&&cursor<bytes;++i){
        if(cursor>bytes-4)return -2;
        uint32_t n=0,tag=0;std::memcpy(&n,data+cursor,4);cursor+=4;
        if(n<44||n>1080||int(n)>bytes-cursor||(!region&&n!=52&&n!=56))return -3;
        std::memcpy(&tag,data+cursor,4);
        if(tag!=28&&(!region||tag!=41))return -4;
        requests[i]=data+cursor;lengths[i]=int(n);cursor+=int(n);++count;
    }
    if(cursor!=bytes||(region?(count!=6398&&count!=6399):(count!=59&&count!=60)))return -5;
    tr_oom=false;ledger={};
    tr_alloc=tracking?track_alloc:std::malloc;
    tr_realloc=tracking?track_resize:std::realloc;
    tr_free=tracking?track_free:std::free;
    auto owned=std::make_unique<World>();World &w=*owned;
    struct Release{World &world;~Release(){world.release();}} release{w};
    w.init(1703,35);
    w.generation_road_columns=staged!=0;
    const int64_t base=ledger.current;
    ledger.peak=base;ledger.requests=0;ledger.total=0;
    using Clock=std::chrono::steady_clock;
    const auto first=terraforest::read_thread_work();
    const auto start=Clock::now();
    for(int i=0;i<count;++i){
        Bytes response;process_request(w,requests[i],lengths[i],response);
        const bool ok=!tr_oom&&response.n==52&&response.p[8]==0;
        response.release();
        if(!ok)return -100-i;
    }
    const auto finish=Clock::now();
    const auto last=terraforest::read_thread_work();
    result[0]=std::chrono::duration_cast<std::chrono::nanoseconds>(finish-start).count();
    result[1]=last[0]-first[0];result[2]=last[1]-first[1];
    result[3]=ledger.requests;result[4]=ledger.total;
    result[5]=ledger.peak-base;result[6]=ledger.current-base;
    result[7]=w.pages.n;result[8]=w.changed_samples;
    result[9]=w.generation_road_columns_count;
    Bytes snapshot;
    w.serialize(snapshot);
    const int length=snapshot.n;
    if(length<=0||length>capacity){snapshot.release();return -7;}
    std::memcpy(field,snapshot.p,length);snapshot.release();
    return length;
}
extern "C" __declspec(dllexport) int64_t bank_unreleased(){return ledger.current;}
