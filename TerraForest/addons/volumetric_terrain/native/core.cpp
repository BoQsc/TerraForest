// SPDX-License-Identifier: 0BSD
#include "core.h"
#include "geology.hpp"
#include "density_surface.hpp"
#include "density_compute.hpp"
#include "terrain_checksum.hpp"
#include "terrain_placement_query.hpp"
#include "generation_contact.hpp"
#include <array>
#if defined(TERRAFOREST_TYPED_BRIDGE)
#include <atomic>
#include <chrono>
#include <algorithm>
#include <memory>
#include <vector>
#endif
static double mesh_clock_ms(){
#if defined(TERRAFOREST_TYPED_BRIDGE)
 return std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now().time_since_epoch()).count();
#else
 return 0;
#endif
}
void *(*tr_alloc)(size_t)=nullptr;
void *(*tr_realloc)(void *,size_t)=nullptr;
void (*tr_free)(void *)=nullptr;
#if defined(TERRAFOREST_TYPED_BRIDGE)
thread_local bool tr_oom=false;
#else
bool tr_oom=false;
#endif
// The worker alone owns World. This atomic counter is the ONLY main-thread
// write observed during a build. No shared mesh/world mutation or forced kill.
static u32 build_epoch_value=0;
u32 terrain_build_epoch(const World *w){return __atomic_load_n(w&&w->build_control?&w->build_control->epoch:&build_epoch_value,__ATOMIC_RELAXED);}
u32 terrain_cancel_builds(const World *w){return __atomic_add_fetch(w&&w->build_control?&w->build_control->epoch:&build_epoch_value,1u,__ATOMIC_RELAXED);}
static bool cancelled(const World &w,u32 epoch){return epoch!=0xffffffffu && terrain_build_epoch(&w)!=epoch;}
static constexpr int NP=WORLD_PAGE_COLUMNS;
static float smooth(float t){return t*t*(3.f-2.f*t);}
static float noise(float x,float z,u32 seed){
 int a=fl(x),b=fl(z);float u=smooth(x-a),v=smooth(z-b);
 float h00=float(hash32(u32(a)*73856093u^u32(b)*19349663u^seed)&65535)/65535.f;
 float h10=float(hash32(u32(a+1)*73856093u^u32(b)*19349663u^seed)&65535)/65535.f;
 float h01=float(hash32(u32(a)*73856093u^u32(b+1)*19349663u^seed)&65535)/65535.f;
 float h11=float(hash32(u32(a+1)*73856093u^u32(b+1)*19349663u^seed)&65535)/65535.f;
 return ((h00+(h10-h00)*u)*(1-v)+(h01+(h11-h01)*u)*v)*2.f-1.f;
}
static float bump(float x,float z,float cx,float cz,float r,float height){
 float a=(x-cx)/r,b=(z-cz)/r,t=mx(0.f,1.f-a*a-b*b);return height*smooth(t);
}
// Offline bounded corridor search: 25 stations x 9 lateral choices per road.
// Keep settlement approaches straight; choose the intervening corridor from terrain
// cost, then smooth bends and constrain vertical grades. No runtime path searches.
void World::plan_roads(){
 for(int road=0;road<4;road++){
  V3 a=sites[0].position,b=sites[road+1].position,axis=b-a;axis.y=0;
  float span=length(axis),step=span/24.f;axis=axis/span;V3 side={-axis.z,0,axis.x};
  float cost[25][9]{},surface[25][9]{},lateral[25][9]{};int previous[25][9]{};
  for(int k=0;k<25;k++){
   float t=float(k)/24.f,dist=t*span;
   float envelope=smooth(clampf((dist-sites[0].radius-24.f)/90.f,0,1))*smooth(clampf((span-dist-sites[road+1].radius-24.f)/90.f,0,1));
   for(int j=0;j<9;j++){
    float approach=0;
    if(generator_id>=SITED_REGION_GENERATOR_ID){
     // Preserve cardinal approaches through authored lots; the countryside
     // corridor still connects the newly offset settlement positions.
     float slope=road<2?-axis.z/side.z:-axis.x/side.x;
     float start_weight=1.f-smooth(clampf((dist-sites[0].radius-36.f)/90.f,0,1));
     float end_weight=1.f-smooth(clampf((span-dist-sites[road+1].radius-36.f)/90.f,0,1));
     approach=slope*(dist*start_weight-(span-dist)*end_weight);
    }
    lateral[k][j]=clampf(approach+(j-4)*24.f*envelope,-96.f,96.f);
    V3 p=a+axis*dist+side*lateral[k][j];
    float h=height(p.x,p.z);
    if(dist<=sites[0].radius+12.f)h=a.y;
    if(span-dist<=sites[road+1].radius+12.f)h=b.y;
    surface[k][j]=h;float desired=a.y+(b.y-a.y)*smooth(t);
    float local=ab(h-desired)*2.f+ab(lateral[k][j])*.012f;
    if(!k){cost[k][j]=j==4?0.f:1e20f;continue;}
    cost[k][j]=1e20f;
    for(int prev=0;prev<9;prev++){
     float shift=lateral[k][j]-lateral[k-1][prev];
     if(ab(shift)>step*.75f)continue;
     float rise=ab(h-surface[k-1][prev]);
     float trial=cost[k-1][prev]+local+rise*5.f+shift*shift/step;
     if(trial<cost[k][j]){cost[k][j]=trial;previous[k][j]=prev;}
    }
   }
  }
  int choice=4;
  for(int k=24;k>=0;k--){road_points[road][k]=a+axis*(step*k)+side*lateral[k][choice];road_points[road][k].y=surface[k][choice];choice=previous[k][choice];}
  road_points[road][0]=a;road_points[road][24]=b;
  for(int pass=0;pass<3;pass++){
   V3 smooth_points[25];copy_bytes(smooth_points,road_points[road],sizeof(smooth_points));
   for(int k=1;k<24;k++){
    float dist=k*step,pad=generator_id>=SITED_REGION_GENERATOR_ID?36.f:24.f;if(dist<sites[0].radius+pad||span-dist<sites[road+1].radius+pad)continue;
    V3 p=(smooth_points[k-1]+smooth_points[k]*2.f+smooth_points[k+1])*.25f;
    p.y=height(p.x,p.z);road_points[road][k]=p;
   }
  }
  // Reserve the entire settlement blend band as a level approach. Otherwise
  // the settlement field would lift a sloping road after route planning.
  for(int k=0;k<25;k++){
   float da=mx(0.f,k*step-sites[0].radius-36.f),db=mx(0.f,span-k*step-sites[road+1].radius-36.f);
   float low=mx(a.y-da*.12f,b.y-db*.12f),high=mn(a.y+da*.12f,b.y+db*.12f);
   road_points[road][k].y=clampf(road_points[road][k].y,low,high);
  }
  // The endpoint grade difference is feasible for every existing regional pair.
  // Alternating projections retain fixed junctions and cap all grades at 12%.
  for(int pass=0;pass<3;pass++){
   for(int k=1;k<24;k++)road_points[road][k].y=clampf(road_points[road][k].y,road_points[road][k-1].y-step*.12f,road_points[road][k-1].y+step*.12f);
   for(int k=23;k>0;k--)road_points[road][k].y=clampf(road_points[road][k].y,road_points[road][k+1].y-step*.12f,road_points[road][k+1].y+step*.12f);
  }
 }
}
float World::road_distance(int road,float x,float z,float &grade)const{
 V3 a=road_points[road][0],b=road_points[road][24],axis=b-a;axis.y=0;
 V3 point={x,0,z},offset={x-a.x,0,z-a.z};
 float axis_length=length(axis);
 // All planned lateral offsets are <=96m; the terrain shoulder adds36m.
 if(ab(offset.x*axis.z-offset.z*axis.x)>132.f*axis_length)return 1e20f;
 float station=dot(offset,axis)/dot(axis,axis)*24.f;
 int middle=fl(station);float best=1e20f;
 // Stations are monotone on the main axis. At most five can influence the
 // 36m supported corridor; distant stations need no density work.
 for(int k=imx(0,middle-2);k<=imn(23,middle+2);k++){
  V3 p=road_points[road][k],q=road_points[road][k+1],v=q-p;v.y=0;
  V3 d={point.x-p.x,0,point.z-p.z};float t=clampf(dot(d,v)/dot(v,v),0,1),distance=length(d-v*t);
  if(distance<best){best=distance;grade=p.y+(q.y-p.y)*t;}
 }
 return best;
}
// Immutable regional layout: constant-size descriptors, no authored voxel pages.
float World::regional_height(float x,float z,float h)const{
 if(regional_roads)for(int i=1;i<site_count;i++){
  if(generator_id>=ROUTED_REGION_GENERATOR_ID){
   float grade=0,distance=road_distance(i-1,x,z,grade);
   if(distance<36.f){float blend=1.f-smooth(clampf((distance-6.f)/30.f,0,1));h=h*(1-blend)+grade*blend;}
   continue;
  }
  const V3 a=sites[0].position,b=sites[i].position;
  V3 delta={b.x-a.x,0,b.z-a.z},offset={x-a.x,0,z-a.z};
  float t=clampf(dot(offset,delta)/dot(delta,delta),0,1);
  float distance=length(offset-delta*t);
  if(distance<36.f){float grade=a.y+(b.y-a.y)*smooth(t),blend=1.f-smooth(clampf((distance-6.f)/30.f,0,1));h=h*(1-blend)+grade*blend;}
 }
 for(int i=0;i<site_count;i++){
  const auto &site=sites[i];float dx=x-site.position.x,dz=z-site.position.z;
  float distance=__builtin_sqrtf(dx*dx+dz*dz);
  if(distance<site.radius+32.f){float blend=1.f-smooth(clampf((distance-site.radius)/32.f,0,1));h=h*(1-blend)+site.position.y*blend;}
 }
 return h;
}
bool World::regional_asphalt(float x,float z)const{
 if(!regional_roads||generator_id>=UNGRADED_REGION_GENERATOR_ID)return false;
 for(int i=1;i<site_count;i++){
  if(generator_id>=ROUTED_REGION_GENERATOR_ID){float grade=0;if(road_distance(i-1,x,z,grade)<=4.5f)return true;continue;}
  V3 a=sites[0].position,b=sites[i].position,delta={b.x-a.x,0,b.z-a.z},offset={x-a.x,0,z-a.z};
  float t=clampf(dot(offset,delta)/dot(delta,delta),0,1);
  if(dot(offset-delta*t,offset-delta*t)<=20.25f)return true;
 }
 return false;
}
float World::ore_weight(V3 point,float h)const{
 float natural=geological_weight(point,h,u32(seed));
 if(generator_id<RESOURCE_MINE_GENERATOR_ID||caves.n<7)return natural;
 // Two finite workings deposits, tied to the same chamber descriptors as
 // density. Reject outside their small bounds before evaluating the capsule.
 // No new voxel pages, scans, per-frame work or independently shaded ore field.
 for(int i=0;i<2;i++){
  V3 center=caves[i?4:2].a+V3{-6.f,-1.f,0};
  V3 q=point-center;
  if(ab(q.x)>6.f||ab(q.y)>3.f||ab(q.z)>3.f)continue;
  q.x-=clampf(q.x,-3.f,3.f);
  float weight=clampf(3.f-length(q),0,1);
  if(weight>0)return natural+((i?-1.f:1.f)-natural)*weight;
 }
 return natural;
}
u8 World::base_material(V3 point,float h)const{
 if(regional_asphalt(point.x,point.z)&&point.y>=h-1.5f&&point.y<=h+1.f)return 4;
 if(has_geology()){float weight=ore_weight(point,h);return weight>.5f?8:(weight<-.5f?9:0);}
 return 0;
}
void World::prepare_buildable_ground(bool coast){
 for(int row=0;row<65;row++)for(int column=0;column<65;column++){
  float center_x=float(column*32),center_z=float(row*32),samples[3][3],slope=0;
  for(int across=0;across<3;across++)for(int along=0;along<3;along++)
   samples[across][along]=inland_height(center_x+float(across-1)*8.f,center_z+float(along-1)*8.f,true);
  for(int across=0;across<2;across++)for(int along=0;along<2;along++){
   float gradient_x=(samples[across+1][along]-samples[across][along])/8.f;
   float gradient_z=(samples[across][along+1]-samples[across][along])/8.f;
   slope=mx(slope,__builtin_sqrtf(gradient_x*gradient_x+gradient_z*gradient_z));
  }
  float weight=1.f-smooth(clampf((slope-.07f)/.09f,0.f,1.f));
  weight*=1.f-smooth(clampf((samples[1][1]-75.f)/20.f,0.f,1.f));
  if(coast){
   float edge=mn(mn(center_x,center_z),mn(float(WORLD)-center_x,float(WORLD)-center_z));
   weight*=smooth(clampf((edge-272.f)/48.f,0.f,1.f));
  }
  for(int basin=0;basin<basin_count;basin++){
   const Basin &lake=basins[basin];
   if(lake.half_length>0){
    float edge_x=ab(center_x-lake.x)-(lake.along_x?lake.half_length:lake.half_width)*1.25f-48.f;
    float edge_z=ab(center_z-lake.z)-(lake.along_x?lake.half_width:lake.half_length)*1.25f-48.f;
    weight*=smooth(clampf(mx(edge_x,edge_z)/32.f,0.f,1.f));continue;
   }
   float distance=length(V3{center_x-basins[basin].x,0,center_z-basins[basin].z});
   float radius=(basin==0?96.f:40.f)+48.f;
   weight*=smooth(clampf((distance-radius)/32.f,0.f,1.f));
  }
  buildable_weights[column+row*65]=u8(clampf(weight,0.f,1.f)*255.f+.5f);
 }
}
float World::buildable_height(float x,float z,float original)const{
 float scaled_x=clampf(x/32.f,0.f,63.999f),scaled_z=clampf(z/32.f,0.f,63.999f);
 int column=fl(scaled_x),row=fl(scaled_z);
 float blend_x=smooth(scaled_x-column),blend_z=smooth(scaled_z-row);
 float near_weight=buildable_weights[column+row*65]*(1.f-blend_x)+buildable_weights[column+1+row*65]*blend_x;
 float far_weight=buildable_weights[column+(row+1)*65]*(1.f-blend_x)+buildable_weights[column+1+(row+1)*65]*blend_x;
 float weight=(near_weight*(1.f-blend_z)+far_weight*blend_z)/255.f;
 return terraforest::generation_contact::terrain_height(original,weight,generator_id>=EMBED_REGION_GENERATOR_ID);
}
static float cached_height(const World &world,EditHeightCache *storage,int x,int z){
 if(!storage||x<0||z<0||x>WORLD||z>WORLD)return world.height(float(x),float(z));
 auto &cache=*storage;const u32 key=u32(x)|(u32(z)<<12);
 // A contiguous 32x32 lattice window occupies distinct slots. A general hash
 // needlessly evicted neighboring samples in overlapping explosion footprints.
 auto &entry=cache.entries[(u32(x)&31)|((u32(z)&31)<<5)];++cache.requests;
 if(entry.key==key){++cache.hits;return entry.value;}
 entry.value=world.height(float(x),float(z));entry.key=key;return entry.value;
}
float World::edit_height(int x,int z)const{return cached_height(*this,edit_height_cache,x,z);}
#if defined(TERRAFOREST_TYPED_BRIDGE)
// Exact immutable field reuse across planning, contacts, maps and mesh sampling.
// Thread-local direct mapping: bounded 768 KiB, no shared lock or per-query allocation.
// Mutable voxel edits are evaluated by their existing owners after this base field.
namespace {
struct HeightMemo {u64 identity=0,coordinates=0;float value=0;bool developed=false;};
thread_local std::array<HeightMemo,32768> height_memo;
std::atomic<u64> next_height_identity{1};
struct HeightConfiguration {
 World &world;
 explicit HeightConfiguration(World &w):world(w){world.immutable_height_identity=0;}
 ~HeightConfiguration(){world.immutable_height_identity=next_height_identity.fetch_add(1,std::memory_order_relaxed);}
};
}
#endif
float World::height(float x,float z,bool developed)const{
#if defined(TERRAFOREST_TYPED_BRIDGE)
 if(height_cache_enabled&&immutable_height_identity){
  u32 a,b;copy_bytes(&a,&x,4);copy_bytes(&b,&z,4);
  const u64 coordinates=u64(a)|(u64(b)<<32);
  auto &entry=height_memo[hash32(a^hash32(b)^u32(developed)*0x9e3779b9u)&32767];
  if(entry.identity==immutable_height_identity&&entry.coordinates==coordinates&&entry.developed==developed)return entry.value;
  const float value=uncached_height(x,z,developed);
  entry={immutable_height_identity,coordinates,value,developed};return value;
 }
#endif
 return uncached_height(x,z,developed);
}
float World::uncached_height(float x,float z,bool developed)const{
 float h=inland_height(x,z,developed);
  if((generator_id==REFINED_ISLAND_GENERATOR_ID||generator_id==SHORE_HABITAT_GENERATOR_ID)){
   float dx=mn(x,float(WORLD)-x),dz=mn(z,float(WORLD)-z),edge=mn(dx,dz);
   if(edge<300.f){
    float distance=edge;
    if(dx<260.f&&dz<260.f)distance=260.f-root((260.f-dx)*(260.f-dx)+(260.f-dz)*(260.f-dz));
    auto detail=[&](float scale,u32 salt){return noise(x/scale,z/scale,u32(seed)+salt);};
    float shore=90.f+48.f*detail(235,331)+16.f*detail(71,347);
    h=terraforest::landforms::shapes::coast(h,distance-shore,64.f,detail,40.f);
   }
  }else if(surrounding_coast(generator_id)){
   // One continuous border field, including corners. Only the outer 240 m
   // changes; settlements and the existing regional interior retain their field.
   float edge=mn(mn(x,z),mn(float(WORLD)-x,float(WORLD)-z));
   if(edge<240.f){
    float dx=mn(x,float(WORLD)-x),dz=mn(z,float(WORLD)-z);
    float corner=mx(32.f-ab(dx-dz),0.f)/32.f;
    float distance=mn(dx,dz)-corner*corner*(generator_id==INHABITED_ISLAND_GENERATOR_ID?34.f:8.f);
    float shore=70.f+18.f*noise(x/170.f,z/170.f,u32(seed)+331u)
                      +6.f*noise(x/43.f,z/43.f,u32(seed)+347u);
    if(generator_id==INHABITED_ISLAND_GENERATOR_ID)shore=clampf(78.f+31.f*noise(x/245.f,z/245.f,u32(seed)+331u)+10.f*noise(x/61.f,z/61.f,u32(seed)+347u),38.f,112.f);
    float t=clampf(distance/(shore+26.f),0.f,1.f);
    float shelf=30.f+14.f*smooth(t);
    float inland=smooth(clampf((edge-140.f)/100.f,0.f,1.f));
    h=shelf*(1.f-inland)+h*inland;
   }
  }
 return buildable_ground(generator_id)?buildable_height(x,z,h):h;
}
float World::inland_height(float x,float z,bool developed)const{
 if(generator_id==MATERIAL_FIELD_GENERATOR_ID)return 0;
 float h=49.f+noise(x/320.f,z/320.f,u32(seed))*20.f+noise(x/100.f,z/100.f,u32(seed)+1u)*8.f+noise(x/34.f,z/34.f,u32(seed)+2u)*2.5f;
 if((generator_id==INHABITED_ISLAND_GENERATOR_ID||(generator_id==REFINED_ISLAND_GENERATOR_ID||generator_id==SHORE_HABITAT_GENERATOR_ID))){
  // Broad lowlands connect inhabited areas; three asymmetric narrow ridges
  // give the island landmarks without filling every quadrant with a massif.
  h=51.f+noise(x/460.f,z/430.f,u32(seed))*10.f+noise(x/145.f,z/145.f,u32(seed)+1u)*2.5f+noise(x/48.f,z/48.f,u32(seed)+2u)*.6f;
  for(const auto &ridge:island_ridges){
   float dx=x-ridge.x,dz=z-ridge.z,along=(dx*ridge.axis_x+dz*ridge.axis_z)/ridge.length,across=(-dx*ridge.axis_z+dz*ridge.axis_x)/ridge.width;
   float radius=along*along+across*across;
   if((generator_id==REFINED_ISLAND_GENERATOR_ID||generator_id==SHORE_HABITAT_GENERATOR_ID)){
    if(radius<1.7f)h+=terraforest::landforms::shapes::ridge(root(radius),ridge.height,.2f,[&](float scale,u32 salt){return noise(x/scale,z/scale,u32(seed)+salt);});
    continue;
   }
   if(radius>=1.f)continue;
   float weight=(1.f-radius)*(1.f-radius);
   h+=weight*(ridge.height+7.f*noise(x/49.f,z/49.f,u32(seed)+73u));
  }
 }
 if(generator_id>=2){
  // Four seed-derived massifs, constant query work and no generated sample storage.
  for(u32 i=0;i<((generator_id==INHABITED_ISLAND_GENERATOR_ID||(generator_id==REFINED_ISLAND_GENERATOR_ID||generator_id==SHORE_HABITAT_GENERATOR_ID))?0u:4u);i++){
   u32 a=hash32(u32(seed)^0x6d2b79f5u^(i*0x9e3779b9u)),b=hash32(a);
   float cx=350.f+float(i&1)*1000.f+float(a&255),cz=350.f+float(i>>1)*1000.f+float((a>>8)&255);
   if(generator_id>=NATURAL_REGION_GENERATOR_ID){
    // Local support bounds avoid evaluating detail outside each mountain.
    float radius=330.f+float(b&127),dx=(x-cx)/radius,dz=(z-cz)/radius;
    if(dx*dx+dz*dz<1.6f){
     float wx=x+55.f*noise(x/190.f,z/190.f,u32(seed)+31u);
     float wz=z+55.f*noise(x/190.f,z/190.f,u32(seed)+47u);
     float mass=bump(wx,wz,cx,cz,radius,85.f+float((b>>8)&63));
     float ridge=1.f-ab(noise(wx/95.f,wz/95.f,u32(seed)+73u));
     float detail=noise(wx/38.f,wz/38.f,u32(seed)+89u);
     h+=mass*(.68f+.32f*ridge)+detail*mn(6.f,mass*.1f);
    }
   }else h+=bump(x,z,cx,cz,330.f+float(b&127),85.f+float((b>>8)&63));
  }
  h=clampf(h,18.f,225.f);
  if(generator_id==COASTAL_REGION_GENERATOR_ID&&x<72.f&&z>968.f&&z<1048.f){
   // One bounded inlet: shallow shelf, sandy ramp and asymmetric headlands.
   // The unmodified landscape remains the outer reference, not a flattened pad.
   float along=(z-1008.f)/40.f;
   float inlet=(1.f-smooth(clampf((ab(along)-.55f)/.45f,0.f,1.f)));
   float shore=25.f+4.f*noise(z/18.f,0,u32(seed)+331u);
   float shelf=38.f+smooth(clampf((x-4.f)/(shore+12.f),0.f,1.f))*5.f;
   float inland=smooth(clampf((x-40.f)/32.f,0.f,1.f));
   float coastal=shelf*(1-inland)+h*inland;
   h=h*(1-inlet)+coastal*inlet;
  }
  if(developed&&generator_id>=REGIONAL_WORLD_GENERATOR_ID&&generator_id<UNGRADED_REGION_GENERATOR_ID)h=regional_height(x,z,h);
  u32 candidates=distributed_region(generator_id)?basin_cells[int(clampf(x/250.f,0,7))+8*int(clampf(z/250.f,0,7))]:((1u<<basin_count)-1);
  while(candidates){
   int i=__builtin_ctz(candidates);candidates&=candidates-1;
   const auto &b=basins[i];float dx=x-b.x,dz=z-b.z,d2=dx*dx+dz*dz;
   if((generator_id==REFINED_ISLAND_GENERATOR_ID||generator_id==SHORE_HABITAT_GENERATOR_ID)){
    float along=b.along_x?dx:dz,across=b.along_x?dz:dx;
    float margin=generator_id==SHORE_HABITAT_GENERATOR_ID?160.f:0.f;
    if(ab(along)>b.half_length*1.5f+margin||ab(across)>b.half_width*1.5f+margin)continue;
    h=lake_fields[i].height(along,across,h,b.level,b.depth,[&](float scale,u32 salt){return noise(x/scale,z/scale,u32(seed)+salt+u32(i)*71u);},generator_id==SHORE_HABITAT_GENERATOR_ID);
    continue;
   }
   if(b.half_length>0){
    float longitudinal=(b.along_x?dx:dz)/b.half_length;
    if(ab(longitudinal)>=1.25f)continue;
    float transverse=(b.along_x?dz:dx)/b.half_width;
    if(ab(transverse)>=1.5f)continue;
    if(b.kind==1)transverse-=.28f*mx(0.f,1.f-longitudinal*longitudinal);
    float neck=generator_id>=EXTENSIVE_LAKES_GENERATOR_ID?.45f:.22f;
    float width=b.kind==2?neck+(1.f-neck)*smooth(clampf(ab(longitudinal)*1.4f,0,1)):1.f;
    float irregular=.94f+.045f*noise(x/27.f,z/27.f,u32(seed)+i*71u+617u);
    float radial=(longitudinal*longitudinal+transverse*transverse/(width*width))/(irregular*irregular);
    if(radial>=1.5625f)continue;
    if(radial<=1.f)return b.level-b.depth+(b.depth+2.f)*radial;
    float blend=smooth((__builtin_sqrtf(radial)-1.f)*4.f);
    return (b.level+2.f)*(1-blend)+h*blend;
   }
   if(generator_id>=NATURAL_REGION_GENERATOR_ID){
    // Keep the whole irregular shore inside the existing catalog bounds.
    // Water uses this same density field for contact; no alternate water mesh.
    float reach=i==0?96.f:40.f;
    if(d2>=reach*reach)continue;
    float shape=.86f+.10f*noise(x/34.f,z/34.f,u32(seed)+113u+i);
    d2/=shape*shape;
   }
   if(generator_id>=LAKE_WORLD_GENERATOR_ID&&i==0){
    // Wide shallow basin: about 126 m wet diameter, five metres maximum depth.
    if(d2>=9216.f)continue;
    if(d2<=6400.f)return b.level-5.f+8.f*d2/6400.f;
    float t=smooth((__builtin_sqrtf(d2)-80.f)/16.f);
    return (b.level+3.f)*(1.f-t)+h*t;
   }
   if(d2>=1600.f)continue;
   // Closed rim at radius 24; outer annulus blends back into the landscape.
   float depth=distributed_region(generator_id)?5.f:9.f;
   if(d2<=576.f)return b.level-depth+(depth+3.f)*d2/576.f;
   float t=smooth((__builtin_sqrtf(d2)-24.f)/16.f);
   return (b.level+3.f)*(1.f-t)+h*t;
  }
  return h;
 }
 h+=bump(x,z,1000,850,480,128)+bump(x,z,440,440,390,85)+bump(x,z,1580,480,390,95)+bump(x,z,1480,1450,430,55);
 return clampf(h,18.f,225.f);
}
static float capsule(V3 p,V3 a,V3 b,float r){V3 pa=p-a,ba=b-a;float t=clampf(dot(pa,ba)/mx(dot(ba,ba),1e-8f),0,1);return length(pa-ba*t)-r;}
float World::base(V3 p,float h)const{
 if(generator_id==MATERIAL_FIELD_GENERATOR_ID)return SDF_BAND;
 float d=p.y-h;
 const bool indexed=indexed_caves==caves.n&&p.x>=0&&p.x<2048&&p.z>=0&&p.z<2048;
 u64 candidates=indexed?cave_columns[(int(p.x)>>6)+32*(int(p.z)>>6)]:0;
 for(int i=0;indexed?candidates!=0:i<caves.n;i++){
  // Preserve generator order so coincident fields produce identical samples.
  if(indexed){i=__builtin_ctzll(candidates);candidates&=candidates-1;}
  const Cave&c=caves[i];
  if(p.x<mn(c.a.x,c.b.x)-c.r-5||p.x>mx(c.a.x,c.b.x)+c.r+5||p.z<mn(c.a.z,c.b.z)-c.r-5||p.z>mx(c.a.z,c.b.z)+c.r+5||p.y<mn(c.a.y,c.b.y)-c.r-5||p.y>mx(c.a.y,c.b.y)+c.r+5)continue;
  float air=-capsule(p,c.a,c.b,c.r);
  if(generator_id>=CHAMBER_WORLD_GENERATOR_ID){
   V3 along=c.b-c.a;along.y=0;V3 offset=p-c.a;offset.y=0;
   float t=clampf(dot(offset,along)/mx(dot(along,along),1e-8f),0,1);
   float floor=c.a.y+(c.b.y-c.a.y)*t-c.floor_drop;
   if(generator_id>=ROUTED_CHAMBER_GENERATOR_ID){
    const Cave &ramp=caves[(i/7)*7];
    float t=clampf((p.x-ramp.b.x)/(ramp.a.x-ramp.b.x),0,1);
    floor=ramp.b.y-5.f+(ramp.a.y-ramp.b.y)*t;
   }
   air=mn(air,p.y-floor); // Flat chamber floors and continuous passage ramps.
  }
  d=mx(d,air);
 }
 d=mx(d,1.f-p.y);d=mx(d,p.y-255.f);d=mx(d,-p.x);d=mx(d,p.x-WORLD);d=mx(d,-p.z);d=mx(d,p.z-WORLD);
 return clampf(d,-SDF_BAND,SDF_BAND);
}
void World::scatter_lakes(bool varied){
 for(int tile=0;tile<12;tile++){
  u32 shape_key=hash32(u32(seed)^u32(tile*613)^0x951c32abu);
  Basin shape{};
  if(varied){
   shape.half_length=tile==0?132.f:(tile==4?86.f:(tile==8?48.f:25.f+float(shape_key%9)));
   shape.half_width=tile==0?32.f:(tile==4?36.f:(tile==8?25.f:17.f+float((shape_key>>8)%7)));
   shape.depth=tile==0?3.2f:(tile==4?3.f:2.5f);
   shape.kind=tile==0?1:(tile==4?2:int(shape_key%2));
   shape.along_x=int((shape_key>>16)&1);
  }
  float best_cost=1e20f;V3 best{};
  for(int attempt=0;attempt<48;attempt++){
   u32 key=hash32(u32(seed)^0x81a73b25u^u32(tile*991+attempt*7919));
   V3 candidate{340.f+float(tile%4)*440.f+float(int(key%161)-80),0,380.f+float(tile/4)*600.f+float(int((key>>12)%161)-80)};
   if(varied){
    if(tile==0||tile==4){candidate.x=320.f+float(key%1361);candidate.z=320.f+float((key>>12)%1361);}
    float extent_x=(shape.along_x?shape.half_length:shape.half_width)*1.5f;
    float extent_z=(shape.along_x?shape.half_width:shape.half_length)*1.5f;
    candidate.x=clampf(candidate.x,280.f+extent_x,(tile==0||tile==4?900.f:1720.f)-extent_x);
    candidate.z=clampf(candidate.z,280.f+extent_z,1720.f-extent_z);
   }
   if(candidate.x<320||candidate.z<320||candidate.x>1680||candidate.z>1680)continue;
   bool clear=true;
   for(int site=0;site<site_count;site++){
    float dx=candidate.x-sites[site].position.x,dz=candidate.z-sites[site].position.z;
    float radius=sites[site].radius+(varied?shape.half_length*1.25f+16.f:96.f);
    if(dx*dx+dz*dz<radius*radius)clear=false;
   }
   for(int lake=0;lake<basin_count;lake++){
    float dx=candidate.x-basins[lake].x,dz=candidate.z-basins[lake].z,radius=varied?(basins[lake].half_length+shape.half_length)*1.25f+16.f:(lake==0?160.f:104.f);
    if(dx*dx+dz*dz<radius*radius)clear=false;
   }
   for(int cave=0;cave<caves.n;cave++){
    const auto &part=caves[cave];float margin=part.r+(varied?shape.half_length*1.25f:48.f);
    if(candidate.x>mn(part.a.x,part.b.x)-margin&&candidate.x<mx(part.a.x,part.b.x)+margin&&candidate.z>mn(part.a.z,part.b.z)-margin&&candidate.z<mx(part.a.z,part.b.z)+margin)clear=false;
   }
   if(!clear)continue;
   float low=256,high=0;
   int survey_radius=varied?2:1;
   for(int across=-survey_radius;across<=survey_radius;across++)for(int along=-survey_radius;along<=survey_radius;along++){
    float reach_x=varied?(shape.along_x?shape.half_length:shape.half_width):32.f;
    float reach_z=varied?(shape.along_x?shape.half_width:shape.half_length):32.f;
    float sample=height(candidate.x+across*reach_x/survey_radius,candidate.z+along*reach_z/survey_radius);low=mn(low,sample);high=mx(high,sample);
   }
   float cost=high-low+mx(high-75.f,0.f)*.2f;
   if(cost<best_cost){best_cost=cost;best=candidate;}
  }
  if(best_cost<1e20f){shape.x=best.x;shape.z=best.z;shape.level=height(best.x,best.z)-(varied?2.f:3.f);basins[basin_count++]=shape;}
 }
 for(int lake=0;lake<basin_count;lake++){
  float radius=varied?basins[lake].half_length*1.5f:(lake==0?96.f:40.f);
  int left=int(clampf((basins[lake].x-radius)/250.f,0,7)),right=int(clampf((basins[lake].x+radius)/250.f,0,7));
  int top=int(clampf((basins[lake].z-radius)/250.f,0,7)),bottom=int(clampf((basins[lake].z+radius)/250.f,0,7));
  for(int row=top;row<=bottom;row++)for(int column=left;column<=right;column++)basin_cells[column+8*row]|=u16(1u<<lake);
 }
}
// Versioned separately: IDs 1..31 retain their exact field and catalog bytes.
void World::scatter_extensive_lakes(){
 for(int tile=0;tile<9;tile++){
  u32 shape_key=hash32(u32(seed)^u32(tile*613)^0x6c17e92bu);
  Basin shape{};
  shape.half_length=tile==0?340.f:(tile==1?300.f:(tile==2?260.f:16.f+float(shape_key%8)));
  shape.half_width=tile==0?20.f:(tile==1?19.f:(tile==2?13.f:9.f+float((shape_key>>8)%5)));
  shape.depth=tile<3?2.6f:2.f;
  if((generator_id==REFINED_ISLAND_GENERATOR_ID||generator_id==SHORE_HABITAT_GENERATOR_ID)){shape.half_width=tile==0?64.f:(tile==1?68.f:(tile==2?60.f:18.f));shape.depth=tile<3?3.25f:2.f;}
  shape.kind=tile==0?1:(tile==2?2:0);
  shape.along_x=int((shape_key>>16)&1);
  float ex=(shape.along_x?shape.half_length:shape.half_width)*1.5f;
  float ez=(shape.along_x?shape.half_width:shape.half_length)*1.5f;
  float best_cost=1e20f;V3 best{};
  // Narrow, long envelopes reserve far less land than circular exclusion radii.
  // All surveys run once during field initialization, never during sampling.
  for(int attempt=0;attempt<256;attempt++){
   u32 key=hash32(u32(seed)^0xda51c783u^u32(tile*991+attempt*7919));
   V3 p{220.f+ex+float(key%65536)/65535.f*(1560.f-2*ex),0,220.f+ez+float(key>>16)/65535.f*(1560.f-2*ez)};
   p.x=float(fl(p.x*.5f))*2;p.z=float(fl(p.z*.5f))*2;
   bool clear=true;
   for(int site=0;site<site_count;site++){
    float dx=mx(ab(p.x-sites[site].position.x)-ex,0.f),dz=mx(ab(p.z-sites[site].position.z)-ez,0.f),radius=sites[site].radius+24.f;
    if(dx*dx+dz*dz<radius*radius)clear=false;
   }
   for(int lake=0;lake<basin_count;lake++){
    const auto &b=basins[lake];float bx=(b.along_x?b.half_length:b.half_width)*1.5f,bz=(b.along_x?b.half_width:b.half_length)*1.5f;
    if(ab(p.x-b.x)<ex+bx+24&&ab(p.z-b.z)<ez+bz+24)clear=false;
   }
   for(int cave=0;cave<caves.n;cave++){
    const auto &c=caves[cave];
    if(p.x+ex>mn(c.a.x,c.b.x)-c.r-16&&p.x-ex<mx(c.a.x,c.b.x)+c.r+16&&p.z+ez>mn(c.a.z,c.b.z)-c.r-16&&p.z-ez<mx(c.a.z,c.b.z)+c.r+16)clear=false;
   }
   if(!clear)continue;
   float low=256,high=0;
   for(int along=-5;along<=5;along++)for(int across=-1;across<=1;across++){
    float a=along*shape.half_length/5.f,c=across*shape.half_width;
    float h=height(p.x+(shape.along_x?a:c),p.z+(shape.along_x?c:a));low=mn(low,h);high=mx(high,h);
   }
   float cost=high-low+mx(high-75.f,0.f)*.2f;
   if(cost<best_cost){best_cost=cost;best=p;}
  }
  if(best_cost<1e20f){
   shape.x=best.x;shape.z=best.z;shape.level=height(best.x,best.z)-2.f;
   if((generator_id==REFINED_ISLAND_GENERATOR_ID||generator_id==SHORE_HABITAT_GENERATOR_ID)){
    // Select a water datum below all surrounding ground, before carving. This
    // avoids an artificial retaining rim or an unbounded outlet to lower land.
    float floor=255.f;
    for(float a=-shape.half_length;a<=shape.half_length;a+=8.f)for(float c=-shape.half_width;c<=shape.half_width;c+=8.f)
     floor=mn(floor,height(best.x+(shape.along_x?a:c),best.z+(shape.along_x?c:a)));
    // Keep the shallow basin within one native 4 m water-brick layer.
    // Selecting the datum downward preserves enclosure and the full outline.
    shape.level=float(fl((floor-1.f)/4.f))*4.f;
    lake_fields[basin_count].init(tile<3?u32(tile):0u,shape.half_length,shape.half_width,shape_key,generator_id==SHORE_HABITAT_GENERATOR_ID);
   }
   basins[basin_count++]=shape;
  }
 }
 for(int lake=0;lake<basin_count;lake++){
  const auto &b=basins[lake];float ex=(b.along_x?b.half_length:b.half_width)*1.5f,ez=(b.along_x?b.half_width:b.half_length)*1.5f;
  if(generator_id==SHORE_HABITAT_GENERATOR_ID){ex+=160.f;ez+=160.f;}
  int left=int(clampf((b.x-ex)/250.f,0,7)),right=int(clampf((b.x+ex)/250.f,0,7)),top=int(clampf((b.z-ez)/250.f,0,7)),bottom=int(clampf((b.z+ez)/250.f,0,7));
  for(int row=top;row<=bottom;row++)for(int column=left;column<=right;column++)basin_cells[column+8*row]|=u16(1u<<lake);
 }
}
void World::index_cave_columns(){
 indexed_caves=-1;
 if(caves.n>64)return;
 zero_bytes(cave_columns,sizeof(cave_columns));
 for(int i=0;i<caves.n;i++){
  const Cave &c=caves[i];
  int x0=imx(0,fl((mn(c.a.x,c.b.x)-c.r-5)/64)),x1=imn(31,fl((mx(c.a.x,c.b.x)+c.r+5)/64));
  int z0=imx(0,fl((mn(c.a.z,c.b.z)-c.r-5)/64)),z1=imn(31,fl((mx(c.a.z,c.b.z)+c.r+5)/64));
  for(int z=z0;z<=z1;z++)for(int x=x0;x<=x1;x++)cave_columns[x+32*z]|=u64(1)<<i;
 }
 indexed_caves=caves.n;
}
void World::init(int p_seed,u32 generator){
 indexed_caves=-1;
 init_generator(p_seed,generator);
 index_cave_columns();
}
void World::init_generator(int p_seed,u32 generator){
#if defined(TERRAFOREST_TYPED_BRIDGE)
 HeightConfiguration configuration(*this); // Do not cache partially constructed geography.
#endif
 seed=p_seed;generator_id=(generator==INHABITED_ISLAND_GENERATOR_ID||(generator==REFINED_ISLAND_GENERATOR_ID||generator==SHORE_HABITAT_GENERATOR_ID))?generator:surrounding_coast(generator)||generator==BUILDABLE_REGION_GENERATOR_ID||distributed_region(generator)?UNGRADED_REGION_GENERATOR_ID:generator;basin_count=0;site_count=0;regional_roads=false;revision=edits=0;changed_samples=0;block_columns.resize(4096);
 edit_columns=(u32*)tr_alloc(NP*NP*sizeof(u32));if(edit_columns)zero_bytes(edit_columns,NP*NP*sizeof(u32));else tr_oom=true;
 if(generator_id==MATERIAL_FIELD_GENERATOR_ID)return;
 if(generator==INHABITED_ISLAND_GENERATOR_ID||(generator==REFINED_ISLAND_GENERATOR_ID||generator==SHORE_HABITAT_GENERATOR_ID)){
  const float centers[3][2]={{650,480},{1460,650},{470,1400}};
  for(u32 i=0;i<3;i++){
   u32 key=hash32(u32(seed)^0x14b7a931u^(i*0x9e3779b9u));float angle=float(key&1023)*.0012f+(i==1?1.f:0.f);
   island_ridges[i]={centers[i][0]+float(int((key>>10)&255)-127),centers[i][1]+float(int((key>>18)&255)-127),__builtin_cosf(angle),__builtin_sinf(angle),300.f+float(key%100),115.f+float((key>>8)%45),65.f+float((key>>16)%35)};
  }
 }
 if(generator_id>=REGIONAL_WORLD_GENERATOR_ID){
  const u32 layout_seed=hash32(u32(seed)^0x71c9e15bu);
  const float cx=1000.f+float(int(layout_seed&63)-31),cz=1000.f+float(int((layout_seed>>8)&63)-31);
  V3 centers[5]={{cx,0,cz},{230,0,cz},{1770,0,cz},{cx,0,230},{cx,0,1770}};
  if(generator_id>=SITED_REGION_GENERATOR_ID){
   // Survey full outer settlement footprints before selecting a location.
   // Terrain relief dominates; seed-derived preference breaks geographic symmetry.
   for(int i=1;i<5;i++){
    V3 original=centers[i],best=original;float best_cost=1e20f;
    float preferred=float(int(hash32(layout_seed+u32(i)*991u)%321u)-160);
    for(int across=-4;across<=4;across++)for(int along=-2;along<=2;along++){
     V3 candidate=original+(i<3?V3{float(along*32),0,float(across*48)}:V3{float(across*48),0,float(along*32)});
     bool near_lake=false;
     for(u32 lake=0;lake<4;lake++){
      u32 key=hash32(u32(seed)^0x7a91c3b5u^(lake*0x9e3779b9u));
      float lx=180.f+float(lake&1)*1000.f+float(key&63),lz=180.f+float(lake>>1)*1000.f+float((key>>8)&63);
      float dx=candidate.x-lx,dz=candidate.z-lz;
      if(dx*dx+dz*dz<(lake==0?205.f*205.f:150.f*150.f))near_lake=true;
     }
     if(near_lake)continue;
     float low=255.f,high=0;
     for(int x=-72;x<=72;x+=36)for(int z=-72;z<=72;z+=36){float h=height(candidate.x+x,candidate.z+z);low=mn(low,h);high=mx(high,h);}
     float score=(high-low)*4.f+ab(across*48.f-preferred)*.015f+ab(along*32.f)*.005f;
     if(score<best_cost){best_cost=score;best=candidate;}
    }
    centers[i]=best;
   }
  }
  for(int i=0;i<5;i++){centers[i].y=float(fl(height(centers[i].x,centers[i].z)));sites[i]={centers[i],i==0?160.f:72.f};}
  if(generator_id>=ROUTED_REGION_GENERATOR_ID)plan_roads();
  site_count=5;regional_roads=true;
 }
 if(generator_id==4||generator_id==WALKABLE_CAVE_GENERATOR_ID||generator_id>=REGIONAL_WORLD_GENERATOR_ID){
  // Separate seed domains and quadrant placement keep basins away from caves.
  for(u32 i=0;i<(distributed_region(generator)?0u:4u);i++){
   u32 h=hash32(u32(seed)^0x7a91c3b5u^(i*0x9e3779b9u));
   float x=180.f+float(i&1)*1000.f+float(h&63),z=180.f+float(i>>1)*1000.f+float((h>>8)&63);
   basins[i]={x,z,height(x,z)-3.f};
  }
  basin_count=distributed_region(generator)?0:4;
 }
 if(generator_id>=POI_UNDERGROUND_GENERATOR_ID){
  // One mine belongs to east regional site 2. No ambient cave networks.
  // Entrance is inside that site's graded footprint, away from its arterial.
  const V3 owner=sites[2].position;
  float floor=mx(12.f,owner.y-24.f);
  if(generator_id>=COVERED_MINE_GENERATOR_ID){
   // Survey once during generation, not on density queries. Reserve cover for
   // the largest dome over the entire underground footprint, including branches.
   float ceiling=255.f;
   for(int dx=-212;dx<=-100;dx+=2)for(int dz=-52;dz<=36;dz+=2)
    ceiling=mn(ceiling,height(owner.x+dx,owner.z+50.f+dz));
   floor=mn(floor,ceiling-24.f);
  }
  V3 entrance={owner.x,owner.y+5.f,owner.z+50.f};
  V3 landing={owner.x-120.f,floor+5.f,owner.z+50.f};
  V3 hall={owner.x-150.f,floor,owner.z+50.f},end=hall+V3{0,5,0};
  caves.push({entrance,landing,6.f,5.f});caves.push({landing,end,6.f,5.f});
  caves.push({hall,hall,18.f,0.f});
  V3 workings=hall+V3{-45.f,0,20.f},secret=hall+V3{0,0,-40.f};
  caves.push({end,workings+V3{0,5,0},6.f,5.f});caves.push({workings,workings,12.f,0.f});
  caves.push({end,secret+V3{0,5,0},6.f,5.f});caves.push({secret,secret,10.f,0.f});
  if(generator>=EXTENSIVE_LAKES_GENERATOR_ID)scatter_extensive_lakes();
  else if(distributed_region(generator))scatter_lakes(generator>=VARIED_LAKES_GENERATOR_ID);
  if(buildable_ground(generator))prepare_buildable_ground(surrounding_coast(generator));
  generator_id=generator;return;
 }
 if(generator_id>=2){
  // Four connected entrance/tunnel/chamber systems. All capsules remain in the
  // canonical cave list used by density, mesh envelopes and visibility queries.
  for(u32 i=0;i<4;i++){
   u32 a=hash32(u32(seed)^0x6d2b79f5u^(i*0x9e3779b9u)),b=hash32(a),c=hash32(b);
   float x=350.f+float(i&1)*1000.f+float(a&255),z=350.f+float(i>>1)*1000.f+float((a>>8)&255);
   float side=(b&1)?1.f:-1.f;
   V3 entrance={x+side*230.f,0,z};// Lift the radius-7 mouth so its bottom meets the surface with a shallow lip.
   // Profiles 1-5 retain their exact base field and existing save/cache identities.
   entrance.y=height(entrance.x,entrance.z)+(generator_id>=WALKABLE_CAVE_GENERATOR_ID?6.f:-2.f);
   float floor=mx(25.f,mn(height(x,z)-45.f,75.f));
   V3 bend={x+side*110.f,floor+10.f,z+float(int(c&63)-31)},center={x,floor,z};
   if(generator_id>=CHAMBER_WORLD_GENERATOR_ID){
    // Shared floor datum: wide domes, not deep spherical bowls. Passage
    // centerlines meet five metres above that floor and retain arched ceilings.
    float ground=mx(12.f,mn(height(x,z)-55.f,60.f));
    entrance.y=height(entrance.x,entrance.z)+5.f;
    V3 hall={x,ground,z},end={x,ground+5.f,z};
    bend.y=entrance.y+(end.y-entrance.y)*(120.f/230.f);
    if(generator_id==ROUTED_CHAMBER_GENERATOR_ID)bend={x+side*(46.f+float((c>>8)&7)),ground+5.f,z};
    caves.push({entrance,bend,7.f,5.f});caves.push({bend,end,8.f,5.f});
    caves.push({hall,hall,32.f+float((c>>8)&7),0.f});
    V3 second={x-side*90.f,ground,z+65.f},second_entry=second+V3{0,5,0};
    caves.push({end,second_entry,7.f,5.f});caves.push({second,second,22.f,0.f});
    V3 alcove={x+side*25.f,ground,z-65.f};
    caves.push({end,alcove+V3{0,5,0},6.f,5.f});caves.push({alcove,alcove,18.f,0.f});
    continue;
   }
   caves.push({entrance,bend,7.f});caves.push({bend,center,9.f});
   caves.push({center,center,18.f+float((c>>8)&7)});
   V3 branch={x-side*110.f,floor-5.f,z+80.f};
   caves.push({center,branch,7.f});caves.push({branch,branch,14.f});
  }
  return;
 }
 // Explicit cave envelopes are derived from these same primitives, never hand-maintained elsewhere.
 V3 entrance={1050,height(1050,1210)-2,1210};
 caves.push({entrance,{1050,76,1115},7});caves.push({{1050,76,1115},{1020,66,1030},8});
 caves.push({{1020,66,1030},{985,61,985},11});caves.push({{985,61,985},{985,61,985},22});
 caves.push({{980,62,1000},{865,51,960},6});caves.push({{870,52,965},{805,47,1060},7});
 caves.push({{990,60,975},{1090,49,900},7});caves.push({{1090,49,900},{1090,49,900},17});
 V3 e2={480,height(480,800)-2,800};caves.push({e2,{460,54,690},6});caves.push({{460,54,690},{430,52,575},8});caves.push({{430,52,575},{420,52,550},18});
}
void World::release(){contact_signs.release();owned_heights.release();release_geometry_cache(*this);light_roofs.release();light_samples.release();light_tops.release();light_probe_ids.release();light_probes.release();light_exact_probes.release();lighting_revision=-1;for(int i=0;i<pages.n;i++){if(pages[i].d)tr_free(pages[i].d);if(pages[i].mat)tr_free(pages[i].mat);}pages.release();pages_by_key.release();blocks.release();caves.release();for(int i=0;i<block_columns.n;i++)block_columns[i].release();block_columns.release();if(edit_columns)tr_free(edit_columns);edit_columns=nullptr;}
static u32 page_key(int x,int y,int z){return u32(x+NP*(z+NP*y))+1;}
static void decode_page(u32 k,int&x,int&y,int&z){int v=int(k-1);x=v%NP;v/=NP;z=v%NP;y=v/NP;}
const Page *World::resident_page(int index)const{
 if(index<0||index>=pages.n){tr_oom=true;return nullptr;}
 const Page &p=pages[index];
 if(!p.d&&(!page_access||!page_access->load(*const_cast<World*>(this),index))){tr_oom=true;return nullptr;}
 if(page_access)page_access->touch(*const_cast<World*>(this),index);return &p;
}
bool World::prepare_pages(V3 lo,V3 hi){
 if(!page_access)return true;
 for(int y=fl(lo.y)/16;y<=fl(hi.y)/16;y++)for(int z=fl(lo.z)/16;z<=fl(hi.z)/16;z++)for(int x=fl(lo.x)/16;x<=fl(hi.x)/16;x++){
  int i=pages_by_key.get(page_key(x,y,z));if(i>=0&&!resident_page(i))return false;
 }
 return true;
}
// Keep all pages touched by an atomic edit resident until its non-fallible commit.
struct EditPagePin {
 World &world;bool previous;V3 lo,hi;
 EditPagePin(World&w,V3 a,V3 b):world(w),previous(w.pages_pinned),lo(w.pin_lo),hi(w.pin_hi){w.pages_pinned=true;w.pin_lo=a;w.pin_hi=b;}
 ~EditPagePin(){world.pages_pinned=previous;world.pin_lo=lo;world.pin_hi=hi;}
};
static u32 block_key(int x,int y,int z){return 1+u32(x|(z<<11)|(y<<22));}
static void decode_block(u32 key,int&x,int&y,int&z){u32 k=key-1;x=k&2047;z=(k>>11)&2047;y=(k>>22)&511;}
bool World::set_block(u32 key,int material){
 int previous=blocks.get(key);List<u32>*column=nullptr;
 if(previous<0){
  if(blocks.n>=2000000)return false;
  int cell_x,cell_y,cell_z;decode_block(key,cell_x,cell_y,cell_z);
  column=&block_columns[(cell_x>>5)+64*(cell_z>>5)];
  if(!column->reserve(column->n+1))return false;
 }
 blocks.put(key,material);if(tr_oom)return false;
 if(column)column->push(key);
 if(previous!=material)lighting_revision=-1;
 return true;
}
void World::erase_block(u32 key){
 if(blocks.get(key)<0)return;lighting_revision=-1;int x,y,z;decode_block(key,x,y,z);auto&column=block_columns[(x>>5)+64*(z>>5)];for(int i=0;i<column.n;i++)if(column[i]==key){column[i]=column[column.n-1];column.n--;break;}blocks.erase(key);
}
static i16 quant(float f){float v=clampf(f,-SDF_BAND,SDF_BAND)*SDF_SCALE;return i16(v>=0?v+0.5f:v-0.5f);}
float World::sample(int x,int y,int z,u8*mat)const{
 if(mat)*mat=0;
 if(x<0||x>WORLD||z<0||z>WORLD||y<0||y>WORLD_Y)return SDF_BAND;
 int index=pages_by_key.get(page_key(x>>4,y>>4,z>>4));
 if(index>=0){const Page*p=resident_page(index);if(!p)return __builtin_nanf("");int j=(x&15)+16*((z&15)+16*(y&15));if(mat)*mat=p->mat[j];return float(p->d[j])/SDF_SCALE;}
 V3 point={float(x),float(y),float(z)};float h=height(point.x,point.z);
 if(mat)*mat=base_material(point,h);
 return base(point,h);
}
struct CutHeights {
 const float *data=nullptr;int x=0,z=0,stride=0;
 float at(const World &w,int wx,int wz)const{return data?data[wx-x+stride*(wz-z)]:w.edit_height(wx,wz);}
};
static bool generate_page(const World &w,int px,int py,int pz,Page &page,CutHeights heights={}){
 page.key=page_key(px,py,pz);page.d=(i16*)tr_alloc(PAGE_SAMPLES*sizeof(i16));page.mat=(u8*)tr_alloc(PAGE_SAMPLES);
 if(!page.d||!page.mat){if(page.d)tr_free(page.d);if(page.mat)tr_free(page.mat);page.d=nullptr;page.mat=nullptr;tr_oom=true;return false;}
 // A page is contained in one 32 m geological cell. Outside the bounded
 // vein and the two authored mine deposits the original material is zero,
 // apart from asphalt at the surface. Resolve these bounds once per page.
 const int x0=px*16,y0=py*16,z0=pz*16;
 const auto vein=geological_vein(px/2,py/2,pz/2,u32(w.seed));
 const float reach=vein.radius+.75f;
 bool mine=false;
 if(w.generator_id>=RESOURCE_MINE_GENERATOR_ID&&w.caves.n>=7){
  for(int i:{2,4}){
   V3 c=w.caves[i].a+V3{-6.f,-1.f,0};
   if(x0<=c.x+6&&x0+15>=c.x-6&&y0<=c.y+3&&y0+15>=c.y-3&&z0<=c.z+3&&z0+15>=c.z-3)mine=true;
  }
 }
 const bool cave_free=w.indexed_caves==w.caves.n&&x0+15<2048&&z0+15<2048
     &&w.cave_columns[(x0>>6)+32*(z0>>6)]==0;
 const bool empty_field=w.generator_id==MATERIAL_FIELD_GENERATOR_ID;
 for(int z=0;z<16;z++)for(int x=0;x<16;x++){
  int wx=x0+x,wz=z0+z;float h=heights.at(w,wx,wz);
  bool asphalt=y0<=h+1.f&&y0+15>=h-1.5f&&w.regional_asphalt(wx,wz);
  bool ore=w.has_geology()&&(mine||(wx>=vein.start.x-reach&&wx<=vein.end.x+reach
      &&wz>=vein.start.z-reach&&wz<=vein.end.z+reach&&y0<=vein.end.y+reach&&y0+15>=vein.start.y-reach));
  float side=mx(mx(-float(wx),float(wx-WORLD)),mx(-float(wz),float(wz-WORLD)));
  for(int y=0;y<16;y++){
   int index=x+16*(z+16*y);float wy=float(y0+y);V3 point={float(wx),wy,float(wz)};
   float density=empty_field?SDF_BAND:(cave_free?mx(mx(wy-h,1.f-wy),mx(wy-255.f,side)):w.base(point,h));
   page.d[index]=quant(density);
   u8 id=0;
   if(asphalt&&wy>=h-1.5f&&wy<=h+1.f)id=4;
   else if(ore){float weight=w.ore_weight(point,h);id=weight>.5f?8:(weight<-.5f?9:0);}
   page.mat[index]=id;
  }
 }
 return true;
}
// First authoring a page also admits its procedural lattice band to the
// extractor, including the sealed world floor. The entire page footprint
// can acquire triangles even where the edit left every density unchanged.
static void invalidate_new_surface_page(const World&w,int x,int y,int z){
 invalidate_geometry_cache(w,{float(x*16),float(y*16-1),float(z*16)},
                           {float(x*16+15),float(y*16+17),float(z*16+15)});
}
Page* World::ensure(int px,int py,int pz){
 u32 key=page_key(px,py,pz);int at=pages_by_key.get(key);if(at>=0)return resident_page(at)?&pages[at]:nullptr;
 if(pages.n>=(page_access?MAX_AUTHORED_PAGES:MAX_PAGES)||(page_access&&!page_access->admit(*this)))return nullptr;
 Page page;if(!generate_page(*this,px,py,pz,page))return nullptr;
 int idx=pages.push(page);pages_by_key.put(key,idx);edit_columns[px+NP*pz]|=(1u<<py);if(page_access)page_access->inserted(*this,idx);invalidate_new_surface_page(*this,px,py,pz);return &pages[idx];
}
static float box_distance(V3 p,V3 c,float r){V3 q={ab(p.x-c.x)-r,ab(p.y-c.y)-r,ab(p.z-c.z)-r};return length({mx(q.x,0),mx(q.y,0),mx(q.z,0)})+mn(mx(q.x,mx(q.y,q.z)),0);}
// Large excavations keep one replacement per touched page. Sampling, inventory
// accounting and generation happen on private buffers. The live indices and
// their revisions change only once all pages have passed resident admission.
struct CutPages {
 struct Replacement {Page data;int source;u32 order;};
 World &world;
 List<Replacement> replacements;
 Map by_key;
 int added=0,changed=0;
 u32 removed[16]{};
 CutHeights heights;
 explicit CutPages(World &w):world(w){}
 ~CutPages(){
  for(int i=0;i<replacements.n;i++){tr_free(replacements[i].data.d);tr_free(replacements[i].data.mat);}
  replacements.release();by_key.release();
 }
 Page *write_page(u32 key,int source,int x,int y,int z){
  const int px=x>>4,py=y>>4,pz=z>>4;
  int at=replacements.push({{},source,u32(z<<20|x<<9|y)});if(tr_oom)return nullptr;
  Page &page=replacements[at].data;page.key=key;
  if(source<0){
   if(world.pages.n+added>=(world.page_access?MAX_AUTHORED_PAGES:MAX_PAGES))return nullptr;
   if(!generate_page(world,px,py,pz,page,heights))return nullptr;
   ++added;
  }else{
   const Page &original=world.pages[source];
   page.d=static_cast<i16*>(tr_alloc(PAGE_SAMPLES*sizeof(i16)));
   page.mat=static_cast<u8*>(tr_alloc(PAGE_SAMPLES));
   if(!page.d||!page.mat){tr_oom=true;return nullptr;}
   copy_bytes(page.d,original.d,PAGE_SAMPLES*sizeof(i16));
   copy_bytes(page.mat,original.mat,PAGE_SAMPLES);
  }
  by_key.put(key,at);return tr_oom?nullptr:&page;
 }
 bool commit(){
  if(!changed)return true;
  const int original_pages=world.pages.n;
  if(added){
   if(!world.pages.reserve(original_pages+added))return false;
   int cap=world.pages_by_key.cap?world.pages_by_key.cap:64;
   while((world.pages_by_key.n+added+1)*10>=cap*7)cap*=2;
   if(cap!=world.pages_by_key.cap||(world.pages_by_key.used+added+1)*10>=cap*7)world.pages_by_key.rehash(cap);
   if(tr_oom)return false;
  }
  // Reserve the live LRU slots in order. The edit pin protects these new
  // slots. A rejection unwinds just the reservation; no old field was changed.
  for(int i=0;i<replacements.n;i++){
   auto &r=replacements[i];if(r.source>=0)continue;
   if(world.page_access&&!world.page_access->admit(world)){
    while(world.pages.n>original_pages){int at=world.pages.n-1;world.page_access->removed(world,at);--world.pages.n;}
    return false;
   }
   Page slot;slot.key=r.data.key;r.source=world.pages.push(slot);
   if(world.page_access)world.page_access->inserted(world,r.source);
  }
  ++world.storage_serial;
  for(int i=0;i<replacements.n;i++){
   auto &r=replacements[i];Page &live=world.pages[r.source];
   if(r.source>=original_pages){
    int x,y,z;decode_page(live.key,x,y,z);
    world.pages_by_key.put(live.key,r.source);world.edit_columns[x+NP*z]|=1u<<y;
    invalidate_new_surface_page(world,x,y,z);
    if(world.edit_writes)world.edit_writes->append(TerrainEditWrites::address(x*16,y*16,z*16),TerrainEditWrites::PAGE_ADMITTED);
   }
   auto *old_density=live.d;auto *old_material=live.mat;
   live.d=r.data.d;live.mat=r.data.mat;r.data.d=old_density;r.data.mat=old_material;
   live.storage_version=world.storage_serial;live.geometry_digest_valid=false;
  }
  return true;
 }
};
static void invalidate_written_samples(const World&,const TerrainEditWrites&);
static bool cut_columns(CutPages &txn,V3 center,float radius,int shape,u8 material,V3 lo,V3 hi,bool count_removed,TerrainEditWrites *writes){
 auto &w=txn.world;
 for(int z=fl(lo.z);z<=fl(hi.z);z++)for(int x=fl(lo.x);x<=fl(hi.x);x++){
  float height=txn.heights.at(w,x,z);
  int source=-1,last_py=-1;u32 key=0;Page *replacement=nullptr;
  for(int y=fl(lo.y);y<=fl(hi.y);y++){
   V3 p={float(x),float(y),float(z)};
   float brush=shape==1?box_distance(p,center,radius):length(p-center)-radius;
   if(brush>SDF_BAND)continue;
   int py=y>>4;
   if(py!=last_py){
    last_py=py;key=page_key(x>>4,py,z>>4);source=w.pages_by_key.get(key);
    int at=txn.by_key.get(key);replacement=at<0?nullptr:&txn.replacements[at].data;
   }
   int j=(x&15)+16*((z&15)+16*(y&15));
   const Page *samples=replacement?replacement:(source<0?nullptr:&w.pages[source]);
   i16 old=samples?samples->d[j]:quant(w.base(p,height));
   i16 value=y<=3?old:imx(old,quant(-brush));
   if(x==0||x==WORLD||z==0||z==WORLD||y<=1||y>=255)value=imx(value,0);
   if(value==old)continue;
   if(!replacement){
    replacement=txn.write_page(key,source,x,y,z);
    if(!replacement)return false;
   }
   if(count_removed&&old<0&&value>=0){
    u8 id=replacement->mat[j];if(id==0&&float(y)>=height-2.f)id=10;
    if(id<16)++txn.removed[id];
   }
   replacement->d[j]=value;if(!w.has_geology())replacement->mat[j]=material;
   if(writes)writes->sample(x,y,z);
   ++txn.changed;
  }
 }
 return true;
}
#if defined(TERRAFOREST_TYPED_BRIDGE)
static bool cut_parallel_columns(CutPages &txn,V3 center,float radius,int shape,u8 material,V3 lo,V3 hi,bool count_removed){
 auto &world=txn.world;
 const int x0=fl(lo.x)&~15,z0=fl(lo.z)&~15;
 const int cols=((fl(hi.x)-x0)>>4)+1,rows=((fl(hi.z)-z0)>>4)+1;
 const int width=cols*16;
 // edit_height has a writer-owned memo. Pin immutable input once per X/Z
 // lattice point, including the complete footprint of every admitted page.
 std::vector<float> samples(size_t(width)*rows*16);
 for(int z=0;z<rows*16;++z)for(int x=0;x<width;++x)
  samples[x+width*z]=world.edit_height(x0+x,z0+z);
 struct Lane {
  CutPages pages;TerrainEditWrites writes;bool ok=false;
  explicit Lane(World &w):pages(w){}
 };
 struct Work {
  V3 center,lo,hi;float radius;int shape,cols,x0,z0;u8 material;bool removed,journal;
  std::vector<std::unique_ptr<Lane>> lanes;
 } work{center,lo,hi,radius,shape,cols,x0,z0,material,count_removed,world.edit_writes!=nullptr,{}};
 for(int i=0;i<cols*rows;++i){
  auto lane=std::make_unique<Lane>(world);
  lane->pages.heights={samples.data(),x0,z0,width};work.lanes.push_back(std::move(lane));
 }
 auto prepare=[](void *context,u32 index){
  auto &job=*static_cast<Work*>(context);auto &lane=*job.lanes[index];
  const int x=job.x0+16*int(index%job.cols),z=job.z0+16*int(index/job.cols);
  auto low=job.lo,high=job.hi;
  low.x=mx(x,low.x);low.z=mx(z,low.z);high.x=mn(x+15,high.x);high.z=mn(z+15,high.z);
  tr_oom=false;
  lane.ok=cut_columns(lane.pages,job.center,job.radius,job.shape,job.material,low,high,
                      job.removed,job.journal?&lane.writes:nullptr)&&!tr_oom;
 };
 world.build_control->parallel_edit(prepare,&work,cols*rows);
 for(const auto &lane:work.lanes){
  if(!lane->ok)return false;
  txn.added+=lane->pages.added;txn.changed+=lane->pages.changed;
  for(int i=0;i<16;++i)txn.removed[i]+=lane->pages.removed[i];
 }
 if(world.pages.n+txn.added>(world.page_access?MAX_AUTHORED_PAGES:MAX_PAGES))return false;
 for(auto &lane:work.lanes){
  auto &local=lane->pages.replacements;
  for(int i=0;i<local.n;++i){
   txn.replacements.push(local[i]);if(tr_oom)return false;
   local[i].data.d=nullptr;local[i].data.mat=nullptr;
  }
 }
 // Preserve serial first-write page order, including save and LRU identities.
 if(txn.replacements.n>1)std::sort(txn.replacements.p,txn.replacements.p+txn.replacements.n,
  [](const auto &a,const auto &b){return a.order<b.order;});
 if(auto *writes=world.edit_writes){
  const int begin=writes->records.n;
  for(const auto &lane:work.lanes){
   if(!lane->writes.complete){writes->complete=false;break;}
   for(int i=0;i<lane->writes.records.n;++i){
    const auto &r=lane->writes.records[i];writes->append(r.address,r.detail);
   }
  }
  if(writes->complete&&writes->records.n>begin+1)std::sort(writes->records.p+begin,writes->records.p+writes->records.n,
   [](const auto &a,const auto &b){
    auto ca=a.address&0x3fffffu,cb=b.address&0x3fffffu;
    return ca==cb?a.address<b.address:ca<cb;
   });
 }
 return true;
}
#endif
static bool stage_point_cut(World &w,V3 center,float radius,int shape,u8 material,V3 lo,V3 hi,int &changes,u32 *removed){
 CutPages txn(w);
 bool ok;
#if defined(TERRAFOREST_TYPED_BRIDGE)
 const int samples=(fl(hi.x)-fl(lo.x)+1)*(fl(hi.y)-fl(lo.y)+1)*(fl(hi.z)-fl(lo.z)+1);
 if(w.build_control&&w.build_control->parallel_edit&&samples>=131072)
  ok=cut_parallel_columns(txn,center,radius,shape,material,lo,hi,removed!=nullptr);
 else
#endif
  ok=cut_columns(txn,center,radius,shape,material,lo,hi,removed!=nullptr,w.edit_writes);
 if(!ok||!txn.commit())return false;
 changes=txn.changed;if(removed)copy_bytes(removed,txn.removed,sizeof(txn.removed));return true;
}
static bool contact_brush_center(World &world,V3 contact,V3 &center,float radius,bool &found){
 found=false;
 V3 low={mx(0,contact.x-3),mx(0,contact.y-3),mx(0,contact.z-3)};
 V3 high={mn(WORLD,contact.x+3),mn(255,contact.y+3),mn(WORLD,contact.z+3)};
 if(low.x>high.x||low.y>high.y||low.z>high.z)return true;
 EditPagePin pin(world,low,high);if(!world.prepare_pages(low,high))return false;
 V3 selected{};float nearest=1e9f;
 for(int sample_z=fl(contact.z)-1;sample_z<=fl(contact.z)+2;sample_z++)
 for(int sample_x=fl(contact.x)-1;sample_x<=fl(contact.x)+2;sample_x++)
 for(int sample_y=fl(contact.y)-1;sample_y<=fl(contact.y)+2;sample_y++){
  if(sample_x<=0||sample_x>=WORLD||sample_z<=0||sample_z>=WORLD||sample_y<=3||sample_y>=255)continue;
  V3 point={float(sample_x),float(sample_y),float(sample_z)},offset=point-contact,delta=point-center;
  float distance=dot(delta,delta);
  if(dot(offset,offset)>1.75f*1.75f||distance>=nearest||quant(world.sample(sample_x,sample_y,sample_z))>=0)continue;
  bool exposed=false;
  const int neighbours[6][3]={{1,0,0},{-1,0,0},{0,1,0},{0,-1,0},{0,0,1},{0,0,-1}};
  for(const auto &neighbour:neighbours)
   if(quant(world.sample(sample_x+neighbour[0],sample_y+neighbour[1],sample_z+neighbour[2]))>=0){exposed=true;break;}
  if(exposed){selected=point;nearest=distance;found=true;}
 }
 if(tr_oom)return false;
 if(found&&nearest>(radius-.125f)*(radius-.125f))center=center+(selected-center)*(1.f-(radius-.125f)/__builtin_sqrtf(nearest));
 return true;
}
static float road_bed_field(V3 p,V3 a,V3 b,float half_width,float depth,float shoulder=0,const float *curve=nullptr,int curve_count=0,int curve_index=0,float curve_offset=0,bool cut_shoulder=false,bool rectangular=false,bool level_caps=false,bool clearance_mask=false){
 V3 axis={b.x-a.x,0,b.z-a.z},offset={p.x-a.x,0,p.z-a.z};
 float along=dot(offset,axis)/dot(axis,axis);
 float t=clampf(along,0.f,1.f);
 V3 nearest={a.x+axis.x*t,0,a.z+axis.z*t};
 // Keep the grade plane through the rounded footprint caps. Clamping the
 // elevation flattened each cap, leaving ledges at joined sloping sections.
 float top=a.y+(b.y-a.y)*(level_caps?t:along);
 if(curve){
  float position=along+curve_index;int section=imx(0,imn(curve_count-1,fl(position)));float t=position-section;const float*c=curve+section*4;
  if(position<0)top=c[3]+c[2]*position;
  else if(position>curve_count)top=c[0]+c[1]+c[2]+c[3]+(3*c[0]+2*c[1]+c[2])*(position-curve_count);
  else top=((c[0]*t+c[1])*t+c[2])*t+c[3];
  top+=curve_offset;
 }
 float edge=length(V3{p.x-nearest.x,0,p.z-nearest.z})-half_width;
 if(rectangular){
  float span=length(axis),side=ab(offset.x*axis.z-offset.z*axis.x)/span;
  edge=mx(side-half_width,mx(-along*span,(along-1.f)*span));
  // A subtractive floor mask constrains the vertical field at every covered
  // lattice corner. Capping its air density by distance to a narrow side wall
  // moves the reconstructed zero surface upward through stair treads/slabs.
  // Outside the rectangle ordinary bounded CSG still supplies the transition.
  if(clearance_mask&&edge<=0)return mx(p.y-top,top-depth-p.y);
 }
 if(shoulder>0){
  float drop=depth*clampf(edge/shoulder,0.f,1.f);
  // Excavation rises away from the pad; fill falls away from it.
  if(cut_shoulder)return mx(edge-shoulder,mx(p.y-top,(top-depth-p.y+drop)/__builtin_sqrtf(1.f+(depth/shoulder)*(depth/shoulder))));
  return mx(edge-shoulder,mx((p.y-top+drop)/__builtin_sqrtf(1.f+(depth/shoulder)*(depth/shoulder)),top-depth-p.y));
 }
 return mx(edge,mx(p.y-top,top-depth-p.y));
}
// Generation stamps revisit one horizontal column at many Y levels. Preserve
// the original scalar field exactly while computing its road projection once.
struct RoadBedColumn {
 float top,edge,depth,shoulder,drop,scale;bool cut,mask;
 float sample(float y)const{
  if(mask&&edge<=0)return mx(y-top,top-depth-y);
  if(shoulder>0){
   if(cut)return mx(edge-shoulder,mx(y-top,(top-depth-y+drop)/scale));
   return mx(edge-shoulder,mx((y-top+drop)/scale,top-depth-y));
  }
  return mx(edge,mx(y-top,top-depth-y));
 }
};
static RoadBedColumn road_bed_column(float x,float z,V3 a,V3 b,float width,float depth,float shoulder,const float *curve,int curve_count,int curve_index,float curve_offset,bool cut,bool rectangular,bool level_caps,bool mask=false){
 V3 axis={b.x-a.x,0,b.z-a.z},offset={x-a.x,0,z-a.z};
 float along=dot(offset,axis)/dot(axis,axis),t=clampf(along,0.f,1.f);
 V3 nearest={a.x+axis.x*t,0,a.z+axis.z*t};
 float top=a.y+(b.y-a.y)*(level_caps?t:along);
 if(curve){
  float position=along+curve_index;int section=imx(0,imn(curve_count-1,fl(position)));float t=position-section;const float*c=curve+section*4;
  if(position<0)top=c[3]+c[2]*position;
  else if(position>curve_count)top=c[0]+c[1]+c[2]+c[3]+(3*c[0]+2*c[1]+c[2])*(position-curve_count);
  else top=((c[0]*t+c[1])*t+c[2])*t+c[3];
  top+=curve_offset;
 }
 float edge=length(V3{x-nearest.x,0,z-nearest.z})-width;
 if(rectangular){float span=length(axis),side=ab(offset.x*axis.z-offset.z*axis.x)/span;edge=mx(side-width,mx(-along*span,(along-1.f)*span));}
 float drop=shoulder>0?depth*clampf(edge/shoulder,0.f,1.f):0;
 float scale=shoulder>0?__builtin_sqrtf(1.f+(depth/shoulder)*(depth/shoulder)):1;
 return {top,edge,depth,shoulder,drop,scale,cut,mask};
}
// Stage only the surveyed road landing or site bed. Ordinary roads and
// player brushes keep their original inner loop. Commit/rollback, page pins,
// geometry invalidation and storage accounting below belong to World::edit.
struct EditSample {i32 page;u16 sample;i16 density;u8 flags;};
static bool stage_bank(World &w,V3 a,V3 b,float radius,float depth,float clearance,float shoulder,
                       bool verge,V3 lo,V3 hi,int page_limit,List<EditSample> &staged,List<u32> &new_keys,Map &planned) {
 const V3 axis={b.x-a.x,0,b.z-a.z};
 const float span=length(axis);
 if(!(span>=1&&span<=128&&a.y==b.y&&shoulder>0&&shoulder<=8&&clearance>0))return false;
 // Skip untouched halo before evaluating height. Keep z/x/y write order.
 int x0=fl(lo.x),x1=fl(hi.x),z0=fl(lo.z),z1=fl(hi.z);
 const int y0=fl(lo.y),y1=fl(hi.y);
 if(axis.z==0){x0=fl(mn(a.x,b.x)-shoulder);x1=fl(mx(a.x,b.x)+shoulder);}
 if(axis.x==0){z0=fl(mn(a.z,b.z)-shoulder);z1=fl(mx(a.z,b.z)+shoulder);}
 const int hint=imn(20000,(x1-x0+1)*(z1-z0+1)*int(depth+1));
 if(!staged.reserve(hint))return false;
 const RoadBedColumn bed{a.y,-SDF_BAND,depth,0,0,1,false,false};
 const RoadBedColumn air{a.y+clearance,-SDF_BAND,clearance,0,0,1,true,false};
 for(int z=z0;z<=z1;z++)for(int x=x0;x<=x1;x++){
  const float dx=float(x)-a.x,dz=float(z)-a.z;
  const float along=(dx*axis.x+dz*axis.z)/span;
  if(verge&&along>span)continue;
  const float end=mx(0,mx(-along,along-span));
  const float side=mx(0,ab(dx*axis.z-dz*axis.x)/span-radius);
  const float d2=side*side+end*end;
  if(d2>=shoulder*shoulder)continue;
  const float u=__builtin_sqrtf(d2)/shoulder;
  const float weight=1-u*u*(3-2*u);
  ++w.generation_road_columns_count;
  int lastpy=-1,idx=-1,reference=0;bool present=false,sampled=false;u32 key=0;float h=0;
  for(int y=y0;y<=y1;y++){
   const float brush=bed.sample(float(y)),cut=air.sample(float(y));
   if(brush>SDF_BAND&&cut>SDF_BAND)continue;
   const int py=y>>4;
   if(py!=lastpy){
    key=page_key(x>>4,py,z>>4);idx=w.pages_by_key.get(key);
    const int pending=idx<0?planned.get(key):-1;
    present=idx>=0||pending>=0;reference=idx>=0?idx:-1-pending;lastpy=py;
    if(idx<0&&!sampled){h=w.edit_height(x,z);sampled=true;}
   }
   const V3 p={float(x),float(y),float(z)};
   const int j=(x&15)+16*((z&15)+16*(y&15));
   float old=idx<0?w.base(p,h):float(w.pages[idx].d[j])/SDF_SCALE;
   if(idx<0&&present)old=float(quant(old))/SDF_SCALE;
   // Ease the signed field, including overlap with the approach, rather
   // than making the slope depend on the eight metres of headroom.
   float value=mx(mn(old,brush),-cut);
   if(weight<1)value=old+weight*(value-old);
   if(y<=3)value=old;
   if(y<=1||y>=255)value=mx(value,0.f);
   const i16 q=quant(value);
   // A graded site replaces the original height, so natural topsoil cannot
   // be inferred from that height after a cut or fill. Tag the same upper
   // two metres explicitly. The road landing and deeper fill stay stone.
   const bool soil=!verge&&float(y)>=a.y-2.f;
   const bool repaint=brush<=0&&q<=0&&y>3&&(!present||(idx<0?w.base_material(p,h):w.pages[idx].mat[j])!=(soil?10:1));
   if(q==quant(old)&&!repaint)continue;
   if(!present){
    if(w.pages.n+new_keys.n>=page_limit)return false;
    const int at=new_keys.push(key);planned.put(key,at);if(tr_oom)return false;
    present=true;reference=-1-at;
   }
   if(w.edit_writes)w.edit_writes->sample(x,y,z);
   // Use the ordinary transaction's material and stone-fill flags.
   staged.push({reference,u16(j),q,u8(brush<=0?(soil?1:8):0)});if(tr_oom)return false;
  }
 }
 return true;
}
bool World::edit(V3 a,V3 b,float radius,int shape,bool add,u8 material,V3&lo,V3&hi,int&changes,float depth,float clearance,float shoulder,u32 *removed_samples,const float *curve,int curve_count,int curve_index,bool paid_sample){
 // A verge has a hard end at the surveyed lip. Its other three sides
 // fade identically to a freestanding pad. Leave the road to its owner.
 const bool verge=shape==10;
 const bool blend_bank=shape==9||verge;
 if(blend_bank)shape=7;
 if(removed_samples)zero_bytes(removed_samples,16*sizeof(u32));
 changes=0;radius=clampf(radius,0.5f,64.f);
 lo={mx(0,mn(a.x,b.x)-radius-SDF_BAND-1),mx(0,mn(a.y,b.y)-radius-SDF_BAND-1),mx(0,mn(a.z,b.z)-radius-SDF_BAND-1)};
 hi={mn(WORLD,mx(a.x,b.x)+radius+SDF_BAND+1),mn(255,mx(a.y,b.y)+radius+SDF_BAND+1),mn(WORLD,mx(a.z,b.z)+radius+SDF_BAND+1)};
 if(shape==2||(shape>=5&&shape<=7)){float span=length(V3{b.x-a.x,0,b.z-a.z});float cap_rise=curve?.25f*(span+radius+shoulder):ab(b.y-a.y)*(radius+shoulder)/span;lo.y=mx(0,mn(a.y,b.y)-cap_rise-depth-SDF_BAND-1);hi.y=mn(255,mx(a.y,b.y)+cap_rise+clearance+SDF_BAND+1);}
 if((shape==2||(shape>=5&&shape<=7))&&shoulder>0){lo.x=mx(0,lo.x-shoulder);lo.z=mx(0,lo.z-shoulder);hi.x=mn(WORLD,hi.x+shoulder);hi.z=mn(WORLD,hi.z+shoulder);}
 if(lo.x>hi.x||lo.y>hi.y||lo.z>hi.z)return false;
 // Only a page with a staged write consumes an authored page slot. The
 // sampling halo can cross an untouched page even when all edits fit.
 const int page_limit=page_access?MAX_AUTHORED_PAGES:MAX_PAGES;
 EditPagePin pin(*this,lo,hi);if(!prepare_pages(lo,hi))return false;
 V3 arch_axis={b.x-a.x,0,b.z-a.z};float arch_inverse=shape==8?1.f/mx(dot(arch_axis,arch_axis),1e-8f):0;
 if(!add&&radius>=12.f&&(shape==0||shape==1)&&a.x==b.x&&a.y==b.y&&a.z==b.z&&!paid_sample){
  if(!stage_point_cut(*this,b,radius,shape,material,lo,hi,changes,removed_samples))return false;
 }else{
 // Stage references and values before changing authoritative pages. Virtual
 // page admission preserves the old first-touch quantization/repaint behavior.
 List<EditSample> staged;List<u32> new_keys;Map planned;
 auto discard=[&](){staged.release();new_keys.release();planned.release();};
 if(blend_bank){
  if(!add||material!=1||!stage_bank(*this,a,b,radius,depth,clearance,shoulder,verge,lo,hi,page_limit,staged,new_keys,planned)){
   discard();return false;
  }
  material=10; // Staged site topsoil. The BANK wire format remains unchanged.
 }else{
 int x0=fl(lo.x),x1=fl(hi.x),y0=fl(lo.y),y1=fl(hi.y),z0=fl(lo.z),z1=fl(hi.z);
 const bool point_sphere=edit_height_cache&&shape==0&&a.x==b.x&&a.y==b.y&&a.z==b.z;
 for(int z=z0;z<=z1;z++)for(int x=x0;x<=x1;x++){
  int lastpy=-1,idx=-1,reference=0;bool present=false;u32 key=0;
  float arch_floor=shape==8?a.y+(b.y-a.y)*clampf(dot(V3{float(x)-a.x,0,float(z)-a.z},arch_axis)*arch_inverse,0,1)-depth:0;
  const bool graded=shape==2||(shape>=5&&shape<=7),rectangular=shape==5||shape==7,level_caps=shape==6||shape==7;
  const bool fast_road=graded&&generation_road_columns;
  RoadBedColumn bed{},air{},paving{};
  if(graded){
   if(fast_road)++generation_road_columns_count;
   bed=road_bed_column(float(x),float(z),a,b,radius,depth,shoulder,curve,curve_count,curve_index,0,false,rectangular,level_caps);
   // Both the fill and air stamp have this same horizontal cutoff.
   // No sample can reach the density band, so skip height, paving and Y.
   if(bed.edge-bed.shoulder>SDF_BAND)continue;
  }
  if(fast_road){
   if(clearance>0)air=road_bed_column(float(x),float(z),a+V3{0,clearance,0},b+V3{0,clearance,0},radius,clearance,shoulder,curve,curve_count,curve_index,clearance,true,rectangular,level_caps,rectangular&&!add);
   if(material==4)paving=road_bed_column(float(x),float(z),a,b,radius,mn(depth,1.5f),0,curve,curve_count,curve_index,0,false,rectangular,level_caps);
  }
  const float h=edit_height(x,z);
  for(int y=y0;y<=y1;y++){
   V3 p={float(x),float(y),float(z)};float brush=fast_road?bed.sample(float(y)):graded?road_bed_field(p,a,b,radius,depth,shoulder,curve,curve_count,curve_index,0,false,rectangular,level_caps):(shape==1?box_distance(p,b,radius):(point_sphere?length(p-a)-radius:capsule(p,a,b,radius)));
   if(shape==8)brush=mx(brush,arch_floor-p.y);
   float cut=fast_road&&clearance>0?air.sample(float(y)):graded&&clearance>0?road_bed_field(p,a+V3{0,clearance,0},b+V3{0,clearance,0},radius,clearance,shoulder,curve,curve_count,curve_index,clearance,true,rectangular,level_caps,rectangular&&!add):SDF_BAND+1;
   if(brush>SDF_BAND&&cut>SDF_BAND)continue;
   int py=y>>4;if(py!=lastpy){key=page_key(x>>4,py,z>>4);idx=pages_by_key.get(key);int virtual_page=idx<0?planned.get(key):-1;present=idx>=0||virtual_page>=0;reference=idx>=0?idx:-1-virtual_page;lastpy=py;}
   int j=(x&15)+16*((z&15)+16*(y&15));float old=idx<0?base(p,h):float(pages[idx].d[j])/SDF_SCALE;if(idx<0&&present)old=float(quant(old))/SDF_SCALE;
   float value=graded&&!add?old:(add?mn(old,brush):mx(old,-brush));
   if(shape==4)value=old;
   if(graded&&clearance>0)value=mx(value,-cut);
   if(y<=3)value=old; // Preserve the bottom solid slab; excavation cannot open the world underside.
   // Bedrock and exterior remain outside the writable field.
   if(x==0||x==WORLD||z==0||z==WORLD||y<=1||y>=255)value=mx(value,0.f);
   i16 q=quant(value),previous=quant(old);
   // Paving an already graded solid surface is still a material edit. Keep
   // cut walls, air and protected bedrock outside this repaint operation.
   bool pavement=graded&&material==4;
   bool paved_surface=!pavement||(fast_road?paving.sample(float(y)):road_bed_field(p,a,b,radius,mn(depth,1.5f),0,curve,curve_count,curve_index,0,false,rectangular,level_caps))<=0;
   bool repaint=graded&&add&&paved_surface&&brush<=0&&q<=0&&y>3&&(!present||(idx<0?base_material(p,h):pages[idx].mat[j])!=material);
   if(shape==4){
    if(brush>0||q>=0||y<=3)continue;
    repaint=(idx<0?base_material(p,h):pages[idx].mat[j])!=material;
   }
   if(paid_sample&&previous<0)continue; // Never repaint or deepen existing solid resources.
   if(q==previous&&!repaint)continue;
   if(!present){
    if(pages.n+new_keys.n>=page_limit){discard();return false;}
    int at=new_keys.push(key);planned.put(key,at);if(tr_oom){discard();return false;}
    present=true;reference=-1-at;
   }
   u8 flags=((add||!has_geology())&&!(graded&&clearance>0&&brush>0))?1:0;
   if(pavement&&!paved_surface){flags&=~1;if(previous>=0&&q<0)flags|=8;}
   if(removed_samples&&!add&&shape<2&&previous<0&&q>=0){flags|=2;if(float(y)>=h-2.f)flags|=4;}
   if(edit_writes)edit_writes->sample(x,y,z);
   staged.push({reference,u16(j),q,flags});if(tr_oom){discard();return false;}
  }
 }
 }
 int original_pages=pages.n;
 if(new_keys.n){
  if(!pages.reserve(original_pages+new_keys.n)){discard();return false;}
  int capacity=pages_by_key.cap?pages_by_key.cap:64;
  while((pages_by_key.n+new_keys.n+1)*10>=capacity*7)capacity*=2;
  if(capacity!=pages_by_key.cap||(pages_by_key.used+new_keys.n+1)*10>=capacity*7)pages_by_key.rehash(capacity);
  if(tr_oom){discard();return false;}
  bool allocated=true;
  for(int i=0;i<new_keys.n;i++){
   int x,y,z;decode_page(new_keys[i],x,y,z);
   if(!ensure(x,y,z)||tr_oom||pages.n!=original_pages+i+1){allocated=false;break;}
   if(edit_writes)edit_writes->append(TerrainEditWrites::address(x*16,y*16,z*16),TerrainEditWrites::PAGE_ADMITTED);
  }
  if(!allocated){
   for(int i=pages.n-1;i>=original_pages;i--){auto &page=pages[i];int x,y,z;decode_page(page.key,x,y,z);pages_by_key.erase(page.key);edit_columns[x+NP*z]&=~(1u<<y);if(page_access)page_access->removed(*this,i);tr_free(page.d);tr_free(page.mat);}
   pages.n=original_pages;discard();return false;
  }
 }
 // No fallible allocation remains in the authoritative commit below.
 if(staged.n)++storage_serial;
 for(int i=0;i<staged.n;i++){
  auto sample=staged[i];int id=sample.page<0?original_pages-1-sample.page:sample.page;auto &page=pages[id];
  if(sample.flags&2){u8 source=page.mat[sample.sample];if(source==0&&(sample.flags&4))source=10;if(source<16)removed_samples[source]++;}
  page.d[sample.sample]=sample.density;if(sample.flags&1)page.mat[sample.sample]=material;else if(sample.flags&8)page.mat[sample.sample]=1;page.geometry_digest_valid=false;page.storage_version=storage_serial;
 }
 changes=staged.n;discard();
 }
 // Construction is a separate exact grid. Smooth excavation removes whole intersected cubes,
 // rather than silently rounding them into the smooth density lattice.
 if(!add)for(int cz=fl(lo.z)/32;cz<=fl(hi.z)/32;cz++)for(int cx=fl(lo.x)/32;cx<=fl(hi.x)/32;cx++){
  auto&column=block_columns[cx+64*cz];int j=0;while(j<column.n){u32 key=column[j];int x,y,z;decode_block(key,x,y,z);V3 p={x+.5f,y+.5f,z+.5f};float d=shape==1?box_distance(p,b,radius):capsule(p,a,b,radius);if(shape==8)d=mx(d,a.y+(b.y-a.y)*clampf(dot(p-a,arch_axis)*arch_inverse,0,1)-depth-p.y);if(d<=0){if(edit_writes)edit_writes->append(key-1,TerrainEditWrites::BLOCK);blocks.erase(key);column[j]=column[column.n-1];column.n--;changes++;}else j++;}
 }
 if(changes){
  if(edit_writes&&edit_writes->complete)invalidate_written_samples(*this,*edit_writes);
  else invalidate_geometry_cache(*this,lo,hi);
  revision++;edits++;changed_samples+=changes;lighting_revision=-1;
 }
 return true;
}
// Stage all changed samples before publishing a material edit. Failure leaves
// density and revision unchanged; newly allocated empty pages are rolled back.
bool World::material_box(const World&solid,V3 minimum,V3 maximum,bool add,V3&lo,V3&hi,int&changes){
 changes=0;
 if(generator_id!=MATERIAL_FIELD_GENERATOR_ID||&solid==this)return false;
 V3 center=(minimum+maximum)*.5f,half=(maximum-minimum)*.5f;
 if(!__builtin_isfinite(minimum.x)||!__builtin_isfinite(minimum.y)||!__builtin_isfinite(minimum.z)||
    !__builtin_isfinite(maximum.x)||!__builtin_isfinite(maximum.y)||!__builtin_isfinite(maximum.z)||
    half.x<=0||half.y<=0||half.z<=0||half.x>16||half.y>16||half.z>16)return false;
 lo={mx(0,minimum.x-SDF_BAND),mx(1,minimum.y-SDF_BAND),mx(0,minimum.z-SDF_BAND)};
 hi={mn(WORLD,maximum.x+SDF_BAND),mn(255,maximum.y+SDF_BAND),mn(WORLD,maximum.z+SDF_BAND)};
 if(lo.x>hi.x||lo.y>hi.y||lo.z>hi.z)return false;
 struct Change{int x,y,z;i16 value;};List<Change> staged;
 for(int z=fl(lo.z);z<=fl(hi.z);z++)for(int x=fl(lo.x);x<=fl(hi.x);x++)for(int y=fl(lo.y);y<=fl(hi.y);y++){
  V3 q={ab(x-center.x)-half.x,ab(y-center.y)-half.y,ab(z-center.z)-half.z};
  float brush=length({mx(q.x,0),mx(q.y,0),mx(q.z,0)})+mn(mx(q.x,mx(q.y,q.z)),0);
  float old=sample(x,y,z),value=add?mn(old,brush):mx(old,-brush);
  // No independent floor reconstruction or water-specific contact mesh.
  value=mx(value,-solid.sample(x,y,z));
  if(x==0||x==WORLD||z==0||z==WORLD||y==1||y==255)value=mx(value,0.f);
  i16 encoded=quant(value);if(encoded!=quant(old))staged.push({x,y,z,encoded});
 }
 if(tr_oom){staged.release();return false;}
 if(!staged.n){staged.release();return true;}
 int original_pages=pages.n,needed=0;
 for(int py=fl(lo.y)>>4;py<=(fl(hi.y)>>4);py++)for(int pz=fl(lo.z)>>4;pz<=(fl(hi.z)>>4);pz++)for(int px=fl(lo.x)>>4;px<=(fl(hi.x)>>4);px++)if(pages_by_key.get(page_key(px,py,pz))<0)needed++;
 EditPagePin pin(*this,lo,hi);if(!prepare_pages(lo,hi)){staged.release();return false;}
 if(original_pages+needed>(page_access?MAX_AUTHORED_PAGES:MAX_PAGES)||!pages.reserve(original_pages+needed)){staged.release();return false;}
 int map_capacity=pages_by_key.cap?pages_by_key.cap:64;
 while((pages_by_key.used+needed+1)*10>=map_capacity*7)map_capacity*=2;
 if(map_capacity!=pages_by_key.cap)pages_by_key.rehash(map_capacity);
 if(tr_oom){staged.release();return false;}
 bool allocated=true;
 for(int i=0;i<staged.n;i++){auto c=staged[i];if(!ensure(c.x>>4,c.y>>4,c.z>>4)||tr_oom){allocated=false;break;}}
 if(!allocated){
  // Capacity may have been exhausted without setting the allocator flag.
  for(int i=pages.n-1;i>=original_pages;i--){auto&p=pages[i];int x,y,z;decode_page(p.key,x,y,z);pages_by_key.erase(p.key);edit_columns[x+NP*z]&=~(1u<<y);if(page_access)page_access->removed(*this,i);tr_free(p.d);tr_free(p.mat);}
  pages.n=original_pages;staged.release();return false;
 }
 ++storage_serial;
 for(int i=0;i<staged.n;i++){
  auto c=staged[i];int page=pages_by_key.get(page_key(c.x>>4,c.y>>4,c.z>>4));
  auto&p=pages[page];int at=(c.x&15)+16*((c.z&15)+16*(c.y&15));p.d[at]=c.value;p.mat[at]=0;p.geometry_digest_valid=false;p.storage_version=storage_serial;
 }
 changes=staged.n;staged.release();
 if(changes){invalidate_geometry_cache(*this,lo,hi);revision++;edits++;changed_samples+=changes;lighting_revision=-1;}
 return true;
}
static u32 checksum(const u8*p,int n){u32 h=2166136261u;for(int i=0;i<n;i++){h^=p[i];h*=16777619u;}return h;}
void World::serialize(Bytes&out,bool fast_checksum)const{
 // The complete size is known. Reserve once instead of repeatedly copying the
 // growing history buffer while appending sparse pages.
 i64 required=i64(out.n)+36+i64(pages.n)*(4+PAGE_SAMPLES*3)+i64(blocks.n)*8;
 if(required>0x7fffffff||!out.reserve(int(required))){tr_oom=true;return;}
 int start=out.n;
 out.u(SAVE_MAGIC);out.u(fast_checksum?3:2);out.u(seed);out.u(pages.n);out.u(blocks.n);out.u(revision);out.u(edits);out.u(generator_id);
 for(int i=0;i<pages.n;i++){const Page*p=resident_page(i);if(!p)return;out.u(p->key);out.raw(p->d,PAGE_SAMPLES*2);out.raw(p->mat,PAGE_SAMPLES);}
 for(int i=0;i<blocks.cap;i++)if(blocks.p[i].key&&blocks.p[i].key!=0xffffffffu){out.u(blocks.p[i].key);out.u(blocks.p[i].value);}
 out.u(fast_checksum?terrain_checksum::checksum(out.p+start,out.n-start):checksum(out.p+start,out.n-start));
}
bool World::deserialize(const u8*data,int n){
 if(n<32)return false;u32 actual,format_hint;copy_bytes(&actual,data+n-4,4);copy_bytes(&format_hint,data+4,4);if(actual!=(format_hint==3?terrain_checksum::checksum(data,n-4):checksum(data,n-4)))return false;
 Reader r{data,n-4};if(r.u()!=SAVE_MAGIC)return false;u32 format=r.u();if(format!=1&&format!=2&&format!=3)return false;
 int s=int(r.u()),pc=int(r.u()),bc=int(r.u()),rev=int(r.u()),ed=int(r.u());
 u32 generator=format==1?1:r.u();
 if(!r.good||generator<1||generator>MAX_GENERATOR_ID)return false;
 if(pc<0||pc>MAX_PAGES||bc<0||bc>2000000||i64(pc)*(4+PAGE_SAMPLES*3)+i64(bc)*8+(format==1?28:32)!=n-4)return false;
 World t;t.build_control=build_control;t.init(s,generator);t.revision=rev;t.edits=ed;t.surface_style=surface_style;
 for(int i=0;i<pc;i++){
  u32 k=r.u();int px,py,pz;decode_page(k,px,py,pz);if(!k||k>u32(NP*NP*17)||px<0||pz<0||py<0||px>=NP||pz>=NP||py>16||t.pages_by_key.get(k)>=0){t.release();return false;}
  Page p;p.key=k;p.d=(i16*)tr_alloc(PAGE_SAMPLES*2);p.mat=(u8*)tr_alloc(PAGE_SAMPLES);if(!p.d||!p.mat){if(p.d)tr_free(p.d);if(p.mat)tr_free(p.mat);t.release();return false;}
  copy_bytes(p.d,data+r.at,PAGE_SAMPLES*2);r.at+=PAGE_SAMPLES*2;copy_bytes(p.mat,data+r.at,PAGE_SAMPLES);r.at+=PAGE_SAMPLES;
  int id=t.pages.push(p);t.pages_by_key.put(k,id);t.edit_columns[px+NP*pz]|=1u<<py;
 }
 for(int i=0;i<bc;i++){u32 k=r.u(),v=r.u();int x,y,z;decode_block(k,x,y,z);if(!k||x>=WORLD||z>=WORLD||y<1||y>=255||v<1||v>3||t.blocks.get(k)>=0){t.release();return false;}t.set_block(k,v);}
 if(!r.good){t.release();return false;}release();*this=t;return true;
}

