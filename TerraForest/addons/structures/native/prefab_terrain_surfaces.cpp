// SPDX-License-Identifier: 0BSD
#include "block_prefab.hpp"
#include "block_shapes.hpp"
#include <algorithm>
#include <map>
#include <tuple>

namespace terraforest {
namespace {
// Same oriented convex geometry as collision/picking. These are conservative
// surface probes, not a second shape catalogue or a terrain-rendering offset.
using Hulls=std::vector<std::vector<ShapePlane>>;
Hulls hulls(int word) {
    Hulls result;
    visit_shape_hulls(block_shape(word),[&](){result.emplace_back();},[&](Vector3 normal,double offset){
        Vector3 rotated=orient_block_vector(normal,block_rotation(word)),center(.5,.5,.5);
        result.back().push_back({rotated,offset+rotated.dot(center)-normal.dot(center)});
    },[](){});
    return result;
}
bool contains(const Hulls &shapes,Vector3 point) {
    for(const auto &shape:shapes){bool inside=true;for(const auto &plane:shape)if(plane.normal.dot(point)>plane.offset+1e-6){inside=false;break;}if(inside)return true;}
    return false;
}
const std::vector<Vector3> &surface_template(int word) {
    static thread_local std::map<int,std::vector<Vector3>> cache;
    word=block_word(block_shape(word),block_rotation(word),0);
    auto found=cache.find(word);if(found!=cache.end())return found->second;
    auto &points=cache[word];const auto shapes=hulls(word);
    // Full footprint flat slabs need nine probes. Other shapes include eighths
    // to exercise stair treads, thin trims and all supported mount orientations.
    std::vector<float> grid=block_shape(word)==1||block_shape(word)==2||block_shape(word)==8?
        std::vector<float>{.001f,.5f,.999f}:std::vector<float>{.001f,.125f,.25f,.375f,.5f,.625f,.75f,.875f,.999f};
    for(float x:grid)for(float z:grid){
        double top=-1;
        for(const auto &shape:shapes){
            double low=0,high=1;bool hit=true;
            for(const auto &plane:shape){
                double remainder=plane.offset-plane.normal.x*x-plane.normal.z*z;
                if(std::abs(plane.normal.y)<1e-8){if(remainder<-1e-7){hit=false;break;}}
                else if(plane.normal.y>0)high=std::min(high,remainder/plane.normal.y);
                else low=std::max(low,remainder/plane.normal.y);
            }
            if(hit&&high-low>1e-5)top=std::max(top,high);
        }
        if(top>=0)points.emplace_back(x,float(top),z);
    }
    return points;
}
}
void NativeBlockPrefab::cache_terrain_surfaces(int band) const {
    if(terrain_surface_revision==definition_revision&&terrain_surface_band==band)return;
    terrain_surface_revision=definition_revision;terrain_surface_band=band;
    terrain_surface_probes.clear();terrain_surface_overflow=false;
    if(band<0||band>4095){terrain_surface_overflow=true;return;}
    auto less=[](const PrefabCell &a,const PrefabCell &b){return std::tie(a.x,a.y,a.z)<std::tie(b.x,b.y,b.z);};
    std::map<int,Hulls> shape_cache;
    for(const auto &cell:cells){
        if(cell.y>band)continue;
        for(Vector3 surface:surface_template(cell.word)){
            Vector3 point=Vector3(cell.x,cell.y,cell.z)+surface;
            Vector3 above=point+Vector3(0,.001,0);
            PrefabCell key{int(std::floor(above.x)),int(std::floor(above.y)),int(std::floor(above.z)),0};
            auto other=std::lower_bound(cells.begin(),cells.end(),key,less);
            if(other!=cells.end()&&other->x==key.x&&other->y==key.y&&other->z==key.z){
                auto found=shape_cache.find(other->word);
                if(found==shape_cache.end())found=shape_cache.emplace(other->word,hulls(other->word)).first;
                if(contains(found->second,above-Vector3(key.x,key.y,key.z)))continue;
            }
            // Positive air 2 cm below the visible surface establishes separation;
            // testing half a metre above the slab cannot detect coplanar soil.
            point.y-=.02f;terrain_surface_probes.push_back(point);
            if(terrain_surface_probes.size()>1048576){terrain_surface_probes.clear();terrain_surface_overflow=true;return;}
        }
    }
}
int64_t NativeBlockPrefab::terrain_surface_sample_count(int band) const {
    cache_terrain_surfaces(band);return terrain_surface_overflow?-1:int64_t(terrain_surface_probes.size());
}
PackedVector3Array NativeBlockPrefab::terrain_surface_samples(Vector3i origin,int turns,int64_t offset,int limit,int band) const {
    PackedVector3Array result;
    if(turns<0||turns>3||offset<0||limit<1||limit>512)return result;
    for(int axis=0;axis<3;++axis)if(origin[axis]<-1044480||origin[axis]>1044480)return result;
    int64_t total=terrain_surface_sample_count(band);if(total<0||offset>=total)return result;
    int count=int(std::min(int64_t(limit),total-offset));result.resize(count);
    for(int i=0;i<count;++i){Vector3 point=terrain_surface_probes[offset+i];for(int turn=0;turn<turns;++turn)point=Vector3(1-point.z,point.y,point.x);result.set(i,Vector3(origin)+point);}
    return result;
}
Dictionary NativeBlockPrefab::terrain_surface_clearance(Vector3i origin,int turns,int band,bool merge_rows) const {
    Dictionary result;result["ok"]=false;
    for(int axis=0;axis<3;++axis)if(origin[axis]<-1044480||origin[axis]>1044480){result["reason"]="Surface clearance origin outside limits";return result;}
    if(turns<0||turns>3||terrain_surface_sample_count(band)<0){result["reason"]="Invalid or excessive surface clearance geometry";return result;}
    // Compile the lowest visible surface per cell column into horizontal runs.
    // Subtraction only: never fill an intentionally hollow/unsupported volume.
    std::map<std::pair<int,int>,float> columns;
    for(Vector3 point:terrain_surface_probes){
        for(int turn=0;turn<turns;++turn)point=Vector3(1-point.z,point.y,point.x);
        point+=Vector3(origin);auto key=std::make_pair(int(std::floor(point.z)),int(std::floor(point.x)));
        float height=point.y+.02f-.125f;auto found=columns.find(key);
        if(found==columns.end()||height<found->second)columns[key]=height;
    }
    // Stacked levels and hull orientation have already been resolved. Only
    // adjacent rows with identical endpoints and exactly the same bed can
    // form a rectangle. Their union has the same 1/8 m reveal on every edge.
    struct Run {int left,right,first,last;float bed;};
    std::vector<Run> runs;
    std::map<std::pair<int,int>,size_t> latest;
    Array segments;
    auto emit=[&](const Run &r){
        const float center=(r.first+r.last+1)*.5f,width=(r.last-r.first+1)*.5f+.125f;
        const Vector3 start(r.left-.125f,r.bed,center),finish(r.right+1.125f,r.bed,center);
        Dictionary s;s["start"]=start;s["finish"]=finish;s["half_width"]=width;
        s["depth"]=1.;s["clearance"]=4.;s["shoulder"]=0.;s["material"]=1;
        s["rectangular"]=true;s["cut_only"]=true;s["phase"]="surface_clearance";
        // Keep the original survey envelope. A rectangular mask grows in
        // Z only, unlike the round end caps of a road.
        s["bounds"]=AABB(start-Vector3(.625f,1,width),finish-start+Vector3(1.25f,5,2*width));
        segments.append(s);
    };
    int rows=0;
    for(auto it=columns.begin();it!=columns.end();){
        int z=it->first.first,first=it->first.second,last=first;float y=it->second;++it;
        while(it!=columns.end()&&it->first.first==z&&it->first.second==last+1&&std::abs(it->second-y)<1e-5&&last-first<118){last=it->first.second;++it;}
        if(first<7||last>1992||z<7||z>1992||y<5||y>246||++rows>4096){result["reason"]="Surface clearance exceeds world or segment limits";return result;}
        if(!merge_rows){emit({first,last,z,z,y});continue;}
        auto [pos,added]=latest.emplace(std::make_pair(first,last),runs.size());
        if(!added){
            Run &prev=runs[pos->second];
            const float width=(z-prev.first+1)*.5f+.125f;
            // Each brush must still fit the terrain editor's unchanged
            // width and border limits. Start a new strip if it would not.
            if(prev.last+1==z&&prev.bed==y&&width<=16&&first-.125f>=5+width&&last+1.125f<=1995-width){
                prev.last=z;
                continue;
            }
            pos->second=runs.size();
        }
        runs.push_back({first,last,z,z,y});
    }
    for(const Run &r:runs)emit(r);
    result["ok"]=true;result["segments"]=segments;return result;
}
}
