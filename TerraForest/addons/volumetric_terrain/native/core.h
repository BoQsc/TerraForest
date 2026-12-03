// SPDX-License-Identifier: 0BSD
#pragma once
#include "platform.h"
#include "../../world_runtime/native/island_lake_field.hpp"
constexpr int WORLD=2000, WORLD_Y=256, PAGE=16, PAGE_SAMPLES=4096, MAX_PAGES=16384;
constexpr int WORLD_PAGE_COLUMNS=WORLD/PAGE+1; // Inclusive boundary lattice.
constexpr int MAX_AUTHORED_PAGES=WORLD_PAGE_COLUMNS*WORLD_PAGE_COLUMNS*17;
constexpr float SDF_BAND=4.f, SDF_SCALE=1024.f;
constexpr u32 SAVE_MAGIC=0x32575254u, MESH_MAGIC=0x324d5254u, REPLY_MAGIC=0x32505254u;
constexpr int EDIT_REPLY_CAPACITY=128; // Complete edit receipt, reserved before mutation.
inline bool fixed_edit_reply(u32 command){return command==2||command==3||command==28||command==38||command==41;}
inline int fixed_edit_reply_size(u32 command){return command==2?116:(command==3?20:((command==28||command==38||command==41)?52:0));}
// Identity of the immutable base field (height, caves and generated materials).
// Legacy format-1 worlds use generator 1. New generators must keep that reader.
constexpr u32 MATERIAL_FIELD_GENERATOR_ID=5; // Empty base for independently editable material channels.
constexpr u32 WALKABLE_CAVE_GENERATOR_ID=6; // New immutable landscape profile; never repurpose saved IDs.
constexpr u32 LAKE_WORLD_GENERATOR_ID=12; // Regional world with one substantial lake.
constexpr u32 SURROUNDING_COAST_GENERATOR_ID=19; // All-side coast; prior saved fields stay immutable.
constexpr u32 BUILDABLE_REGION_GENERATOR_ID=20;
constexpr u32 BUILDABLE_COAST_GENERATOR_ID=21;
constexpr u32 EMBED_REGION_GENERATOR_ID=22;
constexpr u32 EMBED_COAST_GENERATOR_ID=23;
constexpr u32 DISTRIBUTED_REGION_GENERATOR_ID=24;
constexpr u32 DISTRIBUTED_COAST_GENERATOR_ID=25;
constexpr u32 DISTRIBUTED_NATURAL_GENERATOR_ID=26;
constexpr u32 DISTRIBUTED_NATURAL_COAST_GENERATOR_ID=27;
constexpr u32 VARIED_LAKES_GENERATOR_ID=28;
constexpr u32 EXTENSIVE_LAKES_GENERATOR_ID=32;
constexpr u32 INHABITED_ISLAND_GENERATOR_ID=36; // New field; existing saved generator identities are immutable.
constexpr u32 REFINED_ISLAND_GENERATOR_ID=37;
constexpr u32 SHORE_HABITAT_GENERATOR_ID=38; // Broad bank relief and persisted shoreline groves.
constexpr u32 MAX_GENERATOR_ID=38;
inline bool distributed_region(u32 generator){return generator>=DISTRIBUTED_REGION_GENERATOR_ID&&generator<=MAX_GENERATOR_ID;}
inline bool surrounding_coast(u32 generator){return generator==SURROUNDING_COAST_GENERATOR_ID||generator==BUILDABLE_COAST_GENERATOR_ID||generator==EMBED_COAST_GENERATOR_ID||generator==DISTRIBUTED_COAST_GENERATOR_ID||generator==DISTRIBUTED_NATURAL_COAST_GENERATOR_ID||generator==29||generator==31||generator==33||generator==35||generator==INHABITED_ISLAND_GENERATOR_ID||generator==REFINED_ISLAND_GENERATOR_ID||generator==SHORE_HABITAT_GENERATOR_ID;}
inline bool buildable_ground(u32 generator){return (generator>=BUILDABLE_REGION_GENERATOR_ID&&generator<=DISTRIBUTED_COAST_GENERATOR_ID)||generator==28||generator==29||generator==32||generator==33||generator==INHABITED_ISLAND_GENERATOR_ID||generator==REFINED_ISLAND_GENERATOR_ID||generator==SHORE_HABITAT_GENERATOR_ID;}
constexpr u32 COASTAL_REGION_GENERATOR_ID=18; // First western coastal inlet; prior fields immutable.
constexpr u32 UNGRADED_REGION_GENERATOR_ID=17; // Natural regional field; roads and lots must be baked as edits.
constexpr u32 SITED_REGION_GENERATOR_ID=16; // Surveyed outer settlements with preserved approach corridors.
constexpr u32 ROUTED_REGION_GENERATOR_ID=15; // Terrain-cost road corridors, shared with the map.
constexpr u32 NATURAL_REGION_GENERATOR_ID=14; // Irregular ridgelines and lake shores; older fields remain immutable.
constexpr u32 RESOURCE_MINE_GENERATOR_ID=13; // Resource-bearing owned mine workings.
constexpr u32 COVERED_MINE_GENERATOR_ID=11; // Terrain-aware mine floor datum.
constexpr u32 POI_UNDERGROUND_GENERATOR_ID=10; // Rare underground owned by surface locations.
constexpr u32 ROUTED_CHAMBER_GENERATOR_ID=9; // Continuous network floors.
constexpr u32 CHAMBER_WORLD_GENERATOR_ID=8; // Regional world with floored dome chambers.
constexpr u32 REGIONAL_WORLD_GENERATOR_ID=7; // Shared settlement/road base layout.
constexpr u32 TERRAIN_GENERATOR_ID=1; // Default remains the legacy landscape.
struct Page {
 u32 key=0; i16 *d=nullptr;u8 *mat=nullptr;
 u64 storage_version=0; // Process-local capture stamp; never serialized.
 u64 clean_version=~u64(0); // Only durable, unchanged samples may be evicted.
 int resident_previous=-1,resident_next=-1;
 // Derived worker-owned digest; never serialized or used as authoritative data.
 mutable bool geometry_digest_valid=false;
 mutable u8 geometry_digest[32]{};
};
struct Cave {V3 a,b;float r;float floor_drop=0;};
struct Basin {float x,z,level;float half_length=0,half_width=0,depth=0;int kind=0,along_x=0;};
struct RegionalSite {V3 position;float radius;};
struct SkyProbe {V3 p,n;float sky;};
struct ExactSkyProbe {V3 origin;u32 sky_bits=0;};
// Stable owner storage outside World, so reset/load cannot reset cancellation.
struct BuildControl {
 u32 epoch=0;
 // Join before returning. Each index owns disjoint private edit pages.
 void (*parallel_edit)(void (*work)(void*,u32),void *context,int count)=nullptr;
};
struct GeometryCache;
// Derived from immutable authored samples on first use by a surface reader.
struct SurfaceSignPage { u16 columns[256]; u32 valid[8]; };
struct World;
struct ResidentSurfaceColumns;
struct PageAccess {
 virtual bool load(World&,int)=0;
 virtual bool admit(World&)=0;
 virtual void inserted(World&,int)=0;
 virtual void touch(World&,int)=0;
 virtual void removed(World&,int)=0;
 virtual ~PageAccess()=default;
};
// Stack-owned by one serialized edit cohort. Generator inputs cannot change
// during its lifetime. Exact keyed values; collisions only cause recomputation.
struct EditHeightCache {
 struct Entry {u32 key=0xffffffffu;float value=0;};
 Entry entries[1024];
 u32 requests=0,hits=0;
};
// Derived output for a single command under the terrain lock. Addresses pack
// x in bits 0..10, z in 11..21 and y in 22..30. Consecutive writes along
// one lattice column share a record. A missing receipt requests broad repair.
struct TerrainEditWrites {
 struct Record {u32 address,detail;};
 enum : u32 { SAMPLE=0, PAGE_ADMITTED=1u<<16, BLOCK=2u<<16 };
 List<Record> records;
 bool complete=true;
 ~TerrainEditWrites(){records.release();}
 static u32 address(int x,int y,int z){return u32(x)|(u32(z)<<11)|(u32(y)<<22);}
 void append(u32 where,u32 detail){
  if(!complete)return;
  // Optional hints must not consume an unbounded allocation or change an
  // otherwise successful edit into an allocation failure.
  if(records.n==records.cap){
   int cap=records.cap?records.cap*2:16;
   if(cap>262144){complete=false;return;}
   auto *p=static_cast<Record*>(tr_realloc(records.p,size_t(cap)*sizeof(Record)));
   if(!p){complete=false;return;}
   records.p=p;records.cap=cap;
  }
  records.p[records.n++]={where,detail};
 }
 void sample(int x,int y,int z){
  if(!complete)return;
  const u32 where=address(x,y,z);
  if(records.n){
   Record &prev=records[records.n-1];
   if((prev.address&0x3fffffu)==(where&0x3fffffu)&&prev.detail+1==u32(y)){
    prev.detail=u32(y);return;
   }
  }
  append(where,u32(y));
 }
 // Fine (step-one) surface owners. Include incident faces, normals, block
 // neighbours and the full procedural band exposed by first page admission.
 static constexpr int OWNER_SIDE=128, OWNER_BYTES=OWNER_SIDE*OWNER_SIDE/8;
 void mark_surface_owners(u8 *bits,int width=16)const{
  const int side=2048/width;
  for(int i=0;i<records.n;++i){
   const Record &r=records[i];
   const int x=r.address&2047,z=(r.address>>11)&2047;
   const int extent=r.detail==PAGE_ADMITTED?15:0;
   // A removed grid block can split a greedy quad anywhere in its parent.
   const int halo=(width==8 && r.detail>=BLOCK)?32:4;
   const int x0=imx(0,x-halo)/width,x1=imn(WORLD,x+extent+halo)/width;
   const int z0=imx(0,z-halo)/width,z1=imn(WORLD,z+extent+halo)/width;
   for(int rz=z0;rz<=z1;++rz)for(int rx=x0;rx<=x1;++rx){
    int owner=rz*side+rx;bits[owner>>3]|=u8(1u<<(owner&7));
   }
  }
 }
};
struct DensityCompute;
struct World {
 DensityCompute *density_compute=nullptr; // Private reconstruction only, never persisted/shared as authority.
 TerrainEditWrites *edit_writes=nullptr; // Command-scoped, never serialized.
 EditHeightCache *edit_height_cache=nullptr; // Non-owning, never serialized.
 bool generation_road_columns=false; // Private staged bake only.
 u64 generation_road_columns_count=0;
 BuildControl *build_control=nullptr;
 Map pages_by_key,blocks; List<Page> pages; List<Cave> caves; List<List<u32>> block_columns;
 u32 *edit_columns=nullptr;
 int seed=1703, revision=0, edits=0;u64 changed_samples=0;
 u64 storage_serial=1;
 PageAccess *page_access=nullptr; // Owner is the native binding; never serialized.
 // A bounded reconstruction copy rejects lighting rays leaving its captured columns.
 bool contact_snapshot=false;
 int contact_revision=-1;
 mutable List<SurfaceSignPage> contact_signs;
 int contact_x0=0,contact_z0=0,contact_x1=WORLD,contact_z1=WORLD;
 mutable bool contact_outside=false;
 bool pages_pinned=false;V3 pin_lo{},pin_hi{};
 const Page *resident_page(int index)const;
 bool prepare_pages(V3 lo,V3 hi);
 u32 generator_id=TERRAIN_GENERATOR_ID;
 u64 immutable_height_identity=0; // Derived configuration identity, never serialized.
 bool height_cache_enabled=true;
 struct IslandRidge {float x,z,axis_x,axis_z,length,width,height;};
 IslandRidge island_ridges[3]{}; // Derived once from seed, never stored as a second terrain authority.
 terraforest::landforms::IslandLakeField lake_fields[12]{};
 Basin basins[12]{};int basin_count=0;
 u16 basin_cells[64]{};
 // Immutable generator geometry, indexed by 64 m horizontal columns.
 u64 cave_columns[32*32]{};
 int indexed_caves=-1;
 void index_cave_columns();
 void init_generator(int seed,u32 generator);
 void scatter_lakes(bool varied=false);
 void scatter_extensive_lakes();
 V3 road_points[4][25]{}; // Immutable derived routes; reconstructed from seed/version.
 void plan_roads();
 u8 buildable_weights[65*65]{};
 void prepare_buildable_ground(bool coast);
 float buildable_height(float x,float z,float original)const;
 float road_distance(int road,float x,float z,float &grade)const;
 RegionalSite sites[5]{};int site_count=0;bool regional_roads=false;
 // Derived only: never serialized. Owned by the terrain worker, not renderer.
 int surface_style=0;
 // Optional diagnostics, worker-owned and never serialized.
 bool profile_mesh=false;
 bool cache_mesh_heights=false; // Qualification-only, scoped exact shader inputs.
 mutable float mesh_stage_ms[4]={}; // extraction, simplification, blocks, shading
 mutable u64 replayed_triangles=0;
 mutable GeometryCache *geometry_cache=nullptr;
 ResidentSurfaceColumns *surface_columns=nullptr; // Non-owning, sealed revision only.
 // Worker-owned immutable generator samples for the current reconstruction column.
 mutable List<float> owned_heights;
 mutable int owned_height_x=-1,owned_height_z=-1,owned_height_size=0,owned_height_seed=0;
 mutable int lighting_revision=-1;
 mutable Map light_roofs,light_samples,light_probe_ids;
 mutable List<float> light_tops;
 mutable List<SkyProbe> light_probes;
 mutable List<ExactSkyProbe> light_exact_probes;
 mutable u64 light_rays=0,light_steps=0,light_unresolved=0,light_probe_hits=0;
 void init(int p_seed=1703,u32 generator=1);void release();
 bool set_block(u32 key,int material);void erase_block(u32 key);
 bool has_geology()const{return generator_id==3||generator_id==4||generator_id==WALKABLE_CAVE_GENERATOR_ID||generator_id>=REGIONAL_WORLD_GENERATOR_ID;}
 float height(float x,float z,bool developed=true)const;
 float uncached_height(float x,float z,bool developed=true)const;
 float edit_height(int x,int z)const;
 float inland_height(float x,float z,bool developed)const;
 float regional_height(float x,float z,float original)const;
 bool regional_asphalt(float x,float z)const;
 u8 base_material(V3 point,float height)const;
 float ore_weight(V3 point,float height)const;
 float base(V3 p,float h)const;
 float sample(int x,int y,int z,u8*mat=nullptr)const;
 Page *ensure(int px,int py,int pz);
 bool edit(V3 a,V3 b,float radius,int shape,bool add,u8 material,V3 &lo,V3 &hi,int &changes,float depth=1.f,float clearance=0.f,float shoulder=0.f,u32 *removed_samples=nullptr,const float *curve=nullptr,int curve_count=0,int curve_index=0,bool paid_sample=false);
 // Bounded CSG material edit, excluding the authoritative solid field.
 bool material_box(const World &solid,V3 minimum,V3 maximum,bool add,V3 &lo,V3 &hi,int &changes);
 void serialize(Bytes &out,bool fast_checksum=false)const;bool deserialize(const u8*p,int n);
};
struct Vertex {V3 p,n;float material=0; u32 face_splits=0,geometry_revision=0,face_revision=0; i32 cx=0,cy=0,cz=0;u32 mask=0; V3 blend{};float substrate=0,sky=1,sun=1,ore=0,asphalt=0;};
struct Mesh {List<Vertex> v; List<u32> i;void release(){v.release();i.release();}};
struct SurfaceFaceRun {u16 column,y;int first;};
struct ResidentSurfaceColumns {
 virtual bool read(const World &world,int x,int z,int size,int bottom,int top,u32 epoch,List<Vertex> &out)=0;
 virtual bool read_mesh(const World &world,int x,int z,u32 epoch,Mesh &out)=0;
 virtual bool read_contacts(const World &world,int x,int z,int bottom,int top,u32 epoch,Bytes &out)=0;
};
void connect_surface_column(const World &world,int x,int z,Mesh &mesh,List<SurfaceFaceRun> &runs);
bool extract_surface_column(const World &world,int x,int z,u32 epoch,List<Vertex> &out);
// Cancellation state is outside World: save/load cannot race a main-thread request.
u32 terrain_build_epoch(const World *world=nullptr);
u32 terrain_cancel_builds(const World *world=nullptr);
bool build_patch(const World&w,int ox,int oz,int size,int step,Mesh&m,u32 expected_epoch=0xffffffffu,bool region_cache=false,bool retain_cells=false,bool defer_shading=false,bool mesh_only=false);
bool build_owned_region(const World&w,int ox,int oz,int size,int step,int y_begin,int y_end,Mesh&m,u32 epoch);
bool build_owned_column(const World&world,int origin_x,int origin_z,int size,int step,Mesh&mesh,u32 epoch,bool defer_shading=false);
// Bounded full-detail material geometry integral; physical volume only when closed.
bool measure_material_surface(const World&w,int x,int z,int size,int y_begin,int y_end,double &integral,int &triangles,bool &closed);
bool copy_surface_columns(const World&source,World&dest,int ox,int oz,int width,int depth,bool pinned_parent=false,bool sealed_source=false);
void release_geometry_cache(const World&w);
void invalidate_geometry_cache(const World&w,V3 lo,V3 hi);
void geometry_cache_stats(const World&w,Bytes&out);
void shade_visibility(const World&w,Mesh&m,u32 expected_epoch=0xffffffffu);
bool terrain_occluded(const World&w,V3 origin,V3 direction);
// 0 visible, 1 occluded, 2 unresolved (budget); conservative bool wrapper above.
int terrain_visibility(const World&w,V3 origin,V3 direction,int budget=1400);
void shade_mesh(const World&w,Mesh&m,u32 expected_epoch=0xffffffffu);
void add_blocks(const World&w,int ox,int oz,int size,Mesh&m,int y_begin=0,int y_end=WORLD_Y);
void encode_mesh(const Mesh&m,int ox,int oz,int size,int step,Bytes&out);
struct MeshChannels {u8 *positions,*normals,*uv,*uv2,*colors,*indices,*collision;};
bool write_mesh_channels(const Mesh &mesh,int step,int faces,const MeshChannels &channels);
void process_request(World&w,const u8*data,int length,Bytes&out);
bool read_homogeneous_water(const World &w,int x,int y,int z,u32 revision,u32 epoch,Bytes &out);
int water_brick_occupancy(const World &w,int x,int y,int z);
bool water_layer_signature(const World &w,int x,int y,int z,i16 *samples);
bool water_extrusion_signature(const World &w,int x,int y,int z,i16 *section);
