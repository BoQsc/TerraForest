// SPDX-License-Identifier: 0BSD
#include "terrain_region_store.hpp"
#include <godot_cpp/variant/packed_string_array.hpp>
#include <set>
#include <algorithm>
namespace terraforest {
namespace {
bool valid_window(godot::Vector3i minimum,godot::Vector3i maximum){
 for(const auto &p:{minimum,maximum})if(p.x<0||p.x>31||p.z<0||p.z>31||p.y<0||p.y>4)return false;
 return minimum.x<=maximum.x&&minimum.y<=maximum.y&&minimum.z<=maximum.z;
}
bool contains_region(uint32_t key,const godot::Vector3i &lo,const godot::Vector3i &hi){
 const uint32_t v=key-1;const godot::Vector3i p(v%32,v/1024,(v/32)%32);
 return p.x>=lo.x&&p.x<=hi.x&&p.y>=lo.y&&p.y<=hi.y&&p.z>=lo.z&&p.z<=hi.z;
}
}
bool NativeTerrainRegionStore::mount_world(World &world,const Buffer &reference){
 std::lock_guard<std::mutex> lock(mutex_);return mount_world_locked(world,reference);
}
bool NativeTerrainRegionStore::public_window_ready(const Buffer &reference,godot::Vector3i lo,godot::Vector3i hi){
 std::lock_guard<std::mutex> lock(mutex_);Index index;
 return session_cache_.is_valid()&&valid_window(lo,hi)&&load_index(reference,index)&&verify_window(index,&lo,&hi);
}
bool NativeTerrainRegionStore::public_window_available(const Buffer &reference,godot::Vector3i lo,godot::Vector3i hi){
 std::lock_guard<std::mutex> lock(mutex_);
 if(session_cache_.is_null()||!valid_window(lo,hi)||reference.size()!=40||reference.decode_u32(0)!=0x52544654||reference.decode_u32(4)!=1)return false;
 if(reference.slice(8,40)!=cached_id_){Index index;if(!load_index(reference,index))return false;}
 // Import already authenticated these products. Mark the whole requested
 // window in the existing bounded priority set: the worker cannot page-fault
 // until this fence opens. Never wait on unrelated background order or read
 // payload bytes here; ordinary page faults still verify actual bytes.
 bool ready=true;godot::PackedStringArray requested;
 for(const auto &[key,entry]:cached_index_.regions){
  if(!contains_region(key,lo,hi))continue;
  requested.push_back(session_region_key(key));
  if(requested.size()==256){ready=bool(session_cache_->call("request_named_products",requested))&&ready;requested.clear();}
 }
 if(!requested.is_empty())ready=bool(session_cache_->call("request_named_products",requested))&&ready;
 return ready;
}
bool NativeTerrainRegionStore::mount_public_world(World &world,const Buffer &reference,godot::Vector3i lo,godot::Vector3i hi){
 std::lock_guard<std::mutex> lock(mutex_);
 return session_cache_.is_valid()&&valid_window(lo,hi)&&mount_world_locked(world,reference,&lo,&hi);
}
bool NativeTerrainRegionStore::verify_window(const Index &index,const godot::Vector3i *lo,const godot::Vector3i *hi){
 // Verify every authoritative product before admitting the checkpoint, but keep
 // only one decoded region in scratch. Never construct an expanded world blob.
 // A public view explicitly narrows admission to its collision/view window.
 // The complete edited-page catalog is retained, never replaced with defaults.
 std::set<uint32_t> expected;
 for(uint32_t page:index.order)if(!lo||contains_region(region_for(page),*lo,*hi))expected.insert(page);
 for(const auto &[key,entry]:index.regions){
  if(lo&&!contains_region(key,*lo,*hi))continue;
  std::map<uint32_t,Buffer> pages;if(!load_region(key,entry,pages))return false;
  for(const auto &[page,raw]:pages)if(!expected.erase(page))return false;
 }
 return expected.empty();
}
bool NativeTerrainRegionStore::mount_world_locked(World &world,const Buffer &reference,const godot::Vector3i *lo,const godot::Vector3i *hi){
 Index index;if(!load_index(reference,index)||!verify_window(index,lo,hi))return false;
 World staged;staged.build_control=world.build_control;staged.init(index.seed,index.generator);staged.surface_style=world.surface_style;staged.revision=index.revision;staged.edits=index.edits;
 if(tr_oom||!staged.edit_columns){staged.release();return false;}
 if(!staged.pages.reserve(int(index.order.size()))){staged.release();return false;}
 int capacity=64;while((index.order.size()+1)*10>=size_t(capacity)*7)capacity*=2;staged.pages_by_key.rehash(capacity);
 if(tr_oom){staged.release();return false;}
 for(uint32_t key:index.order){Page page;page.key=key;page.clean_version=page.storage_version;
  int at=staged.pages.push(page);staged.pages_by_key.put(key,at);uint32_t v=key-1,x=v%WORLD_PAGE_COLUMNS;v/=WORLD_PAGE_COLUMNS;uint32_t z=v%WORLD_PAGE_COLUMNS,y=v/WORLD_PAGE_COLUMNS;staged.edit_columns[x+WORLD_PAGE_COLUMNS*z]|=1u<<y;
 }
 for(int64_t at=0;at<index.blocks.size();at+=8)if(!staged.set_block(index.blocks.decode_u32(at),index.blocks.decode_u32(at+4))){staged.release();return false;}
 if(tr_oom){staged.release();return false;}
 world.release();world=staged;reset_page_cache();return true;
}
NativeTerrainRegionStore::Buffer NativeTerrainRegionStore::read_page(const Buffer &reference,uint32_t page){
 std::lock_guard<std::mutex> lock(mutex_);if(!valid_page(page)||reference.size()!=40)return {};
 Buffer id=reference.slice(8,40);if(id!=cached_id_){Index ignored;if(!load_index(reference,ignored))return {};}
 uint32_t region=region_for(page);
 if(id!=page_cache_id_){reset_page_cache();page_cache_id_=id;}
 auto slot=std::find_if(page_cache_.begin(),page_cache_.end(),[region](const auto &row){return row.key==region;});
 if(slot!=page_cache_.end()){
  page_cache_.splice(page_cache_.end(),page_cache_,slot);
 }else{
  auto found=cached_index_.regions.find(region);if(found==cached_index_.regions.end())return {};
  std::map<uint32_t,Buffer> pages;if(!load_region(region,found->second,pages))return {};
  for(const auto &[key,raw]:pages)if(!std::binary_search(cached_index_.membership.begin(),cached_index_.membership.end(),key))return {};
  // Only fully verified regions enter the cache. Interleaved column scans
  // can revisit a sparse neighbour without decoding its whole product again.
  if(pages.empty()||pages.size()>64||!pages.count(page))return {};
  while(decoded_pages_+pages.size()>64){
   decoded_pages_-=page_cache_.front().pages.size();
   page_cache_.pop_front();
  }
  decoded_pages_+=pages.size();
  page_cache_.push_back({region,std::move(pages)});
 }
 const auto &pages=page_cache_.back().pages;
 auto found=pages.find(page);return found==pages.end()?Buffer():found->second;
}
}