static u32 cell_key(int x,int y,int z,int n){return u32((x+1)+(n+1)*((z+1)+(n+1)*y))+1;}
static void quad(Mesh&m,u32 a,u32 b,u32 c,u32 d,bool reverse){
 terraforest::surface_quad(a,b,c,d,reverse,
  [&](int id){return m.v[id].p;},
  [&](int x,int y,int z){m.i.push(x);m.i.push(y);m.i.push(z);});
}
// One temporary array serves triangle deduplication and vertex intersections.
// Each use gets a fresh stamp; no topology decision survives a collapse.
static u32 next_link_stamp(u32*marks,int count,u32&stamp){
 if(++stamp==0){zero_bytes(marks,size_t(count)*sizeof(u32));++stamp;}
 return stamp;
}
static void prune(List<int>&adj,const Mesh&m,int v,u32*marks,int mark_count,u32&stamp){
 u32 current=next_link_stamp(marks,mark_count,stamp);int n=0;
 for(int j=0;j<adj.n;j++){
  int t=adj[j],at=t*3;
  if(m.i[at]!=0xffffffffu&&(m.i[at]==u32(v)||m.i[at+1]==u32(v)||m.i[at+2]==u32(v))&&marks[t]!=current){marks[t]=current;adj[n++]=t;}
 }
 adj.n=n;
}
static bool try_collapse(Mesh&m,int u,int v,List<int>*adj,float*weight,u8*alive,u32*link_marks,int mark_count,u32&link_stamp){
 if(u==v||!alive[u]||!alive[v])return false;
 prune(adj[u],m,u,link_marks,mark_count,link_stamp);prune(adj[v],m,v,link_marks,mark_count,link_stamp);
 if(adj[u].n>70||adj[v].n>70||adj[u].n<3||adj[v].n<3)return false;
 // The pruned stars have at most 70 triangles, hence fewer than the old
 // 160-neighbor limit. Count the same distinct intersection in linear time.
 // Clear a matching mark after counting it, so duplicate edges count once.
 // This scratch state never caches a decision across topology changes.
 next_link_stamp(link_marks,mark_count,link_stamp);
 for(int j=0;j<adj[u].n;j++)for(int k=0;k<3;k++){u32 n=m.i[adj[u][j]*3+k];if(n!=u32(u))link_marks[n]=link_stamp;}
 int common=0;
 for(int j=0;j<adj[v].n;j++)for(int k=0;k<3;k++){u32 n=m.i[adj[v][j]*3+k];if(n!=u32(v)&&link_marks[n]==link_stamp){++common;link_marks[n]=0;}}
 if(common!=2)return false; // Interior manifold link condition; borders are never candidates.
 float w=weight[u]+weight[v];V3 target=(m.v[u].p*weight[u]+m.v[v].p*weight[v])/w;
 for(int side=0;side<2;side++){const List<int>&a=adj[side?v:u];for(int j=0;j<a.n;j++){
  int t=a[j]*3;u32 i0=m.i[t],i1=m.i[t+1],i2=m.i[t+2];bool hasu=i0==u32(u)||i1==u32(u)||i2==u32(u),hasv=i0==u32(v)||i1==u32(v)||i2==u32(v);if(hasu&&hasv)continue;
  V3 p0=m.v[i0].p,p1=m.v[i1].p,p2=m.v[i2].p,old=cross(p1-p0,p2-p0);
  if(i0==u32(u)||i0==u32(v))p0=target;if(i1==u32(u)||i1==u32(v))p1=target;if(i2==u32(u)||i2==u32(v))p2=target;
  V3 after=cross(p1-p0,p2-p0);float aa=dot(old,old),bb=dot(after,after),dd=dot(old,after);
  if(bb<1e-12f||dd<=0||dd*dd<0.3f*aa*bb)return false;
 }}
 m.v[u].p=target;m.v[u].n=normal(m.v[u].n*weight[u]+m.v[v].n*weight[v]);m.v[u].blend=(m.v[u].blend*weight[u]+m.v[v].blend*weight[v])/w;weight[u]=w;alive[v]=0;
 for(int j=0;j<adj[v].n;j++){
  int t=adj[v][j]*3;bool hasu=m.i[t]==u32(u)||m.i[t+1]==u32(u)||m.i[t+2]==u32(u);
  if(hasu){m.i[t]=m.i[t+1]=m.i[t+2]=0xffffffffu;continue;}
  for(int k=0;k<3;k++)if(m.i[t+k]==u32(v))m.i[t+k]=u;adj[u].push(t/3);
 }
 adj[v].clear();return true;
}
static void simplify(const World&w,Mesh&m,int ox,int oz,int size,int step,u32 epoch,bool shared_regions=false){
 if(step<=1||m.i.n<300)return;
 int nv=m.v.n,mark_count=imx(nv,m.i.n/3);
 auto adj=(List<int>*)tr_alloc(size_t(nv)*sizeof(List<int>));auto alive=(u8*)tr_alloc(nv);
 auto weight=(float*)tr_alloc(size_t(nv)*4);auto group=(u32*)tr_alloc(size_t(nv)*4);
 auto link_marks=(u32*)tr_alloc(size_t(mark_count)*sizeof(u32));u32 link_stamp=0;
 if(!adj||!alive||!weight||!group||!link_marks){if(adj)tr_free(adj);if(alive)tr_free(alive);if(weight)tr_free(weight);if(group)tr_free(group);if(link_marks)tr_free(link_marks);return;}
 zero_bytes(adj,size_t(nv)*sizeof(List<int>));
 zero_bytes(link_marks,size_t(mark_count)*sizeof(u32));
 for(int i=0;i<nv;i++){
  alive[i]=1;weight[i]=1;const Vertex&v=m.v[i];int x=v.cx-ox,z=v.cz-oz;
  // All patch-border representatives stay EXACTLY at their original world positions.
   bool pin=x<=0||z<=0||x>=size-2||z>=size-2;
   if(shared_regions){
    // Every potential 16m horizontal / 32m vertical ownership boundary keeps
    // the original representatives, independent of parent LOD and owner size.
    int bx=v.cx&15,bz=v.cz&15,by=v.cy&31;
    pin=pin||bx==0||bx>=14||bz==0||bz>=14||by==0||by>=30;
   }
  // Editing/caves are NOT a heightfield LOD. Protect their actual vertices at
  // every distance. This also prevents the old unconstrained collapse from
  // shrinking a tunnel mouth or changing an excavation into a different shape.
  bool edited=false;
  int px=v.cx>>4,pz=v.cz>>4;
  // A changed cell below ground must not lock its entire XZ column.
  // Inspect the 3D reconstruction support, not any historical page in a column.
  bool candidate=false;
  int py=imx(0,imn(16,v.cy>>4));u32 ymask=(1u<<py)|(py>0?(1u<<(py-1)):0u)|(py<16?(1u<<(py+1)):0u);
  for(int zz=imx(0,pz-1);zz<=imn(NP-1,pz+1)&&!candidate;zz++)
   for(int xx=imx(0,px-1);xx<=imn(NP-1,px+1);xx++)
    if(w.edit_columns[xx+NP*zz]&ymask){candidate=true;break;}
  // One neighboring 16m page in XYZ protects the complete field support,
  // including currently unchanged rim triangles. Unlike the old XZ-only test,
  // a deep edit cannot pin an unrelated mountain surface hundreds of metres up.
  edited=candidate;
  pin=pin||edited||v.n.y<.65f||v.p.y<w.height(v.p.x,v.p.z)-.6f;
  group[i]=pin?0xffffffffu:u32(x/step+(size/step+1)*(z/step+(size/step+1)*(v.cy/step)))+1;
 }
 for(int t=0;t<m.i.n/3;t++)for(int k=0;k<3;k++)adj[m.i[t*3+k]].push(t);
 for(int pass=0;pass<9;pass++){
  if(cancelled(w,epoch))break;
  int changed=0;for(int t=0;t<m.i.n;t+=3){if((t&255)==0&&cancelled(w,epoch))break;if(m.i[t]==0xffffffffu)continue;for(int k=0;k<3;k++){
   int a=m.i[t+k],b=m.i[t+(k+1)%3];if(a<0||b<0)break;
   if(group[a]==0xffffffffu||group[a]!=group[b]||ab(m.v[a].material-m.v[b].material)>.1f||dot(m.v[a].n,m.v[b].n)<.35f)continue;
   if(try_collapse(m,a,b,adj,weight,alive,link_marks,mark_count,link_stamp)){changed++;break;}
  }}if(changed==0)break;
 }
 List<u32> remap;remap.resize(nv);List<Vertex> vertices;
 for(int i=0;i<nv;i++)if(alive[i]){remap[i]=vertices.n;vertices.push(m.v[i]);}
 int at=0;for(int t=0;t<m.i.n;t+=3)if(m.i[t]!=0xffffffffu){m.i[at++]=remap[m.i[t]];m.i[at++]=remap[m.i[t+1]];m.i[at++]=remap[m.i[t+2]];}
 m.i.n=at;m.v.release();m.v=vertices;
 for(int i=0;i<nv;i++)adj[i].release();tr_free(adj);tr_free(alive);tr_free(weight);tr_free(group);tr_free(link_marks);remap.release();
}
struct Face {int axis,side,plane,u,v,mat;};
static bool face_less(const Face&a,const Face&b){if(a.axis!=b.axis)return a.axis<b.axis;if(a.side!=b.side)return a.side<b.side;if(a.plane!=b.plane)return a.plane<b.plane;if(a.v!=b.v)return a.v<b.v;return a.u<b.u;}
static void sort_faces(Face*p,int lo,int hi){while(lo<hi){Face pivot=p[(lo+hi)/2];int i=lo,j=hi;while(i<=j){while(face_less(p[i],pivot))i++;while(face_less(pivot,p[j]))j--;if(i<=j){Face tmp=p[i];p[i++]=p[j];p[j--]=tmp;}}if(j-lo<hi-i){if(lo<j)sort_faces(p,lo,j);lo=i;}else{if(i<hi)sort_faces(p,i,hi);hi=j;}}}
static void block_quad(Mesh&m,int axis,int side,float plane,float u,float v,float w,float h,int mat){
 V3 p[4];V3 n{};if(axis==0){p[0]={plane,v,u};p[1]={plane,v+h,u};p[2]={plane,v+h,u+w};p[3]={plane,v,u+w};n={float(side),0,0};}
 else if(axis==1){p[0]={u,plane,v};p[1]={u,plane,v+h};p[2]={u+w,plane,v+h};p[3]={u+w,plane,v};n={0,float(side),0};}
 else {p[0]={u,v,plane};p[1]={u+w,v,plane};p[2]={u+w,v+h,plane};p[3]={u,v+h,plane};n={0,0,float(side)};}
 u32 b=m.v.n;for(int i=0;i<4;i++){Vertex q;q.p=p[i];q.n=n;q.material=float(mat+4);m.v.push(q);}quad(m,b,b+1,b+2,b+3,side<0);
}
void add_blocks(const World&w,int ox,int oz,int size,Mesh&m,int y_begin,int y_end){
 List<Face> faces;static const int dx[6]={-1,1,0,0,0,0},dy[6]={0,0,-1,1,0,0},dz[6]={0,0,0,0,-1,1};
 for(int cz=oz/32;cz<imn(64,(oz+size+31)/32);cz++)for(int cx=ox/32;cx<imn(64,(ox+size+31)/32);cx++){
  const auto&column=w.block_columns[cx+64*cz];for(int i=0;i<column.n;i++){
  u32 key=column[i];int x,y,z;decode_block(key,x,y,z);if(x<ox||x>=ox+size||z<oz||z>=oz+size||y<y_begin||y>=y_end)continue;int material=w.blocks.get(key);
  for(int d=0;d<6;d++){
   int xx=x+dx[d],yy=y+dy[d],zz=z+dz[d];if(xx>=0&&xx<WORLD&&zz>=0&&zz<WORLD&&yy>=0&&yy<256&&w.blocks.get(block_key(xx,yy,zz))>=0)continue;
   int a=d/2,s=d%2?1:-1;Face f;f.axis=a;f.side=s;f.mat=material;
   f.plane=(a==0?x:(a==1?y:z))+(s>0);f.u=a==0?z:x;f.v=a==1?z:y;faces.push(f);
  }
 }}
 if(faces.n==0){faces.release();return;}sort_faces(faces.p,0,faces.n-1);
 for(int at=0;at<faces.n;){
  int end=at+1;while(end<faces.n&&faces[end].axis==faces[at].axis&&faces[end].side==faces[at].side&&faces[end].plane==faces[at].plane)end++;
  int u0=faces[at].u,u1=u0,v0=faces[at].v,v1=v0;for(int j=at;j<end;j++){u0=imn(u0,faces[j].u);u1=imx(u1,faces[j].u);v0=imn(v0,faces[j].v);v1=imx(v1,faces[j].v);}int width=u1-u0+1,height=v1-v0+1;
  List<u8> mask;mask.resize(width*height);for(int j=at;j<end;j++)mask[(faces[j].u-u0)+width*(faces[j].v-v0)]=u8(faces[j].mat);
  for(int v=0;v<height;v++)for(int u=0;u<width;u++){
   u8 mat=mask[u+width*v];if(!mat)continue;int rw=1;while(u+rw<width&&(u0+u+rw)/32==(u0+u)/32&&mask[u+rw+width*v]==mat)rw++;int rh=1;bool good=true;while(v+rh<height&&(v0+v+rh)/32==(v0+v)/32&&good){for(int k=0;k<rw;k++)if(mask[u+k+width*(v+rh)]!=mat){good=false;break;}if(good)rh++;}
   block_quad(m,faces[at].axis,faces[at].side,float(faces[at].plane),float(u0+u),float(v0+v),float(rw),float(rh),mat);
   for(int yy=0;yy<rh;yy++)for(int xx=0;xx<rw;xx++)mask[u+xx+width*(v+yy)]=0;
  }mask.release();at=end;
 }faces.release();
}
static void mark_y(u32*bits,int lo,int hi){lo=imx(0,lo);hi=imn(255,hi);for(int y=lo;y<=hi;y++)bits[y>>5]|=1u<<(y&31);}
struct CachedSample {i16 value;u8 material,valid;};
// A resident cut uses the ordinary lattice reconstruction. Restrict the
// excavation to an interior prism until the rest of the revision is ready.
struct LocalCut {
 V3 center;
 float radius;
 int shape,x0,z0,x1,z1;
 float density(int x,int y,int z,float previous)const{
  int edge=imn(imn(x-x0,x1-x),imn(z-z0,z1-z));
  if(edge<=2||y<=3||y>=255)return previous;
  V3 p={float(x),float(y),float(z)};
  float distance=shape==1?box_distance(p,center,radius):length(p-center)-radius;
  float interior=mn(float(edge-4),8.f-mx(ab(float(x)-center.x),ab(float(z)-center.z)));
  return float(quant(mx(previous,mn(-distance,interior))))/SDF_SCALE;
 }
};
// For four resident, authored sample columns a mixed sign is necessary for
// a cell to own a surface vertex. Cull only provably uniform cells. The last
// row of each slab reads another page and stays on the ordinary sampler.
static u16 column_signs(const World&w,int page,int col){
 auto &index=w.contact_signs[page];
 const u32 bit=1u<<(col&31);
 if(!(index.valid[col>>5]&bit)){
  u16 signs=0;const i16 *values=w.pages[page].d+col;
  for(int y=0;y<16;++y)signs|=u16(values[256*y]<0)<<y;
  index.columns[col]=signs;index.valid[col>>5]|=bit;
 }
 return index.columns[col];
}
static void mask_uniform_cells(const World&w,int gx,int gz,u32 pages,u32 (&rows)[8]){
 if(w.contact_signs.n!=w.pages.n){w.contact_signs.resize(w.pages.n);if(tr_oom)return;}
 while(pages){
  const int py=__builtin_ctz(pages);pages&=pages-1;
  if(py>=16)continue;
  int shift=(py&1)*16;
  u32 candidates=(rows[py/2]>>shift)&0x7fff;
  if(__builtin_popcount(candidates)<4)continue;
  u32 any=0,all=0xffff;
  for(int i=0;i<4;i++){
   int x=gx+(i&1),z=gz+(i>>1);
   if(x<0||z<0||x>WORLD||z>WORLD){all=0;any=0xffff;break;}
   int page=w.pages_by_key.get(page_key(x>>4,py,z>>4));
   if(page<0){all=0;any=0xffff;break;}
   u32 signs=column_signs(w,page,(x&15)+16*(z&15));all&=signs;any|=signs;
  }
  const u32 crossing=(any|(any>>1))&~(all&(all>>1));
  rows[py/2]&=~((candidates&~crossing)<<shift);
 }
}
static bool extract_vertices(const World&w,int ox,int oz,int size,Mesh&m,u32 epoch,int y_begin=0,int y_end=WORLD_Y,const float*cached_heights=nullptr,const LocalCut*cut=nullptr,const int*dirty_xz=nullptr){
 // Repeated wall/floor stencils have exactly one connected component. Its
 // local position and normal depend only on the eight densities and refine
 // flag. Never reuse world positions, material ids, or face ownership.
 struct CellShape {float samples[8];terraforest::DensitySurfaceVertex vertex;unsigned component=0;bool refine;};
 CellShape shapes[64];
 struct ComputeBatch {List<DensityComputeCell> cells;List<DensityComputeResult> results;~ComputeBatch(){cells.release();results.release();}} compute;
 // The repair region is expressed in world cells. Sample its positive halo
 // once and preserve the full owner stride for caller-supplied height tables.
 const int x0=dirty_xz?imx(-1,dirty_xz[0]-ox):-1;
 const int z0=dirty_xz?imx(-1,dirty_xz[1]-oz):-1;
 const int x1=dirty_xz?imn(size-1,dirty_xz[2]-ox):size-1;
 const int z1=dirty_xz?imn(size-1,dirty_xz[3]-oz):size-1;
 if(x0>x1||z0>z1)return !cancelled(w,epoch);
 const int width=x1-x0+2,rows=z1-z0+2;
 const int sample_y0=imx(0,y_begin-1),sample_y1=imn(WORLD_Y,y_end);
 if(sample_y0>sample_y1)return !cancelled(w,epoch);
 List<float> heights;
 if(!cached_heights){
  heights.resize(width*rows);
  if(!heights.p)return false;
  for(int z=z0;z<=z1+1;z++){
   if(cancelled(w,epoch)){heights.release();return false;}
   for(int x=x0;x<=x1+1;x++)heights[(x-x0)+width*(z-z0)]=w.height(float(ox+x),float(oz+z));
  }
 }
 const int height_stride=cached_heights?size+2:width;
 const float*height_values=cached_heights?cached_heights:heights.p;
 const int plane_size=width*(sample_y1-sample_y0+1);
 List<CachedSample> cache;cache.resize(plane_size*2);
 if(!cache.p){heights.release();return false;}
 for(int z=z0;z<=z1;z++){
  if(cancelled(w,epoch))break;
  zero_bytes(cache.p+((z+1)&1)*plane_size,size_t(plane_size)*sizeof(CachedSample));
  for(int x=x0;x<=x1;x++){
  int gx=ox+x,gz=oz+z;
  if(gx<-1||gx>WORLD||gz<-1||gz>WORLD)continue;
  const int hc=cached_heights?(x+1)+height_stride*(z+1):(x-x0)+height_stride*(z-z0);
  float h[4]={height_values[hc],height_values[hc+1],height_values[hc+height_stride],height_values[hc+height_stride+1]};
  float low=mn(mn(h[0],h[1]),mn(h[2],h[3]))-2,high=mx(mx(h[0],h[1]),mx(h[2],h[3]))+1;
  u32 ybits[8]={};mark_y(ybits,fl(low),fl(high)+1);
  if(cut&&ab(gx+.5f-cut->center.x)<=10.f&&ab(gz+.5f-cut->center.z)<=10.f){
   // Only cells with a writable corner can gain a crossing. The
   // sealed world underside is outside the brush reconstruction domain.
   int bottom=imx(3,fl(cut->center.y-cut->radius)-2),top=fl(cut->center.y+cut->radius)+2;
   mark_y(ybits,bottom,top);low=mn(low,float(bottom));high=mx(high,float(top));
  }
  bool side=gx<1||gz<1||gx>=WORLD-1||gz>=WORLD-1;if(side){low=0;mark_y(ybits,0,fl(high)+1);}
  const bool indexed=w.indexed_caves==w.caves.n&&gx>=0&&gz>=0&&gx<WORLD&&gz<WORLD;
  u64 caves=indexed?w.cave_columns[(gx>>6)+32*(gz>>6)]:0;
  for(int j=0;indexed?caves!=0:j<w.caves.n;++j){
   if(indexed){j=__builtin_ctzll(caves);caves&=caves-1;}
   const Cave &c=w.caves[j];
   if(gx+1<mn(c.a.x,c.b.x)-c.r-2||gx>mx(c.a.x,c.b.x)+c.r+2||
      gz+1<mn(c.a.z,c.b.z)-c.r-2||gz>mx(c.a.z,c.b.z)+c.r+2)continue;
   mark_y(ybits,fl(mn(c.a.y,c.b.y)-c.r-2),fl(mx(c.a.y,c.b.y)+c.r+2)+1);
   low=mn(low,mn(c.a.y,c.b.y)-c.r-2);high=mx(high,mx(c.a.y,c.b.y)+c.r+2);
  }
  u32 mask=0;for(int zz=0;zz<2;zz++)for(int xx=0;xx<2;xx++){int px=(gx+xx)>>4,pz=(gz+zz)>>4;if(px>=0&&px<NP&&pz>=0&&pz<NP)mask|=w.edit_columns[px+NP*pz];}
  if(mask)for(int py=0;py<=16;py++)if(mask&(1u<<py)){mark_y(ybits,py*16-1,py*16+17);low=mn(low,float(py*16-1));high=mx(high,float(py*16+16));}
   if(mask&&!cut&&w.contact_snapshot&&w.contact_revision==w.revision){
    mask_uniform_cells(w,gx,gz,mask,ybits);
    if(tr_oom){cache.release();heights.release();return false;}
   }
   int y0=imx(imx(0,y_begin-1),fl(low)),y1=imn(y_end-1,fl(high)+1);
  // Page indices for the four vertical sample columns are shared across all Y cells.
  int cached_py=-999,page_indices[4]={-1,-1,-1,-1};
  for(int slab=y0>>5;y0<=y1&&slab<=(y1>>5);++slab){
   u32 candidates=ybits[slab];
   if(slab==(y0>>5))candidates&=~0u<<(y0&31);
   if(slab==(y1>>5))candidates&=~0u>>(31-(y1&31));
   while(candidates){
    int y=slab*32+__builtin_ctz(candidates);candidates&=candidates-1;
    float d[8];u8 mats[8];u32 signs=0;
    for(int k=0;k<8;k++){
     int xx=gx+(k&1),yy=y+((k>>1)&1),zz=gz+((k>>2)&1);int hc=(k&1)+2*((k>>2)&1);mats[k]=0;
     if(xx<0||xx>WORLD||zz<0||zz>WORLD||yy>WORLD_Y){d[k]=SDF_BAND;continue;}
     int cache_at=(x-x0+(k&1))+width*(yy-sample_y0)+((z+((k>>2)&1))&1)*plane_size;
     CachedSample& cached=cache[cache_at];
     if(cached.valid){d[k]=float(cached.value)/SDF_SCALE;mats[k]=cached.material;if(d[k]<0)signs|=1u<<k;continue;}
     int py=yy>>4;if(py!=cached_py){for(int c=0;c<4;c++){int sx=gx+(c&1),sz=gz+((c>>1)&1);page_indices[c]=sx<0||sz<0||sx>WORLD||sz>WORLD?-1:w.pages_by_key.get(page_key(sx>>4,py,sz>>4));}cached_py=py;}
     int pi=page_indices[hc];if(pi>=0){const Page*p=w.resident_page(pi);if(!p)return false;int at=(xx&15)+16*((zz&15)+16*(yy&15));d[k]=float(p->d[at])/SDF_SCALE;mats[k]=p->mat[at];}else d[k]=float(quant(w.base({float(xx),float(yy),float(zz)},h[hc])))/SDF_SCALE;
     if(cut)d[k]=cut->density(xx,yy,zz,d[k]);
     cached.value=quant(d[k]);cached.material=mats[k];cached.valid=1;
     if(d[k]<0)signs|=1u<<k;
    }
    if(signs==0||signs==255)continue;
    bool refine=false;if(w.surface_style==1)for(int k=0;k<8;k++)if(mats[k])refine=true;
    if(w.density_compute){
     DensityComputeCell cell;copy_bytes(cell.d,d,sizeof(d));cell.signs=signs;cell.refine=refine;cell.decisions=density_compute_decisions(d);cell.x=gx;cell.y=y;cell.z=gz;
     float best=1e30f;for(int k=0;k<8;k++)if(mats[k]&&mats[k]<5&&ab(d[k])<best){best=ab(d[k]);cell.material=float(mats[k]);}
     compute.cells.push(cell);if(tr_oom||compute.cells.n>65536)return false;continue;
    }
    auto emit=[&](const terraforest::DensitySurfaceVertex &geometry,unsigned component){
    V3 p=geometry.position;
    Vertex v;v.p={gx+p.x,y+p.y,gz+p.z};v.n=geometry.normal;v.cx=gx;v.cy=y;v.cz=gz;v.mask=component;v.geometry_revision=u32(w.revision);
    // Material classification does not affect the field or topology.
    float best=1e30f;for(int k=0;k<8;k++)if(mats[k]&&mats[k]<5&&ab(d[k])<best){best=ab(d[k]);v.material=float(mats[k]);} // Natural ore IDs are shaded separately from edit materials.
    m.v.push(v);
    };
    if(signs==0x33||signs==0xcc||signs==0x55||signs==0xaa||signs==0x0f||signs==0xf0){
     u32 hash=u32(i32(d[0]*SDF_SCALE))*31u+u32(i32(d[7]*SDF_SCALE))*17u+signs;
     auto &saved=shapes[(hash^(hash>>6))&63];
     bool same=saved.component&&saved.refine==refine;
     for(int j=0;same&&j<8;++j)same=saved.samples[j]==d[j];
     if(same)emit(saved.vertex,saved.component);
     else terraforest::extract_density_components(d,signs,refine,[&](const terraforest::DensitySurfaceVertex &v,unsigned component){
      copy_bytes(saved.samples,d,sizeof(saved.samples));saved.vertex=v;saved.component=component;saved.refine=refine;
      emit(v,component);
     });
    }else terraforest::extract_density_components(d,signs,refine,emit);
   }
  }
 }}
 cache.release();
 if(cancelled(w,epoch)){heights.release();m.release();return false;}
 heights.release();
 if(w.density_compute&&compute.cells.n){
  compute.results.resize(compute.cells.n);if(tr_oom)return false;
  const bool gpu=w.density_compute->reconstruct(compute.cells.p,compute.cells.n,compute.results.p);
  if(cancelled(w,epoch))return false;
  for(int i=0;i<compute.cells.n;i++){
   const auto &cell=compute.cells[i];
   auto emit=[&](V3 p,V3 n,u32 mask){Vertex v;v.p={cell.x+p.x,cell.y+p.y,cell.z+p.z};v.n=n;v.cx=cell.x;v.cy=cell.y;v.cz=cell.z;v.mask=mask;v.material=cell.material;v.geometry_revision=u32(w.revision);m.v.push(v);};
   if(gpu){const auto &result=compute.results[i];for(u32 j=0;j<result.count;j++){const auto &v=result.vertices[j];emit(v.position,v.normal,v.mask);}}
   else terraforest::extract_density_components(cell.d,cell.signs,cell.refine,[&](const terraforest::DensitySurfaceVertex &v,unsigned mask){emit(v.position,v.normal,mask);});
   if((i&255)==0&&cancelled(w,epoch))return false;
  }
 }
 return !tr_oom;
}

