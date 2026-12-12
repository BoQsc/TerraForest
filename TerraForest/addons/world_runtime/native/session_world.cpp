// SPDX-License-Identifier: 0BSD
#include "session_world.hpp"
#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstring>
#include <limits>
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>

namespace terraforest {
using namespace godot;
namespace {
constexpr uint32_t magic=0x4d574654; // TFWM; different from the private compound save.
constexpr uint32_t message_magic=0x44574654; // TFWD, inside the existing session envelope.
constexpr int header=112,entry_header=56;
constexpr int64_t logical_limit=512ll*1024*1024;
PackedByteArray digest(const PackedByteArray &bytes) {
    Ref<HashingContext> hash;hash.instantiate();
    if(hash->start(HashingContext::HASH_SHA256)!=OK||hash->update(bytes)!=OK)return {};
    return hash->finish();
}
PackedByteArray manifest_digest(const PackedByteArray &bytes) {
    Ref<HashingContext> hash;hash.instantiate();
    if(hash->start(HashingContext::HASH_SHA256)!=OK||hash->update(bytes.slice(0,80))!=OK||hash->update(bytes.slice(header))!=OK)return {};
    return hash->finish();
}
bool valid_digest(const PackedByteArray &bytes) {
    return bytes.size()==32&&std::any_of(bytes.ptr(),bytes.ptr()+32,[](uint8_t v){return v!=0;});
}
bool valid_name(const String &name,bool key) {
    if(name.is_empty()||name.length()>(key?128:96)||name.begins_with("/")||name.ends_with("/"))return false;
    const auto parts=name.split("/",true);
    if(!key&&parts.size()!=1)return false;
    for(int i=0;i<parts.size();++i)if(parts[i].is_empty()||parts[i]=="."||parts[i]=="..")return false;
    for(int i=0;i<name.length();++i){const char32_t c=name[i];
        if(!((c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'||c=='.'||c=='-'||(key&&c=='/')))return false;
    }return true;
}
const wchar_t *wide(const Char16String &text){return reinterpret_cast<const wchar_t*>(text.get_data());}
bool ordinary_ancestors(String path) {
    for(;;){const auto w=path.utf16();const DWORD info=GetFileAttributesW(wide(w));
        if(info!=INVALID_FILE_ATTRIBUTES&&(info&FILE_ATTRIBUTE_REPARSE_POINT))return false;
        if(info==INVALID_FILE_ATTRIBUTES&&GetLastError()!=ERROR_FILE_NOT_FOUND&&GetLastError()!=ERROR_PATH_NOT_FOUND)return false;
        const String parent=path.get_base_dir();if(parent==path||parent.is_empty())return true;path=parent;
    }
}
HANDLE open_file(const String &path,DWORD access,DWORD share,DWORD disposition) {
    const auto w=path.utf16();return CreateFileW(wide(w),access,share,nullptr,disposition,FILE_ATTRIBUTE_NORMAL|FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
}
bool file_size(HANDLE handle,int64_t &size) {
    BY_HANDLE_FILE_INFORMATION info{};LARGE_INTEGER value{};
    if(!GetFileInformationByHandle(handle,&info)||(info.dwFileAttributes&(FILE_ATTRIBUTE_REPARSE_POINT|FILE_ATTRIBUTE_DIRECTORY))||!GetFileSizeEx(handle,&value)||value.QuadPart<0)return false;
    size=value.QuadPart;return true;
}
// The transfer worker owns paths, buffers and publication. Helpers only read
// ordinary files into disjoint buffers. Never invoke Godot on a pool thread.
struct CacheRead {
    Char16String path;
    const wchar_t *filename=nullptr;
    PackedByteArray bytes;
    uint8_t *data=nullptr;
    int64_t size=0;
    int row=0;
    bool ok=false;
};
struct CacheBatch {
    std::vector<CacheRead> reads;
    std::atomic<size_t> next{0};
    void run(){
        for(;;){
            const size_t i=next.fetch_add(1);
            if(i>=reads.size())return;
            auto &job=reads[i];
            HANDLE file=CreateFileW(job.filename,GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,
                                    FILE_ATTRIBUTE_NORMAL|FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
            if(file==INVALID_HANDLE_VALUE)continue;
            int64_t size=0;DWORD got=0;
            job.ok=file_size(file,size)&&size==job.size&&ReadFile(file,job.data,DWORD(size),&got,nullptr)&&got==size;
            CloseHandle(file);
        }
    }
    static void CALLBACK read(PTP_CALLBACK_INSTANCE,void *context,PTP_WORK){
        static_cast<CacheBatch *>(context)->run();
    }
};
// One directory walk under the cache lease. File sizes are only used for
// budget accounting. An inventory hit never marks a product ready. The
// requested content is still opened and hashed against the current manifest.
bool inventory_cache(const String &directory,int64_t budget,std::set<String> &inventory,int64_t &used,int64_t &files,std::vector<String> &children){
    const auto pattern=directory.path_join("*").utf16();
    WIN32_FIND_DATAW entry{};
    HANDLE search=FindFirstFileExW(wide(pattern),FindExInfoBasic,&entry,FindExSearchNameMatch,nullptr,FIND_FIRST_EX_LARGE_FETCH);
    if(search==INVALID_HANDLE_VALUE)return false;
    bool ok=false,lock_seen=false,owner_seen=false;
    for(bool first=true;;first=false){
        if(!first&&!FindNextFileW(search,&entry)){
            ok=GetLastError()==ERROR_NO_MORE_FILES;
            break;
        }
        const String name=String::utf16(reinterpret_cast<const char16_t *>(entry.cFileName));
        if(name=="."||name=="..")continue;
        if(entry.dwFileAttributes&(FILE_ATTRIBUTE_REPARSE_POINT|FILE_ATTRIBUTE_DEVICE))break;
        if(entry.dwFileAttributes&FILE_ATTRIBUTE_DIRECTORY){
            if(name!="derived"&&name!="presentation")break;
            children.push_back(name);continue;
        }
        if(name==".lock"){lock_seen=true;continue;}
        if(name==".world-source"){owner_seen=true;continue;}
        if(++files>2*NativeSessionWorld::MAX_RECORDS)break;
        const String id=name.ends_with(".part")?name.substr(0,name.length()-5):name;
        if(id.length()!=64)break;
        bool valid=true;
        for(int i=0;i<64;++i){
            const char32_t c=id[i];
            if(!((c>='0'&&c<='9')||(c>='a'&&c<='f'))){valid=false;break;}
        }
        if(!valid||entry.nFileSizeHigh||entry.nFileSizeLow>NativeSessionWorld::MAX_RECORD_BYTES||entry.nFileSizeLow>budget-used)break;
        inventory.insert(id); // Both a final file and its prefix count towards the budget.
        used+=entry.nFileSizeLow;
    }
    FindClose(search);
    return ok&&lock_seen&&owner_seen;
}
// Old scene startup put auxiliary data inside an otherwise valid owned CAS.
// Only its two known children may move, after the caller validates the same
// world and holds the exclusive cache lease. Never merge, overwrite or delete
// data, follow links, or admit any other child directory.
bool relocate_legacy_auxiliary(const String &directory,const std::vector<String> &children){
    std::vector<std::pair<String,String>> moves;
    for(const String &child:children){
        if(child!="derived"&&child!="presentation")return false;
        const String source=directory.path_join(child);String destination=directory.trim_suffix(".session-cache")+"."+child;
        if(!ordinary_ancestors(source)||!ordinary_ancestors(destination))return false;
        auto name=destination.utf16();DWORD attributes=GetFileAttributesW(wide(name));
        if(attributes!=INVALID_FILE_ATTRIBUTES){
            if(!(attributes&FILE_ATTRIBUTE_DIRECTORY))return false;
            destination=directory.trim_suffix(".session-cache")+".legacy-"+child;
            if(!ordinary_ancestors(destination))return false;name=destination.utf16();attributes=GetFileAttributesW(wide(name));
            if(attributes!=INVALID_FILE_ATTRIBUTES)return false;
        }
        if(GetLastError()!=ERROR_FILE_NOT_FOUND&&GetLastError()!=ERROR_PATH_NOT_FOUND)return false;
        moves.emplace_back(source,destination);
    }
    for(const auto &[source,destination]:moves){const auto from=source.utf16(),to=destination.utf16();if(!MoveFileW(wide(from),wide(to)))return false;}
    return true;
}
bool seek(HANDLE handle,int64_t offset){LARGE_INTEGER value{};value.QuadPart=offset;return SetFilePointerEx(handle,value,nullptr,FILE_BEGIN);}
PackedByteArray hash_file(HANDLE handle,int64_t size) {
    if(!seek(handle,0))return {};
    Ref<HashingContext> hash;hash.instantiate();if(hash->start(HashingContext::HASH_SHA256)!=OK)return {};
    PackedByteArray block;if(block.resize(std::min<int64_t>(size,65536))!=OK)return {};
    for(int64_t offset=0;offset<size;){const DWORD count=DWORD(std::min<int64_t>(65536,size-offset));DWORD got=0;
        if(!ReadFile(handle,block.ptrw(),count,&got,nullptr)||got!=count)return {};
        if(hash->update(count==block.size()?block:block.slice(0,count))!=OK)return {};offset+=count;
    }return hash->finish();
}
bool write_all(HANDLE handle,const PackedByteArray &bytes){DWORD wrote=0;return WriteFile(handle,bytes.ptr(),DWORD(bytes.size()),&wrote,nullptr)&&wrote==bytes.size();}
}

void NativeSessionWorld::_bind_methods() {
    BIND_CONSTANT(PROFILE);BIND_CONSTANT(WIRE_VERSION);BIND_CONSTANT(CRITICAL);BIND_CONSTANT(ROOT);BIND_CONSTANT(MAX_RECORDS);
    BIND_CONSTANT(MAX_RECORD_BYTES);BIND_CONSTANT(MAX_MANIFEST_BYTES);BIND_CONSTANT(MAX_CHUNK_BYTES);BIND_CONSTANT(MAX_PENDING);
    BIND_CONSTANT(MAX_SPAN_BYTES);BIND_CONSTANT(MAX_MESSAGE_BYTES);
    BIND_CONSTANT(MANIFEST_PART);BIND_CONSTANT(REQUEST_RECORD);BIND_CONSTANT(RECORD_PART);BIND_CONSTANT(RECORD_ACK);BIND_CONSTANT(RECORD_END);BIND_CONSTANT(RECORD_COMMITTED);BIND_CONSTANT(REQUEST_SMALL);
    ClassDB::bind_method(D_METHOD("encode_manifest","world","epoch","watermark","records"),&NativeSessionWorld::encode_manifest);
    ClassDB::bind_method(D_METHOD("decode_manifest","bytes"),&NativeSessionWorld::decode_manifest);
    ClassDB::bind_method(D_METHOD("inspect_manifest","bytes"),&NativeSessionWorld::inspect_manifest);
    ClassDB::bind_method(D_METHOD("prepare_source","world","epoch","watermark","sources"),&NativeSessionWorld::prepare_source);
    ClassDB::bind_method(D_METHOD("source_manifest"),&NativeSessionWorld::source_manifest);
    ClassDB::bind_method(D_METHOD("source_record_size","digest"),&NativeSessionWorld::source_record_size);
    ClassDB::bind_method(D_METHOD("read_source_record","digest"),&NativeSessionWorld::read_source_record);
    ClassDB::bind_method(D_METHOD("frame_message","kind","nonce","digest","offset","body"),&NativeSessionWorld::frame_message);
    ClassDB::bind_method(D_METHOD("unframe_message","bytes"),&NativeSessionWorld::unframe_message);
    ClassDB::bind_method(D_METHOD("open_cache","absolute_directory","manifest","budget_bytes"),&NativeSessionWorld::open_cache);
    ClassDB::bind_method(D_METHOD("missing_records","maximum","critical_only"),&NativeSessionWorld::missing_records,DEFVAL(64),DEFVAL(false));
    ClassDB::bind_method(D_METHOD("request_named_products","keys"),&NativeSessionWorld::request_named_products);
    ClassDB::bind_method(D_METHOD("begin_record","digest"),&NativeSessionWorld::begin_record);
    ClassDB::bind_method(D_METHOD("probe_record","digest"),&NativeSessionWorld::probe_record);
    ClassDB::bind_method(D_METHOD("append_record","digest","offset","bytes"),&NativeSessionWorld::append_record);
    ClassDB::bind_method(D_METHOD("append_span","digest","offset","bytes"),&NativeSessionWorld::append_span);
    ClassDB::bind_method(D_METHOD("finish_record","digest"),&NativeSessionWorld::finish_record);
    ClassDB::bind_method(D_METHOD("discard_record","digest"),&NativeSessionWorld::discard_record);
    ClassDB::bind_method(D_METHOD("pause_records"),&NativeSessionWorld::pause_records);
    ClassDB::bind_method(D_METHOD("import_record","bytes"),&NativeSessionWorld::import_record);
    ClassDB::bind_method(D_METHOD("read_product","digest"),&NativeSessionWorld::read_product);
    ClassDB::bind_method(D_METHOD("has_product","digest"),&NativeSessionWorld::has_product);
    ClassDB::bind_method(D_METHOD("request_product","digest"),&NativeSessionWorld::request_product);
    ClassDB::bind_method(D_METHOD("read_named_product","key"),&NativeSessionWorld::read_named_product);
    ClassDB::bind_method(D_METHOD("root_archive_path"),&NativeSessionWorld::root_archive_path);
    ClassDB::bind_method(D_METHOD("read_record","digest","offset","maximum"),&NativeSessionWorld::read_record,DEFVAL(MAX_CHUNK_BYTES));
    ClassDB::bind_method(D_METHOD("state"),&NativeSessionWorld::state);
    ClassDB::bind_method(D_METHOD("close"),&NativeSessionWorld::close);
}

NativeSessionWorld::Bytes NativeSessionWorld::encode_manifest(const Bytes &world,int64_t epoch,int64_t watermark,const Array &values) const {
    Bytes unused;
    return encode_views(world,epoch,watermark,values,{},unused);
}
NativeSessionWorld::Bytes NativeSessionWorld::encode_views(const Bytes &world,int64_t epoch,int64_t watermark,const Array &values,
                                                          const std::set<String> &regional_keys,Bytes &regional) {
    if(!valid_digest(world)||epoch<=0||watermark<0||values.is_empty()||values.size()>MAX_RECORDS)return {};
    std::map<String,Record> sorted;std::map<String,int64_t> sizes;int64_t length=header,total=0;int roots=0;
    for(int i=0;i<values.size();++i){
        if(values[i].get_type()!=Variant::DICTIONARY)return {};const Dictionary value=values[i];
        for(const char *key:{"key","codec","version","flags","bytes","digest"})if(!value.has(key))return {};
        if(value["key"].get_type()!=Variant::STRING||value["codec"].get_type()!=Variant::STRING||value["digest"].get_type()!=Variant::PACKED_BYTE_ARRAY)return {};
        for(const char *key:{"version","flags","bytes"})if(value[key].get_type()!=Variant::INT)return {};
        const int64_t version=value["version"],flags=value["flags"],size=value["bytes"];
        Record record;record.key=value["key"];record.codec=value["codec"];record.digest=value["digest"];
        if(!valid_name(record.key,true)||!valid_name(record.codec,false)||!valid_digest(record.digest)||version<1||uint64_t(version)>UINT32_MAX||flags<0||(flags&~3)||size<1||size>MAX_RECORD_BYTES||sorted.count(record.key))return {};
        if(flags&ROOT){if(!(flags&CRITICAL))return {};if(++roots>1)return {};}
        const String id=record.digest.hex_encode();if(sizes.count(id)&&sizes[id]!=size)return {};sizes[id]=size;
        record.version=uint32_t(version);record.flags=uint32_t(flags);record.size=size;sorted.emplace(record.key,record);
        total+=size;length+=entry_header+record.key.length()+record.codec.length();
        if(total>logical_limit||length>MAX_MANIFEST_BYTES)return {};
    }
    if(roots!=1)return {};
    Bytes out;if(out.resize(length)!=OK)return {};
    out.fill(0);out.encode_u32(0,magic);out.encode_u32(4,PROFILE);out.encode_u32(8,uint32_t(sorted.size()));
    std::memcpy(out.ptrw()+16,world.ptr(),32);out.encode_u64(48,uint64_t(epoch));out.encode_u64(56,uint64_t(watermark));out.encode_u64(64,uint64_t(total));
    int64_t offset=header;
    std::vector<int64_t> deferred;
    for(const auto &[key,r]:sorted){
        if(r.flags==CRITICAL&&r.version==1&&regional_keys.count(key))deferred.push_back(offset+8);
        out.encode_u16(offset,uint16_t(key.length()));out.encode_u16(offset+2,uint16_t(r.codec.length()));out.encode_u32(offset+4,r.version);out.encode_u32(offset+8,r.flags);out.encode_u64(offset+16,uint64_t(r.size));std::memcpy(out.ptrw()+offset+24,r.digest.ptr(),32);offset+=entry_header;
        for(const String &name:{key,r.codec}){const auto text=name.utf8();std::memcpy(out.ptrw()+offset,text.get_data(),name.length());offset+=name.length();}
    }
    const auto hash=manifest_digest(out);if(hash.size()!=32)return {};std::memcpy(out.ptrw()+80,hash.ptr(),32);
    // Both views share one sorted catalog and the same pinned product readers.
    // Only the local owner's explicit v1 readiness bits differ. Never defer a root.
    if(!deferred.empty()){
        regional=out;
        for(const auto at:deferred)regional.encode_u32(at,0);
        const auto id=manifest_digest(regional);if(id.size()!=32)return {};
        std::memcpy(regional.ptrw()+80,id.ptr(),32);
    }
    return out;
}

bool NativeSessionWorld::parse(const Bytes &bytes,std::vector<Record> &records) {
    if(bytes.size()<header||bytes.size()>MAX_MANIFEST_BYTES||bytes.decode_u32(0)!=magic||bytes.decode_u32(4)!=PROFILE||bytes.decode_u32(12)||bytes.decode_u64(72)||!valid_digest(bytes.slice(16,48)))return false;
    const auto count=bytes.decode_u32(8);const auto epoch=bytes.decode_u64(48),watermark=bytes.decode_u64(56),expected=bytes.decode_u64(64);
    if(!count||count>MAX_RECORDS||!epoch||epoch>INT64_MAX||watermark>INT64_MAX||expected>logical_limit||manifest_digest(bytes)!=bytes.slice(80,112))return false;
    int64_t offset=header,total=0;int roots=0;String previous;std::map<String,int64_t> sizes;
    records.clear();records.reserve(count);
    for(uint32_t i=0;i<count;++i){
        if(offset>bytes.size()-entry_header)return false;
        const auto keylen=bytes.decode_u16(offset),codeclen=bytes.decode_u16(offset+2);Record r;
        r.version=bytes.decode_u32(offset+4);r.flags=bytes.decode_u32(offset+8);const auto size=bytes.decode_u64(offset+16);
        if(!keylen||keylen>128||!codeclen||codeclen>96||!r.version||(r.flags&~3)||bytes.decode_u32(offset+12)||!size||size>MAX_RECORD_BYTES||offset+entry_header+keylen+codeclen>bytes.size())return false;
        r.size=int64_t(size);r.digest=bytes.slice(offset+24,offset+56);offset+=entry_header;
        r.key=String::utf8(reinterpret_cast<const char*>(bytes.ptr()+offset),keylen);offset+=keylen;
        r.codec=String::utf8(reinterpret_cast<const char*>(bytes.ptr()+offset),codeclen);offset+=codeclen;
        if(r.key.length()!=keylen||r.codec.length()!=codeclen||!valid_name(r.key,true)||!valid_name(r.codec,false)||!valid_digest(r.digest)||(i&&r.key<=previous))return false;
        if(r.flags&ROOT){if(!(r.flags&CRITICAL)||++roots>1)return false;}
        const String id=r.digest.hex_encode();if(sizes.count(id)&&sizes[id]!=r.size)return false;sizes[id]=r.size;
        total+=r.size;if(total>logical_limit)return false;previous=r.key;records.push_back(r);
    }
    return roots==1&&offset==bytes.size()&&total==int64_t(expected);
}

Dictionary NativeSessionWorld::decode_manifest(const Bytes &bytes) const {
    Dictionary result;result["ok"]=false;std::vector<Record> records;if(!parse(bytes,records))return result;
    Array values;for(const auto &r:records){Dictionary value;value["key"]=r.key;value["codec"]=r.codec;value["version"]=r.version;value["flags"]=r.flags;value["bytes"]=r.size;value["digest"]=r.digest;values.push_back(value);}
    result=anchor(bytes,records);result["records"]=values;return result;
}

Dictionary NativeSessionWorld::anchor(const Bytes &bytes,const std::vector<Record> &records) {
    Dictionary result;int64_t critical=0;
    for(const auto &r:records){if(r.flags&ROOT)result["root_digest"]=r.digest;if(r.flags&CRITICAL)critical+=r.size;}
    result["ok"]=true;result["profile"]=PROFILE;result["world"]=bytes.slice(16,48);result["epoch"]=int64_t(bytes.decode_u64(48));result["watermark"]=int64_t(bytes.decode_u64(56));result["bytes"]=int64_t(bytes.decode_u64(64));result["identity"]=digest(bytes);result["count"]=int64_t(records.size());result["critical_bytes"]=critical;return result;
}
Dictionary NativeSessionWorld::inspect_manifest(const Bytes &bytes) const {
    std::vector<Record> records;if(parse(bytes,records))return anchor(bytes,records);Dictionary result;result["ok"]=false;return result;
}
bool NativeSessionWorld::prepare_source(const Bytes &world,int64_t epoch,int64_t watermark,const Array &sources) {
    // Product owners retain their own codecs and storage. This bounded native
    // registry holds local reader capabilities, never remote paths or methods.
    std::lock_guard<std::mutex> lock(mutex_);
    if(source_closing_||lease_||!source_manifest_.is_empty()||sources.is_empty()||sources.size()>64)return false;
    Array values;std::map<String,Reader> readers;std::set<String> regional_keys;
    for(int i=0;i<sources.size();++i){
        if(sources[i].get_type()!=Variant::DICTIONARY)return false;const Dictionary source=sources[i];
        if(!source.has("reader")||!source.has("records")||source["reader"].get_type()!=Variant::CALLABLE||source["records"].get_type()!=Variant::ARRAY)return false;
        const Callable reader=source["reader"];const Array products=source["records"];if(!reader.is_valid()||products.size()>MAX_RECORDS-values.size())return false;
        if(source.has("regional_codec")&&source["regional_codec"].get_type()!=Variant::STRING)return false;
        const String codec=source.get("regional_codec",String());
        for(int j=0;j<products.size();++j){
            if(products[j].get_type()!=Variant::DICTIONARY)return false;const Dictionary product=products[j];
            if(!product.has("digest")||!product.has("bytes")||product["digest"].get_type()!=Variant::PACKED_BYTE_ARRAY||product["bytes"].get_type()!=Variant::INT)return false;
            const Bytes hash=product["digest"];const int64_t size=product["bytes"];if(!valid_digest(hash)||size<1||size>MAX_RECORD_BYTES)return false;
            const String id=hash.hex_encode();if(readers.count(id)&&readers[id].bytes!=size)return false;
            if(!codec.is_empty()&&product.get("codec",String())==Variant(codec)&&product.get("key",Variant()).get_type()==Variant::STRING)
                regional_keys.insert(String(product["key"]));
            readers.emplace(id,Reader{reader,size});values.push_back(product);
        }
    }
    Bytes regional;
    Bytes manifest=encode_views(world,epoch,watermark,values,regional_keys,regional);if(manifest.is_empty())return false;
    regional_manifest_=regional;
    source_manifest_=manifest;source_readers_=std::move(readers);return true;
}
NativeSessionWorld::Bytes NativeSessionWorld::source_manifest() const {std::lock_guard<std::mutex> lock(mutex_);return source_manifest_;}
NativeSessionWorld::Bytes NativeSessionWorld::regional_manifest() const {std::lock_guard<std::mutex> lock(mutex_);return regional_manifest_;}
int64_t NativeSessionWorld::source_record_size(const Bytes &hash) const {
    std::lock_guard<std::mutex> lock(mutex_);const auto found=source_readers_.find(hash.hex_encode());return valid_digest(hash)&&found!=source_readers_.end()?found->second.bytes:-1;
}
NativeSessionWorld::Bytes NativeSessionWorld::read_source_record(const Bytes &hash) {
    Reader reader;Bytes generation;
    {std::lock_guard<std::mutex> lock(mutex_);const auto found=source_readers_.find(hash.hex_encode());
        if(source_closing_||!valid_digest(hash)||found==source_readers_.end())return {};reader=found->second;generation=source_manifest_;++source_reads_;}
    struct ReadGuard {NativeSessionWorld *owner;~ReadGuard(){std::lock_guard<std::mutex> lock(owner->mutex_);if(!--owner->source_reads_)owner->source_idle_.notify_all();}} guard{this};
    if(!reader.callable.is_valid())return {};const Variant value=reader.callable.call(hash);
    if(value.get_type()!=Variant::PACKED_BYTE_ARRAY)return {};const Bytes bytes=value;
    if(bytes.size()!=reader.bytes||digest(bytes)!=hash)return {};
    {std::lock_guard<std::mutex> lock(mutex_);if(source_closing_||source_manifest_!=generation)return {};}
    return bytes;
}
NativeSessionWorld::Bytes NativeSessionWorld::frame_message(int64_t kind,const Bytes &nonce,const Bytes &hash,int64_t offset,const Bytes &body) const {
    if(kind<MANIFEST_PART||kind>REQUEST_SMALL||nonce.size()!=16||!std::any_of(nonce.ptr(),nonce.ptr()+16,[](uint8_t v){return v!=0;})||!valid_digest(hash)||offset<0)return {};
    if(kind==REQUEST_SMALL&&(offset||body.size()%32||body.size()>(SMALL_LIMIT-1)*32))return {};
    const bool data=kind==MANIFEST_PART||kind==RECORD_PART||kind==REQUEST_SMALL;
    const int64_t limit=kind==MANIFEST_PART?MAX_MANIFEST_BYTES:MAX_RECORD_BYTES;
    if(offset>limit||(data&&(body.is_empty()||body.size()>MAX_SPAN_BYTES||body.size()>limit-offset))||(!data&&!body.is_empty()))return {};
    Bytes result;if(result.resize(MESSAGE_HEADER+body.size())!=OK)return {};
    result.fill(0);result.encode_u32(0,message_magic);result.encode_u16(4,WIRE_VERSION);result.encode_u16(6,uint16_t(kind));
    std::memcpy(result.ptrw()+8,nonce.ptr(),16);std::memcpy(result.ptrw()+24,hash.ptr(),32);result.encode_u64(56,uint64_t(offset));
    if(!body.is_empty())std::memcpy(result.ptrw()+MESSAGE_HEADER,body.ptr(),body.size());return result;
}
Dictionary NativeSessionWorld::unframe_message(const Bytes &bytes) const {
    Dictionary result;result["ok"]=false;
    if(bytes.size()<MESSAGE_HEADER||bytes.size()>MAX_MESSAGE_BYTES||bytes.decode_u32(0)!=message_magic||bytes.decode_u16(4)!=WIRE_VERSION||bytes.decode_u64(56)>INT64_MAX)return result;
    const auto kind=bytes.decode_u16(6);const Bytes nonce=bytes.slice(8,24),hash=bytes.slice(24,56),body=bytes.slice(MESSAGE_HEADER);const int64_t offset=int64_t(bytes.decode_u64(56));
    if(frame_message(kind,nonce,hash,offset,body).is_empty())return result;
    result["ok"]=true;result["kind"]=kind;result["nonce"]=nonce;result["digest"]=hash;result["offset"]=offset;result["body"]=body;return result;
}

bool NativeSessionWorld::open_cache(const String &path,const Bytes &manifest,int64_t budget) {
    std::lock_guard<std::mutex> lock(mutex_);std::vector<Record> records;
    const String directory=path.replace("\\","/").simplify_path();
    if(lease_||!source_manifest_.is_empty()||!path.is_absolute_path()||!directory.ends_with(".session-cache")||!ordinary_ancestors(directory)||!parse(manifest,records)||budget<1024||budget>logical_limit)return false;
    int64_t critical=0;for(const auto &r:records)if(r.flags&CRITICAL)critical+=r.size;if(critical>budget)return false;
    if(DirAccess::make_dir_recursive_absolute(directory)!=OK||!ordinary_ancestors(directory))return false;
    HANDLE lease=open_file(directory.path_join(".lock"),GENERIC_READ|GENERIC_WRITE,0,OPEN_ALWAYS);
    if(lease==INVALID_HANDLE_VALUE)return false;int64_t lease_size=0;
    if(!file_size(lease,lease_size)){CloseHandle(lease);return false;}
    auto dir=DirAccess::open(directory);if(dir.is_null()){CloseHandle(lease);return false;}
    const String owner_path=directory.path_join(".world-source");const bool existing=dir->file_exists(".world-source");
    if(!existing&&(dir->get_files().size()!=1||!dir->get_directories().is_empty())){CloseHandle(lease);return false;}
    HANDLE owner=open_file(owner_path,GENERIC_READ|GENERIC_WRITE,0,existing?OPEN_EXISTING:CREATE_NEW);
    if(owner==INVALID_HANDLE_VALUE){CloseHandle(lease);return false;}
    int64_t size=0;bool valid=file_size(owner,size);const Bytes world=manifest.slice(16,48);
    if(existing){Bytes actual;actual.resize(32);DWORD got=0;valid=valid&&size==32&&ReadFile(owner,actual.ptrw(),32,&got,nullptr)&&got==32&&actual==world;}
    else valid=valid&&write_all(owner,world)&&FlushFileBuffers(owner);
    CloseHandle(owner);
    int64_t used=0;
    std::set<String> inventory;
    std::vector<String> children;
    int64_t files=0;
    const auto started=std::chrono::steady_clock::now();
    if(valid)valid=inventory_cache(directory,budget,inventory,used,files,children);
    if(valid)valid=relocate_legacy_auxiliary(directory,children);
    if(!valid){CloseHandle(lease);return false;}
    inventory_us_=std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now()-started).count();
    inventory_files_=files;
    directory_=directory;lease_=lease;budget_=budget;used_=used;records_=std::move(records);manifest_id_=digest(manifest);
    for(size_t i=0;i<records_.size();++i){auto &r=records_[i];const String id=r.digest.hex_encode();expected_[id]=r.size;named_[r.key]=i;
        r.cache_id=id;r.known_absent=!inventory.count(id);
        product_records_[id].push_back(i);missing_all_.insert(i);if(r.flags&CRITICAL)missing_critical_.insert(i);if(r.flags&ROOT)root_digest_=r.digest;}return true;
}

void NativeSessionWorld::mark_complete_locked(const String &id,bool complete){
    if(complete)complete_[id]=++publication_;else complete_.erase(id);
    const auto found=product_records_.find(id);if(found==product_records_.end())return;
    for(size_t index:found->second){
        if(complete){missing_all_.erase(index);missing_critical_.erase(index);demanded_.erase(index);}
        else {missing_all_.insert(index);if(records_[index].flags&CRITICAL)missing_critical_.insert(index);}
    }
}

void NativeSessionWorld::demand_locked(const String &id){
    const auto found=product_records_.find(id);if(found==product_records_.end())return;
    for(size_t index:found->second)if(missing_all_.count(index))demanded_.insert(index);
}
bool NativeSessionWorld::request_named_products(const PackedStringArray &keys){
    std::lock_guard<std::mutex> lock(mutex_);
    if(!lease_||keys.is_empty()||keys.size()>256)return false;
    // Validate the entire bounded request before changing scheduling. Products
    // remain authenticated by the pinned manifest and original cache writer.
    for(int64_t i=0;i<keys.size();++i)if(!named_.count(keys[i]))return false;
    bool ready=true;
    for(int64_t i=0;i<keys.size();++i){const auto &r=records_[named_.at(keys[i])];
        if(!complete_.count(r.cache_id)){demand_locked(r.cache_id);ready=false;}}
    return ready;
}
Dictionary NativeSessionWorld::missing_records(int64_t maximum,bool critical_only) const {
    return missing_window(maximum,critical_only,nullptr);
}
Dictionary NativeSessionWorld::missing_window(int64_t maximum,bool critical_only,const std::set<String> *scheduled) const {
    std::lock_guard<std::mutex> lock(mutex_);Dictionary result;result["ok"]=false;
    if(!lease_||maximum<1||maximum>64)return result;Array records;
    // Critical first, then native regional demand, then ordinary background.
    // Every set is bounded by the authenticated manifest; no transport change.
    std::set<String> selected;
    for(int pass=0;pass<(critical_only?1:3);++pass)for(size_t index:pass==0?missing_critical_:pass==1?demanded_:missing_all_){
        const auto &r=records_[index];if(pass>0&&(r.flags&CRITICAL)||pass==2&&demanded_.count(index))continue;
        if(scheduled&&(scheduled->count(r.cache_id)||!selected.insert(r.cache_id).second))continue;
        Dictionary row;
        if(scheduled){row["id"]=r.cache_id;row["known_absent"]=r.known_absent;}
        else row["key"]=r.key;
        row["digest"]=r.digest;row["bytes"]=r.size;
        if(!scheduled){row["codec"]=r.codec;row["version"]=r.version;row["flags"]=r.flags;}
        records.push_back(row);
        if(records.size()==maximum){result["ok"]=true;result["records"]=records;return result;}
    }result["ok"]=true;result["records"]=records;return result;
}

Dictionary NativeSessionWorld::begin_record(const Bytes &hash) {
    std::lock_guard<std::mutex> lock(mutex_);Dictionary result;result["ok"]=false;
    const String id=hash.hex_encode();if(!lease_||!valid_digest(hash)||!expected_.count(id))return result;
    if(complete_.count(id)){result["ok"]=true;result["ready"]=true;result["offset"]=expected_[id];return result;}
    if(pending_.count(id)){result["ok"]=true;result["ready"]=false;result["offset"]=pending_[id].size;return result;}
    // The census may skip a scheduling probe only. All aliases must probe
    // again after admission, including paused and failed publications.
    for(size_t index:product_records_.at(id))records_[index].known_absent=false;
    const String final=directory_.path_join(id);HANDLE cached=open_file(final,GENERIC_READ,FILE_SHARE_READ,OPEN_EXISTING);
    if(cached!=INVALID_HANDLE_VALUE){int64_t size=0;const bool ordinary=file_size(cached,size);const bool valid=ordinary&&size==expected_[id]&&hash_file(cached,size)==hash;CloseHandle(cached);
        if(valid){mark_complete_locked(id,true);result["ok"]=true;result["ready"]=true;result["offset"]=size;return result;}
        ++rejected_;
        // A corrupt cache product is replaceable; a valid product, foreign path
        // or unexpected file is not. Remove only this verified ordinary CAS
        // object and request its original canonical bytes again.
        if(!ordinary||size!=expected_[id]||size>used_)return result;
        const auto path=final.utf16();if(!DeleteFileW(wide(path)))return result;used_-=size;
    }else if(GetLastError()!=ERROR_FILE_NOT_FOUND)return result;
    if(pending_.size()>=MAX_PENDING)return result;
    HANDLE file=open_file(final+String(".part"),GENERIC_READ|GENERIC_WRITE,0,OPEN_ALWAYS);int64_t size=0;
    if(file==INVALID_HANDLE_VALUE)return result;
    if(!file_size(file,size)||size>expected_[id]||!seek(file,size)){CloseHandle(file);return result;}
    pending_[id]={file,size,expected_[id]};result["ok"]=true;result["ready"]=false;result["offset"]=size;return result;
}

int64_t NativeSessionWorld::probe_window(const Array &rows,std::set<String> &hits) {
    // At most 64 x 64 KiB of scratch. Large records, missing files, prefixes
    // and failed validation use the normal streaming/repair path below.
    if(rows.size()<4||rows.size()>64)return 0;
    CacheBatch batch;
    batch.reads.reserve(rows.size());
    {
        std::lock_guard<std::mutex> lock(mutex_);
        if(!lease_||source_closing_)return 0;
        for(int i=0;i<rows.size();++i){
            const Dictionary row=rows[i];
            const int64_t size=row["bytes"];
            if(bool(row["known_absent"])||size>65536)continue;
            const String id=row["id"];
            if(pending_.count(id)||complete_.count(id))continue;
            auto &job=batch.reads.emplace_back();
            if(job.bytes.resize(size)!=OK){batch.reads.pop_back();continue;}
            job.path=directory_.path_join(id).utf16();job.filename=wide(job.path);
            job.row=i;job.size=size;job.data=job.bytes.ptrw();
        }
        if(batch.reads.size()<4)return 0;
        ++product_reads_; // Keep the lease through verification, including cancellation.
    }
    const auto started=std::chrono::steady_clock::now();
    PTP_WORK work=CreateThreadpoolWork(CacheBatch::read,&batch,nullptr);
    if(work)for(int i=0;i<3;++i)SubmitThreadpoolWork(work);
    batch.run();
    if(work){WaitForThreadpoolWorkCallbacks(work,FALSE);CloseThreadpoolWork(work);}
    for(auto &job:batch.reads){
        const Dictionary row=rows[job.row];
        job.ok=job.ok&&digest(job.bytes)==Bytes(row["digest"]);
    }
    int64_t verified=0;
    std::lock_guard<std::mutex> lock(mutex_);
    probe_us_+=std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now()-started).count();
    if(!source_closing_)for(const auto &job:batch.reads){
        if(!job.ok)continue;
        const Dictionary row=rows[job.row];const String id=row["id"];
        if(pending_.count(id)||complete_.count(id))continue;
        mark_complete_locked(id,true);hits.insert(id);
        ++window_hits_;++reused_records_;reused_bytes_+=job.size;verified+=job.size;
    }
    if(!--product_reads_)source_idle_.notify_all();
    return verified;
}

Dictionary NativeSessionWorld::probe_record(const Bytes &hash) {
    // Enumerate a request window without allocating one open part file per
    // advertised record. Writes still use MAX_PENDING independent handles.
    std::lock_guard<std::mutex> lock(mutex_);Dictionary result;result["ok"]=false;
    const String id=hash.hex_encode();if(!lease_||!valid_digest(hash)||!expected_.count(id))return result;
    result["ready"]=false;result["offset"]=int64_t(0);
    if(complete_.count(id)){result["ok"]=true;result["ready"]=true;result["offset"]=expected_[id];return result;}
    if(pending_.count(id)){result["ok"]=true;result["offset"]=pending_[id].size;return result;}
    const auto started=std::chrono::steady_clock::now();
    HANDLE final=open_file(directory_.path_join(id),GENERIC_READ,FILE_SHARE_READ,OPEN_EXISTING);
    if(final!=INVALID_HANDLE_VALUE){int64_t size=0;const bool ordinary=file_size(final,size),valid=ordinary&&size==expected_[id]&&hash_file(final,size)==hash;CloseHandle(final);
        probe_us_+=std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now()-started).count();
        if(valid){++reused_records_;reused_bytes_+=size;mark_complete_locked(id,true);result["ok"]=true;result["ready"]=true;result["offset"]=size;return result;}
        ++rejected_;if(!ordinary||size!=expected_[id]||size>used_)return result;
        const auto path=directory_.path_join(id).utf16();if(!DeleteFileW(wide(path)))return result;used_-=size;
    }else if(GetLastError()!=ERROR_FILE_NOT_FOUND)return result;
    HANDLE part=open_file(directory_.path_join(id)+String(".part"),GENERIC_READ,FILE_SHARE_READ,OPEN_EXISTING);
    if(part!=INVALID_HANDLE_VALUE){int64_t size=0;const bool valid=file_size(part,size)&&size<=expected_[id];CloseHandle(part);if(!valid)return result;result["offset"]=size;}
    else if(GetLastError()!=ERROR_FILE_NOT_FOUND)return result;
    result["ok"]=true;return result;
}

bool NativeSessionWorld::append_record(const Bytes &hash,int64_t offset,const Bytes &bytes) {
    std::lock_guard<std::mutex> lock(mutex_);const String id=hash.hex_encode();
    if(!lease_||!valid_digest(hash)||!pending_.count(id)||offset<0||bytes.is_empty()||bytes.size()>MAX_CHUNK_BYTES)return false;
    auto &part=pending_[id];HANDLE file=static_cast<HANDLE>(part.handle);
    if(offset<part.size){if(offset>part.size-bytes.size()||!seek(file,offset))return false;Bytes previous;previous.resize(bytes.size());DWORD got=0;
        const bool same=ReadFile(file,previous.ptrw(),DWORD(bytes.size()),&got,nullptr)&&got==bytes.size()&&previous==bytes;seek(file,part.size);return same;}
    if(offset!=part.size||bytes.size()>part.expected-part.size||bytes.size()>budget_-used_||!seek(file,part.size)||!write_all(file,bytes))return false;
    part.size+=bytes.size();used_+=bytes.size();return true;
}

bool NativeSessionWorld::append_span(const Bytes &hash,int64_t offset,const Bytes &bytes) {
    if(offset<0||bytes.is_empty()||bytes.size()>MAX_SPAN_BYTES||offset>MAX_RECORD_BYTES-bytes.size())return false;
    for(int64_t begin=0;begin<bytes.size();begin+=MAX_CHUNK_BYTES)
        if(!append_record(hash,offset+begin,bytes.slice(begin,std::min<int64_t>(begin+MAX_CHUNK_BYTES,bytes.size()))))return false;
    return true;
}

bool NativeSessionWorld::finish_record(const Bytes &hash) {
    std::lock_guard<std::mutex> lock(mutex_);const String id=hash.hex_encode();
    if(!lease_||!valid_digest(hash))return false;if(complete_.count(id))return true;
    if(!pending_.count(id))return false;auto &part=pending_[id];
    if(part.size!=part.expected)return false;HANDLE file=static_cast<HANDLE>(part.handle);
    if(hash_file(file,part.size)!=hash){++rejected_;return false;}
    // These content-addressed downloads are reconstructible cache products,
    // never the authority's durable world/profile checkpoint. Publish verified
    // bytes atomically without a device flush per tiny product. A fresh owner
    // probes size/hash before reuse; interrupted or corrupt bytes stay missing
    // and are fetched again. The cache lineage marker remains flushed once.
    if(!CloseHandle(file))return false;part.handle=nullptr;
    const auto from=(directory_.path_join(id)+String(".part")).utf16(),to=directory_.path_join(id).utf16();
    if(!MoveFileExW(wide(from),wide(to),0)){pending_.erase(id);return false;}
    pending_.erase(id);mark_complete_locked(id,true);return true;
}

bool NativeSessionWorld::discard_record(const Bytes &hash) {
    std::lock_guard<std::mutex> lock(mutex_);const String id=hash.hex_encode();
    if(!lease_||!valid_digest(hash)||!pending_.count(id)||complete_.count(id))return false;
    auto &part=pending_[id];const int64_t size=part.size;
    if(part.handle){CloseHandle(static_cast<HANDLE>(part.handle));part.handle=nullptr;}
    const auto path=(directory_.path_join(id)+String(".part")).utf16();
    if(!DeleteFileW(wide(path))){
        part.handle=open_file(directory_.path_join(id)+String(".part"),GENERIC_READ|GENERIC_WRITE,0,OPEN_EXISTING);
        if(part.handle==INVALID_HANDLE_VALUE){part.handle=nullptr;pending_.erase(id);}return false;
    }
    used_-=size;pending_.erase(id);return true;
}

bool NativeSessionWorld::import_record(const Bytes &bytes) {
    // Local/native-owner admission only. Network traffic uses bounded append;
    // no full product is required in a network packet or a scene callback.
    if(bytes.is_empty()||bytes.size()>MAX_RECORD_BYTES)return false;
    const Bytes hash=digest(bytes);const Dictionary begin=begin_record(hash);
    if(!bool(begin.get("ok",false)))return false;if(bool(begin.get("ready",false)))return true;
    for(int64_t offset=int64_t(begin["offset"]);offset<bytes.size();offset+=MAX_CHUNK_BYTES)
        if(!append_record(hash,offset,bytes.slice(offset,std::min<int64_t>(offset+MAX_CHUNK_BYTES,bytes.size()))))return false;
    return finish_record(hash);
}

bool NativeSessionWorld::has_product(const Bytes &hash) const {
    std::lock_guard<std::mutex> lock(mutex_);
    return lease_&&valid_digest(hash)&&complete_.count(hash.hex_encode());
}
bool NativeSessionWorld::request_product(const Bytes &hash) {
    if(!valid_digest(hash))return false;
    const String id=hash.hex_encode();
    std::lock_guard<std::mutex> lock(mutex_);
    if(source_closing_||!lease_||!expected_.count(id))return false;
    if(complete_.count(id))return true;
    demand_locked(id);
    return false;
}
NativeSessionWorld::Bytes NativeSessionWorld::read_product(const Bytes &hash) {
    const String id=hash.hex_encode();String path;int64_t expected=0;uint64_t publication=0;
    {std::lock_guard<std::mutex> lock(mutex_);const auto found=expected_.find(id);
        if(source_closing_||!lease_||!valid_digest(hash)||found==expected_.end())return {};
        const auto ready=complete_.find(id);if(ready==complete_.end()){demand_locked(id);return {};}
        path=directory_.path_join(id);expected=found->second;publication=ready->second;++product_reads_;}
    // Immutable products may be read concurrently. Never hold the readiness
    // mutex across filesystem or hash work: scene queries share this owner.
    // Closing waits for these readers before releasing the cache's lease.
    struct ReadGuard {NativeSessionWorld *owner;~ReadGuard(){std::lock_guard<std::mutex> lock(owner->mutex_);if(!--owner->product_reads_)owner->source_idle_.notify_all();}} guard{this};
    HANDLE file=open_file(path,GENERIC_READ,FILE_SHARE_READ,OPEN_EXISTING);
    const DWORD error=file==INVALID_HANDLE_VALUE?GetLastError():ERROR_SUCCESS;
    int64_t size=0;Bytes bytes;
    if(file!=INVALID_HANDLE_VALUE&&file_size(file,size)&&size==expected&&bytes.resize(size)==OK){DWORD got=0;
        if(!ReadFile(file,bytes.ptrw(),DWORD(size),&got,nullptr)||got!=size||digest(bytes)!=hash)bytes.clear();}
    if(file!=INVALID_HANDLE_VALUE)CloseHandle(file);
    {std::lock_guard<std::mutex> lock(mutex_);
        if(source_closing_)return {};
        const auto current=complete_.find(id);
        // An older failed read must not revoke a subsequent repaired product
        // or subtract the same missing file from disk accounting twice.
        if(bytes.is_empty()&&current!=complete_.end()&&current->second==publication){
            if((error==ERROR_FILE_NOT_FOUND||error==ERROR_PATH_NOT_FOUND)&&used_>=expected)used_-=expected;
            mark_complete_locked(id,false);demand_locked(id);++rejected_;}}
    return bytes;
}

NativeSessionWorld::Bytes NativeSessionWorld::read_named_product(const String &key) {
    Bytes hash;
    {std::lock_guard<std::mutex> lock(mutex_);if(!lease_||!valid_name(key,true))return {};
        const auto found=named_.find(key);if(found!=named_.end())hash=records_[found->second].digest;}
    return hash.is_empty()?Bytes():read_product(hash);
}
String NativeSessionWorld::root_archive_path() const {
    std::lock_guard<std::mutex> lock(mutex_);if(!lease_)return {};
    if(!root_digest_.is_empty()&&complete_.count(root_digest_.hex_encode()))return directory_.path_join(root_digest_.hex_encode());
    return {};
}

NativeSessionWorld::Bytes NativeSessionWorld::read_record(const Bytes &hash,int64_t offset,int64_t maximum) const {
    std::lock_guard<std::mutex> lock(mutex_);const String id=hash.hex_encode();
    const auto found=expected_.find(id);
    if(!lease_||!valid_digest(hash)||!complete_.count(id)||found==expected_.end()||offset<0||offset>=found->second||maximum<1||maximum>MAX_CHUNK_BYTES)return {};
    HANDLE file=open_file(directory_.path_join(id),GENERIC_READ,FILE_SHARE_READ,OPEN_EXISTING);if(file==INVALID_HANDLE_VALUE)return {};
    int64_t size=0;Bytes bytes;const int64_t count=std::min(maximum,found->second-offset);
    if(file_size(file,size)&&size==found->second&&seek(file,offset)&&bytes.resize(count)==OK){DWORD got=0;if(!ReadFile(file,bytes.ptrw(),DWORD(count),&got,nullptr)||got!=count)bytes.clear();}
    CloseHandle(file);return bytes;
}

Dictionary NativeSessionWorld::state() const {
    std::lock_guard<std::mutex> lock(mutex_);Dictionary result;
    result["source_readers"]=source_reads_;result["source_closing"]=source_closing_;
    result["product_readers"]=product_reads_;
    result["inventory_files"]=inventory_files_;result["inventory_us"]=inventory_us_;
    result["probe_us"]=probe_us_;result["reused_bytes"]=reused_bytes_;result["reused_records"]=reused_records_;result["window_hits"]=window_hits_;
    const int64_t missing=missing_all_.size(),critical=missing_critical_.size();
    if(!root_digest_.is_empty())result["root_digest"]=root_digest_;
    result["open"]=lease_!=nullptr;result["identity"]=manifest_id_;result["records"]=int64_t(records_.size());result["missing"]=missing;result["critical_missing"]=critical;
    result["critical_ready"]=lease_&&!critical;result["complete"]=lease_&&!missing;result["pending"]=int64_t(pending_.size());result["bytes"]=used_;result["budget"]=budget_;result["rejected"]=rejected_;return result;
}
void NativeSessionWorld::pause_records_locked(){for(auto &[id,part]:pending_)if(part.handle)CloseHandle(static_cast<HANDLE>(part.handle));pending_.clear();}
void NativeSessionWorld::pause_records(){std::lock_guard<std::mutex> lock(mutex_);pause_records_locked();}
void NativeSessionWorld::close_locked(){
    inventory_us_=inventory_files_=probe_us_=reused_bytes_=reused_records_=window_hits_=0;
    pause_records_locked();if(lease_)CloseHandle(static_cast<HANDLE>(lease_));lease_=nullptr;directory_=String();manifest_id_.clear();records_.clear();expected_.clear();named_.clear();complete_.clear();product_records_.clear();missing_all_.clear();missing_critical_.clear();demanded_.clear();root_digest_.clear();source_manifest_.clear();regional_manifest_.clear();source_readers_.clear();used_=budget_=rejected_=0;
}
void NativeSessionWorld::close(){std::unique_lock<std::mutex> lock(mutex_);source_closing_=true;source_idle_.wait(lock,[&]{return source_reads_==0&&product_reads_==0;});close_locked();source_closing_=false;}
NativeSessionWorld::~NativeSessionWorld(){close();}
}
