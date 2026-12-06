// SPDX-License-Identifier: 0BSD
#include "block_region_store.hpp"
#include "static_batch.hpp"
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <atomic>
#include <cstring>
#include <limits>
#include <cmath>
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

namespace terraforest {
static constexpr int64_t CATALOG_LIMIT=4*1024*1024;
static constexpr size_t REGION_LIMIT=65536;
static Dictionary status(Error error,const String &message=String()) {
    Dictionary out;out["ok"]=error==OK;out["error"]=int(error);out["message"]=message;return out;
}
static PackedByteArray digest(const PackedByteArray &bytes) {
    Ref<HashingContext> h;h.instantiate();h->start(HashingContext::HASH_SHA256);h->update(bytes);return h->finish();
}
static String public_model_metadata_key(const String &asset,const PackedByteArray &checkpoint){
    auto identity=asset.to_utf8_buffer();identity.append_array(checkpoint);
    return String("model/meta_")+digest(identity).hex_encode();
}
static bool read_file(const String &path,int64_t limit,PackedByteArray &bytes,bool &exists) {
    const auto name=path.utf16();
    HANDLE file=CreateFileW(reinterpret_cast<LPCWSTR>(name.get_data()),GENERIC_READ,
        FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(file==INVALID_HANDLE_VALUE) {
        DWORD error=GetLastError();exists=error!=ERROR_FILE_NOT_FOUND&&error!=ERROR_PATH_NOT_FOUND;
        bytes=PackedByteArray();return !exists;
    }
    exists=true;LARGE_INTEGER size{};
    bool ok=GetFileSizeEx(file,&size)&&size.QuadPart>=0&&size.QuadPart<=limit;
    if(ok)ok=bytes.resize(size.QuadPart)==OK;
    if(ok&&size.QuadPart) {DWORD got=0;ok=ReadFile(file,bytes.ptrw(),DWORD(size.QuadPart),&got,nullptr)&&got==DWORD(size.QuadPart);}
    CloseHandle(file);return ok;
}
static void delete_exact(const String &path) {
    const auto name=path.utf16();DeleteFileW(reinterpret_cast<LPCWSTR>(name.get_data()));
}
static bool move_file(const String &source,const String &target,bool replace) {
    const auto a=source.utf16(),b=target.utf16();
    return MoveFileExW(reinterpret_cast<LPCWSTR>(a.get_data()),reinterpret_cast<LPCWSTR>(b.get_data()),
        MOVEFILE_WRITE_THROUGH|(replace?MOVEFILE_REPLACE_EXISTING:0));
}
static bool write_pending(const String &target,const PackedByteArray &bytes,String &temporary,int64_t limit=CATALOG_LIMIT) {
    if(bytes.size()>limit)return false;
    static std::atomic<uint64_t> sequence{0};
    temporary=target+String(".pending.")+String::num_uint64(GetCurrentProcessId())+String(".")+String::num_uint64(++sequence);
    const auto name=temporary.utf16();
    HANDLE file=CreateFileW(reinterpret_cast<LPCWSTR>(name.get_data()),GENERIC_WRITE,0,nullptr,CREATE_NEW,
        FILE_ATTRIBUTE_NORMAL|FILE_FLAG_WRITE_THROUGH,nullptr);
    if(file==INVALID_HANDLE_VALUE)return false;
    DWORD wrote=0;
    bool ok=WriteFile(file,bytes.ptr(),DWORD(bytes.size()),&wrote,nullptr)&&wrote==DWORD(bytes.size())&&FlushFileBuffers(file);
    CloseHandle(file);
    PackedByteArray verified;bool exists=false;
    ok=ok&&read_file(temporary,limit,verified,exists)&&exists&&verified==bytes;
    if(!ok)delete_exact(temporary);
    return ok;
}
void NativeBlockRegionStore::_bind_methods() {
    ClassDB::bind_method(D_METHOD("open_store","absolute_directory","recover_backup","readonly"),&NativeBlockRegionStore::open_store,DEFVAL(false),DEFVAL(false));
    ClassDB::bind_method(D_METHOD("open_generation","absolute_directory","checkpoint"),&NativeBlockRegionStore::open_generation);
    ClassDB::bind_method(D_METHOD("open_public_generation","cache","checkpoint"),&NativeBlockRegionStore::open_public_generation);
    ClassDB::bind_method(D_METHOD("open_overlay","absolute_directory","base","checkpoint"),&NativeBlockRegionStore::open_overlay);
    ClassDB::bind_method(D_METHOD("session_records","checkpoint","minimum","maximum","world_coordinates"),&NativeBlockRegionStore::session_records,DEFVAL(false));
    ClassDB::bind_method(D_METHOD("read_session_record","checkpoint","digest"),&NativeBlockRegionStore::read_session_record);
    ClassDB::bind_method(D_METHOD("close"),&NativeBlockRegionStore::close);
    ClassDB::bind_method(D_METHOD("stats"),&NativeBlockRegionStore::stats);
    ClassDB::bind_method(D_METHOD("list_regions"),&NativeBlockRegionStore::list_regions);
    ClassDB::bind_method(D_METHOD("checksum","region"),&NativeBlockRegionStore::checksum);
    ClassDB::bind_method(D_METHOD("read_region","region"),&NativeBlockRegionStore::read_region);
    ClassDB::bind_method(D_METHOD("read_storage_region","region","expected","checkpoint"),&NativeBlockRegionStore::read_storage_region,DEFVAL(PackedByteArray()));
    ClassDB::bind_method(D_METHOD("publish_region","packet","expected_checksum"),&NativeBlockRegionStore::publish_region);
    ClassDB::bind_method(D_METHOD("publish_regions","packets","expected_checksums"),&NativeBlockRegionStore::publish_regions);
    ClassDB::bind_method(D_METHOD("remove_region","region","expected_checksum"),&NativeBlockRegionStore::remove_region);
    ClassDB::bind_method(D_METHOD("collect_garbage","max_inspected"),&NativeBlockRegionStore::collect_garbage);
    ClassDB::bind_method(D_METHOD("pin_checkpoint"),&NativeBlockRegionStore::pin_checkpoint);
    ClassDB::bind_method(D_METHOD("list_checkpoints"),&NativeBlockRegionStore::list_checkpoints);
    ClassDB::bind_method(D_METHOD("checkpoint_regions","checkpoint"),&NativeBlockRegionStore::checkpoint_regions);
    ClassDB::bind_method(D_METHOD("read_checkpoint_region","checkpoint","region"),&NativeBlockRegionStore::read_checkpoint_region);
    ClassDB::bind_method(D_METHOD("activate_checkpoint","checkpoint"),&NativeBlockRegionStore::activate_checkpoint);
    ClassDB::bind_method(D_METHOD("release_checkpoint","checkpoint"),&NativeBlockRegionStore::release_checkpoint);
    ClassDB::bind_method(D_METHOD("publish_block_snapshot","blocks"),&NativeBlockRegionStore::publish_block_snapshot);
    ClassDB::bind_method(D_METHOD("publish_storage_state","resident","unavailable_keys","unavailable_checksums","checkpoint"),&NativeBlockRegionStore::publish_storage_state,DEFVAL(PackedByteArray()));
    ClassDB::bind_method(D_METHOD("read_block_checkpoint","checkpoint"),&NativeBlockRegionStore::read_block_checkpoint);
}
PackedByteArray NativeBlockRegionStore::pack_digest(const Digest &value) {
    PackedByteArray out;out.resize(32);std::memcpy(out.ptrw(),value.data(),32);return out;
}
bool NativeBlockRegionStore::set_model_asset(const String &asset) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(opened()||!NativeStaticBatch::valid_asset(asset))return false;
    model_asset_=asset;model_asset_hash_=digest(asset.to_utf8_buffer());return true;
}
bool NativeBlockRegionStore::packet_entry(const PackedByteArray &bytes,BlockKey &key,Entry &entry) const {
    if(model_asset_.is_empty()) {
        std::map<BlockKey,BlockChunk> chunks;
        if(!NativeBlockWorld::parse_region(bytes,key,chunks))return false;
    } else {
        String asset;std::map<int64_t,NativeStaticBatch::Placement> values;
        if(!NativeStaticBatch::parse_region(bytes,asset,key,values)||asset!=model_asset_)return false;
    }
    std::memcpy(entry.digest.data(),bytes.ptr()+bytes.size()-32,32);entry.size=uint32_t(bytes.size());return true;
}
bool NativeBlockRegionStore::parse_catalog(const PackedByteArray &bytes,Catalog &entries,uint64_t &generation) const {
    const bool models=!model_asset_.is_empty();const int64_t header=models?52:20;
    if(bytes.size()<header+32||bytes.size()>CATALOG_LIMIT)return false;
    if(models) {
        if(std::memcmp(bytes.ptr(),"TFMC\2\0\0\0",8)||bytes.slice(20,52)!=model_asset_hash_)return false;
    } else if(std::memcmp(bytes.ptr(),"TFRC\1\0\0\0",8)&&std::memcmp(bytes.ptr(),"TFRC\2\0\0\0",8))return false;
    uint64_t gen=bytes.decode_u64(8),count=bytes.decode_u32(16);
    if(!gen||gen>uint64_t(INT64_MAX)||count>REGION_LIMIT||bytes.size()!=int64_t(header+32+48*count))return false;
    if(digest(bytes.slice(0,bytes.size()-32))!=bytes.slice(bytes.size()-32))return false;
    Catalog parsed;BlockKey previous;
    for(uint64_t i=0;i<count;i++) {
        int64_t at=header+48*i;
        BlockKey key{int(bytes.decode_s32(at)),int(bytes.decode_s32(at+4)),int(bytes.decode_s32(at+8))};
        if(!(models?NativeStaticBatch::valid_model_region(key):NativeBlockWorld::valid_region(key))||(i&&!(previous<key)))return false;
        Entry entry;entry.size=uint32_t(bytes.decode_u32(at+44));
        if(entry.size<(models?105:100)||entry.size>blob_limit())return false;
        std::memcpy(entry.digest.data(),bytes.ptr()+at+12,32);parsed.emplace(key,entry);previous=key;
    }
    entries=std::move(parsed);generation=gen;return true;
}
PackedByteArray NativeBlockRegionStore::encode_catalog(const Catalog &entries,uint64_t generation) const {
    const bool models=!model_asset_.is_empty();const int64_t header=models?52:20;
    PackedByteArray out;out.resize(header+48*entries.size());std::memcpy(out.ptrw(),models?"TFMC\2\0\0\0":"TFRC\2\0\0\0",8);
    if(models)std::memcpy(out.ptrw()+20,model_asset_hash_.ptr(),32);
    out.encode_u64(8,generation);out.encode_u32(16,uint32_t(entries.size()));int64_t at=header;
    for(const auto &entry:entries) {
        out.encode_s32(at,entry.first.x);out.encode_s32(at+4,entry.first.y);out.encode_s32(at+8,entry.first.z);
        std::memcpy(out.ptrw()+at+12,entry.second.digest.data(),32);out.encode_u32(at+44,entry.second.size);at+=48;
    }
    out.append_array(digest(out));return out;
}
void NativeBlockRegionStore::reset_scan() {if(scan_){FindClose(static_cast<HANDLE>(scan_));scan_=nullptr;}}
void NativeBlockRegionStore::close_locked() {
    reset_scan();if(lease_)CloseHandle(static_cast<HANDLE>(lease_));lease_=nullptr;readonly_=false;
    directory_=String();session_cache_.unref();inherited_.unref();entries_.clear();retained_.clear();canonical_bytes_=PackedByteArray();backup_bytes_=PackedByteArray();
    checkpoints_.clear();pinned_blobs_.clear();pins_bytes_=PackedByteArray();
    canonical_exists_=backup_exists_=canonical_active_=backup_valid_=recovered_=false;generation_=generation_floor_=deleted_=0;
}
NativeBlockRegionStore::~NativeBlockRegionStore(){close();}
Dictionary NativeBlockRegionStore::open_generation(const String &path,const PackedByteArray &hash) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(opened()||hash.size()!=32||!path.is_absolute_path()||path.begins_with("res://")||path.begins_with("user://"))return status(ERR_INVALID_PARAMETER);
    const auto root=path.utf16();DWORD attributes=GetFileAttributesW(reinterpret_cast<LPCWSTR>(root.get_data()));
    if(attributes==INVALID_FILE_ATTRIBUTES||!(attributes&FILE_ATTRIBUTE_DIRECTORY)||(attributes&FILE_ATTRIBUTE_REPARSE_POINT))return status(ERR_CANT_OPEN);
    directory_=path.simplify_path();
    for(const char *child:{"blobs","checkpoints"}) {
        const auto folder=directory_.path_join(child).utf16();const DWORD flags=GetFileAttributesW(reinterpret_cast<LPCWSTR>(folder.get_data()));
        if(flags==INVALID_FILE_ATTRIBUTES||!(flags&FILE_ATTRIBUTE_DIRECTORY)||(flags&FILE_ATTRIBUTE_REPARSE_POINT)){directory_=String();return status(ERR_CANT_OPEN);}
    }
    const auto file=directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfrc")).utf16();
    // One OS handle pins an entire immutable checkpoint, not one handle per blob.
    // Writer release takes DELETE access; these rights make admission/reclamation
    // atomic across processes, without touching .region.lock or saved metadata.
    HANDLE pin=CreateFileW(reinterpret_cast<LPCWSTR>(file.get_data()),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL|FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
    if(pin==INVALID_HANDLE_VALUE){directory_=String();return status(ERR_BUSY,"Checkpoint is unavailable or retiring.");}
    lease_=pin;readonly_=true;
    BY_HANDLE_FILE_INFORMATION info{};LARGE_INTEGER length{};PackedByteArray bytes;
    bool ok=GetFileInformationByHandle(pin,&info)&&!(info.dwFileAttributes&(FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT))&&
        GetFileSizeEx(pin,&length)&&length.QuadPart>=0&&length.QuadPart<=CATALOG_LIMIT&&bytes.resize(length.QuadPart)==OK;
    if(ok){DWORD got=0;ok=ReadFile(pin,bytes.ptrw(),DWORD(bytes.size()),&got,nullptr)&&got==DWORD(bytes.size());}
    Checkpoint checkpoint;
    ok=ok&&digest(bytes)==hash&&parse_catalog(bytes,checkpoint.entries,checkpoint.generation);
    // Check membership after pinning: an orphan left by a failed file deletion
    // is never a valid generation. The pin now prevents a concurrent release.
    bool exists=false;PackedByteArray pins;
    ok=ok&&read_file(directory_.path_join("checkpoints.tfcp"),556,pins,exists)&&exists&&pins.size()>=44&&
        !std::memcmp(pins.ptr(),"TFCP\1\0\0\0",8)&&pins.decode_u32(8)<=16&&pins.size()==44+32*int64_t(pins.decode_u32(8))&&
        digest(pins.slice(0,pins.size()-32))==pins.slice(pins.size()-32);
    bool member=false;
    if(ok)for(uint32_t i=0;i<pins.decode_u32(8);i++)if(pins.slice(12+32*i,44+32*i)==hash)member=true;
    if(!ok||!member){close_locked();return status(ERR_FILE_CORRUPT,"Invalid or unretained generation.");}
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);entries_=checkpoint.entries;generation_=checkpoint.generation;checkpoints_.emplace(id,std::move(checkpoint));
    for(const auto &entry:entries_)++pinned_blobs_[entry.second.digest];
    Dictionary out=status(OK);out["generation"]=int64_t(generation_);out["regions"]=int(entries_.size());out["view"]=true;return out;
}
void NativeBlockRegionStore::close(){std::lock_guard<std::mutex> lock(mutex_);close_locked();}
Dictionary NativeBlockRegionStore::open_public_generation(const Ref<RefCounted> &cache,const PackedByteArray &hash){
    std::lock_guard<std::mutex> lock(mutex_);
    if(opened()||cache.is_null()||!cache->is_class("NativeSessionWorld")||hash.size()!=32)return status(ERR_INVALID_PARAMETER);
    const PackedByteArray bytes=cache->call("read_product",hash);Checkpoint checkpoint;
    if(bytes.is_empty()||digest(bytes)!=hash||!parse_catalog(bytes,checkpoint.entries,checkpoint.generation))return status(ERR_FILE_CORRUPT,"Public catalog is missing or invalid.");
    session_cache_=cache;readonly_=true;canonical_bytes_=bytes;entries_=checkpoint.entries;generation_=checkpoint.generation;
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);checkpoints_.emplace(id,std::move(checkpoint));
    for(const auto &[key,entry]:entries_)++pinned_blobs_[entry.digest];
    Dictionary out=status(OK);out["generation"]=int64_t(generation_);out["regions"]=int(entries_.size());out["public_view"]=true;return out;
}
Dictionary NativeBlockRegionStore::open_overlay(const String &path,const Ref<NativeBlockRegionStore> &base,const PackedByteArray &hash){
    if(base.is_null()||base.ptr()==this||hash.size()!=32||!path.is_absolute_path())return status(ERR_INVALID_PARAMETER);
    String asset,source;
    {std::lock_guard<std::mutex> lock(mutex_);if(opened())return status(ERR_ALREADY_IN_USE);asset=model_asset_;}
    {std::lock_guard<std::mutex> lock(base->mutex_);
        if(!base->opened()||!base->readonly_||base->session_cache_.is_valid()||base->inherited_.is_valid()||base->model_asset_!=asset)return status(ERR_UNAUTHORIZED);
        source=base->directory_;
    }
    const String target=path.replace("\\","/").simplify_path().to_lower(),original=source.replace("\\","/").simplify_path().to_lower();
    if(target==original||target.begins_with(original+String("/"))||original.begins_with(target+String("/")))return status(ERR_INVALID_PARAMETER);
    for(String parent=path;!parent.is_empty();){const auto name=parent.utf16();const DWORD info=GetFileAttributesW(reinterpret_cast<LPCWSTR>(name.get_data()));
        if(info==INVALID_FILE_ATTRIBUTES||!(info&FILE_ATTRIBUTE_DIRECTORY)||(info&FILE_ATTRIBUTE_REPARSE_POINT))return status(ERR_CANT_OPEN);
        const String next=parent.get_base_dir();if(next==parent)break;parent=next;
    }
    const PackedByteArray bytes=base->read_session_record(hash,hash);Checkpoint inherited;
    if(bytes.is_empty()||digest(bytes)!=hash||!parse_catalog(bytes,inherited.entries,inherited.generation))return status(ERR_FILE_CORRUPT);
    const Dictionary opened=open_store(path,false,false);if(!bool(opened["ok"]))return opened;
    std::scoped_lock lock(mutex_,base->mutex_);
    auto reject=[&](Error error,const String &message){close_locked();return status(error,message);};
    if(!base->opened()||!base->readonly_||base->directory_!=source||base->session_cache_.is_valid()||base->inherited_.is_valid()||base->model_asset_!=asset)return reject(ERR_BUSY,"Immutable source retired during overlay admission.");
    const String marker=directory_.path_join("overlay.base");PackedByteArray observed;bool exists=false;
    if(!read_file(marker,32,observed,exists)|| (exists&&observed!=hash))return reject(ERR_FILE_CORRUPT,"Overlay base identity differs.");
    if(!exists){
        if(generation_!=1||!entries_.empty()||!checkpoints_.empty())return reject(ERR_UNAUTHORIZED,"Cannot adopt an existing nonempty store as an overlay.");
        String pending;if(!write_pending(marker,hash,pending))return reject(ERR_FILE_CANT_WRITE,"Cannot record overlay lineage.");
        if(!move_file(pending,marker,false)){delete_exact(pending);return reject(ERR_FILE_CANT_WRITE,"Cannot publish overlay lineage.");}
    }
    inherited_=base;Digest id{};std::memcpy(id.data(),hash.ptr(),32);
    if(!checkpoints_.count(id)){
        if(checkpoints_.size()>=16)return reject(ERR_OUT_OF_MEMORY,"Overlay checkpoint retention capacity exhausted.");
        const String checkpoint=directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfrc"));
        if(!read_file(checkpoint,CATALOG_LIMIT,observed,exists)||(exists&&observed!=bytes))return reject(ERR_FILE_CORRUPT,"Overlay checkpoint is inconsistent.");
        if(!exists){String pending;if(!write_pending(checkpoint,bytes,pending))return reject(ERR_FILE_CANT_WRITE,"Cannot flush inherited checkpoint metadata.");
            if(!move_file(pending,checkpoint,false)){delete_exact(pending);return reject(ERR_FILE_CANT_WRITE,"Cannot publish inherited checkpoint metadata.");}}
        std::set<Digest> ids;for(const auto &row:checkpoints_)ids.insert(row.first);ids.insert(id);
        if(!publish_pins(ids))return reject(ERR_FILE_CANT_WRITE,"Cannot retain inherited checkpoint metadata.");
        checkpoints_.emplace(id,inherited);for(const auto &[key,entry]:inherited.entries)++pinned_blobs_[entry.digest];
    }
    // Retry-safe initial seeding copies only bounded catalog metadata. Region
    // payloads remain immutable in the source; ordinary saves publish deltas.
    if(generation_==1&&entries_.empty()){
        generation_floor_=std::max(generation_floor_,inherited.generation);Catalog entries=inherited.entries;
        const Dictionary seeded=commit_catalog(std::move(entries));if(!bool(seeded["ok"])){close_locked();return seeded;}
    }
    rebuild_retained();Dictionary result=status(OK);result["overlay"]=true;result["regions"]=int(entries_.size());result["generation"]=int64_t(generation_);return result;
}
Dictionary NativeBlockRegionStore::session_records(const PackedByteArray &hash,Vector3i minimum,Vector3i maximum,bool world_coordinates) const {
    std::unique_lock<std::mutex> lock(mutex_);
    if(!opened()||hash.size()!=32||minimum.x>maximum.x||minimum.y>maximum.y||minimum.z>maximum.z)return status(ERR_INVALID_PARAMETER);
    if(world_coordinates){
        // Reuse each owner's actual quantizer; model and block regions have
        // different dimensions. Transport code must not duplicate those rules.
        for(const auto &p:{minimum,maximum})for(int axis=0;axis<3;++axis)
            if(p[axis]<INT32_MIN/2||p[axis]>INT32_MAX/2)return status(ERR_INVALID_PARAMETER);
        auto region=[&](Vector3i p){
            if(model_asset_.is_empty())return NativeBlockWorld::region_for(NativeBlockWorld::key_for(p.x,p.y,p.z));
            NativeStaticBatch::Placement pose{};pose[3]=p.x;pose[7]=p.y;pose[11]=p.z;return NativeStaticBatch::group_for(pose);
        };
        const auto lo=region(minimum),hi=region(maximum);minimum=Vector3i(lo.x,lo.y,lo.z);maximum=Vector3i(hi.x,hi.y,hi.z);
    }
    for(const auto &p:{minimum,maximum}){BlockKey key{p.x,p.y,p.z};if(!(model_asset_.is_empty()?NativeBlockWorld::valid_region(key):NativeStaticBatch::valid_model_region(key)))return status(ERR_INVALID_PARAMETER);}
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);const auto checkpoint=checkpoints_.find(id);
    if(checkpoint==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Public source requires a retained checkpoint.");
    PackedByteArray catalog;bool exists=false;
    if(session_cache_.is_valid())catalog=session_cache_->call("read_product",hash);
    else if(!read_file(directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfrc")),CATALOG_LIMIT,catalog,exists)||!exists)return status(ERR_FILE_CORRUPT);
    if(catalog.is_empty()||digest(catalog)!=hash)return status(ERR_FILE_CORRUPT);
    const bool models=!model_asset_.is_empty();const String prefix=models?String("model/"):String("blocks/");Array records;
    auto add=[&](const String &key,const char *codec,int version,int64_t size,const PackedByteArray &digest,int flags){
        Dictionary r;r["key"]=key;r["codec"]=String(codec);r["version"]=version;r["bytes"]=size;r["digest"]=digest;r["flags"]=flags;records.push_back(r);
    };
    add(prefix+String("c_")+hash.hex_encode(),models?"model.catalog":"blocks.catalog",int(catalog.decode_u32(4)),catalog.size(),hash,1);
    for(const auto &[key,entry]:checkpoint->second.entries){
        const auto expected=pack_digest(entry.digest);const bool critical=key.x>=minimum.x&&key.x<=maximum.x&&key.y>=minimum.y&&key.y<=maximum.y&&key.z>=minimum.z&&key.z<=maximum.z;
        add(prefix+String("r_")+expected.hex_encode(),models?"model.region":"blocks.region",1,entry.size-32,expected,critical?1:0);
    }
    // The existing metadata owner verifies cross-region IDs and retains native
    // bounds. Do not fetch every placement on the receiving client to rebuild it.
    const String asset=model_asset_;lock.unlock();
    if(models){const Dictionary metadata=read_model_metadata(hash,false);if(!bool(metadata.get("ok",false)))return metadata;
        const PackedByteArray bytes=metadata["metadata"];if(bytes.size()<=32)return status(ERR_FILE_CORRUPT);
        add(public_model_metadata_key(asset,hash),"model.metadata",1,bytes.size()-32,bytes.slice(bytes.size()-32),1);
    }
    Dictionary out=status(OK);out["records"]=records;return out;
}
PackedByteArray NativeBlockRegionStore::read_session_record(const PackedByteArray &hash,const PackedByteArray &expected) const {
    std::unique_lock<std::mutex> lock(mutex_);if(!opened()||hash.size()!=32||expected.size()!=32)return {};
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);const auto checkpoint=checkpoints_.find(id);if(checkpoint==checkpoints_.end())return {};
    if(expected==hash){PackedByteArray bytes;bool exists=false;
        if(session_cache_.is_valid())bytes=session_cache_->call("read_product",hash);
        else if(!read_file(directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfrc")),CATALOG_LIMIT,bytes,exists)||!exists)return {};
        return !bytes.is_empty()&&digest(bytes)==hash?bytes:PackedByteArray();
    }
    for(const auto &[key,entry]:checkpoint->second.entries)if(pack_digest(entry.digest)==expected){
        const Dictionary read=read_entry(key,entry,checkpoint->second.generation);if(!bool(read.get("ok",false)))return {};
        const PackedByteArray bytes=read["bytes"];return bytes.slice(0,bytes.size()-32);
    }
    const bool models=!model_asset_.is_empty();lock.unlock();
    if(models){const Dictionary metadata=read_model_metadata(hash,false);if(!bool(metadata.get("ok",false)))return {};
        const PackedByteArray bytes=metadata["metadata"];if(bytes.size()>32&&bytes.slice(bytes.size()-32)==expected)return bytes.slice(0,bytes.size()-32);
    }return {};
}
void NativeBlockRegionStore::rebuild_retained() {
    reset_scan();retained_.clear();for(const auto &entry:entries_)retained_.insert(entry.second.digest);
    Catalog backup;uint64_t generation=0;
    if(backup_valid_&&parse_catalog(backup_bytes_,backup,generation))for(const auto &entry:backup)retained_.insert(entry.second.digest);
}
Dictionary NativeBlockRegionStore::open_store(const String &path,bool recover_backup,bool readonly) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(opened()||!path.is_absolute_path()||path.begins_with("res://")||path.begins_with("user://"))return status(ERR_INVALID_PARAMETER,"Use an existing absolute store directory and a closed store instance.");
    const auto root=path.utf16();DWORD attributes=GetFileAttributesW(reinterpret_cast<LPCWSTR>(root.get_data()));
    if(attributes==INVALID_FILE_ATTRIBUTES||!(attributes&FILE_ATTRIBUTE_DIRECTORY)||(attributes&FILE_ATTRIBUTE_REPARSE_POINT))return status(ERR_CANT_OPEN,"Store must be a local ordinary directory.");
    directory_=path.simplify_path();const auto lease_path=directory_.path_join(".region.lock").utf16();
    HANDLE lease=CreateFileW(reinterpret_cast<LPCWSTR>(lease_path.get_data()),readonly?GENERIC_READ:GENERIC_READ|GENERIC_WRITE,readonly?FILE_SHARE_READ:0,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(lease==INVALID_HANDLE_VALUE){directory_=String();return status(ERR_BUSY,"Store directory is locked or inaccessible.");}
    lease_=lease;readonly_=readonly;
    const auto blobs=directory_.path_join("blobs").utf16();const auto b=reinterpret_cast<LPCWSTR>(blobs.get_data());
    if(!readonly_)CreateDirectoryW(b,nullptr);attributes=GetFileAttributesW(b);
    if(attributes==INVALID_FILE_ATTRIBUTES||!(attributes&FILE_ATTRIBUTE_DIRECTORY)||(attributes&FILE_ATTRIBUTE_REPARSE_POINT)) {close_locked();return status(ERR_CANT_CREATE,"Cannot use blob directory.");}
    if(!read_file(directory_.path_join("catalog.tfrc"),CATALOG_LIMIT,canonical_bytes_,canonical_exists_)||
       !read_file(directory_.path_join("catalog.tfrc.bak"),CATALOG_LIMIT,backup_bytes_,backup_exists_)) {close_locked();return status(ERR_FILE_CANT_READ,"Catalog files exceed limits or cannot be read.");}
    Catalog main,backup;uint64_t main_gen=0,backup_gen=0;
    bool main_valid=canonical_exists_&&parse_catalog(canonical_bytes_,main,main_gen);
    bool initialized=false;
    backup_valid_=backup_exists_&&parse_catalog(backup_bytes_,backup,backup_gen);
    if((recover_backup&&!backup_valid_)||(!recover_backup&&!main_valid&&(canonical_exists_||backup_exists_))) {
        Dictionary out=status(ERR_FILE_CORRUPT,"No valid selected catalog. Backup recovery must be explicitly requested.");
        out["backup_available"]=backup_valid_;close_locked();return out;
    }
    if(recover_backup){entries_=std::move(backup);generation_=backup_gen;recovered_=true;}
    else if(main_valid){entries_=std::move(main);generation_=main_gen;canonical_active_=true;}
    else {
        if(readonly_){close_locked();return status(ERR_DOES_NOT_EXIST,"Read-only store requires an existing catalog.");}
        // Establish a committed empty catalog before any region blob can be
        // published. Existing blobs without either catalog are not a new world.
        WIN32_FIND_DATAW data{};const auto pattern=directory_.path_join("blobs").path_join("*.tfrg").utf16();
        HANDLE found=FindFirstFileW(reinterpret_cast<LPCWSTR>(pattern.get_data()),&data);
        if(found!=INVALID_HANDLE_VALUE){FindClose(found);close_locked();return status(ERR_FILE_CORRUPT,"Region blobs exist without a catalog; refusing to infer an empty world.");}
        if(GetLastError()!=ERROR_FILE_NOT_FOUND){close_locked();return status(ERR_FILE_CANT_READ,"Cannot inspect new store directory.");}
        const String path=directory_.path_join("catalog.tfrc");String pending;
        canonical_bytes_=encode_catalog({},1);
        if(!write_pending(path,canonical_bytes_,pending)){close_locked();return status(ERR_FILE_CANT_WRITE,"Cannot initialize empty catalog.");}
        if(!move_file(pending,path,false)){delete_exact(pending);close_locked();return status(ERR_FILE_CANT_WRITE,"Cannot publish initial catalog.");}
        canonical_exists_=canonical_active_=true;generation_=main_gen=1;
        initialized=true;
    }
    if(!open_checkpoints(!readonly_&&(initialized||(canonical_active_&&canonical_bytes_[4]==1)))){close_locked();return status(ERR_FILE_CORRUPT,"Cannot validate checkpoint retention metadata; no storage cleanup is permitted.");}
    generation_floor_=std::max(main_gen,backup_gen);rebuild_retained();
    for(const auto &checkpoint:checkpoints_)generation_floor_=std::max(generation_floor_,checkpoint.second.generation);
    Dictionary out=status(OK);out["generation"]=int64_t(generation_);out["regions"]=int(entries_.size());out["recovered_from_backup"]=recovered_;out["backup_valid"]=backup_valid_;return out;
}
bool NativeBlockRegionStore::observed_files_unchanged() const {
    PackedByteArray bytes;bool exists=false;
    if(!read_file(directory_.path_join("catalog.tfrc"),CATALOG_LIMIT,bytes,exists)||exists!=canonical_exists_||bytes!=canonical_bytes_)return false;
    if(!read_file(directory_.path_join("catalog.tfrc.bak"),CATALOG_LIMIT,bytes,exists)||exists!=backup_exists_||bytes!=backup_bytes_)return false;
    return read_file(directory_.path_join("checkpoints.tfcp"),556,bytes,exists)&&exists&&bytes==pins_bytes_;
}
Dictionary NativeBlockRegionStore::commit_catalog(Catalog &&next) {
    if(generation_floor_>=uint64_t(INT64_MAX))return status(ERR_OUT_OF_MEMORY,"Catalog generation exhausted.");
    if(!observed_files_unchanged())return status(ERR_BUSY,"Catalog files changed outside this owner; reopen the store.");
    const auto bytes=encode_catalog(next,generation_floor_+1);String pending;
    const String canonical=directory_.path_join("catalog.tfrc");
    if(!write_pending(canonical,bytes,pending))return status(ERR_FILE_CANT_WRITE,"Cannot write and verify new catalog.");
    if(canonical_active_) {
        const String backup=directory_.path_join("catalog.tfrc.bak");String backup_pending;
        if(!write_pending(backup,canonical_bytes_,backup_pending)){delete_exact(pending);return status(ERR_FILE_CANT_WRITE,"Cannot flush backup catalog.");}
        if(!move_file(backup_pending,backup,true)){delete_exact(backup_pending);delete_exact(pending);return status(ERR_FILE_CANT_WRITE,"Cannot publish backup catalog.");}
        backup_bytes_=canonical_bytes_;backup_exists_=backup_valid_=true;
        // Even a later failed canonical rename must retain the actual backup state.
        rebuild_retained();
    }
    if(!move_file(pending,canonical,canonical_exists_)){delete_exact(pending);return status(ERR_FILE_CANT_WRITE,"Cannot atomically publish catalog.");}
    canonical_bytes_=bytes;canonical_exists_=canonical_active_=true;recovered_=false;
    entries_=std::move(next);generation_=++generation_floor_;rebuild_retained();
    Dictionary out=status(OK);out["generation"]=int64_t(generation_);out["regions"]=int(entries_.size());return out;
}
Dictionary NativeBlockRegionStore::publish_region(const PackedByteArray &packet,const PackedByteArray &expected_checksum) {
    Array packets,expected;packets.push_back(packet);expected.push_back(expected_checksum);return publish_regions(packets,expected);
}
Dictionary NativeBlockRegionStore::publish_regions(const Array &packets,const Array &expected_checksums) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(packets.is_empty()||packets.size()>64||packets.size()!=expected_checksums.size())return status(ERR_INVALID_PARAMETER,"Batch must contain 1..64 packet/checksum pairs.");
    struct Pending {PackedByteArray bytes;Entry entry;};std::vector<Pending> pending;Catalog next=entries_;std::set<BlockKey> seen;
    int64_t total=0;bool changed=false;
    for(int64_t i=0;i<packets.size();i++) {
        if(packets[i].get_type()!=Variant::PACKED_BYTE_ARRAY||expected_checksums[i].get_type()!=Variant::PACKED_BYTE_ARRAY)return status(ERR_INVALID_DATA,"Packets and expected checksums must be byte arrays.");
        PackedByteArray packet=packets[i],expected=expected_checksums[i];total+=packet.size();
        if(total>64*1024*1024)return status(ERR_OUT_OF_MEMORY,"Batch exceeds 64 MiB.");
        BlockKey key;Entry entry;
        if(!packet_entry(packet,key,entry)||!seen.insert(key).second)return status(ERR_INVALID_DATA,"Invalid packet or duplicate region in batch.");
        const auto old=entries_.find(key);
        if(old==entries_.end()?!expected.is_empty():expected!=pack_digest(old->second.digest))return status(ERR_BUSY,"Expected region version no longer matches catalog.");
        changed=changed||old==entries_.end()||old->second.digest!=entry.digest||old->second.size!=entry.size;
        next[key]=entry;if(next.size()>REGION_LIMIT)return status(ERR_OUT_OF_MEMORY,"Catalog region capacity exceeded.");
        pending.push_back({packet,entry});
    }
    if(!observed_files_unchanged())return status(ERR_BUSY,"Catalog files changed outside this owner; reopen the store.");
    for(const auto &item:pending) {
        const String target=directory_.path_join("blobs").path_join(pack_digest(item.entry.digest).hex_encode()+String(".tfrg"));
        PackedByteArray existing;bool exists=false;
        if(!inspect_packet(item.entry,existing,exists))return status(ERR_FILE_CANT_READ,"Cannot inspect content-addressed blob.");
        if(exists){if(existing!=item.bytes)return status(ERR_FILE_CORRUPT,"Existing immutable blob is corrupt; it was not overwritten.");continue;}
        String temporary;
        if(!write_pending(target,item.bytes,temporary,blob_limit()))return status(ERR_FILE_CANT_WRITE,"Cannot flush and verify region blob.");
        if(!move_file(temporary,target,false)){delete_exact(temporary);return status(ERR_FILE_CANT_WRITE,"Cannot publish region blob.");}
    }
    if(!changed&&!recovered_) {Dictionary out=status(OK);out["generation"]=int64_t(generation_);out["unchanged"]=true;return out;}
    return commit_catalog(std::move(next));
}
Dictionary NativeBlockRegionStore::remove_region(Vector3i region,const PackedByteArray &expected_checksum) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    const BlockKey key{region.x,region.y,region.z};auto it=entries_.find(key);
    if(it==entries_.end()||expected_checksum!=pack_digest(it->second.digest))return status(ERR_BUSY,"Expected region version no longer matches catalog.");
    Catalog next=entries_;next.erase(key);return commit_catalog(std::move(next));
}
PackedByteArray NativeBlockRegionStore::checksum(Vector3i region) const {
    std::lock_guard<std::mutex> lock(mutex_);auto it=entries_.find({region.x,region.y,region.z});return it==entries_.end()?PackedByteArray():pack_digest(it->second.digest);
}
PackedInt32Array NativeBlockRegionStore::list_regions() const {
    std::lock_guard<std::mutex> lock(mutex_);PackedInt32Array out;out.resize(entries_.size()*3);int64_t at=0;
    for(const auto &entry:entries_){out.set(at++,entry.first.x);out.set(at++,entry.first.y);out.set(at++,entry.first.z);}return out;
}
Dictionary NativeBlockRegionStore::read_region(Vector3i region) const {
    std::lock_guard<std::mutex> lock(mutex_);if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    const BlockKey key{region.x,region.y,region.z};auto it=entries_.find(key);
    if(it==entries_.end())return status(ERR_DOES_NOT_EXIST,"Region is not cataloged.");
    return read_entry(key,it->second,generation_);
}
bool NativeBlockRegionStore::read_packet(const Entry &stored,PackedByteArray &bytes) const {
    const auto expected=pack_digest(stored.digest);
    if(session_cache_.is_valid()){
        // Native region IDs checksum the payload before its checksum trailer.
        // Send/store that exact payload as a SHA-256 CAS product and restore the
        // already authenticated trailer here, in its existing codec owner.
        bytes=session_cache_->call("read_product",expected);
        if(bytes.size()!=int64_t(stored.size)-32)return false;bytes.append_array(expected);return true;
    }
    bool exists=false;return inspect_packet(stored,bytes,exists)&&exists&&bytes.size()==stored.size;
}
bool NativeBlockRegionStore::inspect_packet(const Entry &stored,PackedByteArray &bytes,bool &exists) const {
    const String path=directory_.path_join("blobs").path_join(pack_digest(stored.digest).hex_encode()+String(".tfrg"));
    if(!read_file(path,blob_limit(),bytes,exists))return false;if(exists||inherited_.is_null())return true;
    std::lock_guard<std::mutex> lock(inherited_->mutex_);
    if(!inherited_->opened())return false;if(!inherited_->pinned_blobs_.count(stored.digest))return true;
    exists=true;return inherited_->read_packet(stored,bytes);
}
Dictionary NativeBlockRegionStore::read_entry(const BlockKey &key,const Entry &stored,uint64_t generation) const {
    const auto expected=pack_digest(stored.digest);PackedByteArray bytes;BlockKey parsed;Entry entry;
    if(!read_packet(stored,bytes)||
       bytes.size()!=stored.size||!packet_entry(bytes,parsed,entry)||parsed<key||key<parsed||entry.digest!=stored.digest)return status(ERR_FILE_CORRUPT,"Cataloged blob is missing or corrupt.");
    Dictionary out=status(OK);out["bytes"]=bytes;out["checksum"]=expected;out["generation"]=int64_t(generation);return out;
}
Dictionary NativeBlockRegionStore::stats() const {
    std::lock_guard<std::mutex> lock(mutex_);Dictionary out;uint64_t bytes=0;for(const auto &entry:entries_)bytes+=entry.second.size;
    out["open"]=opened();out["regions"]=int(entries_.size());out["generation"]=int64_t(generation_);
    out["recovered_from_backup"]=recovered_;out["catalog_bytes"]=canonical_bytes_.size();out["referenced_blob_bytes"]=int64_t(bytes);
    out["garbage_deleted"]=int64_t(deleted_);out["max_regions"]=int(REGION_LIMIT);
    out["checkpoints"]=int(checkpoints_.size());out["pinned_unique_blobs"]=int64_t(pinned_blobs_.size());out["max_checkpoints"]=16;return out;
}
bool NativeBlockRegionStore::publish_pins(const std::set<Digest> &ids) {
    PackedByteArray bytes;bytes.resize(12+32*ids.size());std::memcpy(bytes.ptrw(),"TFCP\1\0\0\0",8);
    bytes.encode_u32(8,uint32_t(ids.size()));int64_t at=12;
    for(const auto &id:ids){std::memcpy(bytes.ptrw()+at,id.data(),32);at+=32;}
    bytes.append_array(digest(bytes));String temporary;
    const String path=directory_.path_join("checkpoints.tfcp");
    if(!write_pending(path,bytes,temporary))return false;
    if(!move_file(temporary,path,!pins_bytes_.is_empty())){delete_exact(temporary);return false;}
    pins_bytes_=bytes;reset_scan();return true;
}
bool NativeBlockRegionStore::open_checkpoints(bool allow_initialize) {
    const auto path=directory_.path_join("checkpoints").utf16();const auto folder=reinterpret_cast<LPCWSTR>(path.get_data());
    if(!readonly_)CreateDirectoryW(folder,nullptr);DWORD attributes=GetFileAttributesW(folder);
    if(attributes==INVALID_FILE_ATTRIBUTES||!(attributes&FILE_ATTRIBUTE_DIRECTORY)||(attributes&FILE_ATTRIBUTE_REPARSE_POINT))return false;
    bool exists=false;
    if(!read_file(directory_.path_join("checkpoints.tfcp"),556,pins_bytes_,exists))return false;
    if(!exists) {
        if(!allow_initialize)return false;
        WIN32_FIND_DATAW data{};const auto pattern=directory_.path_join("checkpoints").path_join("*.tfrc").utf16();
        HANDLE found=FindFirstFileW(reinterpret_cast<LPCWSTR>(pattern.get_data()),&data);
        if(found!=INVALID_HANDLE_VALUE){FindClose(found);return false;}
        if(GetLastError()!=ERROR_FILE_NOT_FOUND)return false;
        return publish_pins({});
    }
    if(pins_bytes_.size()<44||std::memcmp(pins_bytes_.ptr(),"TFCP\1\0\0\0",8))return false;
    uint32_t count=pins_bytes_.decode_u32(8);
    if(count>16||pins_bytes_.size()!=44+32*count||digest(pins_bytes_.slice(0,pins_bytes_.size()-32))!=pins_bytes_.slice(pins_bytes_.size()-32))return false;
    Digest previous{};
    for(uint32_t i=0;i<count;++i) {
        Digest id{};std::memcpy(id.data(),pins_bytes_.ptr()+12+32*i,32);
        if(i&&!(previous<id))return false;previous=id;
        PackedByteArray bytes;Checkpoint checkpoint;
        const String file=directory_.path_join("checkpoints").path_join(pack_digest(id).hex_encode()+String(".tfrc"));
        if(!read_file(file,CATALOG_LIMIT,bytes,exists)||!exists||digest(bytes)!=pack_digest(id)||!parse_catalog(bytes,checkpoint.entries,checkpoint.generation))return false;
        for(const auto &entry:checkpoint.entries)++pinned_blobs_[entry.second.digest];
        checkpoints_.emplace(id,std::move(checkpoint));
    }
    return true;
}
Dictionary NativeBlockRegionStore::pin_checkpoint() {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(!observed_files_unchanged())return status(ERR_BUSY,"Catalog or retention metadata changed outside this owner.");
    // Old catalog readers ignore checkpoint pins. Upgrade the active catalog
    // before exposing any pin so those readers reject ordinary opening.
    if(!canonical_active_||canonical_bytes_[4]==1) {
        Catalog next=entries_;Dictionary upgraded=commit_catalog(std::move(next));
        if(!bool(upgraded["ok"]))return upgraded;
    }
    const PackedByteArray bytes=encode_catalog(entries_,generation_),hash=digest(bytes);Digest id{};std::memcpy(id.data(),hash.ptr(),32);
    if(checkpoints_.count(id)){Dictionary out=status(OK);out["checkpoint"]=hash;out["unchanged"]=true;return out;}
    if(checkpoints_.size()>=16)return status(ERR_OUT_OF_MEMORY,"Release an unreferenced checkpoint before creating more than 16.");
    const String path=directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfrc"));
    PackedByteArray existing;bool exists=false;
    if(!read_file(path,CATALOG_LIMIT,existing,exists))return status(ERR_FILE_CANT_READ,"Cannot inspect immutable checkpoint.");
    if(exists&&existing!=bytes)return status(ERR_FILE_CORRUPT,"Existing checkpoint does not match its content identity.");
    if(!exists) {
        String temporary;if(!write_pending(path,bytes,temporary))return status(ERR_FILE_CANT_WRITE,"Cannot flush checkpoint catalog.");
        if(!move_file(temporary,path,false)){delete_exact(temporary);return status(ERR_FILE_CANT_WRITE,"Cannot publish checkpoint catalog.");}
    }
    std::set<Digest> ids;for(const auto &checkpoint:checkpoints_)ids.insert(checkpoint.first);ids.insert(id);
    if(!publish_pins(ids))return status(ERR_FILE_CANT_WRITE,"Cannot publish checkpoint retention index.");
    checkpoints_.emplace(id,Checkpoint{entries_,generation_});for(const auto &entry:entries_)++pinned_blobs_[entry.second.digest];
    Dictionary out=status(OK);out["checkpoint"]=hash;out["generation"]=int64_t(generation_);return out;
}
PackedByteArray NativeBlockRegionStore::list_checkpoints() const {
    std::lock_guard<std::mutex> lock(mutex_);PackedByteArray out;out.resize(checkpoints_.size()*32);int64_t at=0;
    for(const auto &checkpoint:checkpoints_){std::memcpy(out.ptrw()+at,checkpoint.first.data(),32);at+=32;}return out;
}
Dictionary NativeBlockRegionStore::checkpoint_regions(const PackedByteArray &hash) const {
    std::lock_guard<std::mutex> lock(mutex_);
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(hash.size()!=32)return status(ERR_INVALID_PARAMETER,"Checkpoint identity must contain 32 bytes.");
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);auto it=checkpoints_.find(id);
    if(it==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Checkpoint is not pinned.");
    PackedInt32Array keys;keys.resize(it->second.entries.size()*3);int64_t at=0;
    PackedByteArray checksums;checksums.resize(it->second.entries.size()*32);int64_t digest_at=0;
    for(const auto &entry:it->second.entries){keys.set(at++,entry.first.x);keys.set(at++,entry.first.y);keys.set(at++,entry.first.z);
        std::memcpy(checksums.ptrw()+digest_at,entry.second.digest.data(),32);digest_at+=32;}
    Dictionary out=status(OK);out["keys"]=keys;out["checksums"]=checksums;out["generation"]=int64_t(it->second.generation);return out;
}
Dictionary NativeBlockRegionStore::read_checkpoint_region(const PackedByteArray &hash,Vector3i region) const {
    std::lock_guard<std::mutex> lock(mutex_);
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(hash.size()!=32)return status(ERR_INVALID_PARAMETER,"Checkpoint identity must contain 32 bytes.");
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);auto checkpoint=checkpoints_.find(id);
    if(checkpoint==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Checkpoint is not pinned.");
    const BlockKey key{region.x,region.y,region.z};auto entry=checkpoint->second.entries.find(key);
    if(entry==checkpoint->second.entries.end())return status(ERR_DOES_NOT_EXIST,"Region is absent from checkpoint.");
    return read_entry(key,entry->second,checkpoint->second.generation);
}
Dictionary NativeBlockRegionStore::activate_checkpoint(const PackedByteArray &hash) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(hash.size()!=32)return status(ERR_INVALID_PARAMETER,"Checkpoint identity must contain 32 bytes.");
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);auto checkpoint=checkpoints_.find(id);
    if(checkpoint==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Checkpoint is not pinned.");
    Catalog next=checkpoint->second.entries;return commit_catalog(std::move(next));
}
Dictionary NativeBlockRegionStore::release_checkpoint(const PackedByteArray &hash) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(hash.size()!=32)return status(ERR_INVALID_PARAMETER,"Checkpoint identity must contain 32 bytes.");
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);auto checkpoint=checkpoints_.find(id);
    if(checkpoint==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Checkpoint is not pinned.");
    if(!observed_files_unchanged())return status(ERR_BUSY,"Catalog or retention metadata changed outside this owner.");
    const auto checkpoint_path=directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfrc")).utf16();
    HANDLE retiring=CreateFileW(reinterpret_cast<LPCWSTR>(checkpoint_path.get_data()),GENERIC_READ|DELETE,FILE_SHARE_DELETE,nullptr,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(retiring==INVALID_HANDLE_VALUE){
        if(GetLastError()==ERROR_SHARING_VIOLATION){Dictionary out=status(OK);out["retained_view"]=true;out["checkpoint_file_removed"]=false;return out;}
        return status(ERR_CANT_OPEN,"Cannot reserve checkpoint reclamation.");
    }
    struct ReleaseGuard{HANDLE handle;~ReleaseGuard(){CloseHandle(handle);}} release_guard{retiring};
    std::set<Digest> ids;for(const auto &pin:checkpoints_)if(pin.first!=id)ids.insert(pin.first);
    if(!publish_pins(ids))return status(ERR_FILE_CANT_WRITE,"Cannot publish checkpoint release.");
    for(const auto &entry:checkpoint->second.entries){auto count=pinned_blobs_.find(entry.second.digest);if(--count->second==0)pinned_blobs_.erase(count);}
    checkpoints_.erase(checkpoint);
    const auto path=directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfrc")).utf16();
    bool removed=DeleteFileW(reinterpret_cast<LPCWSTR>(path.get_data()));
    if(!model_asset_.is_empty())delete_exact(directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfmd")));
    Dictionary out=status(OK);out["checkpoint_file_removed"]=removed;return out;
}
Dictionary NativeBlockRegionStore::read_storage_region(Vector3i region,const PackedByteArray &expected,const PackedByteArray &checkpoint) const {
    std::lock_guard<std::mutex> lock(mutex_);
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(expected.size()!=32||(checkpoint.size()!=0&&checkpoint.size()!=32))return status(ERR_INVALID_PARAMETER,"Invalid region or checkpoint digest length.");
    BlockKey key{region.x,region.y,region.z};
    auto active=entries_.find(key);
    if(active!=entries_.end()&&!std::memcmp(active->second.digest.data(),expected.ptr(),32))return read_entry(key,active->second,generation_);
    if(checkpoint.size()==32) {
        Digest id{};std::memcpy(id.data(),checkpoint.ptr(),32);auto pin=checkpoints_.find(id);
        if(pin!=checkpoints_.end()) {
            auto older=pin->second.entries.find(key);
            if(older!=pin->second.entries.end()&&!std::memcmp(older->second.digest.data(),expected.ptr(),32))return read_entry(key,older->second,pin->second.generation);
        }
    }
    return status(ERR_BUSY,"Exact region version is not available in active or specified pinned catalog.");
}
Dictionary NativeBlockRegionStore::publish_block_snapshot(const PackedByteArray &blocks) {
    return publish_storage_state(blocks,PackedInt32Array(),PackedByteArray());
}
Dictionary NativeBlockRegionStore::publish_model_snapshot(const PackedByteArray &snapshot) {
    return publish_model_storage(snapshot,PackedInt32Array(),PackedByteArray(),PackedByteArray());
}
Dictionary NativeBlockRegionStore::publish_model_storage(const PackedByteArray &snapshot,const PackedInt32Array &keys,const PackedByteArray &checksums,const PackedByteArray &checkpoint_hash) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");
    if(!opened()||model_asset_.is_empty())return status(ERR_UNCONFIGURED,"Model store is closed.");
    if(keys.size()%3||keys.size()/3>4096||checksums.size()!=keys.size()/3*32||
       (checkpoint_hash.size()!=0&&checkpoint_hash.size()!=32))return status(ERR_INVALID_DATA,"Invalid model unavailable manifest lengths.");
    String asset;std::map<int64_t,NativeStaticBatch::Placement> values;
    if(!NativeStaticBatch::parse(snapshot,asset,&values)||asset!=model_asset_)return status(ERR_INVALID_DATA,"Invalid or mismatched resident model snapshot.");
    if(!observed_files_unchanged())return status(ERR_BUSY,"Storage metadata changed outside this owner.");
    std::map<BlockKey,std::map<int64_t,NativeStaticBatch::Placement>> regions;
    for(auto &entry:values)regions[NativeStaticBatch::group_for(entry.second)].emplace(entry.first,std::move(entry.second));
    Catalog next;
    const Catalog *fallback=nullptr;
    if(!checkpoint_hash.is_empty()) {
        Digest id{};std::memcpy(id.data(),checkpoint_hash.ptr(),32);auto pin=checkpoints_.find(id);
        if(pin==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Specified model checkpoint is not pinned.");
        fallback=&pin->second.entries;
    }
    if(regions.size()+keys.size()/3>4096)return status(ERR_OUT_OF_MEMORY,"Combined model region capacity exceeded.");
    std::set<int64_t> identities;for(const auto &value:values)identities.insert(value.first);
    BlockKey previous;
    for(int64_t i=0;i<keys.size()/3;++i) {
        BlockKey key{keys[i*3],keys[i*3+1],keys[i*3+2]};
        if(!NativeStaticBatch::valid_model_region(key)||(i&&!(previous<key))||regions.count(key))return status(ERR_INVALID_DATA,"Unavailable model regions must be sorted, unique and disjoint from resident regions.");
        const Entry *selected=nullptr;
        auto current=entries_.find(key);
        if(current!=entries_.end()&&!std::memcmp(current->second.digest.data(),checksums.ptr()+i*32,32))selected=&current->second;
        if(!selected&&fallback){auto old=fallback->find(key);if(old!=fallback->end()&&!std::memcmp(old->second.digest.data(),checksums.ptr()+i*32,32))selected=&old->second;}
        if(!selected)return status(ERR_BUSY,"Exact unavailable model version is not retained by the selected catalogs.");
        // Until persistent ID manifests exist, verify one referenced region at a
        // time on the I/O owner. Never admit cross-region identity collisions.
        Dictionary read=read_entry(key,*selected,generation_);if(!bool(read["ok"]))return read;
        String decoded_asset;BlockKey decoded_key;std::map<int64_t,NativeStaticBatch::Placement> decoded;
        if(!NativeStaticBatch::parse_region(read["bytes"],decoded_asset,decoded_key,decoded))return status(ERR_FILE_CORRUPT,"Unavailable model region cannot be decoded.");
        if(identities.size()+decoded.size()>100000)return status(ERR_OUT_OF_MEMORY,"Combined model instance capacity exceeded.");
        for(const auto &value:decoded)if(!identities.insert(value.first).second)return status(ERR_INVALID_DATA,"Duplicate model identity across resident and unavailable regions.");
        next.emplace(key,*selected);previous=key;
    }
    for(const auto &region:regions) {
        auto payload=NativeStaticBatch::encode_placements(asset,region.second);PackedByteArray packet;packet.resize(24);
        std::memcpy(packet.ptrw(),"TFMR\1\0\0\0",8);packet.encode_s32(8,region.first.x);packet.encode_s32(12,region.first.y);packet.encode_s32(16,region.first.z);
        packet.encode_u32(20,payload.size());packet.append_array(payload);auto hash=digest(packet);packet.append_array(hash);
        Entry entry;std::memcpy(entry.digest.data(),hash.ptr(),32);entry.size=uint32_t(packet.size());next.emplace(region.first,entry);
        const String path=directory_.path_join("blobs").path_join(hash.hex_encode()+String(".tfrg"));
        PackedByteArray existing;bool exists=false;
        if(!inspect_packet(entry,existing,exists))return status(ERR_FILE_CANT_READ,"Cannot inspect model blob.");
        if(exists&&existing!=packet)return status(ERR_FILE_CORRUPT,"Existing model blob is corrupt.");
        if(!exists) {
            String temporary;if(!write_pending(path,packet,temporary,blob_limit()))return status(ERR_FILE_CANT_WRITE,"Cannot flush model blob.");
            if(!move_file(temporary,path,false)){delete_exact(temporary);return status(ERR_FILE_CANT_WRITE,"Cannot publish model blob.");}
        }
    }
    bool unchanged=next.size()==entries_.size();
    for(const auto &entry:next){auto old=entries_.find(entry.first);unchanged=unchanged&&old!=entries_.end()&&old->second.digest==entry.second.digest&&old->second.size==entry.second.size;}
    if(unchanged&&!recovered_){Dictionary out=status(OK);out["unchanged"]=true;out["generation"]=int64_t(generation_);return out;}
    return commit_catalog(std::move(next));
}
Dictionary NativeBlockRegionStore::read_model_checkpoint(const PackedByteArray &hash) const {
    std::lock_guard<std::mutex> lock(mutex_);
    if(!opened()||model_asset_.is_empty())return status(ERR_UNCONFIGURED,"Model store is closed.");
    if(hash.size()!=32)return status(ERR_INVALID_PARAMETER,"Checkpoint identity must contain 32 bytes.");
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);auto checkpoint=checkpoints_.find(id);
    if(checkpoint==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Checkpoint is not pinned.");
    if(checkpoint->second.entries.size()>4096)return status(ERR_OUT_OF_MEMORY,"Checkpoint exceeds collection region capacity.");
    std::map<int64_t,NativeStaticBatch::Placement> values;
    for(const auto &entry:checkpoint->second.entries) {
        Dictionary read=read_entry(entry.first,entry.second,checkpoint->second.generation);
        if(!bool(read["ok"]))return read;
        String asset;BlockKey region;std::map<int64_t,NativeStaticBatch::Placement> decoded;
        if(!NativeStaticBatch::parse_region(read["bytes"],asset,region,decoded)||asset!=model_asset_)return status(ERR_FILE_CORRUPT,"Invalid model checkpoint region.");
        if(values.size()+decoded.size()>100000)return status(ERR_OUT_OF_MEMORY,"Checkpoint exceeds collection instance capacity.");
        for(auto &value:decoded)if(!values.emplace(value.first,std::move(value.second)).second)return status(ERR_INVALID_DATA,"Model checkpoint has duplicate placement IDs across regions.");
    }
    Dictionary out=status(OK);out["snapshot"]=NativeStaticBatch::encode_placements(model_asset_,values);return out;
}
Dictionary NativeBlockRegionStore::read_model_metadata(const PackedByteArray &hash,bool bake) const {
    std::lock_guard<std::mutex> lock(mutex_);
    bake=bake&&!readonly_;
    if(!opened()||model_asset_.is_empty())return status(ERR_UNCONFIGURED,"Model store is closed.");
    if(hash.size()!=32)return status(ERR_INVALID_PARAMETER,"Checkpoint identity must contain 32 bytes.");
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);auto checkpoint=checkpoints_.find(id);
    if(checkpoint==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Checkpoint is not pinned.");
    const auto &catalog=checkpoint->second.entries;
    if(catalog.size()>4096)return status(ERR_OUT_OF_MEMORY,"Checkpoint exceeds collection region capacity.");
    const String path=directory_.path_join("checkpoints").path_join(hash.hex_encode()+String(".tfmd"));
    if(inherited_.is_valid()){
        const auto name=path.utf16();if(GetFileAttributesW(reinterpret_cast<LPCWSTR>(name.get_data()))==INVALID_FILE_ATTRIBUTES){
            const DWORD error=GetLastError();if(error!=ERROR_FILE_NOT_FOUND&&error!=ERROR_PATH_NOT_FOUND)return status(ERR_FILE_CANT_READ);
            bool original=false;{std::lock_guard<std::mutex> lock(inherited_->mutex_);original=inherited_->checkpoints_.count(id)!=0;}
            if(original)return inherited_->read_model_metadata(hash,false);
        }
    }
    PackedByteArray bytes;bool exists=false;
    if(session_cache_.is_valid()){
        bytes=session_cache_->call("read_named_product",public_model_metadata_key(model_asset_,hash));
        exists=!bytes.is_empty();if(exists)bytes.append_array(digest(bytes));
    }
    if((session_cache_.is_valid()&&exists)||(session_cache_.is_null()&&read_file(path,1144272,bytes,exists)&&exists)) {
        String asset;PackedByteArray cached_pin;std::map<BlockKey,NativeStaticBatch::MetadataRegion> regions;std::set<int64_t> ids;
        bool valid=NativeStaticBatch::parse_metadata(bytes,asset,cached_pin,regions,ids)&&asset==model_asset_&&cached_pin==hash&&regions.size()==catalog.size();
        auto region=regions.begin();
        for(auto entry=catalog.begin();valid&&entry!=catalog.end();++entry,++region)
            valid=!(entry->first<region->first)&&!(region->first<entry->first)&&pack_digest(entry->second.digest)==region->second.checksum;
        if(valid){Dictionary out=status(OK);out["metadata"]=bytes;out["cache_hit"]=true;out["regions_read"]=0;return out;}
    }
    if(session_cache_.is_valid())return status(ERR_FILE_CORRUPT,"Public model metadata product is missing or invalid.");
    // First generation reads one packet at a time, never reconstructing a full
    // transform map. IDs remain necessary to reject cross-region collisions.
    bytes.resize(48);std::memcpy(bytes.ptrw(),"TFMD\1\0\0\0",8);
    auto asset_bytes=model_asset_.to_utf8_buffer();bytes.encode_u32(8,asset_bytes.size());bytes.encode_u32(12,catalog.size());
    std::memcpy(bytes.ptrw()+16,hash.ptr(),32);bytes.append_array(asset_bytes);
    std::set<int64_t> identities;
    for(const auto &entry:catalog) {
        Dictionary read=read_entry(entry.first,entry.second,checkpoint->second.generation);if(!bool(read["ok"]))return read;
        String asset;BlockKey key;std::map<int64_t,NativeStaticBatch::Placement> values;
        if(!NativeStaticBatch::parse_region(read["bytes"],asset,key,values)||asset!=model_asset_)return status(ERR_FILE_CORRUPT,"Invalid model metadata source region.");
        if(identities.size()+values.size()>100000)return status(ERR_OUT_OF_MEMORY,"Checkpoint exceeds collection instance capacity.");
        std::array<float,9> maximum{};
        for(const auto &value:values) {
            if(!identities.insert(value.first).second)return status(ERR_INVALID_DATA,"Checkpoint contains duplicate placement identities.");
            for(int row=0;row<3;++row)for(int col=0;col<3;++col)maximum[row*3+col]=std::max(maximum[row*3+col],std::abs(value.second[row*4+col]));
        }
        const int64_t at=bytes.size();bytes.resize(at+84+values.size()*8);
        bytes.encode_s32(at,key.x);bytes.encode_s32(at+4,key.y);bytes.encode_s32(at+8,key.z);
        std::memcpy(bytes.ptrw()+at+12,entry.second.digest.data(),32);bytes.encode_u32(at+44,values.size());
        for(int j=0;j<9;++j)bytes.encode_float(at+48+j*4,maximum[j]);
        int64_t offset=at+84;for(const auto &value:values){bytes.encode_u64(offset,value.first);offset+=8;}
    }
    bytes.append_array(digest(bytes));
    String pending;bool cached=bake&&write_pending(path,bytes,pending);
    if(cached){cached=move_file(pending,path,true);if(!cached)delete_exact(pending);}
    Dictionary out=status(OK);out["metadata"]=bytes;out["cache_hit"]=false;out["cache_written"]=cached;out["regions_read"]=int(catalog.size());return out;
}
Dictionary NativeBlockRegionStore::publish_storage_state(const PackedByteArray &blocks,const PackedInt32Array &keys,const PackedByteArray &checksums,const PackedByteArray &checkpoint) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if((checkpoint.size()!=0&&checkpoint.size()!=32)||keys.size()%3||keys.size()/3>int64_t(REGION_LIMIT)||checksums.size()!=keys.size()/3*32)return status(ERR_INVALID_DATA,"Invalid unavailable-region manifest lengths.");
    std::map<BlockKey,BlockChunk> chunks;
    if(!NativeBlockWorld::parse(blocks,&chunks))return status(ERR_INVALID_DATA,"Invalid resident block snapshot.");
    if(!observed_files_unchanged())return status(ERR_BUSY,"Storage metadata changed outside this owner.");
    std::map<BlockKey,std::map<BlockKey,BlockChunk>> regions;
    for(auto &entry:chunks)regions[NativeBlockWorld::region_for(entry.first)].emplace(entry.first,std::move(entry.second));
    const Catalog *fallback=nullptr;
    if(checkpoint.size()==32){Digest id{};std::memcpy(id.data(),checkpoint.ptr(),32);auto pin=checkpoints_.find(id);if(pin!=checkpoints_.end())fallback=&pin->second.entries;}
    Catalog next;
    BlockKey previous;
    for(int64_t i=0;i<keys.size()/3;++i) {
        BlockKey key{keys[i*3],keys[i*3+1],keys[i*3+2]};
        if(!NativeBlockWorld::valid_region(key)||(i&&!(previous<key))||regions.count(key))return status(ERR_INVALID_DATA,"Unavailable regions must be sorted, unique and disjoint from resident chunks.");
        auto found=entries_.find(key);
        const Entry *entry=found!=entries_.end()?&found->second:nullptr;
        if(!entry||std::memcmp(entry->digest.data(),checksums.ptr()+i*32,32)) {
            entry=nullptr;
            if(fallback){auto older=fallback->find(key);if(older!=fallback->end()&&!std::memcmp(older->second.digest.data(),checksums.ptr()+i*32,32))entry=&older->second;}
        }
        if(!entry)return status(ERR_BUSY,"Unavailable region version does not match active or specified pinned catalog.");
        next.emplace(key,*entry);previous=key;
    }
    if(next.size()+regions.size()>REGION_LIMIT)return status(ERR_OUT_OF_MEMORY,"Combined resident and unavailable regions exceed catalog capacity.");
    for(const auto &region:regions) {
        const auto payload=NativeBlockWorld::encode_chunks(region.second);PackedByteArray packet;packet.resize(24);
        std::memcpy(packet.ptrw(),"TFRG\1\0\0\0",8);packet.encode_s32(8,region.first.x);packet.encode_s32(12,region.first.y);packet.encode_s32(16,region.first.z);
        packet.encode_u32(20,uint32_t(payload.size()));packet.append_array(payload);const auto hash=digest(packet);packet.append_array(hash);
        Entry entry;std::memcpy(entry.digest.data(),hash.ptr(),32);entry.size=uint32_t(packet.size());next.emplace(region.first,entry);
        const String path=directory_.path_join("blobs").path_join(hash.hex_encode()+String(".tfrg"));
        PackedByteArray existing;bool exists=false;
        if(!inspect_packet(entry,existing,exists))return status(ERR_FILE_CANT_READ,"Cannot inspect region blob.");
        if(exists&&existing!=packet)return status(ERR_FILE_CORRUPT,"Existing region blob is corrupt.");
        if(!exists) {
            String temporary;if(!write_pending(path,packet,temporary,blob_limit()))return status(ERR_FILE_CANT_WRITE,"Cannot flush region blob.");
            if(!move_file(temporary,path,false)){delete_exact(temporary);return status(ERR_FILE_CANT_WRITE,"Cannot publish region blob.");}
        }
    }
    bool unchanged=next.size()==entries_.size();
    for(const auto &entry:next) {auto previous=entries_.find(entry.first);if(previous==entries_.end()||previous->second.digest!=entry.second.digest||previous->second.size!=entry.second.size){unchanged=false;break;}}
    if(unchanged&&!recovered_){Dictionary out=status(OK);out["unchanged"]=true;return out;}
    return commit_catalog(std::move(next));
}
Dictionary NativeBlockRegionStore::read_block_checkpoint(const PackedByteArray &hash) const {
    std::lock_guard<std::mutex> lock(mutex_);
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(hash.size()!=32)return status(ERR_INVALID_PARAMETER,"Checkpoint identity must contain 32 bytes.");
    Digest id{};std::memcpy(id.data(),hash.ptr(),32);auto checkpoint=checkpoints_.find(id);
    if(checkpoint==checkpoints_.end())return status(ERR_DOES_NOT_EXIST,"Checkpoint is not pinned.");
    std::map<BlockKey,BlockChunk> chunks;
    for(const auto &entry:checkpoint->second.entries) {
        PackedByteArray bytes;BlockKey region;std::map<BlockKey,BlockChunk> decoded;
        const auto expected=pack_digest(entry.second.digest);
        if(!read_packet(entry.second,bytes)||
           bytes.slice(bytes.size()-32)!=expected||!NativeBlockWorld::parse_region(bytes,region,decoded)||region<entry.first||entry.first<region)
            return status(ERR_FILE_CORRUPT,"Checkpoint region is missing or corrupt.");
        if(chunks.size()+decoded.size()>2048)return status(ERR_OUT_OF_MEMORY,"Checkpoint exceeds full-resident restore capacity.");
        for(auto &chunk:decoded)chunks.emplace(chunk.first,std::move(chunk.second));
    }
    Dictionary out=status(OK);out["blocks"]=NativeBlockWorld::encode_chunks(chunks);return out;
}
Dictionary NativeBlockRegionStore::collect_garbage(int max_inspected) {
    std::lock_guard<std::mutex> lock(mutex_);
    if(readonly_)return status(ERR_UNAUTHORIZED,"Read-only store cannot mutate saved data.");
    if(!opened())return status(ERR_UNCONFIGURED,"Store is closed.");
    if(max_inspected<1||max_inspected>256)return status(ERR_INVALID_PARAMETER,"Inspection budget must be 1..256 files.");
    if(recovered_||(backup_exists_&&!backup_valid_)||!observed_files_unchanged())return status(ERR_BUSY,"Publish recovery or repair/reopen catalog state before cleanup.");
    WIN32_FIND_DATAW data{};bool found=false;DWORD enumeration_error=ERROR_SUCCESS;
    if(scan_){found=FindNextFileW(static_cast<HANDLE>(scan_),&data);if(!found)enumeration_error=GetLastError();}
    else {
        const auto pattern=directory_.path_join("blobs").path_join("*.tfrg").utf16();
        HANDLE handle=FindFirstFileW(reinterpret_cast<LPCWSTR>(pattern.get_data()),&data);
        if(handle!=INVALID_HANDLE_VALUE){scan_=handle;found=true;}
        else if(GetLastError()!=ERROR_FILE_NOT_FOUND)return status(ERR_FILE_CANT_READ,"Cannot enumerate blob directory.");
    }
    int inspected=0,removed=0;bool complete=false;
    while(found&&inspected<max_inspected) {
        ++inspected;String name=String::utf16(reinterpret_cast<const char16_t*>(data.cFileName));
        bool eligible=!(data.dwFileAttributes&(FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT))&&name.length()==69&&name.ends_with(".tfrg");
        for(int i=0;eligible&&i<64;i++)eligible=(name[i]>='0'&&name[i]<='9')||(name[i]>='a'&&name[i]<='f');
        if(eligible) {
            Digest id{};auto nibble=[](char32_t c){return c<='9'?int(c-'0'):int(c-'a'+10);};
            for(int i=0;i<32;i++)id[i]=uint8_t((nibble(name[i*2])<<4)|nibble(name[i*2+1]));
            if(!retained_.count(id)&&!pinned_blobs_.count(id)) {
                const String path=directory_.path_join("blobs").path_join(name);PackedByteArray bytes;bool exists=false;BlockKey key;Entry entry;
                if(read_file(path,blob_limit(),bytes,exists)&&exists&&packet_entry(bytes,key,entry)&&entry.digest==id) {
                    const auto file=path.utf16();if(DeleteFileW(reinterpret_cast<LPCWSTR>(file.get_data()))){++removed;++deleted_;}
                }
            }
        }
        if(inspected<max_inspected){found=FindNextFileW(static_cast<HANDLE>(scan_),&data);if(!found)enumeration_error=GetLastError();}
    }
    bool failed=enumeration_error!=ERROR_SUCCESS&&enumeration_error!=ERROR_NO_MORE_FILES;
    if(!found){reset_scan();complete=!failed;}
    Dictionary out=status(failed?ERR_FILE_CANT_READ:OK,failed?String("Blob enumeration failed."):String());out["inspected"]=inspected;out["deleted"]=removed;out["complete"]=complete;return out;
}
}