static void connect_patch(const World&w,int ox,int oz,int size,Mesh&m,int y_begin=0,int y_end=WORLD_Y,const LocalCut*cut=nullptr,List<SurfaceFaceRun>*runs=nullptr){
 const int representatives=m.v.n;
 Map ids,face_vertices;
 for(int j=0;j<m.v.n;j++){const Vertex&v=m.v[j];u32 k=cell_key(v.cx-ox,v.cy,v.cz-oz,size);if(ids.get(k)<0)ids.put(k,j);}
 terraforest::connect_material_surface(m.v.n,{ox,ox+size,y_begin,y_end,oz,oz+size},
  [&](int j)->const Vertex&{return m.v[j];},
  [&](int x,int y,int z,int ax,int ay,int az,int axis){
   if(y<0)return -1;int first=ids.get(cell_key(x-ox,y,z-oz,size));unsigned edge=1u<<(8+terraforest::density_edge_index((ax-x)+2*(ay-y)+4*(az-z),axis));
   for(int i=first;i>=0&&i<m.v.n;i++){const auto &v=m.v[i];if(v.cx!=x||v.cy!=y||v.cz!=z)break;if(v.mask&edge)return i;}return -1;
  },
  [&](int axis,int x,int y,int z){return !((axis==0&&(y<1||z<oz))||(axis==2&&y<1));},
  [&](int x,int y,int z,int axis,int ex,int ey,int ez,int edge_axis,int left,int right){
   unsigned arc=0;V3 p=terraforest::density_face_arc(x,y,z,axis,ex,ey,ez,edge_axis,
    [&](int xx,int yy,int zz){float d=float(quant(w.sample(xx,yy,zz)))/SDF_SCALE;return cut?cut->density(xx,yy,zz,d):d;},arc);
   u32 key=(cell_key(x-ox,y,z-oz,size)*3+axis)*4+arc;int found=face_vertices.get(key);if(found>=0)return found;
   Vertex v=m.v[left];v.p=p;v.n=normal(m.v[left].n+m.v[right].n);v.mask=0;
   int id=m.v.push(v);face_vertices.put(key,id);return id;
  },
  [&](int a,int b,int c,int d,bool reverse,const int *middle){
   terraforest::surface_split_quad(a,b,c,d,reverse,middle,[&](int i){return m.v[i].p;},
    [&](int a,int b,int c,int d){Vertex v=m.v[a];v.p=(m.v[a].p+m.v[b].p+m.v[c].p+m.v[d].p)*.25f;
     v.n=normal(m.v[a].n+m.v[b].n+m.v[c].n+m.v[d].n);v.mask=0;return m.v.push(v);},
    [&](int a,int b,int c){m.i.push(a);m.i.push(b);m.i.push(c);});},
  [&](int j,int axis,int a,int b,int d,bool reverse,bool ordinary){
   if(runs&&!ordinary){
    const auto &v=m.v[j];
    const u16 column=u16(v.cx-ox+16*(v.cz-oz));
    if(!runs->n||(*runs)[runs->n-1].column!=column||(*runs)[runs->n-1].y!=v.cy)
     runs->push({column,u16(v.cy),m.i.n});
   }
   // Cell identities are stable, packed mesh indices are revision-local.
   // Retain the diagonal of ordinary faces and remap their four live vertices.
   unsigned split=(m.v[j].face_splits>>(2*axis))&3;
   // A page can become authored without changing these representatives.
   // Only replay the old diagonal when all four inputs have stayed the same
   // since that face was built. The lookup already identifies the crossing.
   const auto previous=m.v[j].face_revision;
   if(m.v[a].geometry_revision>previous||m.v[b].geometry_revision>previous||
      m.v[d].geometry_revision>previous||m.v[j].geometry_revision>previous)split=0;
   if(!split){
    if(!ordinary)return false;
    const auto ac=m.v[a].p-m.v[j].p,bd=m.v[b].p-m.v[d].p;
    split=dot(ac,ac)<=dot(bd,bd)?1:2;
   }else w.replayed_triangles+=2;
   m.v[j].face_splits|=split<<(8+2*axis);
   if(reverse){int swap=b;b=d;d=swap;}
   auto triangle=[&](int i,int k,int l){m.i.push(i);m.i.push(k);m.i.push(l);};
   if(split==1){triangle(a,j,b);triangle(a,d,j);}
   else{triangle(a,d,b);triangle(b,d,j);}
   return true;
  });
 // A missing or newly ambiguous face earns no reusable recipe.
 for(int i=0;i<representatives;++i){
  m.v[i].face_splits>>=8;m.v[i].face_revision=u32(w.revision);
 }
 ids.release();face_vertices.release();
}

