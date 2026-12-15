// SPDX-License-Identifier: 0BSD
#pragma once
#include "regional_water.hpp"
#include "lake_catalog.hpp"
#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <mutex>
#include <atomic>
#include <cstring>
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
namespace terraforest {
// One serialized I/O owner. Immutable blobs/checkpoints; no mutable current-world
// pointer. The compound world archive must own the selected checkpoint identity.
class NativeWaterRegionStore : public godot::RefCounted {
 GDCLASS(NativeWaterRegionStore,godot::RefCounted)
 using Bytes=godot::PackedByteArray;
 std::mutex mutex;
 godot::String directory;
 HANDLE lease=INVALID_HANDLE_VALUE;
 bool view_open=false;
 godot::Ref<godot::RefCounted> public_cache;
 godot::Ref<NativeWaterRegionStore> inherited;
 struct SessionProduct {Bytes digest,native_id;godot::String key,codec,suffix;int64_t bytes=0,offset=0,source_bytes=0;int kind=0;godot::Vector3i coordinate;bool required=true;};
 Bytes session_snapshot,public_identity,public_snapshot;
 int64_t session_record_reads=0,session_read_bytes=0;
 std::map<godot::String,SessionProduct> session_products;
 struct GeneratedRegion {uint64_t coordinate;Bytes pack,digest;int64_t offset,length,bytes;};
 Bytes public_base;std::map<uint64_t,GeneratedRegion> public_regions;
 bool opened() const{return lease!=INVALID_HANDLE_VALUE||view_open;}
 Bytes indexed_id,indexed_catalog;
 int64_t index_loads=0,index_hits=0;
 bool index(const Bytes &id){
  if(id.size()!=32)return false;
  if(id==indexed_id){++index_hits;return true;}
  Bytes bytes;std::map<uint64_t,Bytes> checked;
  if(!read(id,".checkpoint",CATALOG_LIMIT,bytes)||!parse(bytes,checked))return false;
  indexed_catalog=bytes;indexed_id=id;++index_loads;return true;
 }
 int64_t lower_bound(uint64_t wanted) const {
  int64_t lo=0,hi=indexed_catalog.decode_u32(8);
  while(lo<hi){int64_t mid=lo+(hi-lo)/2;if(indexed_catalog.decode_u64(12+mid*40)<wanted)lo=mid+1;else hi=mid;}
  return lo;
 }
 static constexpr int64_t REGION_LIMIT=8*1024*1024,CATALOG_LIMIT=4*1024*1024;
 static Bytes hash(const Bytes &b){godot::Ref<godot::HashingContext> h;h.instantiate();h->start(godot::HashingContext::HASH_SHA256);h->update(b);return h->finish();}
 static godot::Dictionary result(bool ok){godot::Dictionary d;d["ok"]=ok;return d;}
 static uint64_t key(const godot::Vector3i &p){return (uint64_t(p.x)<<24)|(uint64_t(p.y)<<12)|uint64_t(p.z);}
 static bool valid(const godot::Vector3i &p){return p.x>=0&&p.x<500&&p.y>=0&&p.y<64&&p.z>=0&&p.z<500;}
 static godot::Vector3i coordinate(uint64_t k){return godot::Vector3i((k>>24)&4095,(k>>12)&4095,k&4095);}
 godot::String path(const Bytes &id,const char *suffix) const{return directory.path_join(id.hex_encode()+suffix);}
 static bool read_file(const godot::String &path,int64_t limit,Bytes &data){
  auto name=path.utf16();HANDLE f=CreateFileW((LPCWSTR)name.get_data(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
  if(f==INVALID_HANDLE_VALUE)return false;LARGE_INTEGER size{};bool ok=GetFileSizeEx(f,&size)&&size.QuadPart>0&&size.QuadPart<=limit;
  if(ok)ok=data.resize(size.QuadPart)==godot::OK;
  DWORD got=0;if(ok)ok=ReadFile(f,data.ptrw(),DWORD(size.QuadPart),&got,nullptr)&&got==size.QuadPart;CloseHandle(f);return ok;
 }
 static godot::String public_region_key(const Bytes &id){return godot::String("water/r_")+id.hex_encode();}
 static Bytes compress_public_region(const Bytes &packet){
  if(packet.size()<32||packet.size()>REGION_LIMIT)return {};
  const auto compressed=packet.compress(godot::FileAccess::COMPRESSION_ZSTD);if(compressed.is_empty())return {};
  Bytes framed;framed.resize(8);framed.encode_u64(0,uint64_t(packet.size()));framed.append_array(compressed);return framed;
 }
 static Bytes expand_public_region(const Bytes &packet){
  if(packet.size()<=8)return {};const uint64_t size=packet.decode_u64(0);
  if(size<32||size>REGION_LIMIT)return {};
  return packet.slice(8).decompress(size,godot::FileAccess::COMPRESSION_ZSTD);
 }
 bool read(const Bytes &id,const char *suffix,int64_t limit,Bytes &data) const{
  if(public_cache.is_valid()){
   if(!std::strcmp(suffix,".water")){
    const Bytes compressed=public_cache->call("read_named_product",public_region_key(id));
    if(compressed.is_empty())return false;data=expand_public_region(compressed);
   }else data=public_cache->call("read_product",id);
   return id.size()==32&&!data.is_empty()&&data.size()<=limit&&hash(data)==id;
  }
  if(id.size()!=32)return false;const auto name=path(id,suffix).utf16();
  if(inherited.is_valid()&&GetFileAttributesW((LPCWSTR)name.get_data())==INVALID_FILE_ATTRIBUTES){
   const DWORD error=GetLastError();if(error!=ERROR_FILE_NOT_FOUND&&error!=ERROR_PATH_NOT_FOUND)return false;
   std::lock_guard<std::mutex> lock(inherited->mutex);return inherited->read(id,suffix,limit,data);
  }
  return read_file(path(id,suffix),limit,data)&&hash(data)==id;
 }
 // session_records authenticated the whole immutable pack and each advertised
 // product. Network order is digest order, so a one-pack cache repeatedly read
 // and hashed packed neighbours. Read the bounded span; the caller still checks
 // the complete advertised product hash before any byte enters the transfer.
 bool read_session_span(const SessionProduct &p,Bytes &data) const{
  if(p.native_id.size()!=32||p.offset<0||p.bytes<1||p.source_bytes<1||p.source_bytes>16*1024*1024||p.offset>p.source_bytes||p.bytes>p.source_bytes-p.offset)return false;
  const auto name=path(p.native_id,".wpack").utf16();
  HANDLE file=CreateFileW((LPCWSTR)name.get_data(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
  if(file==INVALID_HANDLE_VALUE){const DWORD error=GetLastError();
   if(inherited.is_valid()&&(error==ERROR_FILE_NOT_FOUND||error==ERROR_PATH_NOT_FOUND)){
    std::lock_guard<std::mutex> lock(inherited->mutex);return inherited->read_session_span(p,data);
   }return false;
  }
  LARGE_INTEGER size{},offset{};offset.QuadPart=p.offset;
  bool ok=GetFileSizeEx(file,&size)&&size.QuadPart==p.source_bytes&&SetFilePointerEx(file,offset,nullptr,FILE_BEGIN)&&data.resize(p.bytes)==godot::OK;
  DWORD got=0;if(ok)ok=ReadFile(file,data.ptrw(),DWORD(p.bytes),&got,nullptr)&&got==p.bytes;
  const bool closed=CloseHandle(file)!=0;return ok&&closed;
 }
 bool publish(const Bytes &data,const char *suffix,Bytes &id){
  id=hash(data);auto target=path(id,suffix);auto target_name=target.utf16();
  if(GetFileAttributesW((LPCWSTR)target_name.get_data())!=INVALID_FILE_ATTRIBUTES){Bytes old;return read(id,suffix,data.size(),old)&&old==data;}
  if(inherited.is_valid()){
   std::lock_guard<std::mutex> lock(inherited->mutex);const auto source=inherited->path(id,suffix).utf16();
   if(GetFileAttributesW((LPCWSTR)source.get_data())!=INVALID_FILE_ATTRIBUTES){Bytes old;return inherited->read(id,suffix,data.size(),old)&&old==data;}
   const DWORD error=GetLastError();if(error!=ERROR_FILE_NOT_FOUND&&error!=ERROR_PATH_NOT_FOUND)return false;
  }
  static std::atomic<uint64_t> sequence{0};
  auto temporary=target+".pending."+godot::String::num_uint64(GetCurrentProcessId())+"."+godot::String::num_uint64(++sequence);auto name=temporary.utf16();
  HANDLE f=CreateFileW((LPCWSTR)name.get_data(),GENERIC_WRITE,0,nullptr,CREATE_NEW,FILE_ATTRIBUTE_NORMAL|FILE_FLAG_WRITE_THROUGH,nullptr);
  if(f==INVALID_HANDLE_VALUE)return false;DWORD written=0;
  bool ok=WriteFile(f,data.ptr(),DWORD(data.size()),&written,nullptr)&&written==data.size()&&FlushFileBuffers(f);CloseHandle(f);
  Bytes verified;ok=ok&&read_file(temporary,data.size(),verified)&&verified==data;
  if(ok)ok=MoveFileExW((LPCWSTR)name.get_data(),(LPCWSTR)target_name.get_data(),MOVEFILE_WRITE_THROUGH);
  if(!ok)DeleteFileW((LPCWSTR)name.get_data());return ok;
 }
 static bool packet_valid(const godot::Vector3i &p,const Bytes &packet){
  godot::Ref<NativeRegionalWater> validator;validator.instantiate();return validator->restore_region_snapshot(p,packet,0,true);
 }
 static bool parse(const Bytes &bytes,std::map<uint64_t,Bytes> &entries){
  if(bytes.size()<12||bytes.size()>CATALOG_LIMIT||std::memcmp(bytes.ptr(),"TFWC\1\0\0\0",8))return false;
  uint32_t count=bytes.decode_u32(8);if(count>65536||bytes.size()!=12+int64_t(count)*40)return false;
  uint64_t previous=0;for(uint32_t i=0;i<count;++i){int64_t at=12+int64_t(i)*40;uint64_t k=bytes.decode_u64(at);auto p=coordinate(k);
   if(!valid(p)||key(p)!=k||(i&&k<=previous))return false;previous=k;entries.emplace(k,bytes.slice(at+8,at+40));}
  return true;
 }
 void close_unlocked(){if(lease!=INVALID_HANDLE_VALUE)CloseHandle(lease);lease=INVALID_HANDLE_VALUE;view_open=false;public_cache.unref();inherited.unref();directory=godot::String();indexed_id=Bytes();indexed_catalog=Bytes();index_loads=index_hits=0;session_snapshot=Bytes();session_record_reads=session_read_bytes=0;session_products.clear();public_identity=Bytes();public_snapshot=Bytes();public_base=Bytes();public_regions.clear();}
 struct GeneratedSnapshot {Bytes base,catalog;godot::Ref<NativeWaterMapIdentity> prepared;std::vector<GeneratedRegion> regions;};
 // One native metadata decoder for full canonical restore and private public
 // preparation. The public path authenticates each compressed product through
 // CAS, then the original raw-region digest and codec below.
 bool generated_snapshot(const Bytes &snapshot,GeneratedSnapshot &output) const {
  if(!opened()||snapshot.size()<112||snapshot.size()>64*1024*1024||std::memcmp(snapshot.ptr(),"TFWG\1\0\0\0",8)||snapshot.decode_u64(8)!=uint64_t(snapshot.size()-80))return false;
  Bytes index;if(!read(snapshot.slice(16,48),".windex",8*1024*1024,index)||index.size()<12||std::memcmp(index.ptr(),"TFWI\1\0\0\0",8))return false;
  const uint32_t count=index.decode_u32(8);if(count>NativeRegionalWater::MAX_REGIONS||index.size()!=12+int64_t(count)*84)return false;
  output.base=snapshot.slice(80);godot::Ref<NativeWaterMapIdentity> factory;factory.instantiate();output.prepared=factory->prepare(output.base);
  if(output.prepared.is_null()||!output.prepared->decoded->regions.empty())return false;
  output.catalog=output.prepared->catalog;uint64_t previous=0;
  for(uint32_t i=0;i<count;++i){
   const int64_t at=12+int64_t(i)*84;const uint64_t k=index.decode_u64(at);const auto point=coordinate(k);
   if(!valid(point)||key(point)!=k||(i&&k<=previous))return false;previous=k;
   const int64_t offset=index.decode_u32(at+40),length=index.decode_u32(at+44),bytes=index.decode_u32(at+48);
   if(!length||length>16*1024*1024||offset>16*1024*1024-length||bytes<32||bytes>REGION_LIMIT)return false;
   output.regions.push_back({k,index.slice(at+8,at+40),index.slice(at+52,at+84),offset,length,bytes});
  }return true;
 }
 bool generated_region(const GeneratedRegion &entry,const Bytes &catalog,Bytes &cached_id,Bytes &pack,godot::Ref<NativeRegionalWater> &single) const {
  Bytes compressed;
  if(public_cache.is_valid()){
   compressed=public_cache->call("read_named_product",public_region_key(entry.digest));if(compressed.size()!=entry.length)return false;
  }else{
   if(entry.pack!=cached_id){if(!read(entry.pack,".wpack",16*1024*1024,pack))return false;cached_id=entry.pack;}
   if(entry.offset>pack.size()||entry.length>pack.size()-entry.offset)return false;compressed=pack.slice(entry.offset,entry.offset+entry.length);
  }
  const Bytes raw=compressed.decompress(entry.bytes,godot::FileAccess::COMPRESSION_ZSTD);
  if(raw.size()!=entry.bytes||hash(raw)!=entry.digest)return false;single.instantiate();
  return single->decode(raw,true,false)&&single->regions.size()==1&&single->regions.count(entry.coordinate)&&raw.slice(32,32+raw.decode_u32(8))==catalog;
 }
 // Reuse only metadata authenticated by this reader under its pinned manifest.
 // No prepared object is retained here: it owns a reader reference itself.
 bool public_metadata(const Bytes &snapshot,GeneratedSnapshot &output) const {
  if(public_snapshot.is_empty())return generated_snapshot(snapshot,output);
  if(snapshot!=public_snapshot||public_base.is_empty())return false;
  output.base=public_base;godot::Ref<NativeWaterMapIdentity> factory;factory.instantiate();output.prepared=factory->prepare(public_base);
  if(output.prepared.is_null()||!output.prepared->decoded->regions.empty())return false;
  output.catalog=output.prepared->catalog;
  for(const auto &[k,entry]:public_regions)output.regions.push_back(entry);
  return true;
 }
 // The cache can be closed/reopened by its owner. Pin the manifest and
 // reference, and check both before creating any private completion.
 bool public_ready() const {
  if(public_cache.is_null()||public_identity.size()!=32)return false;
  const godot::Dictionary state=public_cache->call("state");
  return bool(state.get("open",false))&&bool(state.get("critical_ready",false))&&Bytes(state.get("identity",Bytes()))==public_identity;
 }
 godot::Dictionary prepare_public(const Bytes &snapshot,const godot::AABB &bounds,bool root){
  auto output=result(false);
  if(!public_ready()||(!public_snapshot.is_empty()&&snapshot!=public_snapshot))return output;
  godot::AABB closure;
  if(!root){
   if(!bounds.position.is_finite()||!bounds.size.is_finite()||bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0||!(bounds.position+bounds.size).is_finite())return output;
   closure=bounds.grow(4.0);if(!closure.position.is_finite()||!closure.size.is_finite()||!(closure.position+closure.size).is_finite())return output;
  }
  GeneratedSnapshot data;if(!public_metadata(snapshot,data))return output;
  int64_t selected=0,expanded=data.base.size();
  for(const auto &entry:data.regions)if(!root&&closure.intersects(godot::AABB(godot::Vector3(coordinate(entry.coordinate))*4,godot::Vector3(4,4,4)))){
   ++selected;expanded+=entry.bytes;
   if(selected>PUBLIC_REGION_BATCH||expanded>PUBLIC_REGION_BYTES){output["limit"]=true;return output;}
  }
  auto water=data.prepared->decoded;godot::Ref<NativeLakeCatalog> lake_catalog;lake_catalog.instantiate();const auto region_catalog=lake_catalog->encode(godot::Array());
  Bytes cached_id,pack;int64_t missing=0;
  water->projection_base_bytes=data.base.size();
  for(const auto &entry:data.regions){
   water->projection_region_bytes.emplace(entry.coordinate,uint32_t(entry.bytes));
   if(root||!closure.intersects(godot::AABB(godot::Vector3(coordinate(entry.coordinate))*4,godot::Vector3(4,4,4)))){water->deferred_regions.emplace(entry.coordinate,entry.digest);continue;}
   godot::Ref<NativeRegionalWater> single;
   if(!generated_region(entry,region_catalog,cached_id,pack,single)){++missing;continue;}
   if(single->total>NativeRegionalWater::MAX_TOTAL-water->total||single->solid_cache_bytes>64*1024*1024-water->solid_cache_bytes)return output;
   water->regions.emplace(entry.coordinate,std::move(single->regions.begin()->second));water->total+=single->total;water->solid_cache_bytes+=single->solid_cache_bytes;
  }
  if(missing){output["unavailable"]=true;output["missing_regions"]=missing;return output;}
  if(!public_ready())return output;
  water->stage_restored_regions();water->invalidate_snapshot(false);water->projection_identity=public_identity;data.prepared->public_identity=public_identity;
  if(public_snapshot.is_empty()){
   public_base=data.base;for(const auto &entry:data.regions)public_regions.emplace(entry.coordinate,entry);
   public_snapshot=snapshot;
  }
  data.prepared->public_reader=godot::Ref<NativeWaterRegionStore>(this);
  Bytes closure_identity;closure_identity.resize(48);
  for(int axis=0;axis<3;++axis){closure_identity.encode_double(axis*8,bounds.position[axis]);closure_identity.encode_double(24+axis*8,bounds.size[axis]);}
  Bytes certified=public_identity;certified.append_array(hash(snapshot));certified.append_array(closure_identity);certified.append(root?1:0);
  data.prepared->identity="public-water-v1|"+hash(certified).hex_encode();
  output["ok"]=true;output["prepared"]=data.prepared;output["regions"]=selected;output["deferred_regions"]=int64_t(water->deferred_regions.size());output["expanded_bytes"]=expanded;return output;
 }
protected:
 static void _bind_methods(){
  godot::ClassDB::bind_method(godot::D_METHOD("pack_generated_snapshot","snapshot"),&NativeWaterRegionStore::pack_generated_snapshot);
  godot::ClassDB::bind_method(godot::D_METHOD("publish_frozen_regions","snapshot","previous"),&NativeWaterRegionStore::publish_frozen_regions);
  godot::ClassDB::bind_method(godot::D_METHOD("prepare_saved_regions","snapshot"),&NativeWaterRegionStore::prepare_saved_regions);
  godot::ClassDB::bind_method(godot::D_METHOD("unpack_generated_snapshot","snapshot"),&NativeWaterRegionStore::unpack_generated_snapshot);
  godot::ClassDB::bind_method(godot::D_METHOD("prepare_public_snapshot","snapshot","bounds"),&NativeWaterRegionStore::prepare_public_snapshot);
  godot::ClassDB::bind_method(godot::D_METHOD("prepare_public_root","snapshot"),&NativeWaterRegionStore::prepare_public_root);
  godot::ClassDB::bind_method(godot::D_METHOD("prepare_public_regions","request"),&NativeWaterRegionStore::prepare_public_regions);
  BIND_CONSTANT(PUBLIC_REGION_BATCH);BIND_CONSTANT(PUBLIC_REGION_BYTES);
  godot::ClassDB::bind_method(godot::D_METHOD("merge_water_snapshot","resident","inherited_checkpoint"),&NativeWaterRegionStore::merge_water_snapshot);
  godot::ClassDB::bind_method(godot::D_METHOD("checkpoint_window","checkpoint","minimum","maximum","cursor","limit"),&NativeWaterRegionStore::checkpoint_window);
  godot::ClassDB::bind_method(godot::D_METHOD("describe_water_snapshot","snapshot"),&NativeWaterRegionStore::describe_water_snapshot);
  godot::ClassDB::bind_method(godot::D_METHOD("publish_water_snapshot","snapshot"),&NativeWaterRegionStore::publish_water_snapshot);
  godot::ClassDB::bind_method(godot::D_METHOD("expand_water_snapshot","snapshot"),&NativeWaterRegionStore::expand_water_snapshot);
  godot::ClassDB::bind_method(godot::D_METHOD("checkpoint_page","checkpoint","cursor","limit"),&NativeWaterRegionStore::checkpoint_page);
  godot::ClassDB::bind_method(godot::D_METHOD("index_stats"),&NativeWaterRegionStore::index_stats);
  godot::ClassDB::bind_method(godot::D_METHOD("open_store","absolute_directory"),&NativeWaterRegionStore::open_store);
  godot::ClassDB::bind_method(godot::D_METHOD("open_view","absolute_directory"),&NativeWaterRegionStore::open_view);
  godot::ClassDB::bind_method(godot::D_METHOD("open_overlay","absolute_directory","base","writable"),&NativeWaterRegionStore::open_overlay,DEFVAL(true));
  godot::ClassDB::bind_method(godot::D_METHOD("open_public_view","cache"),&NativeWaterRegionStore::open_public_view);
  godot::ClassDB::bind_method(godot::D_METHOD("session_records","snapshot","record_limit","require_generated_regions"),&NativeWaterRegionStore::session_records,DEFVAL(true));
  godot::ClassDB::bind_method(godot::D_METHOD("inspect_session_window","bounds"),&NativeWaterRegionStore::inspect_session_window);
  godot::ClassDB::bind_method(godot::D_METHOD("read_session_record","snapshot","digest"),&NativeWaterRegionStore::read_session_record);
  godot::ClassDB::bind_method(godot::D_METHOD("close"),&NativeWaterRegionStore::close);
  godot::ClassDB::bind_method(godot::D_METHOD("publish_region","coordinate","packet"),&NativeWaterRegionStore::publish_region);
  godot::ClassDB::bind_method(godot::D_METHOD("publish_checkpoint","coordinates","digests"),&NativeWaterRegionStore::publish_checkpoint);
  godot::ClassDB::bind_method(godot::D_METHOD("read_region","checkpoint","coordinate"),&NativeWaterRegionStore::read_region);
 }
public:
 enum {PUBLIC_REGION_BATCH=256,PUBLIC_REGION_BYTES=16*1024*1024};
 // Versioned generated-water packs. Each record is an independently compressed
 // native region snapshot, including original ownership/contacts/vacancies.
 // Existing edited-ocean APIs and their strict packet contract are unchanged.
 Bytes pack_generated_snapshot(const Bytes &snapshot){
  std::lock_guard<std::mutex> lock(mutex);
  if(lease==INVALID_HANDLE_VALUE||snapshot.size()>NativeRegionalWater::MAX_EXPANDED_BYTES)return {};
  godot::Ref<NativeRegionalWater> water;water.instantiate();
  if(!water->decode(snapshot,true,false)||water->regions.size()>NativeRegionalWater::MAX_REGIONS)return {};
  auto catalog=snapshot.slice(32,32+snapshot.decode_u32(8));
  return write_regions(water,catalog,{},true);
 }
 // The prior root comes from a verified load or the last completed compound
 // publication. Never select "latest" from the directory of immutable packs.
 Bytes publish_frozen_regions(const godot::Ref<NativeWaterSnapshot> &snapshot,const Bytes &previous){
  std::lock_guard<std::mutex> lock(mutex);
  if(lease==INVALID_HANDLE_VALUE||snapshot.is_null()||!snapshot->regional)return {};
  std::lock_guard<std::mutex> capture_lock(snapshot->serialization);
  auto water=snapshot->frozen;
  if(water.is_null()||!water->deferred_regions.empty()||water->regions.size()>NativeRegionalWater::MAX_REGIONS)return {};
  // This exact immutable capture already authenticated the mapping from
  // coordinates to pack ranges. Verify its dependencies in this store
  // without encoding, decompressing or rewriting unchanged regions.
  if(!previous.is_empty()&&snapshot->published==previous){
   GeneratedSnapshot data;if(!generated_snapshot(previous,data))return {};
   std::map<godot::String,Bytes> packs;
   for(const auto &entry:data.regions)packs.emplace(entry.pack.hex_encode(),entry.pack);
   for(const auto &[id,key]:packs){
    Bytes verified;if(!read(key,".wpack",16*1024*1024,verified))return {};
   }
   return previous;
  }
  auto result=write_regions(water,snapshot->catalog,previous,false);
  if(!result.is_empty())snapshot->published=result;
  return result;
 }
private:
 Bytes write_regions(const godot::Ref<NativeRegionalWater> &water,const Bytes &catalog,const Bytes &previous,bool contiguous){
  GeneratedSnapshot prior;
  if(!previous.is_empty()&&!generated_snapshot(previous,prior))return {};
  godot::Ref<NativeRegionalWater> empty;empty.instantiate();auto base=empty->capture_snapshot(catalog);
  if(base.is_empty())return {};
  godot::Ref<NativeLakeCatalog> lake_catalog;lake_catalog.instantiate();auto region_catalog=lake_catalog->encode(godot::Array());
  Bytes index;if(index.resize(12+water->regions.size()*84)!=godot::OK)return {};index.fill(0);
  std::memcpy(index.ptrw(),"TFWI\1\0\0\0",8);index.encode_u32(8,water->regions.size());
  Bytes pack;std::vector<int64_t> rows;
  auto flush=[&](){
   if(rows.empty())return true;Bytes id;if(!publish(pack,".wpack",id))return false;
   for(auto row:rows)std::memcpy(index.ptrw()+row+8,id.ptr(),32);
   pack=Bytes();rows.clear();return true;
  };
  int64_t row=12,decoded_bytes=base.size();size_t cursor=0;
  std::map<godot::String,std::vector<const GeneratedRegion*>> reused;
  water->total=0;
  for(const auto &[k,r]:water->regions){
   godot::Ref<NativeRegionalWater> single;single.instantiate();single->regions.emplace(k,r);
   for(auto amount:r.water)single->total+=amount;
   if(single->total>NativeRegionalWater::MAX_TOTAL-water->total)return {};
   water->total+=single->total;
   auto raw=single->capture_snapshot(region_catalog);
   if(raw.is_empty()||raw.size()>REGION_LIMIT)return {};
   decoded_bytes+=raw.size();
   if(contiguous&&decoded_bytes>NativeRegionalWater::MAX_EXPANDED_BYTES)return {};
   auto digest=hash(raw);if(digest.size()!=32)return {};
   index.encode_u64(row,k);index.encode_u32(row+48,raw.size());
   std::memcpy(index.ptrw()+row+52,digest.ptr(),32);
   while(cursor<prior.regions.size()&&prior.regions[cursor].coordinate<k)++cursor;
   if(cursor<prior.regions.size()){
    const auto &old=prior.regions[cursor];
    if(old.coordinate==k&&old.bytes==raw.size()&&old.digest==digest){
     std::memcpy(index.ptrw()+row+8,old.pack.ptr(),32);
     index.encode_u32(row+40,old.offset);index.encode_u32(row+44,old.length);
     reused[old.pack.hex_encode()].push_back(&old);
     row+=84;continue;
    }
   }
   // The old whole-snapshot validator is now a per-packet admission check.
   // Reloading into the temporary owner cannot mutate the pinned live state.
   if(!contiguous&&!single->decode(raw,false,false))return {};
   auto compressed=raw.compress(godot::FileAccess::COMPRESSION_ZSTD);
   if(compressed.is_empty()||compressed.size()>16*1024*1024)return {};
   if(pack.size()+compressed.size()>1024*1024&&!flush())return {};
   index.encode_u32(row+40,pack.size());index.encode_u32(row+44,compressed.size());
   rows.push_back(row);pack.append_array(compressed);row+=84;
  }
  if(!flush())return {};
  // Verify immutable dependencies once per pack even when a later save
  // interleaves old and edited coordinates. Never publish over missing data.
  for(const auto &[id,entries]:reused){
   Bytes existing;if(!read(entries.front()->pack,".wpack",16*1024*1024,existing))return {};
   for(const auto *entry:entries){
    if(entry->offset>existing.size()||entry->length>existing.size()-entry->offset)return {};
    auto raw=existing.slice(entry->offset,entry->offset+entry->length).decompress(entry->bytes,godot::FileAccess::COMPRESSION_ZSTD);
    if(raw.size()!=entry->bytes||hash(raw)!=entry->digest)return {};
   }
  }
  auto digest=water->encode_snapshot(catalog,true);
  if(digest.size()!=32)return {};
  Bytes id;if(!publish(index,".windex",id))return {};
  Bytes out;out.resize(80+base.size());out.fill(0);std::memcpy(out.ptrw(),"TFWG\1\0\0\0",8);
  out.encode_u64(8,base.size());std::memcpy(out.ptrw()+16,id.ptr(),32);
  std::memcpy(out.ptrw()+48,digest.ptr(),32);std::memcpy(out.ptrw()+80,base.ptr(),base.size());return out;
 }
public:
 // Restore into a private simulation owner one bounded packet at a time.
 // No partial state reaches the scene, even if the last pack is corrupt.
 godot::Ref<NativeWaterMapIdentity> prepare_saved_regions(const Bytes &snapshot){
  std::lock_guard<std::mutex> lock(mutex);
  GeneratedSnapshot data;if(!generated_snapshot(snapshot,data))return {};
  auto water=data.prepared->decoded;
  godot::Ref<NativeLakeCatalog> catalog;catalog.instantiate();const auto region_catalog=catalog->encode(godot::Array());
  std::map<godot::String,std::vector<const GeneratedRegion*>> packs;
  for(const auto &entry:data.regions)packs[entry.pack.hex_encode()].push_back(&entry);
  Bytes cached_id,pack;
  for(const auto &[id,entries]:packs){
   for(const auto *entry:entries){
    // Bound a packet's expansion against available commit, including the
    // decoded triangle arrays. Never rely on a claimed whole-world size.
    MEMORYSTATUSEX memory{};memory.dwLength=sizeof(memory);
    if(!GlobalMemoryStatusEx(&memory)||memory.ullAvailPageFile<uint64_t(entry->bytes)*4+16*1024*1024)return {};
    godot::Ref<NativeRegionalWater> single;
    if(!generated_region(*entry,region_catalog,cached_id,pack,single)||
       single->total>NativeRegionalWater::MAX_TOTAL-water->total||
       single->solid_cache_bytes>64*1024*1024-water->solid_cache_bytes)return {};
    water->regions.emplace(entry->coordinate,std::move(single->regions.begin()->second));
    water->total+=single->total;water->solid_cache_bytes+=single->solid_cache_bytes;
   }
  }
  const auto digest=water->encode_snapshot(data.catalog,true,data.base.decode_u32(4));
  if(digest.size()!=32||digest!=snapshot.slice(48,80))return {};
  // The catalog-only base was written by an empty owner. Preserve the
  // oldest actual occupancy revision for the scene's migration check.
  uint32_t version=data.base.decode_u32(4);
  for(const auto &[k,r]:water->regions)version=std::min<uint32_t>(version,r.occupancy_version);
  data.prepared->bytes.encode_u32(4,version);
  water->stage_restored_regions();
  data.prepared->identity="snapshot-v1|"+digest.hex_encode();
  return data.prepared;
 }
 Bytes unpack_generated_snapshot(const Bytes &snapshot){
  std::lock_guard<std::mutex> lock(mutex);GeneratedSnapshot data;if(!generated_snapshot(snapshot,data))return {};
  int64_t expanded=data.base.size();
  for(const auto &entry:data.regions)if((expanded+=entry.bytes)>NativeRegionalWater::MAX_EXPANDED_BYTES)return {};
  auto water=data.prepared->decoded;godot::Ref<NativeLakeCatalog> lake_catalog;lake_catalog.instantiate();const auto region_catalog=lake_catalog->encode(godot::Array());
  Bytes cached_id,pack;
  for(const auto &entry:data.regions){
   godot::Ref<NativeRegionalWater> single;if(!generated_region(entry,region_catalog,cached_id,pack,single)||single->total>NativeRegionalWater::MAX_TOTAL-water->total)return {};
   water->regions.emplace(entry.coordinate,single->regions.begin()->second);water->total+=single->total;
  }
  water->invalidate_snapshot(false);auto output=water->capture_snapshot(data.catalog);
  if(data.regions.empty()&&!output.is_empty())output.encode_u32(4,data.base.decode_u32(4));
  return !output.is_empty()&&hash(output)==snapshot.slice(48,80)&&water->validate_snapshot(output)?output:Bytes();
 }
 godot::Dictionary prepare_public_snapshot(const Bytes &snapshot,const godot::AABB &bounds){
  std::lock_guard<std::mutex> lock(mutex);return prepare_public(snapshot,bounds,false);
 }
 godot::Dictionary prepare_public_root(const Bytes &snapshot){
  std::lock_guard<std::mutex> lock(mutex);return prepare_public(snapshot,godot::AABB(),true);
 }
 godot::Ref<NativeWaterRegionBatch> prepare_public_regions(const godot::Ref<NativeWaterRegionRequest> &request){
  std::lock_guard<std::mutex> lock(mutex);
  if(request.is_null()||request->identity!=public_identity||!public_ready()||public_snapshot.is_empty()||request->records.empty()||request->records.size()>PUBLIC_REGION_BATCH)return {};
  godot::PackedStringArray products;
  for(const auto &[coordinate,digest]:request->records){
   const auto found=public_regions.find(coordinate);if(found==public_regions.end()||digest!=found->second.digest)return {};
   products.push_back(public_region_key(digest));
  }
  // The cache scheduler owns bounded authenticated delivery. Announce the
  // whole batch before reading it, so one missing packet cannot hide the
  // remaining local demand behind arbitrary distant background products.
  if(!bool(public_cache->call("request_named_products",products)))return {};
  godot::Ref<NativeWaterMapIdentity> factory;factory.instantiate();auto prepared=factory->prepare(public_base);
  if(prepared.is_null()||!prepared->decoded->regions.empty())return {};
  godot::Ref<NativeWaterRegionBatch> batch;batch.instantiate();batch->identity=public_identity;batch->revision=request->revision;batch->records=request->records;
  batch->decoded=prepared->decoded;auto water=batch->decoded;
  godot::Ref<NativeLakeCatalog> catalog;catalog.instantiate();const auto region_catalog=catalog->encode(godot::Array());
  Bytes cached_id,pack;int64_t expanded=public_base.size();
  for(const auto &[coordinate,digest]:request->records){
   const auto found=public_regions.find(coordinate);if(found==public_regions.end())return {};
   const auto &entry=found->second;
   if(digest!=entry.digest||entry.bytes>PUBLIC_REGION_BYTES-expanded)return {};expanded+=entry.bytes;
   godot::Ref<NativeRegionalWater> single;if(!generated_region(entry,region_catalog,cached_id,pack,single)||single->total>NativeRegionalWater::MAX_TOTAL-water->total||single->solid_cache_bytes>64*1024*1024-water->solid_cache_bytes)return {};
   water->regions.emplace(entry.coordinate,std::move(single->regions.begin()->second));water->total+=single->total;water->solid_cache_bytes+=single->solid_cache_bytes;
  }
  if(water->regions.size()!=request->records.size()||!public_ready())return {};
  water->stage_restored_regions();return batch;
 }
 ~NativeWaterRegionStore(){close();}
 bool open_store(const godot::String &absolute_directory){std::lock_guard<std::mutex> lock(mutex);if(opened()||!absolute_directory.is_absolute_path())return false;
  if(godot::DirAccess::make_dir_recursive_absolute(absolute_directory)!=godot::OK)return false;
  auto name=absolute_directory.path_join("writer.lock").utf16();lease=CreateFileW((LPCWSTR)name.get_data(),GENERIC_READ|GENERIC_WRITE,0,nullptr,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,nullptr);
  if(lease==INVALID_HANDLE_VALUE)return false;directory=absolute_directory;return true;
 }
 // Checkpoints and blobs are append-only and content addressed. A future
 // reclamation API must add reader pins before retiring any generation.
 // The existing open_store lease remains exclusive, including legacy readers.
 bool open_view(const godot::String &absolute_directory){
  std::lock_guard<std::mutex> lock(mutex);
  if(opened()||!absolute_directory.is_absolute_path()||absolute_directory.begins_with("res://")||absolute_directory.begins_with("user://"))return false;
  auto name=absolute_directory.utf16();DWORD attributes=GetFileAttributesW((LPCWSTR)name.get_data());
  if(attributes==INVALID_FILE_ATTRIBUTES||!(attributes&FILE_ATTRIBUTE_DIRECTORY)||(attributes&FILE_ATTRIBUTE_REPARSE_POINT))return false;
  directory=absolute_directory;view_open=true;return true;
 }
 bool open_public_view(const godot::Ref<godot::RefCounted> &cache){
  std::lock_guard<std::mutex> lock(mutex);
  if(opened()||cache.is_null()||!cache->is_class("NativeSessionWorld"))return false;
  const godot::Dictionary state=cache->call("state");if(!bool(state.get("open",false)))return false;
  const Bytes identity=state.get("identity",Bytes());if(identity.size()!=32)return false;
  public_cache=cache;public_identity=identity;view_open=true;return true;
 }
 bool open_overlay(const godot::String &target,const godot::Ref<NativeWaterRegionStore> &base,bool writable=true){
  if(base.is_null()||base.ptr()==this||!target.is_absolute_path())return false;
  {std::lock_guard<std::mutex> lock(mutex);if(opened())return false;}
  godot::String source;
  {std::lock_guard<std::mutex> lock(base->mutex);if(!base->view_open||base->directory.is_empty()||base->public_cache.is_valid()||base->inherited.is_valid())return false;source=base->directory;}
  const auto destination=target.replace("\\","/").simplify_path().to_lower(),original=source.replace("\\","/").simplify_path().to_lower();
  if(destination==original||destination.begins_with(original+godot::String("/"))||original.begins_with(destination+godot::String("/")))return false;
  const auto target_name=target.utf16();const DWORD target_info=GetFileAttributesW((LPCWSTR)target_name.get_data());
  if(target_info!=INVALID_FILE_ATTRIBUTES&&(!(target_info&FILE_ATTRIBUTE_DIRECTORY)||(target_info&FILE_ATTRIBUTE_REPARSE_POINT)))return false;
  for(godot::String parent=target.get_base_dir();!parent.is_empty();){
   const auto name=parent.utf16();const DWORD info=GetFileAttributesW((LPCWSTR)name.get_data());if(info==INVALID_FILE_ATTRIBUTES||!(info&FILE_ATTRIBUTE_DIRECTORY)||(info&FILE_ATTRIBUTE_REPARSE_POINT))return false;
   const auto next=parent.get_base_dir();if(next==parent)break;parent=next;
  }
  if(!(writable?open_store(target):open_view(target)))return false;
  std::scoped_lock lock(mutex,base->mutex);
  if(!base->view_open||base->directory!=source||base->public_cache.is_valid()||base->inherited.is_valid()){close_unlocked();return false;}
  inherited=base;return true;
 }
 // Startup still requires the existing owner's complete canonical water state.
 // Each region is nevertheless an independent compressed product, so later
 // changes need no packed-neighbour transfer or transport-side water schema.
 godot::Dictionary session_records(const Bytes &snapshot,int64_t record_limit,bool require_generated_regions=true){
  std::lock_guard<std::mutex> lock(mutex);
  if(!opened()||record_limit<1)return result(false);
  record_limit=std::min<int64_t>(record_limit,int64_t(NativeRegionalWater::MAX_REGIONS)+1);
  godot::Array records;std::map<godot::String,SessionProduct> staged;
  auto add=[&](SessionProduct p){
   if(p.digest.size()!=32||p.bytes<=0||staged.size()>=uint64_t(record_limit)||staged.count(p.digest.hex_encode()))return false;
   p.required=p.kind!=1||require_generated_regions;
   godot::Dictionary row;row["key"]=p.key;row["codec"]=p.codec;row["version"]=1;row["flags"]=p.required?1:0;row["bytes"]=p.bytes;row["digest"]=p.digest;records.push_back(row);staged.emplace(p.digest.hex_encode(),std::move(p));return true;
  };
  const bool generated=snapshot.size()>=8&&!std::memcmp(snapshot.ptr(),"TFWG\1\0\0\0",8);
  const bool edited=snapshot.size()>=8&&!std::memcmp(snapshot.ptr(),"TFWS\1\0\0\0",8);
  if(generated){
   if(snapshot.size()<112||snapshot.size()>64*1024*1024||snapshot.decode_u64(8)!=uint64_t(snapshot.size()-80))return result(false);
   Bytes index;const auto id=snapshot.slice(16,48);
   if(!read(id,".windex",8*1024*1024,index)||index.size()<12||std::memcmp(index.ptr(),"TFWI\1\0\0\0",8))return result(false);
   const auto count=index.decode_u32(8);if(count>NativeRegionalWater::MAX_REGIONS||count+1>record_limit||index.size()!=12+int64_t(count)*84)return result(false);
   godot::Ref<NativeRegionalWater> base;base.instantiate();if(!base->restore_snapshot(snapshot.slice(80))||!base->regions.empty())return result(false);
   SessionProduct metadata;metadata.digest=id;metadata.native_id=id;metadata.key="water/generated_index";metadata.codec="water.generated_index";metadata.suffix=".windex";metadata.bytes=index.size();if(!add(metadata))return result(false);
   Bytes cached_id,pack;uint64_t previous=0;
   for(uint32_t n=0;n<count;++n){const int64_t at=12+int64_t(n)*84;const auto k=index.decode_u64(at);const auto p=coordinate(k);
    if(!valid(p)||key(p)!=k||(n&&k<=previous))return result(false);previous=k;
    const auto pack_id=index.slice(at+8,at+40),raw_digest=index.slice(at+52,at+84);
    const uint64_t offset=index.decode_u32(at+40),length=index.decode_u32(at+44),size=index.decode_u32(at+48);
    if(!length||length>16*1024*1024||size<32||size>REGION_LIMIT)return result(false);Bytes compressed;
    if(public_cache.is_valid())compressed=public_cache->call("read_named_product",public_region_key(raw_digest));
    else {if(pack_id!=cached_id){if(!read(pack_id,".wpack",16*1024*1024,pack))return result(false);cached_id=pack_id;}
     if(offset+length>uint64_t(pack.size()))return result(false);compressed=pack.slice(offset,offset+length);}
    if(compressed.size()!=int64_t(length))return result(false);
    SessionProduct product;product.digest=hash(compressed);product.native_id=pack_id;product.key=public_region_key(raw_digest);product.codec="water.generated_region.zstd";product.suffix=".wpack";product.bytes=length;product.offset=offset;product.source_bytes=pack.size();product.kind=1;product.coordinate=p;if(!add(product))return result(false);
   }
  }else if(edited){
   if(snapshot.size()<48||snapshot.size()>64*1024*1024||snapshot.decode_u64(8)!=uint64_t(snapshot.size()-48)||!index(snapshot.slice(16,48)))return result(false);
   godot::Ref<NativeRegionalWater> base;base.instantiate();if(!base->restore_snapshot(snapshot.slice(48))||!base->edited_region_coordinates().is_empty())return result(false);
   const int64_t count=indexed_catalog.decode_u32(8);if(count+1>record_limit)return result(false);
   SessionProduct metadata;metadata.digest=indexed_id;metadata.native_id=indexed_id;metadata.key="water/edited_index";metadata.codec="water.edited_index";metadata.suffix=".checkpoint";metadata.bytes=indexed_catalog.size();if(!add(metadata))return result(false);
   for(int64_t n=0;n<count;++n){const auto id=indexed_catalog.slice(20+n*40,52+n*40);Bytes packet,compressed;
    if(public_cache.is_valid())compressed=public_cache->call("read_named_product",public_region_key(id));
    else {if(!read(id,".water",REGION_LIMIT,packet))return result(false);compressed=compress_public_region(packet);}
    if(compressed.is_empty())return result(false);
    SessionProduct product;product.digest=hash(compressed);product.native_id=id;product.key=public_region_key(id);product.codec="water.edited_region.zstd";product.suffix=".water";product.bytes=compressed.size();product.kind=2;product.coordinate=coordinate(indexed_catalog.decode_u64(12+n*40));if(!add(product))return result(false);
   }
  }else{
   godot::Ref<NativeRegionalWater> water;water.instantiate();godot::Ref<NativeLakeCatalog> lakes;lakes.instantiate();
   if(!water->validate_snapshot(snapshot)&&!lakes->validate_snapshot(snapshot))return result(false);
  }
  session_snapshot=snapshot;session_products=std::move(staged);session_record_reads=session_read_bytes=0;auto out=result(true);out["records"]=records;return out;
 }
 // Read-only source census. Spatial overlap is not hydration/collision
 // readiness. Count the source-declared mandatory bytes independently.
 godot::Dictionary inspect_session_window(const godot::AABB &bounds){
  std::lock_guard<std::mutex> lock(mutex);
  if(!opened()||session_snapshot.is_empty()||!bounds.position.is_finite()||!bounds.size.is_finite()||
     !(bounds.position+bounds.size).is_finite()||bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0)return result(false);
  int64_t total_bytes=0,metadata_bytes=0,metadata_records=0,region_records=0,window_bytes=0,window_records=0,required_bytes=0;
  for(const auto &[id,p]:session_products){
   total_bytes+=p.bytes;if(p.required)required_bytes+=p.bytes;
   if(!p.kind){metadata_bytes+=p.bytes;++metadata_records;continue;}
   ++region_records;
   // The owning water codec uses8 half-metre cells per region, matching
   // NativeRegionalWater's region snapshots and local-capture coordinates.
   if(bounds.intersects(godot::AABB(godot::Vector3(p.coordinate)*4,godot::Vector3(4,4,4)))){window_bytes+=p.bytes;++window_records;}
  }
  auto out=result(true);out["records"]=int64_t(session_products.size());out["bytes"]=total_bytes;
  out["metadata_records"]=metadata_records;out["metadata_bytes"]=metadata_bytes;out["region_records"]=region_records;
  out["window_records"]=window_records;out["window_bytes"]=window_bytes;out["outside_bytes"]=total_bytes-metadata_bytes-window_bytes;
  out["spatial_lower_bound_bytes"]=metadata_bytes+window_bytes;out["current_required_bytes"]=required_bytes;return out;
 }
 Bytes read_session_record(const Bytes &snapshot,const Bytes &expected){
  std::lock_guard<std::mutex> lock(mutex);
  if(!opened()||expected.size()!=32||snapshot!=session_snapshot)return {};
  const auto found=session_products.find(expected.hex_encode());if(found==session_products.end())return {};const auto &p=found->second;Bytes bytes;
  if(public_cache.is_valid())bytes=public_cache->call("read_product",expected);
  else if(p.kind==1){
   if(!read_session_span(p,bytes))return {};session_read_bytes+=bytes.size();
  }else if(p.kind==2){Bytes raw;if(!read(p.native_id,".water",REGION_LIMIT,raw))return {};bytes=compress_public_region(raw);}
  else {const auto suffix=p.suffix.utf8();if(!read(p.native_id,suffix.get_data(),p.bytes,bytes))return {};}
  if(bytes.is_empty()||bytes.size()!=p.bytes||hash(bytes)!=expected)return {};
  ++session_record_reads;return bytes;
 }
 void close(){std::lock_guard<std::mutex> lock(mutex);close_unlocked();}
 godot::Dictionary publish_region(const godot::Vector3i &p,const Bytes &packet){std::lock_guard<std::mutex> lock(mutex);
  if(lease==INVALID_HANDLE_VALUE||!valid(p)||packet.size()>REGION_LIMIT||!packet_valid(p,packet))return result(false);
  Bytes id;if(!publish(packet,".water",id))return result(false);auto out=result(true);out["digest"]=id;
  godot::Ref<NativeWaterRegionReceipt> receipt;receipt.instantiate();receipt->coordinate=p;receipt->packet=packet;receipt->digest=id;out["receipt"]=receipt;return out;
 }
 godot::Dictionary publish_checkpoint(const godot::PackedInt32Array &coordinates,const godot::Array &digests){std::lock_guard<std::mutex> lock(mutex);
  if(lease==INVALID_HANDLE_VALUE||coordinates.size()%3||digests.size()!=coordinates.size()/3||digests.size()>65536)return result(false);
  std::map<uint64_t,Bytes> entries;
  for(int64_t i=0;i<digests.size();++i){godot::Vector3i p(coordinates[i*3],coordinates[i*3+1],coordinates[i*3+2]);if(!valid(p)||digests[i].get_type()!=godot::Variant::PACKED_BYTE_ARRAY)return result(false);
   Bytes id=digests[i],packet;if(!entries.emplace(key(p),id).second||!read(id,".water",REGION_LIMIT,packet)||!packet_valid(p,packet))return result(false);
  }
  Bytes bytes;bytes.resize(12+entries.size()*40);std::memcpy(bytes.ptrw(),"TFWC\1\0\0\0",8);bytes.encode_u32(8,entries.size());int64_t at=12;
  for(const auto &[k,id]:entries){bytes.encode_u64(at,k);std::memcpy(bytes.ptrw()+at+8,id.ptr(),32);at+=40;}
  Bytes id;if(!publish(bytes,".checkpoint",id))return result(false);auto out=result(true);out["checkpoint"]=id;out["regions"]=int64_t(entries.size());return out;
 }
 godot::Dictionary read_region(const Bytes &checkpoint,const godot::Vector3i &p){std::lock_guard<std::mutex> lock(mutex);
  if(!opened()||!valid(p))return result(false);
  if(!index(checkpoint))return result(false);
  int64_t n=lower_bound(key(p));if(n>=indexed_catalog.decode_u32(8)||indexed_catalog.decode_u64(12+n*40)!=key(p))return result(false);
  Bytes id=indexed_catalog.slice(20+n*40,52+n*40),packet;
  if(!read(id,".water",REGION_LIMIT,packet)||!packet_valid(p,packet))return result(false);
  auto out=result(true);out["packet"]=packet;out["digest"]=id;
  godot::Ref<NativeWaterRegionReceipt> receipt;receipt.instantiate();receipt->coordinate=p;receipt->packet=packet;receipt->digest=id;out["receipt"]=receipt;return out;
 }
 godot::Dictionary checkpoint_page(const Bytes &checkpoint,int64_t cursor,int64_t limit){
  std::lock_guard<std::mutex> lock(mutex);
  if(!opened()||cursor<0||limit<1||limit>256||!index(checkpoint))return result(false);
  int64_t count=indexed_catalog.decode_u32(8);if(cursor>count)return result(false);
  int64_t end=std::min(count,cursor+limit);godot::PackedInt32Array coordinates;Bytes digests;
  coordinates.resize((end-cursor)*3);digests.resize((end-cursor)*32);
  for(int64_t n=cursor;n<end;++n){auto p=coordinate(indexed_catalog.decode_u64(12+n*40));int64_t i=n-cursor;
   coordinates.set(i*3,p.x);coordinates.set(i*3+1,p.y);coordinates.set(i*3+2,p.z);
   std::memcpy(digests.ptrw()+i*32,indexed_catalog.ptr()+20+n*40,32);
  }
  auto out=result(true);out["coordinates"]=coordinates;out["digests"]=digests;out["cursor"]=end;out["complete"]=end==count;return out;
 }
 // Metadata-only admission query. At most 1024 records inspected, 256 emitted.
 // Cursor is an absolute index into this immutable checkpoint, never a live store.
 godot::Dictionary checkpoint_window(const Bytes &checkpoint,const godot::Vector3i &minimum,const godot::Vector3i &maximum,int64_t cursor,int64_t limit){
  std::lock_guard<std::mutex> lock(mutex);
  if(!opened()||!valid(minimum)||!valid(maximum)||minimum.x>maximum.x||minimum.y>maximum.y||minimum.z>maximum.z||cursor<0||limit<1||limit>256||!index(checkpoint))return result(false);
  int64_t count=indexed_catalog.decode_u32(8);if(cursor>count)return result(false);
  cursor=std::max(cursor,lower_bound(key(godot::Vector3i(minimum.x,0,0))));
  int64_t end=lower_bound(key(godot::Vector3i(maximum.x+1,0,0))),scanned=0;
  godot::PackedInt32Array coordinates;Bytes digests;
  while(cursor<end&&scanned<1024&&coordinates.size()/3<limit){
   int64_t at=12+cursor*40;auto p=coordinate(indexed_catalog.decode_u64(at));++cursor;++scanned;
   if(p.y<minimum.y||p.y>maximum.y||p.z<minimum.z||p.z>maximum.z)continue;
   coordinates.push_back(p.x);coordinates.push_back(p.y);coordinates.push_back(p.z);digests.append_array(indexed_catalog.slice(at+8,at+40));
  }
  auto out=result(true);out["coordinates"]=coordinates;out["digests"]=digests;out["cursor"]=cursor;out["complete"]=cursor>=end;out["inspected"]=scanned;return out;
 }
 godot::Dictionary describe_water_snapshot(const Bytes &snapshot){
  std::lock_guard<std::mutex> lock(mutex);
  if(!opened()||snapshot.size()<48||snapshot.size()>64*1024*1024||std::memcmp(snapshot.ptr(),"TFWS\1\0\0\0",8)||snapshot.decode_u64(8)!=uint64_t(snapshot.size()-48))return result(false);
  Bytes id=snapshot.slice(16,48),base=snapshot.slice(48);
  godot::Ref<NativeRegionalWater> validator;validator.instantiate();
  if(!validator->restore_snapshot(base)||!validator->edited_region_coordinates().is_empty()||!index(id))return result(false);
  // Existing base regions and deferred checkpoint entries must never own the same key.
  if(base.size()<32||base.decode_u32(4)<2)return result(false);
  int64_t offset=32+base.decode_u32(8),count=indexed_catalog.decode_u32(8);
  for(uint32_t n=0;n<base.decode_u32(12);++n){uint64_t k=base.decode_u64(offset+n*9076);int64_t at=lower_bound(k);
   if(at<count&&indexed_catalog.decode_u64(12+at*40)==k)return result(false);
  }
  auto out=result(true);out["base"]=base;out["checkpoint"]=id;out["archived_regions"]=count;out["blobs_verified"]=false;return out;
 }
 // Save-worker adapter. No live water references; no selected checkpoint mutation.
 Bytes publish_water_snapshot(const Bytes &snapshot){
  if(snapshot.size()>64*1024*1024&&snapshot.decode_u32(0)==NativeRegionalWater::MAGIC)
   return pack_generated_snapshot(snapshot);
  if(snapshot.size()<4||snapshot.decode_u32(0)!=0x54574654)return merge_water_snapshot(snapshot,Bytes());
  godot::Ref<NativeRegionalWater> validator;validator.instantiate();auto inspected=validator->inspect_streaming_snapshot(snapshot);
  if(!bool(inspected["ok"]))return {};godot::PackedInt32Array keys=inspected["coordinates"];Bytes packed=inspected["digests"];
  godot::Array ids;for(int64_t i=0;i<packed.size();i+=32)ids.append(packed.slice(i,i+32));
  auto inherited=publish_checkpoint(keys,ids);if(!bool(inherited["ok"]))return {};
  return merge_water_snapshot(inspected["base"],inherited["checkpoint"]);
 }
 Bytes merge_water_snapshot(const Bytes &snapshot,const Bytes &inherited){
  godot::Ref<NativeRegionalWater> water;water.instantiate();
  if(!water->restore_snapshot(snapshot)){godot::Ref<NativeLakeCatalog> catalog;catalog.instantiate();return inherited.is_empty()&&catalog->validate_snapshot(snapshot)?snapshot:Bytes();}
  std::map<uint64_t,Bytes> entries;
  if(!inherited.is_empty()){
   int64_t cursor=0;
   for(;;){auto page=checkpoint_page(inherited,cursor,256);if(!bool(page["ok"]))return {};
    godot::PackedInt32Array keys=page["coordinates"];Bytes digests=page["digests"];
    for(int64_t i=0;i<keys.size();i+=3)entries.emplace(key(godot::Vector3i(keys[i],keys[i+1],keys[i+2])),digests.slice(i/3*32,i/3*32+32));
    if(bool(page["complete"]))break;cursor=page["cursor"];
   }
  }
  auto keys=water->edited_region_coordinates();if(keys.is_empty()&&entries.empty())return snapshot;
  auto catalog=water->snapshot_catalog(snapshot);auto base=water->capture_unarchived_snapshot(catalog);if(base.is_empty())return {};
  // Never let a pristine/ordinary resident record conceal an inherited edit.
  int64_t offset=32+base.decode_u32(8);
  for(uint32_t n=0;n<base.decode_u32(12);++n)if(entries.count(base.decode_u64(offset+n*9076)))return {};
  for(int64_t i=0;i<keys.size();i+=3){godot::Vector3i p(keys[i],keys[i+1],keys[i+2]);auto reply=publish_region(p,water->capture_region_snapshot(p));
   if(!bool(reply["ok"]))return {};entries[key(p)]=reply["digest"];
  }
  if(entries.size()>65536)return {};
  godot::PackedInt32Array all_keys;godot::Array ids;
  for(const auto &[k,id]:entries){auto p=coordinate(k);all_keys.push_back(p.x);all_keys.push_back(p.y);all_keys.push_back(p.z);ids.append(id);}
  auto checkpoint=publish_checkpoint(all_keys,ids);if(!bool(checkpoint["ok"]))return {};
  Bytes id=checkpoint["checkpoint"],out;if(base.size()>64*1024*1024-48)return {};
  out.resize(48+base.size());std::memcpy(out.ptrw(),"TFWS\1\0\0\0",8);out.encode_u64(8,base.size());
  std::memcpy(out.ptrw()+16,id.ptr(),32);std::memcpy(out.ptrw()+48,base.ptr(),base.size());return out;
 }
 Bytes expand_water_snapshot(const Bytes &snapshot){
  if(snapshot.size()>=8&&!std::memcmp(snapshot.ptr(),"TFWG\1\0\0\0",8))return unpack_generated_snapshot(snapshot);
  if(snapshot.size()>=4&&snapshot.decode_u32(0)==0x54574654)return {};
  godot::Ref<NativeRegionalWater> water;water.instantiate();
  if(snapshot.size()<8||std::memcmp(snapshot.ptr(),"TFWS\1\0\0\0",8))return water->validate_snapshot(snapshot)?snapshot:Bytes();
  if(snapshot.size()<48||snapshot.size()>64*1024*1024||snapshot.decode_u64(8)!=uint64_t(snapshot.size()-48))return {};
  Bytes id=snapshot.slice(16,48),base=snapshot.slice(48);if(!water->restore_snapshot(base)||!water->edited_region_coordinates().is_empty())return {};
  int64_t cursor=0;
  for(;;){auto page=checkpoint_page(id,cursor,256);if(!bool(page["ok"]))return {};
   godot::PackedInt32Array keys=page["coordinates"];
   for(int64_t i=0;i<keys.size();i+=3){godot::Vector3i p(keys[i],keys[i+1],keys[i+2]);auto region=read_region(id,p);
    // Archive expansion is byte-preserving, not runtime occupancy admission.
    // The game coordinator migrates old geometry after the canonical bytes
    // have been verified. Runtime hydration intentionally invalidates it.
    if(!bool(region["ok"]))return {};
    godot::Ref<NativeRegionalWater> decoded;decoded.instantiate();
    if(!decoded->decode(region["packet"],true,false)||decoded->regions.size()!=1)return {};
    auto found=decoded->regions.find(key(p));
    if(found==decoded->regions.end()||found->second.ocean_state!=2||water->regions.count(key(p))||water->regions.size()>=NativeRegionalWater::MAX_REGIONS||decoded->total>NativeRegionalWater::MAX_TOTAL-water->total||decoded->solid_cache_bytes>64*1024*1024-water->solid_cache_bytes)return {};
    water->regions.emplace(key(p),found->second);water->total+=decoded->total;water->solid_cache_bytes+=decoded->solid_cache_bytes;water->invalidate_snapshot(false);
   }
   if(bool(page["complete"]))break;cursor=page["cursor"];
  }
  return water->capture_snapshot(water->snapshot_catalog(base));
 }
 godot::Dictionary index_stats(){std::lock_guard<std::mutex> lock(mutex);godot::Dictionary out;out["loads"]=index_loads;out["hits"]=index_hits;out["bytes"]=indexed_catalog.size()+indexed_id.size();out["session_record_reads"]=session_record_reads;out["session_read_bytes"]=session_read_bytes;out["session_pack_cache_bytes"]=0;return out;}
};
}
