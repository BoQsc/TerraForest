// SPDX-License-Identifier: 0BSD
#include "session_journal.hpp"
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <cstring>
#include <set>

namespace terraforest {
using namespace godot;
namespace {
constexpr uint32_t magic=0x4a534654; // TFSJ
void put32(uint8_t *p,uint32_t n){for(int i=0;i<4;++i)p[i]=uint8_t(n>>(8*i));}
void put64(uint8_t *p,uint64_t n){for(int i=0;i<8;++i)p[i]=uint8_t(n>>(8*i));}
uint32_t get32(const uint8_t *p){uint32_t n=0;for(int i=0;i<4;++i)n|=uint32_t(p[i])<<(8*i);return n;}
uint64_t get64(const uint8_t *p){uint64_t n=0;for(int i=0;i<8;++i)n|=uint64_t(p[i])<<(8*i);return n;}
PackedByteArray hash(const PackedByteArray &bytes){Ref<HashingContext> h;h.instantiate();if(h->start(HashingContext::HASH_SHA256)!=OK||h->update(bytes)!=OK)return {};return h->finish();}
Dictionary refusal(const char *reason){Dictionary d;d["ok"]=false;d["reason"]=reason;return d;}
bool typed(const Dictionary &row,const char *key,Variant::Type type){return row.has(key)&&row[key].get_type()==type;}
}
void NativeSessionJournal::_bind_methods(){
    BIND_CONSTANT(MAX_KEYS);BIND_CONSTANT(MAX_CHANGES);BIND_CONSTANT(MAX_COMMITS);BIND_CONSTANT(MAX_PAYLOAD);
    BIND_CONSTANT(MAX_COMMIT_BYTES);BIND_CONSTANT(MAX_HISTORY_BYTES);BIND_CONSTANT(MAX_BATCH_BYTES);
    BIND_CONSTANT(HEADER_BYTES);BIND_CONSTANT(DIGEST_BYTES);
    ClassDB::bind_method(D_METHOD("configure","world","epoch"),&NativeSessionJournal::configure);
    ClassDB::bind_method(D_METHOD("publish","changes"),&NativeSessionJournal::publish);
    ClassDB::bind_method(D_METHOD("state"),&NativeSessionJournal::state);
    ClassDB::bind_method(D_METHOD("encode_after","sequence","maximum_commits","maximum_bytes"),&NativeSessionJournal::encode_after,DEFVAL(16),DEFVAL(MAX_BATCH_BYTES));
    ClassDB::bind_method(D_METHOD("decode_batch","bytes","expected_sequence"),&NativeSessionJournal::decode_batch);
    ClassDB::bind_method(D_METHOD("close"),&NativeSessionJournal::close);
}
bool NativeSessionJournal::valid_name(const String &value,int maximum){
    if(value.is_empty()||value.length()>maximum||value.to_utf8_buffer().size()!=value.length())return false;
    for(int i=0;i<value.length();++i){const auto c=value[i];if(!((c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'||c=='-'||c=='.'||c=='/'))return false;}
    return value[0]!='/'&&value[value.length()-1]!='/'&&!value.contains("..")&&!value.contains("//");
}
Dictionary NativeSessionJournal::describe(const Change &c){
    Dictionary d;d["key"]=c.key;d["codec"]=c.codec;d["version"]=c.version;d["expected"]=c.expected;
    d["revision"]=c.revision;d["removed"]=c.removed;d["payload"]=c.payload;return d;
}
bool NativeSessionJournal::configure(const Bytes &world,int64_t epoch){
    std::lock_guard<std::mutex> lock(mutex_);if(!world_.is_empty()||world.size()!=32||epoch<1)return false;
    world_=world;epoch_=epoch;return true;
}
Dictionary NativeSessionJournal::publish(const Array &changes){
    std::lock_guard<std::mutex> lock(mutex_);
    if(world_.is_empty()||sequence_==INT64_MAX||changes.is_empty()||changes.size()>MAX_CHANGES)return refusal("invalid_commit");
    Commit staged;staged.sequence=sequence_+1;staged.bytes=16;std::set<String> keys;size_t additions=0;
    for(int i=0;i<changes.size();++i){
        if(changes[i].get_type()!=Variant::DICTIONARY)return refusal("invalid_change");const Dictionary row=changes[i];
        if(row.size()!=7||!typed(row,"key",Variant::STRING)||!typed(row,"codec",Variant::STRING)||!typed(row,"version",Variant::INT)||!typed(row,"expected",Variant::INT)||!typed(row,"revision",Variant::INT)||!typed(row,"removed",Variant::BOOL)||!typed(row,"payload",Variant::PACKED_BYTE_ARRAY))return refusal("invalid_change");
        Change c;c.key=row["key"];c.codec=row["codec"];c.version=row["version"];c.expected=row["expected"];c.revision=row["revision"];c.removed=row["removed"];c.payload=row["payload"];
        if(!valid_name(c.key,128)||!valid_name(c.codec,64)||c.version<1||c.version>UINT32_MAX||c.expected<0||c.revision<=c.expected||c.payload.size()>MAX_PAYLOAD||(c.removed&&!c.payload.is_empty())||(!c.removed&&c.payload.is_empty())||!keys.insert(c.key).second)return refusal("invalid_change");
        const auto head=heads_.find(c.key);
        if(head==heads_.end()){if(c.expected!=0)return refusal("stale_revision");++additions;}
        else if(c.expected!=head->second.revision||c.codec!=head->second.codec||c.version!=head->second.version)return refusal("stale_revision");
        staged.bytes+=36+c.key.length()+c.codec.length()+c.payload.size();
        if(staged.bytes>MAX_COMMIT_BYTES-HEADER_BYTES-DIGEST_BYTES)return refusal("commit_capacity");
        staged.changes.push_back(std::move(c));
    }
    if(heads_.size()+additions>MAX_KEYS)return refusal("key_capacity");
    for(const auto &c:staged.changes)heads_[c.key]={c.codec,c.version,c.revision};
    sequence_=staged.sequence;bytes_+=staged.bytes;history_.push_back(std::move(staged));
    // Slow subscribers cannot block authoritative gameplay or grow history.
    // Their next read explicitly requires a fresh baseline instead of skipping.
    while(history_.size()>MAX_COMMITS||bytes_>MAX_HISTORY_BYTES){floor_=history_.front().sequence;bytes_-=history_.front().bytes;history_.pop_front();}
    Dictionary d;d["ok"]=true;d["sequence"]=sequence_;d["floor"]=floor_;return d;
}
Dictionary NativeSessionJournal::state() const{
    std::lock_guard<std::mutex> lock(mutex_);Dictionary d;d["configured"]=!world_.is_empty();d["world"]=world_;d["epoch"]=epoch_;d["sequence"]=sequence_;d["floor"]=floor_;d["commits"]=int64_t(history_.size());d["keys"]=int64_t(heads_.size());d["bytes"]=bytes_;return d;
}
Dictionary NativeSessionJournal::encode_after(int64_t cursor,int64_t maximum_commits,int64_t maximum_bytes) const{
    std::lock_guard<std::mutex> lock(mutex_);
    if(world_.is_empty()||cursor<0||cursor>sequence_||maximum_commits<1||maximum_commits>MAX_COMMITS||maximum_bytes<HEADER_BYTES+DIGEST_BYTES||maximum_bytes>MAX_BATCH_BYTES)return refusal("invalid_cursor");
    if(cursor<floor_)return refusal("baseline_required");
    int64_t size=HEADER_BYTES+DIGEST_BYTES,end=cursor;std::vector<const Commit *> chosen;
    for(const auto &commit:history_){
        if(commit.sequence<=cursor)continue;
        if(int64_t(chosen.size())==maximum_commits||size+commit.bytes>maximum_bytes)break;
        chosen.push_back(&commit);size+=commit.bytes;end=commit.sequence;
    }
    if(end==cursor&&cursor!=sequence_)return refusal("batch_capacity");
    Bytes bytes;if(bytes.resize(size)!=OK)return refusal("allocation");bytes.fill(0);auto *p=bytes.ptrw();
    put32(p,magic);put32(p+4,1);std::memcpy(p+8,world_.ptr(),32);put64(p+40,epoch_);put64(p+48,cursor);put64(p+56,end);put32(p+64,chosen.size());put32(p+68,size);
    int64_t offset=HEADER_BYTES;
    for(const auto *commit:chosen){
        put64(p+offset,commit->sequence);put32(p+offset+8,commit->changes.size());offset+=16;
        for(const auto &c:commit->changes){
            put32(p+offset,c.key.length());put32(p+offset+4,c.codec.length());put32(p+offset+8,c.version);put32(p+offset+12,c.removed?1:0);
            put64(p+offset+16,c.expected);put64(p+offset+24,c.revision);put32(p+offset+32,c.payload.size());offset+=36;
            const auto key=c.key.utf8(),codec=c.codec.utf8();std::memcpy(p+offset,key.get_data(),key.length());offset+=key.length();std::memcpy(p+offset,codec.get_data(),codec.length());offset+=codec.length();
            if(!c.payload.is_empty())std::memcpy(p+offset,c.payload.ptr(),c.payload.size());offset+=c.payload.size();
        }
    }
    const auto checksum=hash(bytes.slice(0,size-DIGEST_BYTES));if(checksum.size()!=DIGEST_BYTES)return refusal("hash_failure");std::memcpy(bytes.ptrw()+size-DIGEST_BYTES,checksum.ptr(),DIGEST_BYTES);
    Dictionary d;d["ok"]=true;d["bytes"]=bytes;d["after"]=cursor;d["through"]=end;d["current"]=sequence_;d["complete"]=end==sequence_;return d;
}
Dictionary NativeSessionJournal::decode_batch(const Bytes &bytes,int64_t expected_sequence) const{
    std::lock_guard<std::mutex> lock(mutex_);
    if(world_.is_empty()||expected_sequence<0||bytes.size()<HEADER_BYTES+DIGEST_BYTES||bytes.size()>MAX_BATCH_BYTES)return refusal("invalid_batch");
    const auto *p=bytes.ptr();const int64_t limit=bytes.size()-DIGEST_BYTES;
    if(get32(p)!=magic||get32(p+4)!=1||std::memcmp(p+8,world_.ptr(),32)||get64(p+40)!=uint64_t(epoch_)||get64(p+48)!=uint64_t(expected_sequence)||get32(p+68)!=bytes.size()||get64(p+72)||hash(bytes.slice(0,limit))!=bytes.slice(limit))return refusal("invalid_identity_or_digest");
    const uint32_t count=get32(p+64);const uint64_t through=get64(p+56);
    if(count>MAX_COMMITS||through>INT64_MAX||through!=uint64_t(expected_sequence)+count)return refusal("invalid_sequence");
    int64_t offset=HEADER_BYTES;Array commits;std::map<String,Head> projected;
    for(uint32_t index=0;index<count;++index){
        if(offset>limit-16)return refusal("truncated_commit");const uint64_t sequence=get64(p+offset);const uint32_t changes=get32(p+offset+8);
        if(sequence!=uint64_t(expected_sequence)+index+1||!changes||changes>MAX_CHANGES||get32(p+offset+12))return refusal("invalid_commit");offset+=16;Array values;std::set<String> keys;
        for(uint32_t i=0;i<changes;++i){
            if(offset>limit-36)return refusal("truncated_change");const uint32_t key_size=get32(p+offset),codec_size=get32(p+offset+4),flags=get32(p+offset+12),size=get32(p+offset+32);
            Change c;c.version=get32(p+offset+8);const uint64_t expected=get64(p+offset+16),revision=get64(p+offset+24);
            if(!key_size||key_size>128||!codec_size||codec_size>64||!c.version||flags>1||size>MAX_PAYLOAD||expected>INT64_MAX||revision>INT64_MAX||revision<=expected||(flags&&size)||(!flags&&!size))return refusal("invalid_change");offset+=36;
            if(int64_t(key_size)+codec_size+size>limit-offset)return refusal("truncated_payload");
            c.key=String::utf8(reinterpret_cast<const char *>(p+offset),key_size);offset+=key_size;c.codec=String::utf8(reinterpret_cast<const char *>(p+offset),codec_size);offset+=codec_size;
            if(c.key.length()!=key_size||c.codec.length()!=codec_size||!valid_name(c.key,128)||!valid_name(c.codec,64)||!keys.insert(c.key).second)return refusal("invalid_name");
            c.expected=expected;c.revision=revision;c.removed=flags;c.payload=bytes.slice(offset,offset+size);offset+=size;
            const auto previous=projected.find(c.key);
            if(previous!=projected.end()&&(previous->second.revision!=c.expected||previous->second.codec!=c.codec||previous->second.version!=c.version))return refusal("invalid_revision_chain");
            projected[c.key]={c.codec,c.version,c.revision};values.append(describe(c));
        }
        Dictionary commit;commit["sequence"]=int64_t(sequence);commit["changes"]=values;commits.append(commit);
    }
    if(offset!=limit)return refusal("trailing_bytes");
    Dictionary d;d["ok"]=true;d["world"]=world_;d["epoch"]=epoch_;d["after"]=expected_sequence;d["through"]=int64_t(through);d["commits"]=commits;return d;
}
void NativeSessionJournal::close(){std::lock_guard<std::mutex> lock(mutex_);world_=Bytes();epoch_=sequence_=floor_=bytes_=0;history_.clear();heads_.clear();}
}