void connect_surface_column(const World &world,int x,int z,Mesh &mesh,List<SurfaceFaceRun> &runs){
 connect_patch(world,x,z,16,mesh,0,WORLD_Y,nullptr,&runs);
}

bool measure_material_surface(const World&w,int x,int z,int size,int y_begin,int y_end,double&integral,int&triangles,bool&closed){
 integral=0;triangles=0;closed=false;
 if(w.generator_id!=MATERIAL_FIELD_GENERATOR_ID||x<0||z<0||size<1||size>32||x+size>WORLD||z+size>WORLD||y_begin<1||y_end>255||y_end<=y_begin||y_end-y_begin>32)return false;
 const u32 epoch=terrain_build_epoch(&w);Mesh mesh;
 if(!extract_vertices(w,x,z,size,mesh,epoch,y_begin,y_end)){mesh.release();return false;}
 connect_patch(w,x,z,size,mesh,y_begin,y_end);
 if(tr_oom||cancelled(w,epoch)||mesh.v.n>=65535){mesh.release();return false;}
 struct Edge{int count=0,balance=0;};Map ids;List<Edge> edges;
 for(int i=0;i<mesh.i.n;i+=3){
  V3 a=mesh.v[mesh.i[i]].p-V3{float(x),float(y_begin),float(z)};
  V3 b=mesh.v[mesh.i[i+1]].p-V3{float(x),float(y_begin),float(z)};
  V3 c=mesh.v[mesh.i[i+2]].p-V3{float(x),float(y_begin),float(z)};
  integral+=(double(a.x)*(double(b.y)*c.z-double(b.z)*c.y)+double(a.y)*(double(b.z)*c.x-double(b.x)*c.z)+double(a.z)*(double(b.x)*c.y-double(b.y)*c.x))/6.0;
  for(int j=0;j<3;j++){
   u32 a=mesh.i[i+j],b=mesh.i[i+(j+1)%3];u32 key=((a<b?a:b)<<16)|(a<b?b:a);key++;
   int id=ids.get(key);if(id<0){id=edges.push({});if(tr_oom)break;ids.put(key,id);}
   if(tr_oom)break;edges[id].count++;edges[id].balance+=a<b?1:-1;
  }
  if(tr_oom)break;
 }
 triangles=mesh.i.n/3;closed=true;
 for(int i=0;i<edges.n;i++)if(edges[i].count!=2||edges[i].balance!=0){closed=false;break;}
 bool ok=!tr_oom&&!cancelled(w,epoch);mesh.release();ids.release();edges.release();return ok;
}

