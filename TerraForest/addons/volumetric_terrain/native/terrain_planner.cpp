#include "terrain_planner.hpp"
#include "terrain_placement_query.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <godot_cpp/variant/vector3i.hpp>
#include <limits>
#include <array>
#include <vector>
#include <algorithm>
#include <cmath>

namespace terraforest {
using namespace godot;
namespace {
constexpr int COUNT=21824;
enum Flag { PRESENT=1,DIRTY=2,VISIBLE=4,SPLIT=8,CHOSEN=16,RETAINED_COARSE=32,VISIBLE_BELOW=64 };
int index_for(Vector3i key) {
    if(key.x<0||key.y<0||key.x>=2048||key.y>=2048)return -1;
    int offset=0;
    for(int size=16;size<=256;size*=2) {
        int width=2048/size;
        if(key.z==size)return key.x%size||key.y%size?-1:offset+(key.y/size)*width+key.x/size;
        offset+=width*width;
    }
    return -1;
}
Dictionary failure() {Dictionary out;out["ok"]=false;return out;}
struct State {
    std::array<uint8_t,COUNT> flags{};
    Array tile_keys;
    bool load(const Dictionary &tiles,const Dictionary &split,const Array &visible) {
        if(tiles.size()>COUNT||split.size()>COUNT||visible.size()>COUNT)return false;
        tile_keys=tiles.keys();
        for(int i=0;i<tile_keys.size();i++) {
            Variant key=tile_keys[i],value=tiles[key];
            if(key.get_type()!=Variant::VECTOR3I||value.get_type()!=Variant::DICTIONARY)return false;
            int index=index_for(key);if(index<0)return false;
            Dictionary tile=value;Variant dirty=tile.get("dirty",false);
            if(dirty.get_type()!=Variant::BOOL)return false;
            flags[index]|=PRESENT|(bool(dirty)?DIRTY:0);
            Vector3i tile_key=key;Variant step=tile.get("step",std::max(1,tile_key.z/32));
            if(step.get_type()!=Variant::INT||int64_t(step)<1||int64_t(step)>8)return false;
            if(int64_t(step)>std::max(1,tile_key.z/32))flags[index]|=RETAINED_COARSE;
        }
        Array split_keys=split.keys();
        for(int i=0;i<split_keys.size();i++) {
            Variant key=split_keys[i],value=split[key];
            if(key.get_type()!=Variant::VECTOR3I||value.get_type()!=Variant::BOOL)return false;
            int index=index_for(key);if(index<0)return false;
            if(bool(value))flags[index]|=SPLIT;
        }
        for(int i=0;i<visible.size();i++) {
            Variant key=visible[i];if(key.get_type()!=Variant::VECTOR3I)return false;
            Vector3i tile=key;
            int index=index_for(tile);if(index<0)return false;flags[index]|=VISIBLE;
            // Index the published cut once. Stop at a shared ancestor:
            // its entire path has already been marked by an earlier tile.
            while(tile.z<256) {
                const int size=tile.z*2;
                tile=Vector3i(tile.x/size*size,tile.y/size*size,size);
                auto &ancestor=flags[index_for(tile)];
                if(ancestor&VISIBLE_BELOW)break;
                ancestor|=VISIBLE_BELOW;
            }
        }
        return true;
    }
};
std::array<Vector3i,4> children(Vector3i key) {
    int half=key.z/2;
    return {Vector3i(key.x,key.y,half),Vector3i(key.x+half,key.y,half),
            Vector3i(key.x,key.y+half,half),Vector3i(key.x+half,key.y+half,half)};
}
double distance(Vector3i key,Vector3 focus,bool collision) {
    double dx=std::max({double(key.x)-focus.x,double(focus.x)-(key.x+key.z),0.0});
    double dz=std::max({double(key.y)-focus.z,double(focus.z)-(key.y+key.z),0.0});
    double dy=collision?0:std::max(0.0,double(focus.y)-256);
    return std::sqrt(dx*dx+dz*dz+dy*dy);
}
struct Request {Vector3i key;double priority;};
void collect(Vector3i key,Vector3 focus,bool collision,State &state,Dictionary &split,Dictionary &wanted,std::vector<Request> &requests,const Vector3 *target=nullptr,const std::vector<Vector3> *travel=nullptr,const Vector3 *view=nullptr,double projection_scale=1.0,size_t local_actors=0) {
    if(key.x>=2000||key.y>=2000)return;
    wanted[key]=true;int index=index_for(key);auto flag=state.flags[index];
    double d=distance(key,focus,collision);bool divide=false;
    if(target)d=std::min(d,distance(key,*target,true));
    if(view)d=std::min(d,distance(key,*view,false)/projection_scale);
    // A full 32 m tile already has one-metre terrain and exposes four
    // collision leaves. Local AI needs those leaves, not another mesh and
    // physics cook for each quadrant. Preserve player/target/travel/view
    // refinement, service peers, clipped world edges and all priorities.
    // Keep an already published split within the existing hysteresis.
    // Dropping live children while an actor still needs the terrain can
    // evict them immediately and cook them again on the player's return.
    const bool share_parent=key.z==32 && key.x+32<=2000 && key.y+32<=2000 &&
                            (flag&(SPLIT|VISIBLE_BELOW))!=(SPLIT|VISIBLE_BELOW);
    double split_distance=d;
    if(travel) {
        const size_t refinement_count=travel->size()-(share_parent?local_actors:0);
        for(size_t i=0;i<refinement_count;++i)d=std::min(d,distance(key,(*travel)[i],collision));
        split_distance=d;
        for(size_t i=refinement_count;i<travel->size();++i)d=std::min(d,distance(key,(*travel)[i],collision));
    }
    if(key.z>16) {
        double radius=key.z==32?48:(key.z==64?100:key.z*1.4);
        divide=split_distance<radius*((flag&SPLIT)?1.30:1.0);split[key]=divide;
        state.flags[index]=(state.flags[index]&~SPLIT)|(divide?SPLIT:0);
    }
    if(!(flag&PRESENT)||(flag&RETAINED_COARSE)||((flag&DIRTY)&&(!divide||(flag&VISIBLE)))) {
        double priority=d+(key.z==256?0:(key.z<=32?20:200));
        if(key.z<=32&&d<25)priority-=5000;
        requests.push_back({key,priority});
    }
    if(divide)for(auto child:children(key))collect(child,focus,collision,state,split,wanted,requests,target,travel,view,projection_scale,local_actors);
}
bool cover(Vector3i key,const State &state,std::vector<Vector3i> &out,bool available=false) {
    if(key.x>=2000||key.y>=2000)return true;
    auto flag=state.flags[index_for(key)];size_t start=out.size();
    bool attempted=(flag&SPLIT)&&key.z>16;
    if(attempted) {
        bool complete=true;
        for(auto child:children(key))if(!cover(child,state,out,available)){complete=false;if(!available)break;}
        if(complete)return true;
        if(!available)out.resize(start);
        // A late coarse arrival must not downgrade an already published fine
        // cut while refinement is still requested. Keep its disjoint partial
        // descendants until complete replacement coverage exists.
        else if(!(flag&VISIBLE)&&(flag&VISIBLE_BELOW))return false;
    }
    // Keep dirty live collision/visuals until their edit transaction publishes;
    // never resurrect a dirty hidden parent while its replacement is pending.
    if((flag&PRESENT)&&(!(flag&DIRTY)||(flag&VISIBLE))) {out.resize(start);out.push_back(key);return true;}
    if(!attempted&&key.z>16) {
        bool complete=true;
        for(auto child:children(key))if(!cover(child,state,out,available)) {
            complete=false;
            if(!available){out.resize(start);return false;}
        }
        return complete;
    }
    return false;
}
void prioritize_coverage(Vector3 focus,bool collision,const State &state,const Dictionary &wanted,std::vector<Request> &pending,double bias=0) {
    // Finish one nearby activation path before accumulating more hidden detail.
    // Sibling coverage at every ancestor is required by cover(); the old
    // distance-only order deferred those 64/128m bridges behind distant detail.
    if(focus.x<=-25||focus.z<=-25||focus.x>=2025||focus.z>=2025)return;
    Vector3i target(-1,-1,16);
    double best=1e30;
    int x0=std::max(0,int(std::floor((focus.x-25)/16))*16);
    int z0=std::max(0,int(std::floor((focus.z-25)/16))*16);
    int x1=std::min(1999,int(std::floor((focus.x+25)/16))*16);
    int z1=std::min(1999,int(std::floor((focus.z+25)/16))*16);
    for(int z=z0;z<=z1;z+=16)for(int x=x0;x<=x1;x+=16) {
        Vector3i key(x,z,16);
        if(!wanted.has(key)||(state.flags[index_for(key)]&VISIBLE)||distance(key,focus,collision)>=25)continue;
        double dx=x+8-focus.x,dz=z+8-focus.z;
        double rank=dx*dx+dz*dz;
        if(focus.x>=x&&focus.x<x+16&&focus.z>=z&&focus.z<z+16)rank=-1;
        if(rank<best){best=rank;target=key;}
    }
    if(target.x<0)return;
    for(auto &request:pending)if(request.key==target)request.priority=std::min(request.priority,-12000+bias);
    std::vector<Vector3i> covered;
    for(Vector3i child=target;child.z<256;) {
        int size=child.z*2;
        Vector3i parent(child.x/size*size,child.y/size*size,size);
        for(auto sibling:children(parent)) {
            if(sibling==child)continue;
            covered.clear();
            if(cover(sibling,state,covered))continue;
            // Preserve the request set. A dirty hidden sibling may need its
            // descendants instead of a parent rebuild; prioritize those too.
            for(auto &request:pending) {
                auto key=request.key;
                if(key.z<=sibling.z&&key.x>=sibling.x&&key.y>=sibling.y&&
                   key.x+key.z<=sibling.x+sibling.z&&key.y+key.z<=sibling.y+sibling.z)
                    request.priority=std::min(request.priority,-11000-key.z+distance(key,focus,collision)*0.01+bias);
            }
        }
        child=parent;
    }
}
}
void NativeTerrainPlanner::_bind_methods() {
    ClassDB::bind_method(D_METHOD("resident_placement_target","point","normal","origin","empty"),&NativeTerrainPlanner::resident_placement_target);
    ClassDB::bind_method(D_METHOD("placement_target","point","normal","origin","empty"),&NativeTerrainPlanner::placement_target);
    ClassDB::bind_method(D_METHOD("requests_navigation","focus","require_collision","velocity","target","points","tiles","split_state","visible_cut","include_coverage","include_eviction","view","projection_scale","service","defer_hidden"),&NativeTerrainPlanner::requests_navigation,DEFVAL(false),DEFVAL(false),DEFVAL(Vector3(INFINITY,INFINITY,INFINITY)),DEFVAL(1.0),DEFVAL(false),DEFVAL(false));
    ClassDB::bind_method(D_METHOD("requests_travel","focus","require_collision","velocity","tiles","split_state","visible_cut"),&NativeTerrainPlanner::requests_travel);
    ClassDB::bind_method(D_METHOD("collision_region_ready","bounds","active_leaves"),&NativeTerrainPlanner::collision_region_ready);
    ClassDB::bind_method(D_METHOD("requests","focus","require_collision","tiles","split_state","visible_cut"),&NativeTerrainPlanner::requests);
    ClassDB::bind_method(D_METHOD("requests_targeted","focus","require_collision","target","tiles","split_state","visible_cut"),&NativeTerrainPlanner::requests_targeted);
    ClassDB::bind_method(D_METHOD("coverage","tiles","split_state","visible_cut"),&NativeTerrainPlanner::coverage);
    ClassDB::bind_method(D_METHOD("coverage_available","tiles","split_state","visible_cut"),&NativeTerrainPlanner::coverage_available);
    ClassDB::bind_method(D_METHOD("summarize_cut","tiles","keys"),&NativeTerrainPlanner::summarize_cut);
    ClassDB::bind_method(D_METHOD("eviction_candidates","tiles","visible_cut","requested_keys"),&NativeTerrainPlanner::eviction_candidates);
}
Dictionary NativeTerrainPlanner::resident_placement_target(Vector3 point,Vector3 normal,Vector3i origin,const PackedByteArray &empty) const {
    Dictionary result;
    result["status"]="outside";
    if(empty.size()!=512||!point.is_finite()||!normal.is_finite()||
       point.x<0||point.x>2000||point.y<0||point.y>256||point.z<0||point.z>2000||
       origin.x<0||origin.x>1985||origin.y<0||origin.y>241||origin.z<0||origin.z>1985)return result;
    const uint8_t *bits=empty.ptr();
    float coordinates[3]={point.x,point.y,point.z},direction[3]={normal.x,normal.y,normal.z};
    int base[3]={origin.x,origin.y,origin.z},cell[3]{};
    int status=select_placement_cell(coordinates,direction,base,16,
        [bits](int index){return bits[index>>3]&(1u<<(index&7));},cell);
    if(status>=0)result["status"]=status==1?"hit":"miss";
    if(status==1)result["cell"]=Vector3i(cell[0],cell[1],cell[2]);
    return result;
}
Dictionary NativeTerrainPlanner::placement_target(Vector3 point,Vector3 normal,Vector3i origin,const PackedByteArray &empty) const {
    Dictionary result;result["status"]="outside";
    if(empty.size()!=16||origin.x<-2||origin.x>2000||origin.z<-2||origin.z>2000||origin.y<-2||origin.y>256)return result;
    uint32_t mask[4];for(int index=0;index<4;index++)mask[index]=uint32_t(empty.decode_u32(index*4));
    float coordinates[3]={point.x,point.y,point.z},direction[3]={normal.x,normal.y,normal.z};
    int base[3]={origin.x,origin.y,origin.z},cell[3]{};
    int status=select_terrain_placement(coordinates,direction,base,mask,cell);
    if(status>=0)result["status"]=status==1?"hit":"miss";
    if(status==1)result["cell"]=Vector3i(cell[0],cell[1],cell[2]);
    return result;
}
bool NativeTerrainPlanner::collision_region_ready(AABB bounds,const Dictionary &active_leaves) const {
    Vector3 start=bounds.position,end=bounds.position+bounds.size;
    if(!start.is_finite()||!bounds.size.is_finite()||!end.is_finite()||bounds.size.x<0||bounds.size.y<0||bounds.size.z<0)return false;
    // Terrain columns span the vertical domain. Include the far boundary cell:
    // a body touching a streaming seam must not rely on its center cell alone.
    if(start.x<0||start.z<0||end.x>=2000||end.z>=2000)return false;
    int x0=int(std::floor(start.x/16)),z0=int(std::floor(start.z/16));
    int x1=int(std::floor(end.x/16)),z1=int(std::floor(end.z/16));
    for(int z=z0;z<=z1;++z)for(int x=x0;x<=x1;++x){
        Variant ready=active_leaves.get(Vector2i(x,z),false);
        if(ready.get_type()!=Variant::BOOL||!bool(ready))return false;
    }
    return true;
}
static Dictionary coverage_from_state(State &state,const Array &visible,bool available);
static Dictionary eviction_from_state(const State &state,const Dictionary &tiles,const Dictionary &requested,int protected_flag);
static Dictionary plan_requests(Vector3 focus,bool collision,const Dictionary &tiles,const Dictionary &previous,const Array &visible,const Vector3 *target,const std::vector<Vector3> *travel=nullptr,bool include_coverage=false,bool include_eviction=false,const Vector3 *view=nullptr,double projection_scale=1.0,bool defer_hidden=false,size_t local_actors=0) {
    State state;if(!focus.is_finite()||(target&&!target->is_finite())||!state.load(tiles,previous,visible))return failure();
    Dictionary split=previous.duplicate(),wanted;
    std::vector<Request> pending;pending.reserve(512);
    for(int z=0;z<2048;z+=256)for(int x=0;x<2048;x+=256)collect(Vector3i(x,z,256),focus,collision,state,split,wanted,pending,target,travel,view,projection_scale,local_actors);
    // Regional clients keep fine coverage when a coarse fallback arrives
    // late. Building an absent, still-split parent cannot change that cut.
    // Keep residency and siblings intact. As soon as the player moves away
    // and this branch coarsens, its fallback is eligible in the same plan.
    if(defer_hidden) {
        pending.erase(std::remove_if(pending.begin(),pending.end(),[&](const Request &request){
            const auto flags=state.flags[index_for(request.key)];
            return (flags&(SPLIT|VISIBLE_BELOW|PRESENT))==(SPLIT|VISIBLE_BELOW);
        }),pending.end());
    }
    prioritize_coverage(target?*target:focus,target?true:collision,state,wanted,pending);
    // Ahead detail is unusable until its sibling coverage can replace the
    // visible ancestor. Finish those dependencies before accumulating more
    // hidden fine meshes, with current-position activation always first.
    if(travel)for(size_t i=0;i<travel->size();++i)
        prioritize_coverage((*travel)[i],collision,state,wanted,pending,2000.0+100.0*i);
    std::vector<Vector3i> covered;
    for(auto &request:pending) {
        const auto key=request.key;
        // A hidden ancestor cannot replace an already visible finer cut.
        // In that case the first missing sibling on each branch is itself
        // coverage, even when the coarse root is already resident. Keep the
        // same requests and leave collision/activation at higher priority.
        const auto flags=state.flags[index_for(key)];
        if((flags&SPLIT)&&(flags&VISIBLE_BELOW))continue;
        if(key.z<256) {
            const int size=key.z*2;
            const Vector3i parent(key.x/size*size,key.y/size*size,size);
            if(!(state.flags[index_for(parent)]&VISIBLE_BELOW))continue;
        }
        covered.clear();
        if(!cover(key,state,covered))
            request.priority=std::min(request.priority,-2000+distance(key,focus,collision)*0.1);
    }
    std::stable_sort(pending.begin(),pending.end(),[](const Request &a,const Request &b){return a.priority<b.priority;});
    TypedArray<Vector3i> keys;keys.resize(pending.size());Dictionary activation;
    for(size_t i=0;i<pending.size();i++) {
        keys[i]=pending[i].key;
        if(pending[i].priority<-10000)activation[pending[i].key]=true;
    }
    Dictionary result;result["ok"]=true;result["requests"]=keys;result["requested_keys"]=wanted;result["split_state"]=split;result["activation_keys"]=activation;
    if(include_coverage)result["coverage"]=coverage_from_state(state,visible,true);
    if(include_eviction)result["eviction"]=eviction_from_state(state,tiles,wanted,include_coverage?CHOSEN:VISIBLE);
    return result;
}
Dictionary NativeTerrainPlanner::requests(Vector3 focus,bool collision,const Dictionary &tiles,const Dictionary &previous,const Array &visible) const {
    return plan_requests(focus,collision,tiles,previous,visible,nullptr);
}
Dictionary NativeTerrainPlanner::requests_navigation(Vector3 focus,bool collision,Vector3 velocity,Vector3 target,const PackedVector3Array &points,const Dictionary &tiles,const Dictionary &previous,const Array &visible,bool include_coverage,bool include_eviction,Vector3 view,double projection_scale,bool service,bool defer_hidden)const{
    if(points.size()>8||!velocity.is_finite()||!std::isfinite(projection_scale)||projection_scale<0.25||projection_scale>2.0||(view!=Vector3(INFINITY,INFINITY,INFINITY)&&!view.is_finite()))return failure();
    std::vector<Vector3> samples;
    velocity.y=0;const double speed=velocity.length(),length=std::min(speed*2,128.0);
    if(length>0){const int count=int(std::ceil(length/32));for(int i=1;i<=count;++i)samples.push_back(focus+velocity/real_t(speed)*real_t(length*i/count));}
    for(int i=0;i<points.size();++i){if(!points[i].is_finite()||points[i].length()>8192||(!service&&points[i].distance_to(focus)>128))return failure();samples.push_back(points[i]);}
    return plan_requests(focus,collision,tiles,previous,visible,target.is_finite()?&target:nullptr,&samples,include_coverage,include_eviction,view.is_finite()?&view:nullptr,projection_scale,defer_hidden,service?0:size_t(points.size()));
}
Dictionary NativeTerrainPlanner::requests_travel(Vector3 focus,bool collision,Vector3 velocity,const Dictionary &tiles,const Dictionary &previous,const Array &visible) const {
    if(!velocity.is_finite())return failure();
    // Two seconds of travel, capped at 128 m. Samples at <=32 m retain a
    // continuous refinement corridor while bounding additional planning work.
    velocity.y=0;
    double speed=velocity.length();
    if(!std::isfinite(speed))return failure();
    double length=std::min(speed*2,128.0);
    std::vector<Vector3> samples;
    if(length>0){
        int count=int(std::ceil(length/32));samples.reserve(count);
        Vector3 direction=velocity/real_t(speed);
        for(int i=1;i<=count;++i)samples.push_back(focus+direction*real_t(length*i/count));
    }
    return plan_requests(focus,collision,tiles,previous,visible,nullptr,&samples);
}
Dictionary NativeTerrainPlanner::requests_targeted(Vector3 focus,bool collision,Vector3 target,const Dictionary &tiles,const Dictionary &previous,const Array &visible) const {
    return plan_requests(focus,collision,tiles,previous,visible,&target);
}
static Dictionary coverage_from_state(State &state,const Array &visible,bool available) {
    std::vector<Vector3i> covered;covered.reserve(512);int roots=0;Dictionary covered_roots;
    for(int z=0;z<2048;z+=256)for(int x=0;x<2048;x+=256) {
        Vector3i root(x,z,256);
        // An absent root is already a coverage hole. Publish valid disjoint
        // descendants there without waiting for siblings across 256 metres.
        // A usable parent remains the fallback until its full replacement is
        // ready: never turn previously covered space into a new hole.
        if(cover(root,state,covered,available)) {++roots;covered_roots[root]=true;}
    }
    TypedArray<Vector3i> keys,hidden;keys.resize(covered.size());
    for(size_t i=0;i<covered.size();i++) {keys[i]=covered[i];state.flags[index_for(covered[i])]|=CHOSEN;}
    for(int i=0;i<visible.size();i++)if(!(state.flags[index_for(visible[i])]&CHOSEN))hidden.push_back(visible[i]);
    Dictionary result;result["ok"]=true;result["keys"]=keys;result["hidden"]=hidden;result["root_coverage"]=roots;result["covered_roots"]=covered_roots;return result;
}
static Dictionary plan_coverage(const Dictionary &tiles,const Dictionary &split,const Array &visible,bool available) {
    State state;if(!state.load(tiles,split,visible))return failure();
    return coverage_from_state(state,visible,available);
}
Dictionary NativeTerrainPlanner::coverage(const Dictionary &tiles,const Dictionary &split,const Array &visible) const {
    return plan_coverage(tiles,split,visible,false);
}
Dictionary NativeTerrainPlanner::coverage_available(const Dictionary &tiles,const Dictionary &split,const Array &visible) const {
    return plan_coverage(tiles,split,visible,true);
}
// Original 0BSD work: derive the publication bookkeeping in one native pass.
// Scene ownership and visibility changes remain on the caller's main thread.
Dictionary NativeTerrainPlanner::summarize_cut(const Dictionary &tiles,const Array &keys) const {
    if(keys.size()>COUNT)return failure();
    Dictionary leaves;TypedArray<Vector3i> activate;int64_t triangles=0;
    // Reuse key Variants: constructing Strings and empty default Dictionaries
    // per owner otherwise consumes most of the cost saved by batching.
    const Variant count_key="triangles",active_key="active",step_key="step";
    const Variant body_key="body",bricks_key="bricks",pages_key="triangle_pages";
    std::array<uint8_t,COUNT> seen{};
    for(int i=0;i<keys.size();++i) {
        const Variant key_value=keys[i];
        if(key_value.get_type()!=Variant::VECTOR3I)return failure();
        const Vector3i key=key_value;const int index=index_for(key);
        if(index<0||seen[index])return failure();
        seen[index]=1;
        const Variant value=tiles.get(key,Variant());
        if(value.get_type()!=Variant::DICTIONARY)return failure();
        const Dictionary tile=value;
        const Variant count=tile.get(count_key,Variant()),active=tile.get(active_key,false),step=tile.get(step_key,1);
        if(count.get_type()!=Variant::INT||int64_t(count)<0||int64_t(count)>std::numeric_limits<int64_t>::max()-triangles||
           active.get_type()!=Variant::BOOL||step.get_type()!=Variant::INT)return failure();
        triangles+=int64_t(count);
        if(!bool(active))activate.push_back(key);
        if(key.z>32||int64_t(step)!=1)continue;
        bool ready=int64_t(count)==0;
        if(!ready) {
            const Variant body=tile.get(body_key,Variant());
            ready=body.get_type()==Variant::OBJECT&&body.get_validated_object()!=nullptr;
        }
        if(!ready) {
            const Variant bricks=tile.get(bricks_key,Variant()),pages=tile.get(pages_key,false);
            if((bricks.get_type()!=Variant::DICTIONARY&&bricks.get_type()!=Variant::NIL)||pages.get_type()!=Variant::BOOL)return failure();
            const int expected=bool(pages)?(key.z/8)*(key.z/8):8;
            ready=bricks.get_type()==Variant::DICTIONARY&&Dictionary(bricks).size()==expected;
        }
        if(ready)for(int z=key.y/16;z<(key.y+key.z)/16;++z)
            for(int x=key.x/16;x<(key.x+key.z)/16;++x)leaves[Vector2i(x,z)]=true;
    }
    Dictionary result;result["ok"]=true;result["active_leaves"]=leaves;
    result["total_triangles"]=triangles;result["activate"]=activate;return result;
}
static Dictionary eviction_from_state(const State &state,const Dictionary &tiles,const Dictionary &requested,int protected_flag) {
    struct Victim {int64_t used;Vector3i key;};std::vector<Victim> victims;
    for(int i=0;i<tiles.size();i++) {
        Vector3i key=state.tile_keys[i];auto flag=state.flags[index_for(key)];
        if(key.z==256||(flag&protected_flag)||requested.has(key))continue;
        Dictionary tile=tiles[key];Variant used=tile.get("used",0);
        if(used.get_type()!=Variant::INT)return failure();
        victims.push_back({int64_t(used),key});
    }
    std::stable_sort(victims.begin(),victims.end(),[](const Victim &a,const Victim &b){return a.used<b.used;});
    TypedArray<Vector3i> keys;keys.resize(victims.size());for(size_t i=0;i<victims.size();i++)keys[i]=victims[i].key;
    Dictionary result;result["ok"]=true;result["keys"]=keys;return result;
}
Dictionary NativeTerrainPlanner::eviction_candidates(const Dictionary &tiles,const Array &visible,const Dictionary &requested) const {
    State state;if(!state.load(tiles,requested,visible))return failure();
    return eviction_from_state(state,tiles,requested,VISIBLE);
}
}
