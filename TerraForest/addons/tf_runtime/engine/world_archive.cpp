#include "world_archive.hpp"
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/variant/array.hpp>
#include <algorithm>
#include <atomic>
#include <cstring>
#include <vector>
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>

using namespace godot;
namespace terraforest {
static constexpr int64_t LIMIT=256ll*1024*1024;
static constexpr uint8_t MAGIC[8]={'T','F','W','O','R','L','D','1'};
static bool valid_name(const String &name) {
    if(name.length()<1 || name.length()>48)return false;
    for(int i=0;i<name.length();++i) {
        const char32_t c=name[i];
        if(!((c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'))return false;
    }
    return true;
}
static PackedByteArray archive_hash(const PackedByteArray &data) {
    Ref<HashingContext> context; context.instantiate();
    if(context->start(HashingContext::HASH_SHA256)!=OK || context->update(data.slice(8,16))!=OK)return {};
    for(int64_t offset=48;offset<data.size();offset+=65536)
        if(context->update(data.slice(offset,std::min(offset+65536,data.size())))!=OK)return {};
    return context->finish();
}
void NativeWorldArchive::_bind_methods() {
    BIND_CONSTANT(MAX_SECTIONS);
    ClassDB::bind_method(D_METHOD("process_arguments"),&NativeWorldArchive::process_arguments);
    ClassDB::bind_method(D_METHOD("acquire","absolute_path","readonly"),&NativeWorldArchive::acquire,DEFVAL(false));
    ClassDB::bind_method(D_METHOD("acquire_view","absolute_path","expected"),&NativeWorldArchive::acquire_view,DEFVAL(PackedByteArray()));
    ClassDB::bind_method(D_METHOD("acquire_source","owner","expected"),&NativeWorldArchive::acquire_source,DEFVAL(PackedByteArray()));
    ClassDB::bind_method(D_METHOD("acquire_overlay","absolute_path","base"),&NativeWorldArchive::acquire_overlay);
    ClassDB::bind_method(D_METHOD("has_snapshot","absolute_path"),&NativeWorldArchive::has_snapshot);
    ClassDB::bind_method(D_METHOD("checkpoint_identity"),&NativeWorldArchive::checkpoint_identity);
    ClassDB::bind_method(D_METHOD("release"),&NativeWorldArchive::release);
    ClassDB::bind_method(D_METHOD("encode","sections"),&NativeWorldArchive::encode);
    ClassDB::bind_method(D_METHOD("validate_sections","sections"),&NativeWorldArchive::validate_sections);
    ClassDB::bind_method(D_METHOD("decode","bytes"),&NativeWorldArchive::decode);
    ClassDB::bind_method(D_METHOD("read","absolute_path"),&NativeWorldArchive::read);
    ClassDB::bind_method(D_METHOD("publish","absolute_path","bytes"),&NativeWorldArchive::publish);
}
PackedStringArray NativeWorldArchive::process_arguments() const {
    // Godot consumes some engine flags before OS.get_cmdline_args(). Preserve
    // explicit pack identity for child processes using the actual Windows argv.
    PackedStringArray result;
    HMODULE shell=LoadLibraryExW(L"shell32.dll",nullptr,LOAD_LIBRARY_SEARCH_SYSTEM32);
    if(!shell)return result;
    using Parse=LPWSTR *(WINAPI *)(LPCWSTR,int *);
    auto parse=reinterpret_cast<Parse>(GetProcAddress(shell,"CommandLineToArgvW"));
    int count=0;LPWSTR *arguments=parse?parse(GetCommandLineW(),&count):nullptr;
    if(arguments){
        if(count>0&&count<=32768)for(int i=0;i<count;i++)result.push_back(String::utf16(reinterpret_cast<const char16_t *>(arguments[i])));
        LocalFree(arguments);
    }
    FreeLibrary(shell);return result;
}
NativeWorldArchive::~NativeWorldArchive(){release();}
bool NativeWorldArchive::acquire(const String &path,bool readonly) {
    if(lease_ || generation_open_ || !path.is_absolute_path() || path.begins_with("res://") || path.begins_with("user://"))return false;
    const Char16String lock=(path+String(".lock")).utf16();
    HANDLE handle=CreateFileW(reinterpret_cast<LPCWSTR>(lock.get_data()),readonly?GENERIC_READ:GENERIC_READ|GENERIC_WRITE,readonly?FILE_SHARE_READ:0,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(handle==INVALID_HANDLE_VALUE)return false;
    lease_=handle; leased_path_=path;readonly_=readonly;return true;
}
void NativeWorldArchive::release(){if(lease_){CloseHandle(static_cast<HANDLE>(lease_));lease_=nullptr;}leased_path_=String();readonly_=false;generation_open_=false;generation_bytes_=PackedByteArray();generation_identity_=PackedByteArray();overlay_bytes_=PackedByteArray();}
static int64_t archive_section_size(const Dictionary &sections) {
    if(sections.size()<1 || sections.size()>NativeWorldArchive::MAX_SECTIONS || !sections.has("terrain"))return -1;
    Array keys=sections.keys();
    int64_t total=48;
    for(int64_t i=0;i<keys.size();++i) {
        if(keys[i].get_type()!=Variant::STRING)return -1;
        const String name=keys[i]; const Variant value=sections[name];
        if(!valid_name(name) || value.get_type()!=Variant::PACKED_BYTE_ARRAY)return -1;
        const PackedByteArray part=value;
        if(part.size()>LIMIT || (name!="terrain" && part.size()>64*1024*1024))return -1;
        total+=8+name.length()+part.size();
        if(total>LIMIT)return -1;
    }
    return total;
}
bool NativeWorldArchive::validate_sections(const Dictionary &sections) const {return archive_section_size(sections)>=0;}
PackedByteArray NativeWorldArchive::encode(const Dictionary &sections) const {
    int64_t total=archive_section_size(sections);if(total<0)return {};
    Array keys=sections.keys();
    keys.sort();
    PackedByteArray out; if(out.resize(total)!=OK)return {};
    std::memcpy(out.ptrw(),MAGIC,8); out.encode_u32(8,1);out.encode_u32(12,uint32_t(keys.size()));
    int64_t cursor=48;
    for(int64_t i=0;i<keys.size();++i) {
        const String name=keys[i];const PackedByteArray part=sections[name];
        out.encode_u32(cursor,uint32_t(name.length()));out.encode_u32(cursor+4,uint32_t(part.size()));cursor+=8;
        const CharString utf8=name.utf8();std::memcpy(out.ptrw()+cursor,utf8.get_data(),size_t(name.length()));cursor+=name.length();
        if(part.size())std::memcpy(out.ptrw()+cursor,part.ptr(),size_t(part.size()));cursor+=part.size();
    }
    // Digest includes version and count as well as the complete section table.
    const PackedByteArray digest=archive_hash(out);if(digest.size()!=32)return {};
    std::memcpy(out.ptrw()+16,digest.ptr(),32);return out;
}
static Dictionary decode_archive(const PackedByteArray &bytes, bool materialize) {
    Dictionary result;result["ok"]=false;
    if(bytes.size()<48 || bytes.size()>LIMIT || std::memcmp(bytes.ptr(),MAGIC,8)!=0 || bytes.decode_u32(8)!=1)return result;
    const uint32_t count=bytes.decode_u32(12);if(count<1||count>NativeWorldArchive::MAX_SECTIONS)return result;
    if(archive_hash(bytes)!=bytes.slice(16,48))return result;
    // Validate every bound/name before materializing section payloads.
    // Keep the original stack-only path for every legacy-sized archive. Larger
    // tables allocate only bounded metadata, never unvalidated payload buffers.
    struct Section { int64_t offset,length; String name; } local[128];
    std::vector<Section> expanded;
    if(count>128)expanded.resize(count);
    Section *entries=count>128?expanded.data():local;
    int64_t cursor=48;
    String previous;
    for(uint32_t i=0;i<count;++i) {
        if(cursor>bytes.size()-8)return result;
        const uint32_t n=bytes.decode_u32(cursor), length=bytes.decode_u32(cursor+4);cursor+=8;
        if(n<1||n>48||cursor+n>bytes.size()||length>bytes.size()-cursor-n)return result;
        entries[i].name=String::utf8(reinterpret_cast<const char*>(bytes.ptr()+cursor),n);
        if(!valid_name(entries[i].name) || (i && entries[i].name<=previous) || (entries[i].name!="terrain" && length>64*1024*1024))return result;
        previous=entries[i].name;cursor+=n;entries[i].offset=cursor;entries[i].length=length;cursor+=length;
    }
    if(cursor!=bytes.size())return result;
    bool terrain_found=false;
    for(uint32_t i=0;i<count;++i)if(entries[i].name=="terrain")terrain_found=true;
    if(!terrain_found)return result;
    if(!materialize){result["ok"]=true;return result;}
    Dictionary sections;
    for(uint32_t i=0;i<count;++i)sections[entries[i].name]=bytes.slice(entries[i].offset,entries[i].offset+entries[i].length);
    if(!sections.has("terrain"))return result;
    result["ok"]=true;result["sections"]=sections;return result;
}
Dictionary NativeWorldArchive::decode(const PackedByteArray &bytes) const {return decode_archive(bytes,true);}
static PackedByteArray checkpoint_hash(const PackedByteArray &bytes) {
    Ref<HashingContext> hash;hash.instantiate();
    if(hash->start(HashingContext::HASH_SHA256)!=OK)return {};
    if(hash->update(bytes)!=OK)return {};
    return hash->finish();
}
static bool checkpoint_valid(const PackedByteArray &bytes) {
    // Legacy terrain-only semantic validation remains with TerrainCore. Session
    // admission additionally requires that owner's successful ready state.
    return bool(decode_archive(bytes,false).get("ok",false)) ||
        (bytes.size()>=16&&bytes.size()<=LIMIT&&bytes.decode_u32(0)==0x32575254);
}
bool NativeWorldArchive::acquire_view(const String &path,const PackedByteArray &expected) {
    if(lease_||generation_open_||!path.is_absolute_path()||path.begins_with("res://")||path.begins_with("user://")||(!expected.is_empty()&&expected.size()!=32))return false;
    const auto name=path.utf16();
    HANDLE file=CreateFileW(reinterpret_cast<LPCWSTR>(name.get_data()),GENERIC_READ,
        FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,nullptr,OPEN_EXISTING,
        FILE_ATTRIBUTE_NORMAL|FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
    if(file==INVALID_HANDLE_VALUE)return false;
    BY_HANDLE_FILE_INFORMATION info{};LARGE_INTEGER length{};PackedByteArray bytes;
    bool ok=GetFileInformationByHandle(file,&info)&&!(info.dwFileAttributes&(FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT))&&
        GetFileSizeEx(file,&length)&&length.QuadPart>=16&&length.QuadPart<=LIMIT&&bytes.resize(length.QuadPart)==OK;
    if(ok){DWORD got=0;ok=ReadFile(file,bytes.ptrw(),DWORD(bytes.size()),&got,nullptr)&&got==DWORD(bytes.size())&&checkpoint_valid(bytes);}
    PackedByteArray identity=ok?checkpoint_hash(bytes):PackedByteArray();
    if(identity.size()!=32||(!expected.is_empty()&&expected!=identity)){CloseHandle(file);return false;}
    // The verified root is already immutable COW memory. Keep no root-file handle
    // across Windows CopyFile/replace operations; only sidecar manifests need OS
    // pins. A missing sidecar during subsequent admission rejects the whole view.
    CloseHandle(file);leased_path_=path;readonly_=true;generation_open_=true;generation_bytes_=bytes;generation_identity_=identity;return true;
}
PackedByteArray NativeWorldArchive::checkpoint_identity() const {
    if(!generation_identity_.is_empty())return generation_identity_;
    if(!lease_)return {};
    const PackedByteArray bytes=read(leased_path_);
    return checkpoint_valid(bytes)?checkpoint_hash(bytes):PackedByteArray();
}
bool NativeWorldArchive::acquire_source(const Ref<NativeWorldArchive> &owner,const PackedByteArray &expected) {
    if(lease_||generation_open_||owner.is_null()||owner.ptr()==this||(!owner->lease_&&!owner->generation_open_)||(!expected.is_empty()&&expected.size()!=32))return false;
    // Called on the owner's serialized publication boundary. The root can be
    // inherited in memory before the first owned save, with no file to reopen.
    const PackedByteArray bytes=owner->read(owner->leased_path_);
    if(!checkpoint_valid(bytes))return false;
    const PackedByteArray identity=checkpoint_hash(bytes);
    if(identity.size()!=32||(!expected.is_empty()&&identity!=expected))return false;
    leased_path_=owner->leased_path_;readonly_=true;generation_open_=true;generation_bytes_=bytes;generation_identity_=identity;return true;
}
static bool overlay_ancestors(String path){
    for(;;){const auto name=path.utf16();const DWORD info=GetFileAttributesW(reinterpret_cast<LPCWSTR>(name.get_data()));
        if(info==INVALID_FILE_ATTRIBUTES||!(info&FILE_ATTRIBUTE_DIRECTORY)||(info&FILE_ATTRIBUTE_REPARSE_POINT))return false;
        const String parent=path.get_base_dir();if(parent.is_empty()||parent==path)return true;path=parent;
    }
}
bool NativeWorldArchive::acquire_overlay(const String &path,const Ref<NativeWorldArchive> &base){
    if(lease_||generation_open_||base.is_null()||base.ptr()==this||!base->generation_open_||base->generation_bytes_.is_empty()||!path.is_absolute_path())return false;
    const String target=path.replace("\\","/").simplify_path(),source=base->leased_path_.replace("\\","/").simplify_path();
    const String source_folder=source.get_base_dir().to_lower();
    if(target.to_lower()==source.to_lower()||target.to_lower().begins_with(source_folder+String("/"))||!overlay_ancestors(target.get_base_dir()))return false;
    if(!acquire(target,false))return false;
    const String marker_path=target+String(".base-view");const auto marker=marker_path.utf16();const auto destination=target.utf16();
    const bool exists=GetFileAttributesW(reinterpret_cast<LPCWSTR>(marker.get_data()))!=INVALID_FILE_ATTRIBUTES;
    if(!exists&&GetFileAttributesW(reinterpret_cast<LPCWSTR>(destination.get_data()))!=INVALID_FILE_ATTRIBUTES){release();return false;}
    HANDLE file=CreateFileW(reinterpret_cast<LPCWSTR>(marker.get_data()),exists?GENERIC_READ:GENERIC_READ|GENERIC_WRITE,0,nullptr,exists?OPEN_EXISTING:CREATE_NEW,FILE_ATTRIBUTE_NORMAL|FILE_FLAG_OPEN_REPARSE_POINT|FILE_FLAG_WRITE_THROUGH,nullptr);
    if(file==INVALID_HANDLE_VALUE){release();return false;}
    BY_HANDLE_FILE_INFORMATION info{};LARGE_INTEGER size{};const PackedByteArray identity=base->generation_identity_;
    bool good=identity.size()==32&&GetFileInformationByHandle(file,&info)&&!(info.dwFileAttributes&(FILE_ATTRIBUTE_REPARSE_POINT|FILE_ATTRIBUTE_DIRECTORY))&&info.nNumberOfLinks==1&&GetFileSizeEx(file,&size);
    if(exists){PackedByteArray actual;actual.resize(32);DWORD count=0;good=good&&size.QuadPart==32&&ReadFile(file,actual.ptrw(),32,&count,nullptr)&&count==32&&actual==identity;}
    else {DWORD count=0;good=good&&size.QuadPart==0&&WriteFile(file,identity.ptr(),32,&count,nullptr)&&count==32&&FlushFileBuffers(file);}
    CloseHandle(file);if(!good){release();return false;}
    overlay_bytes_=base->generation_bytes_;return true;
}
bool NativeWorldArchive::has_snapshot(const String &path) const {
    return ((!generation_bytes_.is_empty()||!overlay_bytes_.is_empty())&&path==leased_path_)||FileAccess::file_exists(path);
}
PackedByteArray NativeWorldArchive::read(const String &path) const {
    if(!generation_bytes_.is_empty())return path==leased_path_?generation_bytes_:PackedByteArray();
    if(!overlay_bytes_.is_empty()){
        // Retention must inspect the previous owned publication as well as the
        // current root. Only the canonical root may inherit missing base bytes;
        // an absent backup remains absent.
        if(path!=leased_path_&&path!=leased_path_+String(".bak"))return {};
        const auto name=path.utf16();const DWORD info=GetFileAttributesW(reinterpret_cast<LPCWSTR>(name.get_data()));
        if(info==INVALID_FILE_ATTRIBUTES){const DWORD error=GetLastError();return path==leased_path_&&(error==ERROR_FILE_NOT_FOUND||error==ERROR_PATH_NOT_FOUND)?overlay_bytes_:PackedByteArray();}
        if(info&(FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT))return {};
    }
    Ref<FileAccess> file=FileAccess::open(path,FileAccess::READ);
    if(file.is_null() || file->get_length()>LIMIT)return {};
    return file->get_buffer(file->get_length());
}
int64_t NativeWorldArchive::publish(const String &path,const PackedByteArray &bytes) const {
    if(readonly_)return ERR_UNAUTHORIZED;
    if(!lease_ || path!=leased_path_ || !bool(decode_archive(bytes,false)["ok"]))return ERR_INVALID_DATA;
    static std::atomic<uint64_t> sequence{0};
    const String temporary=path+String(".pending.")+String::num_uint64(GetCurrentProcessId())+String(".")+String::num_uint64(++sequence);
    const Char16String temp=temporary.utf16(), target=path.utf16(), backup=(path+String(".bak")).utf16(), backup_temp=(temporary+String(".bak")).utf16();
    const auto t=reinterpret_cast<LPCWSTR>(temp.get_data()), p=reinterpret_cast<LPCWSTR>(target.get_data());
    HANDLE file=CreateFileW(t,GENERIC_WRITE,0,nullptr,CREATE_NEW,FILE_ATTRIBUTE_NORMAL|FILE_FLAG_WRITE_THROUGH,nullptr);
    if(file==INVALID_HANDLE_VALUE)return ERR_CANT_CREATE;
    DWORD written=0;const BOOL wrote=WriteFile(file,bytes.ptr(),DWORD(bytes.size()),&written,nullptr);
    const BOOL flushed=wrote && written==DWORD(bytes.size()) && FlushFileBuffers(file);
    CloseHandle(file);
    bool verified=flushed;
    {
        Ref<FileAccess> verify=FileAccess::open(temporary,FileAccess::READ);
        verified=verified && verify.is_valid() && verify->get_length()==uint64_t(bytes.size());
        for(int64_t offset=0;verified&&offset<bytes.size();offset+=65536) {
            const int64_t length=std::min(int64_t(65536),bytes.size()-offset);
            verified=verify->get_buffer(length)==bytes.slice(offset,offset+length);
        }
    }
    if(!verified){DeleteFileW(t);return ERR_FILE_CANT_WRITE;}
    // Copy the previous version without moving the canonical file out of place.
    if(GetFileAttributesW(p)!=INVALID_FILE_ATTRIBUTES) {
        const auto bt=reinterpret_cast<LPCWSTR>(backup_temp.get_data());
        if(!CopyFileW(p,bt,TRUE) || !MoveFileExW(bt,reinterpret_cast<LPCWSTR>(backup.get_data()),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH)) {
            DeleteFileW(bt);DeleteFileW(t);return ERR_FILE_CANT_WRITE;
        }
    }
    if(!MoveFileExW(t,p,MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH)){DeleteFileW(t);return ERR_FILE_CANT_WRITE;}
    return OK;
}
}