#include "geometry_regions.hpp"

bool build_patch(const World&w,int ox,int oz,int size,int step,Mesh&m,u32 expected_epoch,bool region_cache,bool retain_cells,bool defer_shading,bool mesh_only){
 double mark=w.profile_mesh?mesh_clock_ms():0;
 if(w.profile_mesh)zero_bytes(w.mesh_stage_ms,sizeof(w.mesh_stage_ms));
 const u32 epoch=expected_epoch==0xffffffffu?terrain_build_epoch(&w):expected_epoch;
 if(cancelled(w,epoch))return false;
 const bool aligned=(size==16||size==32)&&ox%16==0&&oz%16==0&&ox+size<=WORLD&&oz+size<=WORLD;
 const bool resident=aligned&&(w.contact_snapshot||retain_cells);
 const bool reuse=resident&&has_surface_columns(w,ox,oz,size,true);
 // The water index stores a second copy of the connected triangles plus a
 // vertical run table. A renderer with no contact consumer can connect the
 // same ordered representatives directly. A late subscriber still has the
 // sealed columns and can build its index when it actually queries them.
 const bool connected=!mesh_only&&resident&&size==16&&w.surface_columns&&w.surface_columns->read_mesh(w,ox,oz,epoch,m);
 const bool shared=connected||(resident&&w.surface_columns&&w.surface_columns->read(w,ox,oz,size,0,WORLD_Y,epoch,m.v));
 bool ok=shared||((reuse||(region_cache&&!(resident&&w.contact_snapshot)))?cached_vertices(w,ox,oz,size,m,epoch):extract_vertices(w,ox,oz,size,m,epoch));
 if(!ok){m.release();return false;}
 if(resident&&!reuse&&!shared)inherit_available_recipes(w,ox,oz,size,m);
 if(!connected)connect_patch(w,ox,oz,size,m);
 if(resident&&!(mesh_only&&shared)&&!remember_surface_columns(w,ox,oz,size,m)){m.release();return false;}
 if(w.profile_mesh){double now=mesh_clock_ms();w.mesh_stage_ms[0]=float(now-mark);mark=now;}
 simplify(w,m,ox,oz,size,step,epoch);
 if(w.profile_mesh){double now=mesh_clock_ms();w.mesh_stage_ms[1]=float(now-mark);mark=now;}
 if(cancelled(w,epoch)){m.release();return false;}
 add_blocks(w,ox,oz,size,m);
 if(w.profile_mesh){double now=mesh_clock_ms();w.mesh_stage_ms[2]=float(now-mark);mark=now;}
 if(cancelled(w,epoch)){m.release();return false;}
 if(defer_shading)return true;
 shade_mesh(w,m,epoch);
 if(w.profile_mesh)w.mesh_stage_ms[3]=float(mesh_clock_ms()-mark);
 if(cancelled(w,epoch)){m.release();return false;}
 return true;
}

static bool build_owned_surface(const World&w,int ox,int oz,int size,int step,int y_begin,int y_end,Mesh&m,u32 epoch,bool column,bool defer_shading=false){
 double mark=w.profile_mesh?mesh_clock_ms():0;
 if(w.profile_mesh)zero_bytes(w.mesh_stage_ms,sizeof(w.mesh_stage_ms));
 if(ox<0||oz<0||ox>=2048||oz>=2048||(size!=16&&size!=32&&size!=64)||
    ox%size||oz%size||(step!=1&&step!=2&&step!=4&&step!=8)||
    y_begin<0||y_end>WORLD_Y||y_begin>=y_end||y_begin%32||(!column&&y_end-y_begin!=32))return false;
 const int hn=size+2;
 if(w.owned_height_x!=ox||w.owned_height_z!=oz||w.owned_height_size!=size||w.owned_height_seed!=w.seed||w.owned_heights.n!=hn*hn){
  w.owned_height_size=0;
  w.owned_heights.resize(hn*hn);
  if(tr_oom)return false;
  for(int z=-1;z<=size;z++){
   if(cancelled(w,epoch))return false;
   for(int x=-1;x<=size;x++)w.owned_heights[(x+1)+hn*(z+1)]=w.height(float(ox+x),float(oz+z));
  }
  w.owned_height_x=ox;w.owned_height_z=oz;w.owned_height_seed=w.seed;w.owned_height_size=size;
 }
 if(cancelled(w,epoch)||!extract_vertices(w,ox,oz,size,m,epoch,y_begin,y_end,w.owned_heights.p)){m.release();return false;}
 connect_patch(w,ox,oz,size,m,y_begin,y_end);
 if(w.profile_mesh){double now=mesh_clock_ms();w.mesh_stage_ms[0]=float(now-mark);mark=now;}
 simplify(w,m,ox,oz,size,step,epoch,!column);
 if(w.profile_mesh){double now=mesh_clock_ms();w.mesh_stage_ms[1]=float(now-mark);mark=now;}
 if(cancelled(w,epoch)||tr_oom){m.release();return false;}
 add_blocks(w,ox,oz,size,m,y_begin,y_end);
 // Halo representatives with no owned face are inputs, not render vertices.
 // Do not perform lighting or transfer them to the engine.
 if(!tr_oom){
  List<u32> remap;remap.resize(m.v.n);
  if(tr_oom){remap.release();m.release();return false;}
  for(int i=0;i<remap.n;i++)remap[i]=0xffffffffu;
  for(int i=0;i<m.i.n;i++)remap[m.i[i]]=0;
  List<Vertex> used;
  for(int i=0;i<m.v.n;i++)if(remap[i]!=0xffffffffu){remap[i]=u32(used.n);used.push(m.v[i]);}
  if(!tr_oom){for(int i=0;i<m.i.n;i++)m.i[i]=remap[m.i[i]];m.v.release();m.v=used;}
  else used.release();
  remap.release();
 }
 if(w.profile_mesh){double now=mesh_clock_ms();w.mesh_stage_ms[2]=float(now-mark);mark=now;}
 if(!defer_shading&&!cancelled(w,epoch)&&!tr_oom)shade_mesh(w,m,epoch);
 if(w.profile_mesh)w.mesh_stage_ms[3]=float(mesh_clock_ms()-mark);
 if(cancelled(w,epoch)||tr_oom){m.release();return false;}
 return true;
}

bool build_owned_region(const World&w,int ox,int oz,int size,int step,int y_begin,int y_end,Mesh&m,u32 epoch){
 return build_owned_surface(w,ox,oz,size,step,y_begin,y_end,m,epoch,false);
}
bool build_owned_column(const World&world,int origin_x,int origin_z,int size,int step,Mesh&mesh,u32 epoch,bool defer_shading){
 return build_owned_surface(world,origin_x,origin_z,size,step,0,WORLD_Y,mesh,epoch,true,defer_shading);
}

// Cached material/occlusion build. No field sampling is done in the frame shader.
static float trilerp(const float*d,V3 p){float v=0;for(int k=0;k<8;k++)v+=d[k]*(k&1?p.x:1-p.x)*(k&2?p.y:1-p.y)*(k&4?p.z:1-p.z);return v;}
static float eased(float a,float b,float v){return smooth(clampf((v-a)/(b-a),0,1));}
static float cubic(float a,float b,float c,float d,float t){return ((a*t+b)*t+c)*t+d;}
static float segment_minimum(const float*d,V3 from,V3 to){
 // Restrict a trilinear cell to a ray segment: an exact cubic. Check endpoints
 // and derivative roots, rather than tunnelling through thin solid intervals.
 V3 v=to-from;float f0=trilerp(d,from),f1=trilerp(d,from+v/3.f),f2=trilerp(d,from+v*(2.f/3.f)),f3=trilerp(d,to);
 float a=4.5f*(f3-3*f2+3*f1-f0),b=4.5f*(f2-2*f1+f0)-a,c=f3-f0-a-b,result=mn(f0,f3);
 if(ab(a)<1e-6f){if(ab(b)>1e-6f){float t=-c/(2*b);if(t>0&&t<1)result=mn(result,cubic(a,b,c,f0,t));}}
 else {float disc=b*b-3*a*c;if(disc>=0){float q=root(disc);float t0=(-b-q)/(3*a),t1=(-b+q)/(3*a);if(t0>0&&t0<1)result=mn(result,cubic(a,b,c,f0,t0));if(t1>0&&t1<1)result=mn(result,cubic(a,b,c,f0,t1));}}
 return result;
}
static float exit_time(V3 p,V3 dir,int x,int y,int z,float size){
 float t=1e10f;float pos[3]={p.x,p.y,p.z},d[3]={dir.x,dir.y,dir.z},lo[3]={float(x),float(y),float(z)};
 for(int i=0;i<3;i++)if(ab(d[i])>1e-8f){float v=(lo[i]+(d[i]>0?size:0)-pos[i])/d[i];if(v>=-1e-5f)t=mn(t,mx(v,0));}
 return t;
}

