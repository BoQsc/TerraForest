// SPDX-License-Identifier: 0BSD
#pragma once
#include "core.h"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <list>
#include <map>
#include <mutex>
#include <vector>

namespace terraforest {
class NativeTerrainCapture;
// Immutable 64 m region products selected by the compound world's checkpoint.
// This class owns no mutable "latest" pointer and never substitutes base terrain
// for a missing region. Callers retain canonical/backup checkpoint references.
class NativeTerrainRegionStore : public godot::RefCounted {
 GDCLASS(NativeTerrainRegionStore,godot::RefCounted)
 using Buffer=godot::PackedByteArray;
 struct Region {uint32_t pages=0,offset=0,length=0;Buffer digest,pack;};
 struct Index {
  uint32_t seed=0,generator=1,revision=0,edits=0;
  std::vector<uint32_t> order;
  std::vector<uint32_t> membership;
  Buffer blocks;
  std::map<uint32_t,Region> regions;
 };
 std::mutex mutex_;
 godot::String directory_;
 void *lease_=nullptr;
 bool writable_=false;
 godot::Ref<godot::RefCounted> session_cache_;
 godot::Ref<NativeTerrainRegionStore> inherited_;
 int worker_limit_=4,last_workers_=1;
 int64_t written_=0,reused_=0,reused_regions_=0,written_bytes_=0,read_regions_=0;
 Buffer cached_id_;
 Index cached_index_;
 // Sparse regions share the old one-full-region allowance. The front is
 // least recently used. All members belong to the same immutable checkpoint.
 struct DecodedRegion {uint32_t key;std::map<uint32_t,Buffer> pages;};
 Buffer page_cache_id_;
 std::list<DecodedRegion> page_cache_;
 size_t decoded_pages_=0;
 void reset_page_cache(){page_cache_.clear();page_cache_id_=Buffer();decoded_pages_=0;}
 static Buffer hash(const Buffer &bytes);
 static bool ordinary(const godot::String &path,bool directory);
 static bool read_file(const godot::String &path,int64_t limit,Buffer &bytes);
 bool read_blob(const Buffer &id,const char *suffix,int64_t limit,Buffer &bytes) const;
 bool publish_blob(const Buffer &bytes,const char *suffix,Buffer &id);
 bool read_packet(const Region &entry,Buffer &bytes) const;
 static uint32_t region_for(uint32_t page);
 static godot::String session_region_key(uint32_t region);
 static bool valid_page(uint32_t page);
 static bool valid_blocks(const Buffer &blocks);
 static bool parse_index(const Buffer &bytes,Index &out);
 bool load_index(const Buffer &reference,Index &out);
 bool load_region(uint32_t key,const Region &entry,std::map<uint32_t,Buffer> &pages,bool account=true);
 bool verify_window(const Index &index,const godot::Vector3i *minimum=nullptr,const godot::Vector3i *maximum=nullptr);
 bool mount_world_locked(World &world,const Buffer &reference,const godot::Vector3i *minimum=nullptr,const godot::Vector3i *maximum=nullptr);
 struct Product{uint32_t key=0,pages=0;Buffer packet;};
 Buffer publish_products(Index metadata,std::vector<Product> &products,const Index &previous,bool preserve,int64_t stop);
 void close_locked();
protected:
 static void _bind_methods();
public:
 ~NativeTerrainRegionStore();
 bool open_store(const godot::String &absolute_directory,bool writable=false);
 // Trusted local immutable base. Only newly published products are written
 // beneath absolute_directory; inherited packets retain their original bytes.
 bool open_overlay(const godot::String &absolute_directory,const godot::Ref<NativeTerrainRegionStore> &base,bool writable=true);
 // Public products retain their canonical index/region bytes. The cache owns
 // verified CAS files; no host paths, packed sidecar copies or new parser.
 bool open_public_view(const godot::Ref<godot::RefCounted> &cache,const Buffer &reference);
 godot::Dictionary session_records(const Buffer &reference,godot::Vector3i minimum,godot::Vector3i maximum);
 Buffer read_session_record(const Buffer &reference,const Buffer &digest);
 bool configure_worker_limit(int64_t workers);
 void close();
 Buffer publish_snapshot(const Buffer &snapshot,const Buffer &inherited=Buffer(),int64_t test_stop_after=-1);
 Buffer publish_capture(const godot::Ref<NativeTerrainCapture> &capture,const Buffer &inherited=Buffer(),int64_t test_stop_after=-1);
 Buffer expand_snapshot(const Buffer &reference);
 godot::Dictionary describe_snapshot(const Buffer &reference);
 godot::Dictionary verify_snapshot(const Buffer &reference);
 godot::Dictionary read_region(const Buffer &reference,godot::Vector3i coordinate);
 godot::Dictionary stats();
 // Worker-only native paging API, not script-owned mutable page data.
 bool mount_world(World &world,const Buffer &reference);
 // Worker-only view admission: authenticate all products needed by this
 // explicit region window; keep distant edited pages unavailable until their
 // exact canonical products arrive. Ordinary mounts still verify everything.
 bool mount_public_world(World &world,const Buffer &reference,godot::Vector3i minimum,godot::Vector3i maximum);
 bool public_window_ready(const Buffer &reference,godot::Vector3i minimum,godot::Vector3i maximum);
 bool public_window_available(const Buffer &reference,godot::Vector3i minimum,godot::Vector3i maximum);
 Buffer read_page(const Buffer &reference,uint32_t page);
};
}
