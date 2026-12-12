// SPDX-License-Identifier: 0BSD
#include "selection.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/vector2i.hpp>
#include <cmath>
#include <algorithm>
using namespace godot;
namespace terraforest {
void NativeVegetationSelection::_bind_methods(){
 ClassDB::bind_method(D_METHOD("upsert_shadow_root","id","transform"),&NativeVegetationSelection::upsert_shadow_root);
 ClassDB::bind_method(D_METHOD("remove_shadow_root","id"),&NativeVegetationSelection::remove_shadow_root);
 ClassDB::bind_method(D_METHOD("prepare_shadow_snapshot","source","origin","span","resolution","sun"),&NativeVegetationSelection::prepare_shadow_snapshot);
 ClassDB::bind_method(D_METHOD("prepare_shadow_mask","renderer","origin","span","resolution","sun"),&NativeVegetationSelection::prepare_shadow_mask);
 ClassDB::bind_method(D_METHOD("build_shadow_mask"),&NativeVegetationSelection::build_shadow_mask);
 ClassDB::bind_method(D_METHOD("shadow_mask","renderer","origin","span","resolution","sun"),&NativeVegetationSelection::shadow_mask);
 ClassDB::bind_method(D_METHOD("flush","renderer"),&NativeVegetationSelection::flush);
 ClassDB::bind_method(D_METHOD("select","renderer","eye","projection","time","instant"),&NativeVegetationSelection::select);
 ClassDB::bind_method(D_METHOD("clear"),&NativeVegetationSelection::clear);
 ClassDB::bind_method(D_METHOD("erase","id"),&NativeVegetationSelection::erase);
 ClassDB::bind_method(D_METHOD("queue_stats"),&NativeVegetationSelection::queue_stats);
}
// Bounded distant canopy projection. No terrain rays, per-tree draw calls or
// additional shadow-map pass. Max-composition is stable under owner ordering.
PackedByteArray NativeVegetationSelection::shadow_mask(Object *f,Vector3 origin,double span,int resolution,Vector3 sun){
 return prepare_shadow_mask(f,origin,span,resolution,sun)?build_shadow_mask():PackedByteArray();
}
bool NativeVegetationSelection::upsert_shadow_root(int64_t id,const Transform3D &transform){
 if(!transform.is_finite())return false;
 auto found=canopy_slots.find(id);
 if(found!=canopy_slots.end()){canopy_roots[found->second]=transform;return true;}
 canopy_slots.emplace(id,canopy_roots.size());canopy_ids.push_back(id);canopy_roots.push_back(transform);return true;
}
void NativeVegetationSelection::remove_shadow_root(int64_t id){
 auto found=canopy_slots.find(id);if(found==canopy_slots.end())return;
 const size_t slot=found->second,last=canopy_roots.size()-1;
 if(slot!=last){canopy_roots[slot]=canopy_roots[last];canopy_ids[slot]=canopy_ids[last];canopy_slots[canopy_ids[slot]]=slot;}
 canopy_roots.pop_back();canopy_ids.pop_back();canopy_slots.erase(found);
}
bool NativeVegetationSelection::prepare_shadow_snapshot(Object *source,Vector3 origin,double span,int resolution,Vector3 sun){
 shadow_roots.clear();shadow_resolution=0;
 auto *index=Object::cast_to<NativeVegetationSelection>(source);
 if(!index||!origin.is_finite()||!sun.is_finite()||sun.y<.15||!std::isfinite(span)||span<64||span>2048||resolution<16||resolution>256||index->canopy_roots.size()>65536)return false;
 // Copy on the owner thread. Later edits cannot change a running worker's input.
 shadow_roots=index->canopy_roots;
 shadow_origin=origin;shadow_sun=sun;shadow_span=span;shadow_resolution=resolution;return true;
}
bool NativeVegetationSelection::prepare_shadow_mask(Object *f,Vector3 origin,double span,int resolution,Vector3 sun){
 shadow_roots.clear();shadow_resolution=0;
 if(!f||!origin.is_finite()||!sun.is_finite()||sun.y<.15||!std::isfinite(span)||span<64||span>2048||resolution<16||resolution>256)return false;
 Dictionary roots=f->get("roots");if(roots.size()>65536)return false;
 shadow_roots.reserve(roots.size());Array ids=roots.keys();
 for(int i=0;i<ids.size();++i){Dictionary row=roots[ids[i]];shadow_roots.push_back(row["t"]);}
 shadow_origin=origin;shadow_sun=sun;shadow_span=span;shadow_resolution=resolution;return true;
}
PackedByteArray NativeVegetationSelection::build_shadow_mask()const{
 PackedByteArray pixels;if(!shadow_resolution)return pixels;
 const int resolution=shadow_resolution;const double span=shadow_span;
 const Vector3 origin=shadow_origin,sun=shadow_sun;
 pixels.resize(resolution*resolution);pixels.fill(0);auto *out=pixels.ptrw();
 const double texel=span/resolution;
 for(const auto &t:shadow_roots){
  double scale=t.basis.get_column(0).length();
  if(!t.origin.is_finite()||!std::isfinite(scale)||scale<.05||scale>10)continue;
  Vector2 root(t.origin.x,t.origin.z),axis(-sun.x/sun.y*9*scale,-sun.z/sun.y*9*scale);
  Vector2 a=root+axis*.25,b=root+axis;double radius=std::max(2.,3.5*scale),length2=(b-a).length_squared();
  int x0=std::max(0,int(std::floor((std::min(a.x,b.x)-radius-origin.x)/texel))),x1=std::min(resolution-1,int(std::ceil((std::max(a.x,b.x)+radius-origin.x)/texel)));
  int z0=std::max(0,int(std::floor((std::min(a.y,b.y)-radius-origin.z)/texel))),z1=std::min(resolution-1,int(std::ceil((std::max(a.y,b.y)+radius-origin.z)/texel)));
  for(int z=z0;z<=z1;++z)for(int x=x0;x<=x1;++x){
   Vector2 p(origin.x+(x+.5)*texel,origin.z+(z+.5)*texel);
   double along=length2>.001?std::clamp(double((p-a).dot(b-a))/length2,0.,1.):0.;
   double r=(p-(a+(b-a)*along)).length()/radius;if(r>=1)continue;
   uint8_t value=uint8_t(std::round(255*(1-r*r)*(1-r*r)));
   out[z*resolution+x]=std::max(out[z*resolution+x],value);
  }
 }
 return pixels;
}
// Resetting LOD decisions must retain distant canopy membership.
void NativeVegetationSelection::clear(){events={};live.clear();travel=0;}
void NativeVegetationSelection::erase(int64_t id){live.erase(id);}
void NativeVegetationSelection::schedule(int64_t id,double slack){Event e{travel+std::max(0.0,slack-0.02),id,++serial};live[id]=e;events.push(e);}
Dictionary NativeVegetationSelection::queue_stats()const{Dictionary d;d["records"]=int64_t(events.size());d["live"]=int64_t(live.size());return d;}
static int desired(double px,int current,bool reference){
 if(reference)return current==0?(px>=75?0:1):(px>95?0:1);
 if(current==0)return px>=180?0:(px<70?2:1);
 if(current==1)return px>220?0:(px<70?2:1);
 return px>220?0:(px>90?1:2);
}
static int mask(int a,int b){return (a>=0?1<<a:0)|(b>=0?1<<b:0);}
void NativeVegetationSelection::select(Object *f,Vector3 eye,double projection,double time,bool instant){
 if(!f||!eye.is_finite()||!std::isfinite(projection)||projection<=0||!std::isfinite(time))return;
 const uint64_t started=Time::get_singleton()->get_ticks_usec();
 Dictionary roots=f->get("roots"),cells=f->get("cells"),moving=f->get("moving"),dirty=f->get("dirty"),dirty_rows=f->get("dirty_rows"),invalid=f->get("_invalid_decisions"),audit_pending=f->get("_audit_pending"),stats=f->get("stats"),previous=f->get("previous_neighborhood");
 const bool reference=f->get("reference"),audit=f->get("audit_enabled");
 const double reach_base=f->get("shadow_reach"),scale_max=f->get("max_scale"),guard=f->get("membership_guard_m");
 const Vector3 last_eye=f->get("last_eye");
 const double height=18.4712715;
 // Projected size crosses a threshold p at distance height * scale * projection / p.
 // Even the largest tree at the lowest threshold moves its boundary by at most
 // projection_travel. Charge that in addition to camera travel, so a landing
 // pulse expires only decisions which could change. Shadow thresholds are fixed.
 const double last_projection=f->get("last_projection");
 const double max_radius_per_pixel=height*scale_max/70.0;
 const double projection_travel=max_radius_per_pixel*std::abs(projection-last_projection);
 // On a large zoom, rebuilding avoids popping a queue full of expired entries.
 const bool reset=bool(f->get("changed"))||instant||last_projection<=0||projection_travel>=32.0;
 if(reset){clear();invalid.clear();}else travel+=last_eye.distance_to(eye)+projection_travel;
 const double radius=std::max(reach_base+30.0,height*scale_max*projection/70.0)+guard+6.0;
 // Match the script's single-precision Vector3 arithmetic before binning.
 const Vector3 low=eye-Vector3(radius,0,radius),high=eye+Vector3(radius,0,radius);
 const Vector2i lo(std::floor(low.x/128.0),std::floor(low.z/128.0)),hi(std::floor(high.x/128.0),std::floor(high.z/128.0));
 Dictionary current,due;
 for(int z=lo.y;z<=hi.y;++z)for(int x=lo.x;x<=hi.x;++x){Vector2i k(x,z);if(cells.has(k))current[k]=true;}
 int64_t popped=0;
 while(!events.empty()&&events.top().distance<=travel){
  const Event e=events.top();events.pop();++popped;
  auto it=live.find(e.id);if(it==live.end()||it->second.token!=e.token)continue;
  live.erase(it);
  if(roots.has(e.id)){Dictionary row=roots[e.id];if(current.has(row["key"]))due[e.id]=true;}
 }
 Array invalid_ids=invalid.keys();
 for(int i=0;i<invalid_ids.size();++i){Variant id=invalid_ids[i];if(roots.has(id)){Dictionary row=roots[id];if(current.has(row["key"]))due[id]=true;}}
 invalid.clear();Dictionary visit=current.duplicate();Array old_keys=previous.keys();
 for(int i=0;i<old_keys.size();++i)visit[old_keys[i]]=true;
 int64_t reused=0;Array keys=visit.keys();
 for(int i=0;i<keys.size();++i){Variant k=keys[i];if(!cells.has(k))continue;
  if(reset||current.has(k)!=previous.has(k)){
   Array rows=f->call("_members",cells[k]);for(int j=0;j<rows.size();++j){Dictionary row=rows[j];due[row["id"]]=true;}
  }else ++reused;
 }
 auto mark=[&](Dictionary row,int bits){
  Variant id=row["id"],key=row["key"];
  invalid[id]=true;if(audit)audit_pending[id]=true;
  if(cells.has(key)){Dictionary cell=cells[key];cell["certificate_valid"]=false;}
  dirty[key]=int64_t(dirty.get(key,0))|bits;
  if(!dirty_rows.has(key))dirty_rows[key]=Dictionary();
  Dictionary changes=dirty_rows[key];changes[id]=int64_t(changes.get(id,0))|bits;
 };
 Array ids=due.keys();
 for(int i=0;i<ids.size();++i){
  const int64_t id=ids[i];Dictionary row=roots[id];
  const bool nearby=current.has(row["key"]);
  const double scale=row["scale"],dist=eye.distance_to(Vector3(row["center"])),root_dist=eye.distance_to(Transform3D(row["t"]).origin),size_factor=height*scale*projection;
  int lod=int64_t(row["lod"]),next=int64_t(row["next"]),shadow=int64_t(row["shadow"]),shadow_next=int64_t(row["shadow_next"]);
  if(next==-1){
   int want=desired(size_factor/std::max(dist,0.1),lod,reference);if(!nearby)want=reference?1:2;
   if(want!=lod){mark(row,mask(lod,want));if(instant){row["lod"]=want;lod=want;}else{row["next"]=want;next=want;row["time"]=time;moving[id]=true;}}
  }
  const double reach=reach_base+20.0*scale,band=reference?58.0:32.0,threshold=shadow==3?band+3:band-3;
  int want=dist<reach?4:-1;if(root_dist<threshold)want=3;
  if(shadow_next==-2&&want!=shadow){mark(row,mask(shadow,want));if(instant){row["shadow"]=want;shadow=want;}else{row["shadow_next"]=want;shadow_next=want;row["shadow_time"]=time;moving[id]=true;}}
  invalid.erase(id);
  if(!nearby){erase(id);continue;}
  double slack=0;
  if(next==-1&&shadow_next==-2){
   const double visual_dist=std::max(dist,0.1);
   if(reference)slack=std::abs(visual_dist-size_factor/(lod==0?75.0:95.0));
   else if(lod==0)slack=std::abs(visual_dist-size_factor/180.0);
   else if(lod==1)slack=std::min(std::abs(visual_dist-size_factor/220.0),std::abs(visual_dist-size_factor/70.0));
   else slack=std::abs(visual_dist-size_factor/90.0);
   slack=std::min(slack,std::abs(dist-reach));slack=std::min(slack,std::abs(root_dist-(shadow==3?band+3:band-3)));
  }
  schedule(id,slack);
 }
 if(events.size()>4*live.size()+1024){events={};for(const auto &entry:live)events.push(entry.second);}
 stats["selection_checked"]=int64_t(stats["selection_checked"])+due.size();
 stats["selection_skipped_cells"]=int64_t(stats["selection_skipped_cells"])+reused;
 stats["event_pops"]=int64_t(stats.get("event_pops",0))+popped;
 stats["event_queue_records"]=int64_t(events.size());stats["live_certificates"]=int64_t(live.size());
 stats["selection_jobs"]=int64_t(stats["selection_jobs"])+1;stats["tested_rows"]=due.size();
 stats["selection_us"]=int64_t(Time::get_singleton()->get_ticks_usec()-started);
 f->set("previous_neighborhood",current);f->set("last_eye",eye);f->set("last_projection",projection);f->set("changed",false);f->set("membership_changed",false);
}
}