// Revision-local worker-owned memoization of sampled fields, roofs and sky probes.
// Neighboring patches reuse it; any authoritative edit invalidates it. Soft size
// limits are checked at each patch/relight boundary. Nothing is persisted.
struct RoofCache {
 const World&w;Map &ids,&samples;List<float> &tops;
 // A box wall has many vertices vertically above one another. Both heights
 // depend only on XZ within this read-only build. Keep the fractional inputs
 // exact, including those produced by the visibility-origin adjustment.
 struct HeightEntry {float x=-1e20f,z=0,value=0;};
 HeightEntry painted_height[256],surface_height[256];
 static int slot_at(float x,float z){
  return int((u32(fl(x))*53u+u32(fl(z))*97u)&255u);
 }
 float paint_height(float x,float z){
  auto &entry=painted_height[slot_at(x,z)];
  if(entry.x!=x||entry.z!=z)entry={x,z,w.height(x,z)};
  return entry.value;
 }
 // Resident pages on a sealed reader cannot be paged out. The lookup is
 // shared by roof interpolation, projecting a vertex into air and sky rays.
 struct PageSlot {u32 key=0;const Page *page=nullptr;};
 PageSlot sample_pages[64];
 explicit RoofCache(const World&world):w(world),ids(world.light_roofs),samples(world.light_samples),tops(world.light_tops){
  if(w.lighting_revision!=w.revision || samples.n>300000 || ids.n>65536 || w.light_probes.n>32768){
   ids.release();samples.release();tops.release();w.light_probe_ids.release();w.light_probes.release();w.light_exact_probes.release();
   w.lighting_revision=w.revision;
  }
 }
 float sample(int x,int y,int z){
  if(x<0||z<0||x>WORLD||z>WORLD||y<0||y>WORLD_Y)return SDF_BAND;
  if(w.contact_snapshot){
   int px=x>>4,py=y>>4,pz=z>>4;
   auto &slot=sample_pages[(px&3)+4*(pz&3)+16*(py&3)];
   u32 key=page_key(px,py,pz);
   if(slot.key!=key){
    int index=w.pages_by_key.get(key);
    slot={key,index<0?nullptr:w.resident_page(index)};
   }
   if(slot.page){
    int at=(x&15)+16*((z&15)+16*(y&15));
    return clampf(float(slot.page->d[at])/SDF_SCALE,-SDF_BAND,SDF_BAND);
   }
  }
  u32 key=block_key(x,y,z);int v=samples.get(key);if(v>=0)return float(v-32768)/SDF_SCALE;
  i16 q=quant(w.sample(x,y,z));samples.put(key,int(q)+32768);return float(q)/SDF_SCALE;
 }
 float lattice(int x,int z){
  if(x<0||z<0||x>WORLD||z>WORLD)return 0;
  u32 key=u32(x+2001*z)+1;int id=ids.get(key);if(id>=0)return tops[id];
  float h=w.height(float(x),float(z));int upper=imn(255,fl(h)+2);
  u32 bits=w.edit_columns[(x>>4)+NP*(z>>4)];for(int py=0;py<=15;py++)if(bits&(1u<<py))upper=imx(upper,imn(255,py*16+16));
  // This is one vertical scan. Reuse its height and resident page and keep
  // the intermediate air samples out of the general visibility hash table.
  float top=1,d_above=0;
  int last_page=-1,page_index=-1;
  const Page *page=nullptr;
  for(int y=upper;y>=1;--y){
   if((y>>4)!=last_page){
    last_page=y>>4;
    page_index=w.pages_by_key.get(page_key(x>>4,last_page,z>>4));
    page=page_index>=0?w.resident_page(page_index):nullptr;
   }
   float d;
   if(page){
    int col=(x&15)+16*(z&15);
    if(y<upper&&w.contact_snapshot&&w.contact_revision==w.revision&&w.contact_signs.n==w.pages.n){
     // Use the extractor's immutable sign bits to jump across carved air.
     // Retain the sample immediately above the crossing for interpolation,
     // including when the crossing is the top sample of the next page.
     int row=y&15;
     u32 solid=column_signs(w,page_index,col)&((2u<<row)-1);
     if(!solid){
      d_above=clampf(float(page->d[col])/SDF_SCALE,-SDF_BAND,SDF_BAND);
      y-=row;
      continue;
     }
     int high=31-__builtin_clz(solid);
     if(high<row){
      d_above=clampf(float(page->d[col+256*(high+1)])/SDF_SCALE,-SDF_BAND,SDF_BAND);
      y-=row-high;
      if(y<1)break;
     }
    }
    int offset=col+256*(y&15);
    d=clampf(float(page->d[offset])/SDF_SCALE,-SDF_BAND,SDF_BAND);
   }
   else if(page_index<0)d=float(quant(w.base({float(x),float(y),float(z)},h)))/SDF_SCALE;
   else d=sample(x,y,z);
   if(y<upper&&d<0){top=float(y)+d/(d-d_above);break;}
   d_above=d;
  }
  ids.put(key,tops.n);tops.push(top);return top;
 }
 float cube_top(int x,int z){
  if(x<0||z<0||x>=WORLD||z>=WORLD)return 0;
  float result=0;const auto&column=w.block_columns[(x>>5)+64*(z>>5)];
  for(int i=0;i<column.n;i++){int bx,by,bz;decode_block(column[i],bx,by,bz);if(bx==x&&bz==z)result=mx(result,float(by+1));}return result;
 }
 float upper_at(float px,float pz){
  int x=fl(px),z=fl(pz);if(x<0||z<0||x>=WORLD||z>=WORLD)return 0;
  return mx(cube_top(x,z),mx(mx(lattice(x,z),lattice(x+1,z)),mx(lattice(x,z+1),lattice(x+1,z+1))));
 }
 float top_at(float px,float pz){
  auto &entry=surface_height[slot_at(px,pz)];
  if(entry.x!=px||entry.z!=pz)entry={px,pz,calculate_top(px,pz)};
  return entry.value;
 }
 float calculate_top(float px,float pz){
  int x=fl(px),z=fl(pz);if(x<0||z<0||x>=WORLD||z>=WORLD)return 0;
  float fx=px-x,fz=pz-z;float weights[4]={(1-fx)*(1-fz),fx*(1-fz),(1-fx)*fz,fx*fz};
  float top=mx(mx(lattice(x,z),lattice(x+1,z)),mx(lattice(x,z+1),lattice(x+1,z+1)));
  int upper=imn(255,fl(top)+2);float above=4;
  for(int y=upper;y>=1;y--){float d=0;for(int k=0;k<4;k++)d+=weights[k]*sample(x+(k&1),y,z+((k>>1)&1));if(d<0)return mx(cube_top(x,z),float(y)+d/(d-above));above=d;}
  return cube_top(x,z);
 }
};
static int trace_visibility(const World&w,V3 origin,V3 direction,RoofCache*roof,int budget=1400){
 w.light_rays++;
 V3 dir=normal(direction);float t=0.001f;
 for(int iter=0;iter<budget;iter++){
  w.light_steps++;
  V3 p=origin+dir*t;if(p.x<0||p.x>=WORLD||p.z<0||p.z>=WORLD||p.y>=255)return false;if(p.y<1)return true;
  // After a cavity ray emerges outdoors, standard directional shadow maps
  // handle the remaining exterior occluders. This is a cavity-light gate,
  // not a replacement for all world-space shadows / global illumination.
  if(w.contact_snapshot && (p.x<w.contact_x0||p.z<w.contact_z0||p.x>=w.contact_x1||p.z>=w.contact_z1)){
   w.contact_outside=true;return 2;
  }
  if(roof&&p.y>roof->upper_at(p.x,p.z)+.02f)return false;
  int x=fl(p.x),y=fl(p.y),z=fl(p.z);
  if(w.blocks.get(block_key(x,y,z))>=0)return true;
  if(roof && w.block_columns[(x>>5)+64*(z>>5)].n==0){
   bool edited=false;for(int k=0;k<8;k++)if(w.pages_by_key.get(page_key((x+(k&1))>>4,(y+((k>>1)&1))>>4,(z+((k>>2)&1))>>4))>=0){edited=true;break;}
   if(!edited){
    // Original cave capsules have an analytic distance in air. Use that only
    // until the next reconstruction-page boundary; edits retain cubic cell tests.
    float field=w.base(p,w.height(p.x,p.z));
    if(field<=.003f)return true;
    int px=(x>>4)*16,py=(y>>4)*16,pz=(z>>4)*16;
    float edge=exit_time(p,dir,x,y,z,1.f);
    if(p.x<px+15 && p.y<py+15 && p.z<pz+15)edge=exit_time(p,dir,px,py,pz,15.f);
    // Beneath the original height surface, positive air distance comes from
    // the union of the cave capsules (Lipschitz 1). Above it we already exit via roof.
    float advance=mn(field*.75f,edge);
    if(advance>1e-5f){t+=advance+(advance>=edge-1e-6f?.00005f:0.f);continue;}
   }
  }
  float span=exit_time(p,dir,x,y,z,1.f);if(span<1e-5f){t+=.0001f;continue;}
  float d[8],low=1e10f;for(int k=0;k<8;k++){d[k]=roof?roof->sample(x+(k&1),y+((k>>1)&1),z+((k>>2)&1)):w.sample(x+(k&1),y+((k>>1)&1),z+((k>>2)&1));low=mn(low,d[k]);}
  if(low<-.001f){V3 q={p.x-x,p.y-y,p.z-z};V3 end=q+dir*span;if(segment_minimum(d,q,end)<-.002f)return true;}
  t+=span+.00005f;
 }
 w.light_unresolved++;
 return 2; // Kept distinct from confirmed occlusion in diagnostics.
}
static bool trace_occluded(const World&w,V3 p,V3 d,RoofCache*roof){return trace_visibility(w,p,d,roof)!=0;}
int terrain_visibility(const World&w,V3 p,V3 d,int budget){return trace_visibility(w,p,d,nullptr,budget);}
bool terrain_occluded(const World&w,V3 origin,V3 direction){return terrain_visibility(w,origin,direction)!=0;}
static bool has_cover_candidates(const World&w,V3 p,float original_height){
 if(p.y<original_height-.30f)return true;
 int px=fl(p.x)>>4,pz=fl(p.z)>>4,py=imx(0,imn(16,fl(p.y)>>4));
 for(int zz=imx(0,pz-1);zz<=imn(NP-1,pz+1);zz++)for(int xx=imx(0,px-1);xx<=imn(NP-1,px+1);xx++)if(w.edit_columns[xx+NP*zz]>>py)return true;
 int cx=fl(p.x)>>5,cz=fl(p.z)>>5;
 for(int zz=imx(0,cz-1);zz<=imn(63,cz+1);zz++)for(int xx=imx(0,cx-1);xx<=imn(63,cx+1);xx++)if(w.block_columns[xx+64*zz].n)return true;
 return false;
}
static float owned_lattice_height(const World&w,int x,int z,EditHeightCache *cache){
 int rx=x-w.owned_height_x+1,rz=z-w.owned_height_z+1,n=w.owned_height_size+2;
 if(w.owned_height_size>0&&w.owned_height_seed==w.seed&&w.owned_heights.n==n*n&&rx>=0&&rz>=0&&rx<n&&rz<n)return w.owned_heights[rx+n*rz];
 return cached_height(w,cache,x,z);
}
// Adjacent surface vertices interpolate overlapping lattice stencils. These
// samples are valid only during this one read-only mesh build.
struct PaintSample {u32 key=0;float base=0,current=0;u8 material=0;};
struct PaintStencil {
 PaintSample slots[1024];
 struct PagePaint {u32 key=0;bool painted=false;};
 PagePaint page_paint[64];
 bool may_have_paint(const World&w,V3 p){
  if(!w.contact_snapshot||w.regional_roads&&w.generator_id<UNGRADED_REGION_GENERATOR_ID)return true;
  int x=fl(p.x),y=fl(p.y),z=fl(p.z);
  if(x<0||x>=WORLD||y<0||y>=WORLD_Y||z<0||z>=WORLD||((x&15)==15||(y&15)==15||(z&15)==15))return true;
  const int px=x>>4,py=y>>4,pz=z>>4;
  const u32 key=page_key(px,py,pz);
  auto &saved=page_paint[(px&3)+4*(pz&3)+16*(py&3)];
  if(saved.key==key)return saved.painted;
  // Only these four material ids contribute paint or paving. Natural ore
  // still uses the ordinary per-vertex geology and substrate calculations.
  saved={key,false};
  int index=w.pages_by_key.get(key);
  if(index>=0){
   const auto *page=w.resident_page(index);
   if(!page)return true;
   for(int n=0;n<PAGE_SAMPLES;++n){
    if(page->mat[n]>=1&&page->mat[n]<=4){saved.painted=true;break;}
   }
  }
  return saved.painted;
 }
 bool read(const World &w,int x,int y,int z,EditHeightCache *heights,PaintSample &out){
  bool inside=x>=0&&x<=WORLD&&z>=0&&z<=WORLD&&y>=0&&y<=WORLD_Y;
  u32 key=inside?block_key(x,y,z):0;
  auto &slot=slots[(u32(x)&15)|((u32(z)&15)<<4)|((u32(y)&3)<<8)];
  if(inside&&slot.key==key){out=slot;return true;}
  float height=owned_lattice_height(w,x,z,heights);
  float original=w.base({float(x),float(y),float(z)},height);
  out={key,float(quant(original))/SDF_SCALE,inside?original:SDF_BAND,0};
  if(w.generator_id>=REGIONAL_WORLD_GENERATOR_ID&&y>=height-1.5f&&y<=height+1.f&&w.regional_asphalt(float(x),float(z)))out.material=4;
  if(inside){
   int index=w.pages_by_key.get(page_key(x>>4,y>>4,z>>4));
   if(index>=0){
    const Page *page=w.resident_page(index);
    if(!page)return false;
    int at=(x&15)+16*((z&15)+16*(y&15));
    out.current=float(page->d[at])/SDF_SCALE;out.material=page->mat[at];
   }
   slot=out;
  }
  return true;
 }
};
static void shade_vertex_visibility(const World&,RoofCache&,Vertex&,float,u32);
static void shade_mesh_impl(const World&w,Mesh&m,u32 expected_epoch,EditHeightCache *cache){
 const u32 epoch=expected_epoch==0xffffffffu?terrain_build_epoch(&w):expected_epoch;
 if(cancelled(w,epoch))return;
 PaintStencil stencil;RoofCache roof(w);
 for(int i=0;i<m.v.n;i++){
  if((i&7)==0&&cancelled(w,epoch))return;
  Vertex&v=m.v[i];float h=roof.paint_height(v.p.x,v.p.z);
  v.ore=w.has_geology()&&v.material<5?w.ore_weight(v.p,h):0;
  // Carry signed metres below the undisturbed height in the existing UNORM
  // channel. Preserve fills as well as cuts for blending graded shoulders.
  // Apply the soil/rock transition after interpolation in terrain.gdshader.
  v.substrate=clampf(.5f+.125f*(h-v.p.y),0.f,1.f);v.blend={};v.asphalt=0;
  if(v.material<5&&stencil.may_have_paint(w,v.p)){
   int x=fl(v.p.x),y=fl(v.p.y),z=fl(v.p.z);V3 f={v.p.x-x,v.p.y-y,v.p.z-z};float delta=0,total=0,asphalt=0,paved=0,solid=0,original[8];V3 influence{};
   for(int k=0;k<8;k++){
    PaintSample sample;
    if(!stencil.read(w,x+(k&1),y+((k>>1)&1),z+((k>>2)&1),cache,sample))return;
    float base=sample.base,current=sample.current;u8 mat=sample.material;
    original[k]=base;
    float weight=(k&1?f.x:1-f.x)*(k&2?f.y:1-f.y)*(k&4?f.z:1-f.z);float difference=current-base;
    delta+=difference*weight;
    if(current<=0){solid+=weight;if(mat==4)paved+=weight;}
    float amount=ab(difference)*weight;if(mat==1)influence.x+=amount;else if(mat==2)influence.y+=amount;else if(mat==3)influence.z+=amount;else if(mat==4)asphalt+=amount;
   }
   total=influence.x+influence.y+influence.z+asphalt;
   // Unchanged surface => ZERO paint, even in an allocated/previously edited page.
   // Blend continuously across the sub-metre reconstructed rim, not categorical UV thresholds.
   if(total>1e-6f){
    static const int edge[12][2]={{0,1},{2,3},{4,5},{6,7},{0,2},{1,3},{4,6},{5,7},{0,4},{1,5},{2,6},{3,7}};
    V3 original_vertex{};int crossings=0;
    for(int e=0;e<12;e++){int a=edge[e][0],b=edge[e][1];if((original[a]<0)==(original[b]<0))continue;float t=original[a]/(original[a]-original[b]);V3 pa={float(a&1),float((a>>1)&1),float((a>>2)&1)},pb={float(b&1),float((b>>1)&1),float((b>>2)&1)};original_vertex=original_vertex+pa+(pb-pa)*t;crossings++;}
    float amount=eased(.025f,.35f,ab(delta));
    if(crossings)amount=mn(amount,eased(.025f,.28f,length(f-original_vertex/float(crossings))));
    v.blend=influence*(amount/total);v.asphalt=asphalt*(amount/total);
   }
   // Road paint is authoritative even where grading leaves density unchanged.
   // Only occupied samples contribute; excavated air cannot retain paint.
   if(solid>1e-6f&&paved>0){float coverage=clampf(paved/solid,0,1);
    v.blend=v.blend*(1-coverage);v.asphalt=v.asphalt*(1-coverage)+coverage;}
  }
  shade_vertex_visibility(w,roof,v,h,epoch);
 }
}
void shade_mesh(const World&w,Mesh&m,u32 expected_epoch){
 if(w.cache_mesh_heights){EditHeightCache cache;shade_mesh_impl(w,m,expected_epoch,&cache);}
 else shade_mesh_impl(w,m,expected_epoch,nullptr);
}
// Project a representative from the cached mesh to the AIR side of the sampled
// field before testing visibility. Surface Nets representatives need not lie
// exactly on its trilinear zero set; a fixed .18 m offset can still be in rock.
static float interpolated_sample(RoofCache&roof,V3 p){
 int x=fl(p.x),y=fl(p.y),z=fl(p.z);float d[8];
 for(int k=0;k<8;k++)d[k]=roof.sample(x+(k&1),y+((k>>1)&1),z+((k>>2)&1));
 return trilerp(d,{p.x-x,p.y-y,p.z-z});
}
static V3 visibility_origin(RoofCache&roof,const Vertex&v){
 V3 p=v.p+v.n*.06f;
 if(v.material>=5.f)return p;
 for(int j=0;j<8;j++){
  int cell_x=fl(p.x),cell_y=fl(p.y),cell_z=fl(p.z);float samples[8];
  for(int corner=0;corner<8;corner++)samples[corner]=roof.sample(cell_x+(corner&1),cell_y+((corner>>1)&1),cell_z+((corner>>2)&1));
  float f=trilerp(samples,{p.x-cell_x,p.y-cell_y,p.z-cell_z});if(f>=0.f)return p;
  V3 direction=terraforest::density_surface_normal(samples,{p.x-cell_x,p.y-cell_y,p.z-cell_z});
  float ahead=interpolated_sample(roof,p+direction*.10f);
  float slope=mx(.10f,(ahead-f)*10.f);
  float advance=clampf((.02f-f)/slope,.015f,.20f);
  float boundary=exit_time(p,direction,cell_x,cell_y,cell_z,1.f);
  if(boundary>1e-5f)advance=mn(advance,boundary);
  p=p+direction*advance;
 }
 if(interpolated_sample(roof,p)<0.f){
  int cell_x=v.mask?v.cx:fl(v.p.x),cell_y=v.mask?v.cy:fl(v.p.y),cell_z=v.mask?v.cz:fl(v.p.z);
  float nearest=1e30f;
  for(int corner=0;corner<8;corner++){
   if(v.mask){
    bool connected=false;
    for(int axis=0;axis<3;axis++)if(v.mask&(1u<<(8+terraforest::density_edge_index(corner&~(1<<axis),axis))))connected=true;
    if(!connected)continue;
   }
   V3 candidate={float(cell_x+(corner&1)),float(cell_y+((corner>>1)&1)),float(cell_z+((corner>>2)&1))};
   if(roof.sample(int(candidate.x),int(candidate.y),int(candidate.z))<0.f)continue;
   float distance=dot(candidate-v.p,candidate-v.p);
   if(distance<nearest){nearest=distance;p=candidate;}
  }
 }
 return p;
}
// Nearby sky probes may be shared ONLY after verifying a connecting air
// segment in the same authoritative trilinear field. A thin separating wall
// therefore prevents irradiance from being reused on its opposite side.
static bool connected_air(const World&w,RoofCache&roof,V3 a,V3 b){
 float distance=length(b-a);if(distance<.015f)return true;
 V3 dir=(b-a)/distance;float t=0;
 for(int iter=0;iter<40&&t<distance;iter++){
  V3 p=a+dir*t;int x=fl(p.x),y=fl(p.y),z=fl(p.z);
  if(x<0||z<0||x>=WORLD||z>=WORLD||y<1||y>=255)return false;
  if(w.blocks.get(block_key(x,y,z))>=0)return false;
  float span=mn(distance-t,exit_time(p,dir,x,y,z,1.f));
  if(span<1e-6f){t+=.00001f;continue;}
  float d[8];for(int k=0;k<8;k++)d[k]=roof.sample(x+(k&1),y+((k>>1)&1),z+((k>>2)&1));
  V3 q={p.x-x,p.y-y,p.z-z};
  if(segment_minimum(d,q,q+dir*span)<0.f)return false;
  t+=span+.00001f;
 }
 return t>=distance;
}
static bool edited_sky_neighborhood(const World &world,V3 origin){
 for(int page_z=imx(0,fl(origin.z-2)>>4);page_z<=imn(WORLD>>4,fl(origin.z+2)>>4);page_z++)
  for(int page_y=imx(0,fl(origin.y-2)>>4);page_y<=imn(WORLD_Y>>4,fl(origin.y+2)>>4);page_y++)
   for(int page_x=imx(0,fl(origin.x-2)>>4);page_x<=imn(WORLD>>4,fl(origin.x+2)>>4);page_x++)
    if(world.pages_by_key.get(page_key(page_x,page_y,page_z))>=0)return true;
 return false;
}
static float sample_diffuse_sky(const World &world,RoofCache &roof,V3 origin,u32 epoch,bool refine){
 // Every sky ray starts 0.001 m from this origin. If the whole starting
 // sphere is inside the map and below its floor, trace_visibility returns
 // occluded for every direction on the first iteration.
 constexpr float margin=.002f;
 if(origin.y<1.f-margin && origin.x>=margin && origin.x<WORLD-margin &&
    origin.z>=margin && origin.z<WORLD-margin)return 0.f;
 static const V3 sky_dirs[12]={
  {.80f,.60f,0},{-.80f,.60f,0},{0,.60f,.80f},{0,.60f,-.80f},
  {.9837f,.18f,0},{-.9837f,.18f,0},{0,.18f,.9837f},{0,.18f,-.9837f},
  {.6956f,.18f,.6956f},{-.6956f,.18f,.6956f},
  {.6956f,.18f,-.6956f},{-.6956f,.18f,-.6956f}};
 float visible=0;
 for(const V3 &direction:sky_dirs){
  if(cancelled(world,epoch))return 0;
  if(!trace_occluded(world,origin,direction,&roof))visible+=1.f;
 }
 if(visible>0||!refine)return visible/13.f;
 static const auto refinement=[](){
  std::array<V3,64> directions{};
  for(int ray=0;ray<64;ray++){
   float height=(ray+.5f)/64.f,angle=ray*2.39996323f,radius=__builtin_sqrtf(1-height*height);
   directions[ray]={__builtin_cosf(angle)*radius,height,__builtin_sinf(angle)*radius};
  }
  return directions;
 }();
 for(const V3 &direction:refinement){
  if(cancelled(world,epoch))return 0;
  if(!trace_occluded(world,origin,direction,&roof))visible+=1.f;
 }
 return visible/64.f;
}
static float diffuse_sky_visibility(const World &world,RoofCache &roof,V3 origin,u32 epoch){
 constexpr int capacity=32768;
 u32 bits[3];copy_bytes(bits,&origin,sizeof(bits));
 u32 slot=hash32(bits[0]^hash32(bits[1])^hash32(bits[2]))&(capacity-1);
 auto &cache=world.light_exact_probes;
 if(cache.n==capacity){
  const auto &probe=cache[slot];
  if(probe.sky_bits>0&&probe.origin.x==origin.x&&probe.origin.y==origin.y&&probe.origin.z==origin.z){
   u32 stored=probe.sky_bits-1;float value;copy_bytes(&value,&stored,sizeof(value));
   world.light_probe_hits++;return value;
  }
 }
 float value=sample_diffuse_sky(world,roof,origin,epoch,edited_sky_neighborhood(world,origin));
 if(!cancelled(world,epoch)&&!tr_oom){
  if(cache.n!=capacity)cache.resize(capacity);
  u32 stored;copy_bytes(&stored,&value,sizeof(stored));
  if(cache.n==capacity)cache[slot]={origin,stored+1};
 }
 return value;
}
static void shade_vertex_visibility(const World &w,RoofCache &roof,Vertex &v,float h,u32 epoch){
 const V3 toward_sun={-0.3141378f,0.7431448f,0.5908073f};
 Map &probe_ids=w.light_probe_ids;List<SkyProbe>&probes=w.light_probes;
  v.sky=1;v.sun=1;
  if(!has_cover_candidates(w,v.p,h))return;
  // Above all four column crossings the trilinear field is already in air.
  // The ordinary projection would return this same origin immediately.
  // Keep seam, wall and underground vertices on the exact projection path.
  if(w.contact_snapshot&&v.n.y>=.99f){
   V3 air=v.p+v.n*.06f;
   if(air.x>=0&&air.z>=0&&air.x<WORLD&&air.z<WORLD&&air.y<254&&air.y>roof.upper_at(air.x,air.z)+.01f)return;
  }
  V3 start=visibility_origin(roof,v);
  bool open_above=start.y>=roof.top_at(start.x,start.z)-.002f;
  // An unobstructed vertical column is the cheap exterior fast path. Shadow
  // maps resolve exterior sunlight; no stale baked mask multiplies it twice.
  if(open_above)return;
  int nx=fl(clampf(start.x,0,1999.9f)*.5f),ny=fl(clampf(start.y,0,255.f)*.5f),nz=fl(clampf(start.z,0,1999.9f)*.5f);
  int axis=ab(v.n.x)>ab(v.n.y)?(ab(v.n.x)>ab(v.n.z)?0:2):(ab(v.n.y)>ab(v.n.z)?1:2);
  float component=axis==0?v.n.x:(axis==1?v.n.y:v.n.z);
  u32 key=u32(nx+1000*(nz+1000*ny))*6u+u32(axis*2+(component>0?1:0))+1u;
  int at=probe_ids.get(key);
  if(at<0){
   // World-aligned canonical probe, independent of which patch/LOD is built
   // first. A first-vertex cache would give mismatched light on shared borders.
   V3 pp={nx*2.f+1,ny*2.f+1,nz*2.f+1},axis_n={};
   if(axis==0)axis_n.x=component>0?1.f:-1.f;
   else if(axis==1)axis_n.y=component>0?1.f:-1.f;
   else axis_n.z=component>0?1.f:-1.f;
   bool air=false;
   for(int j=0;j<7;j++){
    int bx=fl(pp.x),by=fl(pp.y),bz=fl(pp.z);
    if(bx<0||bz<0||bx>=WORLD||bz>=WORLD||by<1||by>=255)break;
    if(interpolated_sample(roof,pp)>=0.f&&w.blocks.get(block_key(bx,by,bz))<0){air=true;break;}
    pp=pp+axis_n*.25f;
   }
   float value=-1;
   if(air){
    if(pp.y>=roof.top_at(pp.x,pp.z)-.002f)value=1;
    else{
     value=diffuse_sky_visibility(w,roof,pp,epoch);
    }
   }
   at=probes.n;probe_ids.put(key,at);probes.push({pp,axis_n,value});
  }
  bool reusable=probes[at].sky>0.f||(probes[at].sky==0.f&&!edited_sky_neighborhood(w,start));
  bool reused=reusable&&connected_air(w,roof,start,probes[at].p);
  if(reused){v.sky=probes[at].sky;w.light_probe_hits++;}
  else v.sky=diffuse_sky_visibility(w,roof,start,epoch);
  // Keep directional shadowing per-vertex: a shared sky probe must not move
  // the edge of a small direct-sun shaft.
  v.sun=dot(v.n,toward_sun)>0.001f?(trace_occluded(w,start,toward_sun,&roof)?0.f:1.f):0.f;
}
void shade_visibility(const World&w,Mesh&m,u32 expected_epoch){
 const u32 epoch=expected_epoch==0xffffffffu?terrain_build_epoch(&w):expected_epoch;
 RoofCache roof(w);
 for(int i=0;i<m.v.n;i++){
  if((i&7)==0&&cancelled(w,epoch))return;
  Vertex &v=m.v[i];
  shade_vertex_visibility(w,roof,v,w.height(v.p.x,v.p.z),epoch);
 }
}

void encode_mesh(const Mesh&m,int ox,int oz,int size,int step,Bytes&out){
 const int faces=size<=32&&step==1?m.i.n:0;
 const i64 bytes=36+i64(m.v.n)*56+i64(m.i.n)*4+i64(faces)*12;
 // The wire packet and optional reply prefix share a single allocation.
 // Publish its length only after every channel has been written.
 if(bytes+out.n>0x40000000){tr_oom=true;return;}
 if(!out.reserve(out.n+int(bytes)))return;
 u8 *header=out.p+out.n;
 const u32 fields[]={MESH_MAGIC,5,u32(ox),u32(oz),u32(size),u32(step),u32(m.v.n),u32(m.i.n),u32(faces)};
 copy_bytes(header,fields,sizeof(fields));
 u8 *positions=header+sizeof(fields),*normals=positions+12*m.v.n;
 u8 *uv=normals+12*m.v.n,*uv2=uv+8*m.v.n,*colors=uv2+8*m.v.n;
 u8 *indices=colors+16*m.v.n,*collision=indices+4*m.i.n;
 write_mesh_channels(m,step,faces,{positions,normals,uv,uv2,colors,indices,collision});
 out.n+=int(bytes);
}
bool write_mesh_channels(const Mesh&m,int step,int faces,const MeshChannels &dst){
 static_assert(sizeof(V3)==12);
 bool cavity=false;
 for(int i=0;i<m.v.n;++i){
  const Vertex &v=m.v[i];
  cavity|=v.sky<.999;
  const float light[]={v.sky,v.sun};
  const float surface[]={v.material>=5?v.material:v.ore,float(step)+clampf(v.asphalt,0,1)*.25f};
  const float color[]={v.blend.x,v.blend.y,v.blend.z,v.substrate};
  copy_bytes(dst.positions+12*i,&v.p,12);copy_bytes(dst.normals+12*i,&v.n,12);
  copy_bytes(dst.uv+8*i,light,8);copy_bytes(dst.uv2+8*i,surface,8);copy_bytes(dst.colors+16*i,color,16);
 }
 if(m.i.n)copy_bytes(dst.indices,m.i.p,size_t(m.i.n)*4);
 for(int i=0;i<faces;++i)copy_bytes(dst.collision+12*i,&m.v[m.i[i]].p,12);
 return cavity;
}
#include "experimental/density_ray.hpp"

// Match the centroid partition used by NativeTerrainCollision::triangle_pages.
// Emit the selected pages in first-use vertex order so render attributes,
// winding and collider faces can be compared directly with a full tile.
static bool build_triangle_pages(const World&w,int x,int z,int size,u32 selected,u32 epoch,Bytes&out){
 const int side=size/8,count=side*side;
 int bounds[4]={x+size,z+size,x-1,z-1};
 for(int page=0;page<count;++page)if(selected&(1u<<page)){
  const int px=x+(page%side)*8,pz=z+(page/side)*8;
  bounds[0]=imn(bounds[0],px-3);bounds[1]=imn(bounds[1],pz-3);
  bounds[2]=imx(bounds[2],px+10);bounds[3]=imx(bounds[3],pz+10);
 }
 Mesh mesh;
 if(!extract_vertices(w,x,z,size,mesh,epoch,0,WORLD_Y,nullptr,nullptr,bounds)){mesh.release();return false;}
 connect_patch(w,x,z,size,mesh);
 // Greedy exact-grid block faces can span a page. Keep their parent ownership.
 add_blocks(w,x,z,size,mesh);
 List<u32> indices[16];
 for(int i=0;!tr_oom&&i<mesh.i.n;i+=3){
  const V3 sum=mesh.v[mesh.i[i]].p+mesh.v[mesh.i[i+1]].p+mesh.v[mesh.i[i+2]].p;
  const V3 p={sum.x/3.f,sum.y/3.f,sum.z/3.f};
  const int px=imx(0,imn(side-1,fl((p.x-x)/8.f))),pz=imx(0,imn(side-1,fl((p.z-z)/8.f)));
  const int page=px+side*pz;
  if(selected&(1u<<page))for(int k=0;k<3;++k)indices[page].push(mesh.i[i+k]);
 }
 List<int> remap;remap.resize(mesh.v.n);
 for(int page=0;page<count&&!tr_oom&&!cancelled(w,epoch);++page){
  if(!(selected&(1u<<page)))continue;
  Mesh part;
  for(int j=0;j<indices[page].n&&!tr_oom;++j){
   const u32 old=indices[page][j];
   if(!remap[old])remap[old]=part.v.push(mesh.v[old])+1;
   part.i.push(remap[old]-1);
  }
  if(!tr_oom){
   shade_mesh(w,part,epoch);
   const int header=out.n;out.u(page);out.u(0);
   if(!tr_oom){
    encode_mesh(part,x,z,size,1,out);
    const u32 bytes=out.n-header-8;copy_bytes(out.p+header+4,&bytes,4);
   }
  }
  for(int j=0;j<indices[page].n;++j)remap[indices[page][j]]=0;
  part.release();
 }
 for(int i=0;i<count;++i)indices[i].release();
 remap.release();mesh.release();
 return !tr_oom&&!cancelled(w,epoch);
}
// Inspect the exact extraction stencil, including both sides of a page seam.
// A non-constant single-sign field has no triangles, but its original density
// samples still belong in occupancy snapshots used by later structure edits.
static bool homogeneous_water_brick(const World &w,int x,int y,int z,float &density,bool &constant){
 if(x<2||z<2||y<2||x+5>WORLD||z+5>WORLD||y+5>WORLD_Y)return false;
 bool first=true;i16 minimum=32767,maximum=-32768;
 for(int py=(y-2)>>4;py<=(y+5)>>4;++py)
 for(int pz=(z-2)>>4;pz<=(z+5)>>4;++pz)
 for(int px=(x-2)>>4;px<=(x+5)>>4;++px){
  const int index=w.pages_by_key.get(page_key(px,py,pz));
  if(index<0||!w.pages[index].d)return false;
  const i16 *data=w.pages[index].d;
  const int x0=imx(0,x-2-px*16),x1=imn(15,x+5-px*16);
  for(int sy=imx(0,y-2-py*16);sy<=imn(15,y+5-py*16);++sy)
  for(int sz=imx(0,z-2-pz*16);sz<=imn(15,z+5-pz*16);++sz){
   const i16 *row=data+256*sy+16*sz;
   for(int sx=x0;sx<=x1;++sx){
    minimum=imn(minimum,row[sx]);maximum=imx(maximum,row[sx]);
   }
   if(minimum<0&&maximum>=0)return false;
   first=false;
  }
 }
 constant=minimum==maximum;
 density=float(minimum)/SDF_SCALE;return !first&&(constant||minimum>0||maximum<0);
}
static void water_block_mask(const World &w,int x,int y,int z,Bytes &out){
 u8 solids[64]{};
 if(w.blocks.n)for(int dz=0;dz<4;++dz)for(int dy=0;dy<4;++dy)for(int dx=0;dx<4;++dx)
  solids[dx+4*dy+16*dz]=w.blocks.get(block_key(x+dx,y+dy,z+dz))>0;
 out.raw(solids,sizeof(solids));
}
int water_brick_occupancy(const World &w,int x,int y,int z){
 // Coordinates are region-aligned. The caller owns a sealed authored field.
 // Leave the two world-boundary layers and mixed construction to exact clipping.
 if(x<0||z<0||x>WORLD-4||z>WORLD-4||y<4||y>WORLD_Y-8||x%4||y%4||z%4)return 0;
 float density;bool constant;
 if(!homogeneous_water_brick(w,x,y,z,density,constant))return 0;
 if(density<=0)return 2;
 if(w.blocks.n&&w.block_columns[(x>>5)+64*(z>>5)].n)
  for(int dz=0;dz<4;++dz)for(int dy=0;dy<4;++dy)for(int dx=0;dx<4;++dx)
   if(w.blocks.get(block_key(x+dx,y+dy,z+dz))>0)return 0;
 return 1;
}
// A horizontally invariant lattice produces horizontal terrain intersections.
// Their X/Z half-grid coordinates translate exactly throughout the world. Pin
// absolute Y and all eight authored density layers, including the face halo.
bool water_layer_signature(const World &w,int x,int y,int z,i16 *samples){
 if(x<2||z<2||x>WORLD-5||z>WORLD-5||y<0||y>WORLD_Y-8||x%4||y%4||z%4)return false;
 if(w.blocks.n&&w.block_columns[(x>>5)+64*(z>>5)].n)
  for(int dz=0;dz<4;++dz)for(int dy=0;dy<4;++dy)for(int dx=0;dx<4;++dx)
   if(w.blocks.get(block_key(x+dx,y+dy,z+dz))>0)return false;
 for(int dy=-2;dy<=5;++dy){
  int yy=y+dy;
  if(yy<0){samples[dy+2]=0;continue;}
  const int initial=w.pages_by_key.get(page_key((x-2)>>4,yy>>4,(z-2)>>4));
  if(initial<0||!w.pages[initial].d)return false;
  const i16 value=w.pages[initial].d[((x-2)&15)+16*((z-2)&15)+256*(yy&15)];
  for(int pz=(z-2)>>4;pz<=(z+5)>>4;++pz)for(int px=(x-2)>>4;px<=(x+5)>>4;++px){
   int id=w.pages_by_key.get(page_key(px,yy>>4,pz));
   if(id<0||!w.pages[id].d)return false;
   const i16 *plane=w.pages[id].d+256*(yy&15);
   for(int zz=imx(0,z-2-16*pz);zz<=imn(15,z+5-16*pz);++zz)
    for(int xx=imx(0,x-2-16*px);xx<=imn(15,x+5-16*px);++xx)
     if(plane[xx+16*zz]!=value)return false;
  }
  samples[dy+2]=value;
 }
 return true;
}
// A terrain profile extruded along X or Z has the same local vertices at
// every translation along that axis. Each crossing has a paired crossing
// on the opposite face, so the tangential surface-net coordinate is exactly
// one half. Pin the other two world coordinates and every signed sample in
// their section. Missing pages, constructions and domain edges opt out.
bool water_extrusion_signature(const World &w,int x,int y,int z,i16 *section){
 if(x<2||z<2||x>WORLD-5||z>WORLD-5||y<4||y>WORLD_Y-8||x%4||y%4||z%4)return false;
 if(w.blocks.n&&w.block_columns[(x>>5)+64*(z>>5)].n)
  for(int dz=0;dz<4;++dz)for(int dy=0;dy<4;++dy)for(int dx=0;dx<4;++dx)
   if(w.blocks.get(block_key(x+dx,y+dy,z+dz))>0)return false;
 const int x0=x-2,y0=y-2,z0=z-2,px=x0>>4,py=y0>>4,pz=z0>>4;
 const i16 *pages[8]={};
 for(int yy=py;yy<=(y+5)>>4;++yy)for(int zz=pz;zz<=(z+5)>>4;++zz)for(int xx=px;xx<=(x+5)>>4;++xx){
  int id=w.pages_by_key.get(page_key(xx,yy,zz));if(id<0||!w.pages[id].d)return false;
  pages[(xx-px)+2*(zz-pz)+4*(yy-py)]=w.pages[id].d;
 }
 bool along_x=true,along_z=true;i16 x_profile[64],z_profile[64];
 for(int dy=0;dy<8;++dy)for(int dz=0;dz<8;++dz){
  const int yy=y0+dy,zz=z0+dz,offset=256*(yy&15)+16*(zz&15);
  const auto *row=pages+4*((yy>>4)-py)+2*((zz>>4)-pz);
  const i16 first=row[0][offset+(x0&15)];x_profile[dy*8+dz]=first;
  for(int dx=0;dx<8;++dx){
   const int xx=x0+dx;const i16 sample=row[(xx>>4)-px][offset+(xx&15)];
   if(!dz)z_profile[dy*8+dx]=sample;
   else if(z_profile[dy*8+dx]!=sample)along_z=false;
   if(sample!=first)along_x=false;
   if(!along_x&&!along_z)return false;
  }
 }
 section[0]=i16(y);section[1]=i16(along_x?z+1:-(x+1));
 copy_bytes(section+2,along_x?x_profile:z_profile,64*sizeof(i16));return true;
}
static void water_density_lattice(const World &w,int x,int y,int z,Bytes &out){
 // Water contact consumes one revision of triangles, interpolated density
 // and construction occupancy. A 4 m region spans just 125 terrain nodes.
 float lattice[125];
 for(int dz=0;dz<5;++dz)for(int dy=0;dy<5;++dy)for(int dx=0;dx<5;++dx)
  lattice[dx+5*dy+25*dz]=w.sample(x+dx,imn(y+dy,255),z+dz);
 for(int hz=0;hz<9;++hz)for(int hy=0;hy<9;++hy)for(int hx=0;hx<9;++hx){
  V3 p={mn(x+hx*.5f,__builtin_nextafterf(float(WORLD),0.f)),clampf(y+hy*.5f,1.f,255.f),
        mn(z+hz*.5f,__builtin_nextafterf(float(WORLD),0.f))};
  int ix=fl(p.x)-x,iy=fl(p.y)-y,iz=fl(p.z)-z;
  float dx=p.x-fl(p.x),dy=p.y-fl(p.y),dz=p.z-fl(p.z),value=0;
  for(int k=0;k<8;++k){
   float weight=(k&1?dx:1-dx)*(k&2?dy:1-dy)*(k&4?dz:1-dz);
   if(weight>0)value+=weight*lattice[(ix+(k&1))+5*(iy+((k>>1)&1))+25*(iz+((k>>2)&1))];
  }
  out.f(value);
 }
}
// On a sealed reader this branch is reentrant. It touches neither procedural
// heights nor mutable geometry caches. Mixed or unresident bricks delegate to
// the ordinary revision-checked extractor under its cache lock.
bool read_homogeneous_water(const World &w,int x,int y,int z,u32 revision,u32 epoch,Bytes &out){
 if(revision!=u32(w.revision)||cancelled(w,epoch)||x<0||x>=WORLD||z<0||z>=WORLD||
    y<0||y>=WORLD_Y||x%4||y%4||z%4)return false;
 float density;bool constant;
 if(!homogeneous_water_brick(w,x,y,z,density,constant))return false;
 out.n=0;
 out.u(REPLY_MAGIC);out.u(constant?48:43);out.u(0);out.u(revision);out.u(epoch);out.u(0);out.u(0);
 if(constant)out.f(density);else water_density_lattice(w,x,y,z,out);
 water_block_mask(w,x,y,z,out);return true;
}
void process_request(World&w,const u8*data,int n,Bytes&out){
 Reader r{data,n};u32 cmd=r.u();if(!out.reserve(fixed_edit_reply(cmd)?EDIT_REPLY_CAPACITY:12))return;out.u(REPLY_MAGIC);out.u(cmd);out.u(0);
 if(!r.good){out.p[8]=1;return;}
 if(cmd==0){out.u(w.revision);out.u(w.edits);out.u(w.pages.n);out.u(w.blocks.n);out.u(u32(w.changed_samples));out.u(w.seed);}
 else if(cmd==47){
  const int x=int(r.u()),z=int(r.u()),size=int(r.u());const u32 mask=r.u(),revision=r.u(),epoch=r.u();
  if(!r.good||n!=28||(size!=16&&size!=32)||x<0||z<0||x>=2048||z>=2048||x%size||z%size||
     !mask||(mask>>(size/8*(size/8)))){out.p[8]=1;return;}
  if(revision!=u32(w.revision)||cancelled(w,epoch)){out.p[8]=4;return;}
  if(w.contact_snapshot)w.contact_outside=false;
  out.u(revision);
  if(!build_triangle_pages(w,x,z,size,mask,epoch,out)||(w.contact_snapshot&&w.contact_outside)){
   out.n=12;out.p[8]=tr_oom?2:4;
  }
 }
 else if(cmd==1||cmd==20||cmd==44){
  int ox=int(r.u()),oz=int(r.u()),size=int(r.u()),step=int(r.u());
  u32 epoch=r.at+4<=r.n?r.u():terrain_build_epoch(&w);
  if(!r.good||ox<0||oz<0||ox>=2048||oz>=2048||(size!=16&&size!=32&&size!=64&&size!=128&&size!=256)||(step!=1&&step!=2&&step!=4&&step!=8)){out.p[8]=1;return;}
  Mesh m;
  if(w.contact_snapshot)w.contact_outside=false;
  if(!build_patch(w,ox,oz,size,step,m,epoch,cmd==20,cmd==44)){out.p[8]=4;return;}
  if(w.contact_snapshot&&w.contact_outside){m.release();out.p[8]=4;return;}
  out.u(w.revision);encode_mesh(m,ox,oz,size,step,out);m.release();
 }
 else if(cmd==42){
  int x=int(r.u()),z=int(r.u()),size=int(r.u());
  LocalCut cut;cut.center=r.vec();cut.radius=r.f();cut.shape=int(r.u());
  cut.x0=int(r.u());cut.z0=int(r.u());cut.x1=int(r.u());cut.z1=int(r.u());
  u32 revision=r.u(),epoch=r.u();
  if(!r.good||n!=60||(size!=16&&size!=32)||x<0||z<0||x>WORLD-size||z>WORLD-size||
     cut.x0<0||cut.z0<0||cut.x1>WORLD||cut.z1>WORLD||cut.x0>x||cut.z0>z||
     cut.x1<x+size||cut.z1<z+size||cut.x1-cut.x0>64||cut.z1-cut.z0>64||
     !(cut.radius>=.5f&&cut.radius<=64.f&&cut.center.y>=0&&cut.center.y<=WORLD_Y&&
       cut.center.x>=cut.x0&&cut.center.x<=cut.x1&&cut.center.z>=cut.z0&&cut.center.z<=cut.z1)||
     (cut.shape!=0&&cut.shape!=1)||revision!=u32(w.revision)||cancelled(w,epoch)){out.p[8]=1;return;}
  // Exact construction occupancy stays with the normal edit path.
  for(int cz=z/32;cz<=(z+size-1)/32;cz++)for(int cx=x/32;cx<=(x+size-1)/32;cx++)
   for(int i=0;i<w.block_columns[cx+64*cz].n;i++){
    int bx,by,bz;decode_block(w.block_columns[cx+64*cz][i],bx,by,bz);
    if(bx<x||bx>=x+size||bz<z||bz>=z+size)continue;
    V3 point={bx+.5f,by+.5f,bz+.5f};
    float d=cut.shape==1?box_distance(point,cut.center,cut.radius):length(point-cut.center)-cut.radius;
    if(d<=0){out.p[8]=1;return;}
   }
  Mesh m;bool ok=extract_vertices(w,x,z,size,m,epoch,0,WORLD_Y,nullptr,&cut);
  if(ok){connect_patch(w,x,z,size,m,0,WORLD_Y,&cut);add_blocks(w,x,z,size,m);shade_mesh(w,m,epoch);}
  if(ok&&!tr_oom&&!w.contact_outside&&!cancelled(w,epoch)){out.u(revision);encode_mesh(m,x,z,size,1,out);}
  else out.p[8]=4;
  m.release();
 }
 else if(cmd==2){
  V3 a=r.vec(),b=r.vec();float radius=r.f();int shape=int(r.u()),add=int(r.u()),mat=int(r.u());
  bool contact=shape==3;
  if(!r.good||n!=44||!(radius>=.5f&&radius<=64.f)||(shape!=0&&shape!=1&&!contact)||add<0||add>1||mat<0||mat>3||!(ab(a.x)<=10000&&ab(b.x)<=10000&&ab(a.y)<=10000&&ab(b.y)<=10000&&ab(a.z)<=10000&&ab(b.z)<=10000)||(contact&&(add||radius>1.f||dot(b-a,b-a)>.25f))){out.p[8]=1;return;}
  V3 lo=a,hi=a;int changes=0;u32 removed[16]{};bool found=true;
  bool ok=!contact||contact_brush_center(w,a,b,radius,found);
  if(ok&&found){
   EditHeightCache heights;
   auto *previous=w.edit_height_cache;
   if(!previous&&radius>=12)w.edit_height_cache=&heights;
   ok=w.edit(contact?b:a,b,radius,contact?0:shape,add!=0,u8(mat),lo,hi,changes,1.f,0.f,0.f,removed);
   w.edit_height_cache=previous;
  }
  if(!ok)out.p[8]=2;
  out.u(w.revision);out.u(changes);out.u(w.pages.n);out.u(w.blocks.n);out.vec(lo);out.vec(hi);for(u32 count:removed)out.u(ok?count:0);
 }
 else if(cmd==38){ // One paid lattice unit; the radius cannot create a second solid sample.
  int x=int(r.u()),y=int(r.u()),z=int(r.u()),material=int(r.u());
  if(!r.good||n!=20||x<1||x>=WORLD||z<1||z>=WORLD||y<4||y>=254||(material!=1&&material!=8&&material!=9&&material!=10)){out.p[8]=1;return;}
  V3 center={float(x),float(y),float(z)},lo=center,hi=center;int changes=0;
  bool ok=true;
  if(w.sample(x,y,z)>=0)ok=w.edit(center,center,.75f,0,true,u8(material),lo,hi,changes,1.f,0.f,0.f,nullptr,nullptr,0,0,true);
  if(!ok)out.p[8]=2;out.u(w.revision);out.u(changes);out.u(w.pages.n);out.u(w.blocks.n);out.vec(lo);out.vec(hi);
 }
 else if(cmd==46){
  const u32 revision=r.u(),epoch=r.u();
  const int ox=int(r.u()),oy=int(r.u()),oz=int(r.u());
  if(!r.good||n!=24||ox<0||oy<0||oz<0||ox>WORLD-15||oz>WORLD-15||oy>WORLD_Y-15){out.p[8]=1;return;}
  if(revision!=w.revision||cancelled(w,epoch)){out.p[8]=4;return;}
  // One bit per writable, empty lattice sample. A read for hand reach
  // must never page an evicted field back into memory.
  u8 mask[512]{};
  for(int z=0;z<16;++z){
   if(cancelled(w,epoch)){out.p[8]=4;return;}
   for(int x=0;x<16;++x){
    const int gx=ox+x,gz=oz+z;
    if(gx<1||gx>=WORLD||gz<1||gz>=WORLD)continue;
    float height=0;
    bool have_height=false;
    int last_py=-1;
    const Page *page=nullptr;
    for(int y=0;y<16;++y){
     const int gy=oy+y;
     if(gy<4||gy>=254)continue;
     if((gy>>4)!=last_py){
      last_py=gy>>4;
      const int id=w.pages_by_key.get(page_key(gx>>4,last_py,gz>>4));
      page=id>=0?&w.pages[id]:nullptr;
      if(page&&!page->d){out.p[8]=4;return;}
     }
     bool empty;
     if(page)empty=page->d[(gx&15)+16*((gz&15)+16*(gy&15))]>=0;
     else{
      if(!have_height){height=w.height(float(gx),float(gz));have_height=true;}
      empty=w.base({float(gx),float(gy),float(gz)},height)>=0;
     }
     const int bit=x+16*(y+16*z);
     if(empty)mask[bit>>3]|=u8(1u<<(bit&7));
    }
   }
  }
  out.u(w.revision);out.raw(mask,sizeof(mask));
 }
 else if(cmd==39){
  u32 revision=r.u(),epoch=r.u();V3 point=r.vec(),direction=r.vec();
  float magnitude=length(direction);
  if(!r.good||n!=36||!(point.x>=0&&point.x<=WORLD&&point.z>=0&&point.z<=WORLD&&point.y>=0&&point.y<=WORLD_Y&&magnitude>.5f&&magnitude<1.5f)){out.p[8]=1;return;}
  if(revision!=w.revision||cancelled(w,epoch)){out.p[8]=4;return;}
  int origin[3]={fl(point.x+.5f)-2,fl(point.y+.5f)-2,fl(point.z+.5f)-2},selected[3]{};
  u32 empty[4]{};
  for(int local_z=0;local_z<5;local_z++)for(int local_y=0;local_y<5;local_y++)for(int local_x=0;local_x<5;local_x++){
   int cell_x=origin[0]+local_x,cell_y=origin[1]+local_y,cell_z=origin[2]+local_z;
   if(cell_x<1||cell_x>=WORLD||cell_z<1||cell_z>=WORLD||cell_y<4||cell_y>=254||!(w.sample(cell_x,cell_y,cell_z)>=0))continue;
   int index=local_x+5*(local_y+5*local_z);empty[index/32]|=u32(1)<<(index%32);
  }
  float coordinates[3]={point.x,point.y,point.z},normal[3]={direction.x,direction.y,direction.z};
  int found=terraforest::select_terrain_placement(coordinates,normal,origin,empty,selected);
  if(cancelled(w,epoch)){out.p[8]=4;return;}
  out.u(w.revision);out.u(found==1?1:0);out.vec({float(selected[0]),float(selected[1]),float(selected[2])});
  for(int coordinate:origin)out.u(u32(coordinate));
  for(u32 bits:empty)out.u(bits);
 }
 else if(cmd==41){
  V3 a=r.vec(),b=r.vec();float radius=r.f();u32 shape=r.u(),add=r.u(),material=r.u();
  if(!r.good||n!=44||shape!=4||add!=1||(material!=8&&material!=9)||!(radius>=.5f&&radius<=2.f&&a.y>=b.y&&a.y-b.y<=40.f&&b.y>=4&&a.y<=250&&ab(a.x-b.x)<.001f&&ab(a.z-b.z)<.001f&&a.x>=8&&a.z>=8&&a.x<=WORLD-8&&a.z<=WORLD-8)){out.p[8]=1;return;}
  V3 lo,hi;int changes;bool ok=w.edit(a,b,radius,4,true,u8(material),lo,hi,changes);
  if(!ok)out.p[8]=2;out.u(w.revision);out.u(changes);out.u(w.pages.n);out.u(w.blocks.n);out.vec(lo);out.vec(hi);
 }
 else if(cmd==28){
  V3 a=r.vec(),b=r.vec();float width=r.f(),depth=r.f(),clearance=n>=40?r.f():0;u32 material=n>=44?r.u():4;float shoulder=n>=48?r.f():0;V3 axis={b.x-a.x,0,b.z-a.z};float distance=length(axis);
  const bool bank=n==56;
  u32 profile=n==52||bank?r.u():0;
  const bool verge=bank&&profile==(3|16);
  if(bank&&(r.u()!=0x4b4e4142u||(!verge&&profile!=3)||material!=1||a.y!=b.y||!(shoulder>0&&shoulder<=8&&clearance>0))){out.p[8]=1;return;}
  bool rectangular=(profile&1)!=0,level_caps=(profile&2)!=0;
  bool arched=(profile&8)!=0;
  if(n==52&&(profile==0||profile>15||((profile&4)&&clearance<=0)||(arched&&(profile!=12||shoulder!=0||width<1.5f||clearance<width||clearance>width*1.75f)))){out.p[8]=1;return;}
  float coefficients[256];int curve_count=0,curve_index=0;
  if(n>=72){
   curve_count=int(r.u());curve_index=int(r.u());
   if(curve_count<1||curve_count>64||curve_index<0||curve_index>=curve_count||n!=56+16*curve_count){out.p[8]=1;return;}
   for(int i=0;i<curve_count*4;i++){coefficients[i]=r.f();if(!(ab(coefficients[i])<10000)){out.p[8]=1;return;}}
   for(int i=0;i<curve_count;i++){
    const float*c=coefficients+i*4;
    float tests[5]={0,1,0,0,0};int count=2;
    if(ab(c[0])>1e-8f){float t=-c[1]/(3*c[0]);if(t>0&&t<1)tests[count++]=t;}
    float disc=4*c[1]*c[1]-12*c[0]*c[2];
    if(ab(c[0])>1e-8f&&disc>=0){for(int sign=-1;sign<=1;sign+=2){float t=(-2*c[1]+sign*__builtin_sqrtf(disc))/(6*c[0]);if(t>0&&t<1)tests[count++]=t;}}
    else if(ab(c[1])>1e-8f){float t=-c[2]/(2*c[1]);if(t>0&&t<1)tests[count++]=t;}
    for(int j=0;j<count;j++){float t=tests[j],height=((c[0]*t+c[1])*t+c[2])*t+c[3],slope=(3*c[0]*t*t+2*c[1]*t+c[2])/distance;
     if(!(height>=depth+4&&height+clearance<=250&&ab(slope)<=.25001f)){out.p[8]=1;return;}}
    if(i+1<curve_count&&(ab(c[0]+c[1]+c[2]+c[3]-c[7])>.001f||ab(3*c[0]+2*c[1]+c[2]-c[6])>.001f)){out.p[8]=1;return;}
   }
   const float*c=coefficients+curve_index*4;
   if(ab(a.y-c[3])>.001f||ab(b.y-(c[0]+c[1]+c[2]+c[3]))>.001f){out.p[8]=1;return;}
  }
  // A level, tagged soil pad may cover an industrial lot. Curved roads,
  // verges, legacy packets and clearance cuts keep their original limits.
  const float width_limit=bank&&!verge&&depth==4.f?48.f:16.f;
  if(!r.good||(n!=36&&n!=40&&n!=44&&n!=48&&!profile&&!curve_count)||(rectangular&&ab(a.y-b.y)>.001f)||material<1||material>4||!(shoulder>=0&&shoulder<=16)||!(clearance>=0&&clearance<=16&&mx(a.y,b.y)+clearance<=250&&width>=.5f&&width<=width_limit&&depth>=1.f&&depth<=8.f&&distance>=1.f&&distance<=128.f)||
     !(a.x>=width+5&&a.x<=WORLD-width-5&&b.x>=width+5&&b.x<=WORLD-width-5&&a.z>=width+5&&a.z<=WORLD-width-5&&b.z>=width+5&&b.z<=WORLD-width-5&&a.y>=depth+4&&a.y<=250&&b.y>=depth+4&&b.y<=250&&ab(b.y-a.y)<=distance*.25f)){out.p[8]=1;return;}
  if(!(a.x>=width+shoulder+5&&a.x<=WORLD-width-shoulder-5&&b.x>=width+shoulder+5&&b.x<=WORLD-width-shoulder-5&&a.z>=width+shoulder+5&&a.z<=WORLD-width-shoulder-5&&b.z>=width+shoulder+5&&b.z<=WORLD-width-shoulder-5)){out.p[8]=1;return;}
  V3 lo,hi;int changes;bool ok;
  if(arched){float lift=clearance-width;ok=w.edit(a+V3{0,lift,0},b+V3{0,lift,0},width,8,false,u8(material),lo,hi,changes,lift);}
  else ok=w.edit(a,b,width,verge?10:bank?9:level_caps?(rectangular?7:6):(rectangular?5:2),(profile&4)==0,u8(material),lo,hi,changes,depth,clearance,shoulder,nullptr,curve_count?coefficients:nullptr,curve_count,curve_index);
  if(!ok)out.p[8]=2;out.u(w.revision);out.u(changes);out.u(w.pages.n);out.u(w.blocks.n);out.vec(lo);out.vec(hi);
 }
 else if(cmd==3){
  int x=int(r.u()),y=int(r.u()),z=int(r.u()),material=int(r.u());
  if(!r.good||x<0||x>=WORLD||z<0||z>=WORLD||y<2||y>=255||material<0||material>3){out.p[8]=1;return;}
  u32 key=block_key(x,y,z);int old=w.blocks.get(key);
  if(material==0){
   if(old>=0){w.erase_block(key);if(w.edit_writes)w.edit_writes->append(key-1,TerrainEditWrites::BLOCK);w.revision++;w.edits++;}
   else{V3 c={x+.5f,y+.5f,z+.5f},lo,hi;int changes;if(!w.edit(c,c,.5f,1,false,1,lo,hi,changes)){out.p[8]=2;return;}}
  }else if(old!=material){if(!w.set_block(key,material)){out.p[8]=2;return;}if(w.edit_writes)w.edit_writes->append(key-1,TerrainEditWrites::BLOCK|u32(material));w.revision++;w.edits++;}
  out.u(w.revision);out.u(w.blocks.n);
 }
 else if(cmd==4){bool fast=n==8&&r.u()==3;if((n!=4&&!fast)||!r.good){out.p[8]=1;return;}w.serialize(out,fast);}
 else if(cmd==5){if(!w.deserialize(data+4,n-4))out.p[8]=1;out.u(w.revision);out.u(w.pages.n);out.u(w.blocks.n);}
 else if(cmd==6){int seed=int(r.u());u32 generator=n==12?r.u():1;if(!r.good||(n!=8&&n!=12)||generator<1||generator>MAX_GENERATOR_ID){out.p[8]=1;return;}BuildControl *control=w.build_control;w.release();w=World{};w.build_control=control;w.init(seed,generator);}
 else if(cmd==7){V3 p=r.vec();if(!r.good||!(ab(p.x)<=10000&&ab(p.y)<=10000&&ab(p.z)<=10000)){out.p[8]=1;return;}out.f(w.height(p.x,p.z));out.f(w.sample(fl(p.x),fl(p.y),fl(p.z)));}
 else if(cmd==8){ // Deterministic construction proof; not a replay list.
  int bx=1472,bz=1440,by=int(w.height(float(bx),float(bz)))+1;
  for(int y=0;y<12;y++)for(int z=0;z<24;z++)for(int x=0;x<24;x++)if(y==0||y==11||x==0||x==23||z==0||z==23){if(z==0&&x>=10&&x<=13&&y<5)continue;w.set_block(block_key(bx+x,by+y,bz+z),y==11?3:1);}
  w.revision++;out.u(w.revision);out.vec({float(bx),float(by),float(bz)});
 }else if(cmd==10){
  Map columns;for(int z=0;z<NP;z++)for(int x=0;x<NP;x++)if(w.edit_columns[x+NP*z])columns.put(u32(x+NP*z)+1,1);
  for(int i=0;i<w.blocks.cap;i++)if(w.blocks.p[i].key&&w.blocks.p[i].key!=0xffffffffu){int x,y,z;decode_block(w.blocks.p[i].key,x,y,z);columns.put(u32((x>>4)+NP*(z>>4))+1,1);}
  out.u(columns.n);for(int i=0;i<columns.cap;i++)if(columns.p[i].key&&columns.p[i].key!=0xffffffffu)out.u(columns.p[i].key);columns.release();
 }else if(cmd==11){
  // Refresh illumination on EXISTING geometry, not a terrain rebuild. The main
  // thread supplies immutable positions/normals. No colliders or indices change.
  u32 epoch=r.u(),count=r.u();
  if(!r.good||count>2000000u||(i64(count)*24+12!=n && i64(count)*28+12!=n)){out.p[8]=1;return;}
  if(cancelled(w,epoch)){out.p[8]=4;return;}
  Mesh m;m.v.resize(int(count));
  for(u32 i=0;i<count;i++)m.v[i].p=r.vec();
  for(u32 i=0;i<count;i++)m.v[i].n=r.vec();
  if(i64(count)*28+12==n)for(u32 i=0;i<count;i++)m.v[i].material=r.f();
  shade_visibility(w,m,epoch);
  if(cancelled(w,epoch))out.p[8]=4;
  else {out.u(count);for(u32 i=0;i<count;i++){out.f(m.v[i].sky);out.f(m.v[i].sun);}}
  m.release();
 }else if(cmd==12){
  // Safe from the main thread during native meshing: atomic only, no World access.
  out.u(terrain_cancel_builds(&w));return;
 }else if(cmd==13){out.u(terrain_build_epoch(&w));return;}
 else if(cmd==14){int style=int(r.u());if(!r.good||style<0||style>1){out.p[8]=1;return;}if(w.surface_style!=style)release_geometry_cache(w);w.surface_style=style;out.u(style);}
 else if(cmd==15){out.u(u32(w.light_rays));out.u(u32(w.light_steps));out.u(u32(w.light_unresolved));out.u(u32(w.light_probe_hits));out.u(w.light_samples.n);out.u(w.light_probes.n);}
 else if(cmd==16){
  // No Godot-layout constants here: validated offsets come from RenderingServer.
  u32 count=r.u(),stride=r.u(),uv=r.u(),uv2=r.u(),color=r.u();
  bool overlaps=(uv<uv2+8&&uv2<uv+8)||(uv<color+4&&color<uv+8)||(uv2<color+4&&color<uv2+8);
  if(!r.good||count>2000000u||stride<20||stride>256||uv>stride-8||uv2>stride-8||color>stride-4||overlaps||i64(count)*32+24!=n){out.p[8]=1;return;}
  out.u(count);out.u(stride);int begin=out.n;out.resize(begin+int(count*stride));
  const u8*vis=data+24;const u8*tex=vis+count*8;const u8*rgba=tex+count*8;
  for(u32 i=0;i<count;i++){
   u8*p=out.p+begin+i*stride;copy_bytes(p+uv,vis+i*8,8);copy_bytes(p+uv2,tex+i*8,8);
   Reader channels{rgba+i*16,16};for(int k=0;k<4;k++)p[color+k]=u8(clampf(channels.f(),0,1)*255.f+.5f);
  }
 }
 else if(cmd==17){
  // Bounded natural-root support batch. Evaluate the same interpolated density
  // lattice as the terrain surface, never integer-rounded point probes.
  u32 count=r.u();
  if(!r.good||count==0||count>64||n!=8+int(count)*12){out.p[8]=1;return;}
  V3 points[64];
  for(u32 i=0;i<count;i++){
   points[i]=r.vec();V3 p=points[i];
   if(!r.good||!(p.x>=2&&p.x<1998&&p.z>=2&&p.z<1998&&ab(p.y)<=10000)){out.p[8]=1;return;}
  }
  struct SurfaceSample{int cell_x,cell_y,cell_z;float value;u8 material,flags;};
  SurfaceSample samples[256]{};
  auto lattice_sample=[&](int cell_x,int cell_y,int cell_z,u8*material,bool original){
   u32 slot=hash32(u32(cell_x)*73856093u^u32(cell_y)*83492791u^u32(cell_z)*19349663u^u32(original))&255u;
   auto&cached=samples[slot];
   u8 flags=u8(1|(material?2:0)|(original?4:0));
   if((cached.flags&flags)==flags&&(cached.flags&4)==(flags&4)&&cached.cell_x==cell_x&&cached.cell_y==cell_y&&cached.cell_z==cell_z){
    if(material)*material=cached.material;
    return cached.value;
   }
   float value;u8 surface_material=0;
   if(original){
    V3 corner={float(cell_x),float(cell_y),float(cell_z)};
    float height=w.height(corner.x,corner.z);value=w.base(corner,height);
    if(material)surface_material=w.base_material(corner,height);
   }else value=w.sample(cell_x,cell_y,cell_z,material?&surface_material:nullptr);
   cached={cell_x,cell_y,cell_z,float(quant(value))/SDF_SCALE,surface_material,flags};
   if(material)*material=surface_material;
   return cached.value;
  };
  auto density=[&](V3 p,bool *paved=nullptr,bool original=false){
   int x=fl(p.x),y=fl(p.y),z=fl(p.z);float dx=p.x-x,dy=p.y-y,dz=p.z-z,value=0;
   for(int k=0;k<8;k++){
    float weight=(k&1?dx:1-dx)*(k&2?dy:1-dy)*(k&4?dz:1-dz);
    if(weight<=0)continue;
    u8 material=0;
    float sample=lattice_sample(x+(k&1),y+((k>>1)&1),z+((k>>2)&1),paved?&material:nullptr,original);
    value+=sample*weight;
    if(paved&&sample<0&&material==4)*paved=true;
   }
   return value;
  };
  auto support=[&](V3 &point,bool original){
   bool paved=false;
   if(!(density(point+V3{0,-.35f,0},&paved,original)<0)||paved||!(density(point+V3{0,.35f,0},nullptr,original)>0))return V3{};
   float low=point.y-.35f,high=point.y+.35f;
   float below=density(V3{point.x,low,point.z},nullptr,original),above=density(V3{point.x,high,point.z},nullptr,original);
   float boundary=float(fl(low)+1);
   if(boundary<high){
    float middle=density(V3{point.x,boundary,point.z},nullptr,original);
    if(middle>0){high=boundary;above=middle;}else{low=boundary;below=middle;}
   }
   point.y=low+(high-low)*(-below)/(above-below);
   const float epsilon=.05f;
   return ::normal(V3{density(point+V3{epsilon,0,0},nullptr,original)-density(point-V3{epsilon,0,0},nullptr,original),
    density(point+V3{0,epsilon,0},nullptr,original)-density(point-V3{0,epsilon,0},nullptr,original),
    density(point+V3{0,0,epsilon},nullptr,original)-density(point-V3{0,0,epsilon},nullptr,original)});
  };
  out.u(count);V3 normals[64];
  for(u32 i=0;i<count;i++){
   V3 p=points[i];int x=fl(p.x),z=fl(p.z);float dx=p.x-x,dz=p.z-z;
   float h00=w.height(float(x),float(z)),h10=w.height(float(x+1),float(z));
   float h01=w.height(float(x),float(z+1)),h11=w.height(float(x+1),float(z+1));
   p.y=(h00*(1-dx)+h10*dx)*(1-dz)+(h01*(1-dx)+h11*dx)*dz;
   V3 original_point=p,normal=support(p,false);
   if(normal.y>0){
    int bottom=imx(0,fl(original_point.y-.4f)>>4),top=imn(16,(fl(original_point.y+.4f)+1)>>4);
    u32 heights=((1u<<(top-bottom+1))-1u)<<bottom;bool authored=false;
    for(int depth=fl(p.z-.05f)>>4;depth<=((fl(p.z+.05f)+1)>>4);++depth)
     for(int across=fl(p.x-.05f)>>4;across<=((fl(p.x+.05f)+1)>>4);++across)
      if(w.edit_columns[across+NP*depth]&heights)authored=true;
    if(authored){
     V3 original_normal=support(original_point,true);
     if(original_normal.y<normal.y)normal=original_normal;
    }
   }
   // Dry beach grades into the woodland instead of clearing a rectangle.
   // Placement-time, deterministic grouping; no per-frame vegetation scan.
   if(w.generator_id==COASTAL_REGION_GENERATOR_ID&&p.x<55.f&&ab(p.z-1008.f)<36.f){
    float coverage=smooth(clampf((p.y-40.15f)/4.35f,0.f,1.f));
    float patch=.5f+.5f*noise(p.x/3.f,p.z/3.f,u32(w.seed)+947u);
    if(p.y<=40.15f||patch>coverage)normal=V3{};
   }
   if(surrounding_coast(w.generator_id)&&mn(mn(p.x,p.z),mn(float(WORLD)-p.x,float(WORLD)-p.z))<140.f){
    float coverage=smooth(clampf((p.y-40.15f)/4.35f,0.f,1.f));
    float patch=.5f+.5f*noise(p.x/3.f,p.z/3.f,u32(w.seed)+947u);
    if(p.y<=40.15f||patch>coverage)normal=V3{};
   }
   out.vec(p);normals[i]=normal;
  }
  for(u32 i=0;i<count;i++)out.vec(normals[i]);
 }
 else if(cmd==18){
  u32 enabled=r.u();if(!r.good||n!=8||enabled>1){out.p[8]=1;return;}
  w.profile_mesh=enabled!=0;zero_bytes(w.mesh_stage_ms,sizeof(w.mesh_stage_ms));
 }else if(cmd==19){
  if(n!=4){out.p[8]=1;return;}
  for(float value:w.mesh_stage_ms)out.f(value);
 }
 else if(cmd==45){if(n!=4){out.p[8]=1;return;}out.raw(&w.replayed_triangles,sizeof(w.replayed_triangles));}
 else if(cmd==21){if(n!=4){out.p[8]=1;return;}geometry_cache_stats(w,out);}
 else if(cmd==22){u32 budget=r.u();if(!r.good||n!=8||!configure_geometry_cache(w,budget)){out.p[8]=1;return;}}
 else if(cmd==23||cmd==24){
  // Opt-in density interaction query. The typed bridge serializes world access.
  // Request: from, to, max_cells, expected build epoch. No implicit retry.
  V3 from=r.vec(),to=r.vec();u32 budget=r.u(),epoch=r.u();
  if(!r.good||n!=36||budget==0||budget>8192){out.p[8]=1;return;}
  struct QueryEpoch{const World*world;u32 expected;};QueryEpoch state{&w,epoch};
  terraforest::experimental::RayControl control;control.max_cells=budget;control.context=&state;
  control.cancel=[](void*p){auto&s=*static_cast<QueryEpoch*>(p);return terrain_build_epoch(s.world)!=s.expected;};
  if(control.cancel(control.context)){out.p[8]=4;return;}
  auto hit=terraforest::experimental::trace_world_density(w,from,to,control);
  using terraforest::experimental::RayStatus;
  if(hit.status==RayStatus::cancelled||control.cancel(control.context)){out.p[8]=4;return;}
  if(hit.status==RayStatus::invalid_input){out.p[8]=1;return;}
  // Reply payload: revision, result (0 hit, 1 miss, 2 work limit), cells,
  // fraction, position. The latter two are meaningful only for a hit.
  out.u(w.revision);out.u(hit.status==RayStatus::hit?0:(hit.status==RayStatus::miss?1:2));
  out.u(u32(hit.cells));out.f(float(hit.fraction));out.vec(hit.position);
  if(cmd==24)out.vec(hit.normal);
 }
 else if(cmd==25){
  if(n!=4){out.p[8]=1;return;}
  out.u(w.generator_id);out.u(u32(w.seed));out.u(w.caves.n);
  for(int i=0;i<w.caves.n;i++){out.vec(w.caves[i].a);out.vec(w.caves[i].b);out.f(w.caves[i].r);}
 }
 else if(cmd==26){
  V3 point=r.vec();if(!r.good||n!=16||!(point.x>=0&&point.x<=WORLD&&point.z>=0&&point.z<=WORLD&&point.y>=0&&point.y<WORLD_Y)){out.p[8]=1;return;}
  u8 material=0;float density=w.sample(fl(point.x),fl(point.y),fl(point.z),&material);
  out.u(material);out.f(density);out.f(w.has_geology()?w.ore_weight(point,w.height(point.x,point.z)):0);
 }
 else if(cmd==32||cmd==43||cmd==48||cmd==49){
  // Worker-owned boundary packet for material integration. Reuse the exact
  // full-detail terrain extractor/connectivity, without lighting or LOD.
  // Request: revision, cancellation epoch, aligned 4 m region origin (x,y,z).
  u32 revision=r.u(),epoch=r.u();int x=int(r.u()),y=int(r.u()),z=int(r.u());
  if(!r.good||n!=24||x<0||z<0||x>=WORLD||z>=WORLD||y<0||y>=WORLD_Y||x%4||y%4||z%4){out.p[8]=1;return;}
  if(revision!=w.revision||cancelled(w,epoch)){out.p[8]=4;return;}
  const bool indexed_contact=cmd==49&&w.contact_snapshot&&w.surface_columns;
  if(cmd==48||cmd==49){
   out.p[4]=48;
   if(read_homogeneous_water(w,x,y,z,revision,epoch,out))return;
   cmd=43;out.p[4]=43;
  }
  Mesh m;int ox=imx(0,x-1),oz=imx(0,z-1),yb=imx(0,y-1),ye=imn(WORLD_Y,y+5);
  if(indexed_contact){
   out.u(w.revision);out.u(epoch);
   if(w.surface_columns->read_contacts(w,ox,oz,yb,ye,epoch,out)){
    water_density_lattice(w,x,y,z,out);water_block_mask(w,x,y,z,out);return;
   }
   out.n=12;
  }
  // One-cell ownership halo retains faces crossing the requested region.
  // Frozen edit readers share reconstructed density cells with their renderer
  // and collider. Connectivity keeps the original ownership and vertical halo.
  bool extracted=w.surface_columns&&w.surface_columns->read(w,ox,oz,6,yb,ye,epoch,m.v);
  if(!extracted)extracted=w.contact_snapshot&&has_surface_columns(w,ox,oz,6)
   ?cached_vertices(w,ox,oz,6,m,epoch,yb,ye):extract_vertices(w,ox,oz,6,m,epoch,yb,ye);
  if(!extracted){m.release();out.p[8]=4;return;}
  connect_patch(w,ox,oz,6,m,yb,ye);
  if(cancelled(w,epoch)){m.release();out.p[8]=4;return;}
  out.u(w.revision);out.u(epoch);out.u(m.v.n);out.u(m.i.n);
  for(int i=0;i<m.v.n;i++)out.vec(m.v[i].p);
  for(int i=0;i<m.i.n;i++)out.u(m.i[i]);
  if(cmd==43){
   water_density_lattice(w,x,y,z,out);
   water_block_mask(w,x,y,z,out);
  }
  m.release();
 }
 else if(cmd==29||cmd==30||cmd==31||cmd==33||cmd==40){
  // Bounded read-only site probes. The worker owns the density field; never
  // sample it from the scene thread. Revision mismatch publishes no values.
  u32 revision=r.u(),count=r.u(),depth=cmd==30?r.u():0;
  if(!r.good||count<1||count>512||depth>8||n!=(cmd==30?16:12)+int(count)*12){out.p[8]=1;return;}
  V3 points[512];
  for(u32 i=0;i<count;i++){
   points[i]=r.vec();const V3 &p=points[i];
   if(!(p.x>=0&&p.x<WORLD&&p.z>=0&&p.z<WORLD&&p.y>=(depth?3.f:0.f)&&p.y<WORLD_Y)){out.p[8]=1;return;}
  }
  if(revision!=w.revision){out.p[8]=4;return;}
  out.u(w.revision);out.u(count);
  float paving[512]{};
  // Root below/above probes and neighbouring plants often read the same
  // eight samples. Keep density and material together for this read-only
  // revision and packet. A collision simply replaces the cached corner.
  u32 support_keys[1024];float support_density[1024];u8 support_material[1024];
  if(cmd==40)zero_bytes(support_keys,sizeof(support_keys));
  for(u32 i=0;i<count;i++){
   const V3 &p=points[i];float value=0;bool paved=false;
   if(cmd==33){value=w.blocks.get(block_key(fl(p.x),fl(p.y),fl(p.z)))>0?1.f:0.f;}
   else if(cmd==31||cmd==40){
    // Authored vegetation must use the same interpolated lattice as natural
    // roots (command17), not a floor-rounded nearest corner (command29).
    int x=fl(p.x),y=fl(p.y),z=fl(p.z);float dx=p.x-x,dy=p.y-y,dz=p.z-z;
    for(int k=0;k<8;k++){
     float weight=(k&1?dx:1-dx)*(k&2?dy:1-dy)*(k&4?dz:1-dz);
     if(weight>0){
      int sx=x+(k&1),sy=y+((k>>1)&1),sz=z+((k>>2)&1);
      u8 material=0;float sample;
      if(cmd==40){
       u32 key=1u+u32(sx)+(u32(sz)<<11)+(u32(sy)<<22);
       u32 slot=(key*2654435761u)>>22;
       if(support_keys[slot]!=key){
        support_keys[slot]=key;
        support_density[slot]=w.sample(sx,sy,sz,&support_material[slot]);
       }
       sample=support_density[slot];material=support_material[slot];
      }else sample=w.sample(sx,sy,sz);
      if(cmd==40&&sample<0&&material==4)paved=true;
      value+=weight*sample;
     }
    }
   }else value=w.sample(fl(p.x),fl(p.y),fl(p.z));
   for(u32 down=1;down<=depth;down++)value=mx(value,w.sample(fl(p.x),int(mx(3.f,float(fl(p.y))-down)),fl(p.z)));
   if(cmd==40&&w.blocks.get(block_key(fl(p.x),fl(p.y),fl(p.z)))>0)value=-mx(ab(value),.001f);
   out.f(value);
   if(cmd==40)paving[i]=paved?1.f:0.f;
  }
  if(cmd==40)for(u32 index=0;index<count;++index)out.f(paving[index]);
 }
 else if(cmd==35){
  if(n!=4){out.p[8]=1;return;}
  // Version, count; each record: stable POI id, surface owner, kind,
  // entrance floor, conservative bounds, first primitive, primitive count.
  out.u(1);out.u(w.generator_id>=POI_UNDERGROUND_GENERATOR_ID?1:0);
  if(w.generator_id>=POI_UNDERGROUND_GENERATOR_ID){
   V3 lo={WORLD,WORLD_Y,WORLD},hi={0,0,0};
   for(int i=0;i<w.caves.n;i++){const Cave &c=w.caves[i];
    lo={mn(lo.x,mn(c.a.x,c.b.x)-c.r),mn(lo.y,mn(c.a.y,c.b.y)-c.r),mn(lo.z,mn(c.a.z,c.b.z)-c.r)};
    hi={mx(hi.x,mx(c.a.x,c.b.x)+c.r),mx(hi.y,mx(c.a.y,c.b.y)+c.r),mx(hi.z,mx(c.a.z,c.b.z)+c.r)};
   }
   out.u(1);out.u(2);out.u(1);out.vec(w.caves[0].a-V3{0,5,0});out.vec(lo);out.vec(hi);out.u(0);out.u(w.caves.n);
  }
 }
 else if(cmd==36){
  if(n!=4||w.generator_id<ROUTED_REGION_GENERATOR_ID){out.p[8]=1;return;}
  out.u(4);out.u(25);
  for(int road=0;road<4;road++)for(int k=0;k<25;k++)out.vec(w.road_points[road][k]);
 }
 else if(cmd==37){ // Bounded offline earthworks survey, before settlement/road grading.
  int count=int(r.u());
  if(!r.good||count<1||count>256||n!=8+count*12){out.p[8]=1;return;}
  V3 points[256];
  for(int i=0;i<count;i++){
   points[i]=r.vec();
   if(!(points[i].x>=0&&points[i].x<=2000&&points[i].z>=0&&points[i].z<=2000)){out.p[8]=1;return;}
  }
  for(int i=0;i<count;i++){out.f(w.height(points[i].x,points[i].z,false));out.f(w.height(points[i].x,points[i].z));}
 }
 else if(cmd==34){
  if(n!=4){out.p[8]=1;return;}
  out.u(w.site_count);
  for(int i=0;i<w.site_count;i++){out.vec(w.sites[i].position);out.f(w.sites[i].radius);out.u(i==0?1:2);}
  out.u(w.regional_roads?4:0);
  if(w.regional_roads)for(int i=1;i<5;i++){out.u(0);out.u(i);out.f(4.5f);}
 }
 else if(cmd==27){
  if(n!=4){out.p[8]=1;return;}
  auto section_count=[&](const Basin&b){
   if(w.generator_id<EXTENSIVE_LAKES_GENERATOR_ID)return 1;
   int half=int(__builtin_ceilf((b.half_length*1.05f+2)/2))*2,maximum=256;
   if((w.generator_id==REFINED_ISLAND_GENERATOR_ID||w.generator_id==SHORE_HABITAT_GENERATOR_ID)){
    int across=int(__builtin_ceilf((b.half_width*1.05f+2)/2))*2;
    float bottom=float(fl(b.level-b.depth))-1.f;
    int vertical=int(__builtin_ceilf((b.level-bottom+1.f)/2.f))*2;
    // The catalog's coarse grid is not the physical 0.5 m fill lattice.
    // Split wider basins within the existing 2,097,152-cell fill-job cap.
    maximum=imn(maximum,(2097152/(8*across*2*vertical))/2*2);
   }
   return int(__builtin_ceilf(float(half*2)/maximum));
  };
  int record_count=0;
  for(int i=0;i<w.basin_count;i++)record_count+=section_count(w.basins[i]);
  out.u(record_count);
  for(int i=0;i<w.basin_count;i++){
   const auto &b=w.basins[i];
   if(w.generator_id>=EXTENSIVE_LAKES_GENERATOR_ID){
    // Adjacent even-aligned slices share one regional water store and level.
    // Catalog pages stay bounded; the physical lake is never shortened to fit.
    int half=int(__builtin_ceilf((b.half_length*1.05f+2)/2))*2;
    int across=int(__builtin_ceilf((b.half_width*1.05f+2)/2))*2;
    int parts=section_count(b);float bottom=float(fl(b.level-b.depth))-1.f;
    for(int part=0;part<parts;part++){
     int start=-half+2*((half*part)/parts),end=-half+2*((half*(part+1))/parts),length=end-start;
     int spacing=int(__builtin_ceilf(float(mx(length,across*2))/128.f));
     float s=clampf(0.f,float(start+2),float(end-2)),bend=b.kind==1?.28f*mx(0.f,1.f-s*s/(b.half_length*b.half_length))*b.half_width:0;
     if((w.generator_id==REFINED_ISLAND_GENERATOR_ID||w.generator_id==SHORE_HABITAT_GENERATOR_ID))w.lake_fields[i].source(float(start),float(end),s,bend);
     out.vec({b.x+(b.along_x?start:-across),bottom,b.z+(b.along_x?-across:start)});
     out.u(int(__builtin_ceilf(float(b.along_x?length:across*2)/spacing)));out.u(int(mx(3.f,__builtin_ceilf((b.level-bottom+1.f)/spacing))));out.u(int(__builtin_ceilf(float(b.along_x?across*2:length)/spacing)));out.f(float(spacing));out.f(b.level);
     out.vec({b.x+(b.along_x?s:bend),b.level-.5f,b.z+(b.along_x?bend:s)});
    }
    continue;
   }
   if(b.half_length>0){
    int extent_x=int(__builtin_ceilf((b.along_x?b.half_length:b.half_width)*1.05f+2));
    int extent_z=int(__builtin_ceilf((b.along_x?b.half_width:b.half_length)*1.05f+2));
    float bottom=float(fl(b.level-b.depth))-1.f;
    out.vec({b.x-extent_x,bottom,b.z-extent_z});
    int spacing=int(__builtin_ceilf(float(mx(extent_x,extent_z)*2)/128.f));
    out.u(int(__builtin_ceilf(float(extent_x*2)/spacing)));out.u(int(mx(3.f,__builtin_ceilf((b.level-bottom+1.f)/spacing))));out.u(int(__builtin_ceilf(float(extent_z*2)/spacing)));out.f(float(spacing));out.f(b.level);
    out.vec({b.x,b.level-.5f,b.z});continue;
   }
   if(w.generator_id>=LAKE_WORLD_GENERATOR_ID&&i==0){
    // Catalog spacing defines bounds only; regional water retains 0.5 m cells.
    out.vec({b.x-68.f,float(fl(b.level))-6.f,b.z-68.f});
    out.u(68);out.u(4);out.u(68);out.f(2.f);out.f(b.level);
    out.vec({b.x,b.level-4.f,b.z});continue;
   }
   out.vec({b.x-28.f,float(fl(b.level))-12.f,b.z-28.f});
   out.u(56);out.u(16);out.u(56);out.f(1.f);out.f(b.level);
   out.vec({b.x,b.level-4.f,b.z});
  }
 }
 else out.p[8]=1;
 if(tr_oom)out.p[8]=3;
}
