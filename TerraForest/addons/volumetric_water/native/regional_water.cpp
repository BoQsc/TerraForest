// SPDX-License-Identifier: 0BSD
#include <bitset>
#include <map>
#include <set>
#include <cstring>
#include <cstdio>
#include "regional_water.hpp"
#include "water_volume_query.hpp"
#include "water_density_air.hpp"
#include "water_boundary.hpp"
#include "water_level_section.hpp"
#include "water_mesh_key.hpp"
#include "water_terrain_distance.hpp"
#include "water_packet.hpp"
#include "lake_catalog.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/worker_thread_pool.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/mesh_instance3d.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <algorithm>
#include <limits>
#include <cmath>
#include <vector>
#include <queue>
#include <optional>
#include <godot_cpp/variant/packed_float64_array.hpp>
using namespace godot;
namespace terraforest {
static const Vector3i directions[6]={{0,-1,0},{1,0,0},{-1,0,0},{0,0,1},{0,0,-1},{0,1,0}};
static bool reply_ok(const PackedByteArray &p,int size){return p.size()==size&&p.decode_u32(0)==0x32505254&&p.decode_u32(8)==0;}
void NativeRegionalWater::Region::index_intervals() {
    intervals={};
    if(brick_geometry!=WaterBrickGeometry::mixed)return;
    // Hold const handles throughout classification. Reading through writable
    // handles would detach the old terrain unnecessarily on the worker.
    const Region &r=*this;
    const WaterLatticeSigns signs(r.density);
    for(int z=0;z<8;++z)for(int y=0;y<8;++y){
        const int row=y+8*z;
        for(int x=0;x<8;++x){
            const int i=8*row+x, column=x+8*z;
            if(r.floor[i]==r.ceiling[i])intervals.closed[column]|=1u<<y;
            else if(r.has_density&&(signs.air[row]&(1u<<x))&&
                    !(contacts&&contacts->index[i])&&!(structures&&structures->cells[i]))
                intervals.air[column]|=1u<<y;
        }
    }
}
void NativeWaterTerrainBatch::_bind_methods(){
    ClassDB::bind_method(D_METHOD("configure","patches"),&NativeWaterTerrainBatch::configure);
    ClassDB::bind_method(D_METHOD("sample_terrain","core","budget","revision","epoch"),&NativeWaterTerrainBatch::sample_terrain);
}
bool NativeWaterTerrainBatch::configure(const Array &input){
    if(!patches.empty()||input.is_empty()||input.size()>32)return false;
    std::vector<Ref<NativeWaterTerrainPatch>> staged;
    for(int i=0;i<input.size();++i){
        Ref<NativeWaterTerrainPatch> p=input[i];
        if(p.is_null()||int64_t(p->statistics()["status"])!=0)return false;
        for(const auto &other:staged)if(other==p)return false;
        staged.push_back(p);
    }
    patches=std::move(staged);return true;
}
int64_t NativeWaterTerrainBatch::sample_terrain(Object *core,int64_t budget,int64_t rev,int64_t cancel){
    if(patches.empty()||!core||budget<1||budget>2048)return -1;
    if(revision<0){revision=rev;epoch=cancel;}
    if(revision!=rev||epoch!=cancel)return -4;
    if(cursor==patches.size())return 1;
    // One patch slice per invocation preserves the existing worker time bound.
    // The terrain queue requeues status 0 without a main-thread/frame roundtrip.
    int64_t status=patches[cursor]->sample_terrain(core,budget,rev,cancel);
    if(status<0)return status;
    if(status==1)++cursor;
    return cursor==patches.size()?1:0;
}
void NativeWaterTerrainPatch::_bind_methods(){
    ClassDB::bind_method(D_METHOD("configure","coordinate"),&NativeWaterTerrainPatch::configure);
    ClassDB::bind_method(D_METHOD("set_structure_hulls","hulls"),&NativeWaterTerrainPatch::set_structure_hulls);
    ClassDB::bind_method(D_METHOD("sample_terrain","core","budget","revision","epoch"),&NativeWaterTerrainPatch::sample_terrain);
    ClassDB::bind_method(D_METHOD("statistics"),&NativeWaterTerrainPatch::statistics);
    ClassDB::bind_method(D_METHOD("prepare_cached"),&NativeWaterTerrainPatch::prepare_cached);
    ClassDB::bind_method(D_METHOD("cancel_cached"),&NativeWaterTerrainPatch::cancel_cached);
}
bool NativeWaterTerrainPatch::configure(const Vector3i &p){
    if(status!=-1||p.x<0||p.x>=500||p.z<0||p.z>=500||p.y<0||p.y>=64)return false;
    coord=p;status=0;return true;
}
bool NativeWaterTerrainPatch::set_structure_hulls(const Array &input){
    if(status!=0||cursor||input.size()>2048)return false;
    std::vector<std::vector<WaterSolidClip::Plane>> staged;
    for(int i=0;i<input.size();++i){if(input[i].get_type()!=Variant::PACKED_FLOAT64_ARRAY)return false;
        PackedFloat64Array p=input[i];if(p.size()<16||p.size()%4||p.size()>128*4)return false;
        std::vector<WaterSolidClip::Plane> hull;
        for(int j=0;j<p.size();j+=4){WaterSolidClip::Plane plane{{p[j],p[j+1],p[j+2]},p[j+3]};
            if(!WaterSolidClip::valid(plane)||std::abs(plane.normal.dot(plane.normal)-1)>1e-5||std::abs(plane.offset)>10000000)return false;hull.push_back(plane);}
        staged.push_back(std::move(hull));
    }
    structure_hulls=std::move(staged);return true;
}
int64_t NativeWaterTerrainPatch::prepare_structures(){
    if(structure_hulls.empty()&&!structure_only&&!general_terrain)return status=1;
    if(!structures)structures=std::make_shared<StructureWaterContacts>();
    const uint64_t start=Time::get_singleton()->get_ticks_usec();
    while(structure_cursor<512){
        if(cached_cancelled.load(std::memory_order_relaxed))return status=-4;
        int i=structure_cursor++,x=i%8,y=(i/8)%8,z=i/64;
        if(!structure_only&&structure_hulls.empty()&&!(general_rows[i/8]&(1u<<x)))continue;
        if(structure_only){
            Vector3 origin=Vector3(coord)*4+Vector3(x,y,z)*.5;
            if(!AABB(origin,Vector3(.5,.5,.5)).intersects(structure_edit_bounds))continue;
            auto removed=std::move(structures->cells[i]);
            if(removed&&std::find(structures->cells.begin(),structures->cells.end(),removed)==structures->cells.end())
                structures->bytes-=removed->bytes();
        }
        if(floor[i]==ceiling[i])continue;
        float d[8];for(int c=0;c<8;++c)d[c]=density[x+(c&1)+9*(y+((c>>1)&1))+81*(z+((c>>2)&1))];
        auto base=WaterCellProfile::make(d,true,floor[i],ceiling[i]);
        if(contacts)contacts->attach(base,i);
        const bool general=!base.cut&&std::any_of(d,d+8,[](float value){return value>0;})&&std::any_of(d,d+8,[](float value){return value<=0;});
        if(!general&&!base.capacity())continue;
        WaterSolidClip::Point origin{coord.x*4+x*.5,coord.y*4+y*.5,coord.z*4+z*.5};
        std::vector<std::vector<WaterSolidClip::Plane>> solids;
        for(const auto &h:structure_hulls){std::vector<WaterSolidClip::Plane> local;bool outside=false;
            for(auto p:h){p.offset-=p.normal.dot(origin);auto n=p.normal;
                double minimum=std::min(0.0,n.x*.5)+std::min(0.0,n.y*.5)+std::min(0.0,n.z*.5);
                if(minimum>=p.offset-1e-10){outside=true;break;}local.push_back(p);}
            if(!outside)solids.push_back(std::move(local));
        }
        if(general||!solids.empty()){
            const bool terrain_only=general&&solids.empty();
            std::array<uint32_t,8> identity;
            if(terrain_only){
                std::memcpy(identity.data(),d,sizeof(d));
                auto found=density_profiles.find(identity);
                if(found!=density_profiles.end()){structures->cells[i]=found->second;continue;}
            }
            WaterSolidClip::Pieces pieces;
            if(general){
                if(!water_density_air(d,pieces))return status=-2;
                if(!solids.empty()&&coord.y<10){
                    WaterSolidProfile terrain_shape;if(!terrain_shape.prepare(pieces))return status=-2;
                    terrain_ocean_capacity[i]=uint64_t(std::floor(terrain_shape.capacity()*1000000+1e-7));
                }
                for(const auto &solid:solids){WaterSolidClip::Pieces next;if(!WaterSolidClip::subtract(pieces,solid,next))return status=-2;pieces=std::move(next);}
            }else{
                if(!solids.empty()&&coord.y<10)terrain_ocean_capacity[i]=base.capacity();
                if(!base.solid_remainder(500,solids,pieces))return status=-2;
            }
            if(general||std::abs(WaterSolidClip::volume(pieces)*1000000-base.volume(500))>.001){
                auto cache=std::make_shared<WaterSolidProfile>();if(!cache->prepare(pieces))return status=-2;
                structures->bytes+=cache->bytes();if(structures->bytes>4*1024*1024)return status=-2;structures->cells[i]=cache;
                if(terrain_only)density_profiles.emplace(identity,cache);
            }
        }
        if(Time::get_singleton()->get_ticks_usec()-start>=1000)return 0;
    }
    structure_hulls.clear();density_profiles.clear();return status=1;
}
int64_t NativeWaterTerrainPatch::sample_terrain(Object *core,int64_t budget,int64_t rev,int64_t cancel){
    return sample_boundary(core,budget,rev,cancel,nullptr);
}
void NativeWaterTerrainPatch::classify_uniform_terrain(){
    if(!structure_hulls.empty()||structure_only||contacts||structures)return;
    if(std::all_of(floor.begin(),floor.end(),[](auto h){return h==0;}))brick_geometry=WaterBrickGeometry::air;
    else if(std::all_of(floor.begin(),floor.end(),[](auto h){return h==500;}))brick_geometry=WaterBrickGeometry::solid;
}
int64_t NativeWaterTerrainPatch::sample_boundary(Object *core,int64_t budget,int64_t rev,int64_t cancel,const PackedByteArray *packet){
    if(status!=0||!core||budget<1||budget>2048)return status;
    if(revision<0){revision=rev;epoch=cancel;}
    if(revision!=rev||epoch!=cancel)return status=-4;
    if(terrain_prepared)return prepare_structures();
    if(boundary.is_empty()){
        if(packet)boundary=*packet;
        else{
            const bool native_field=core->is_class("TerrainFieldReader")||core->is_class("TerrainCore");
            const int opcode=budget>=729&&native_field?(core->is_class("TerrainFieldReader")?49:48):32;
            PackedByteArray query;query.resize(24);query.encode_u32(0,opcode);query.encode_u32(4,rev);query.encode_u32(8,cancel);
            query.encode_u32(12,coord.x*4);query.encode_u32(16,coord.y*4);query.encode_u32(20,coord.z*4);
            boundary=core->call("execute",query);
        }
        if(boundary.size()<28||boundary.decode_u32(0)!=0x32505254||boundary.decode_u32(8)||boundary.decode_u32(12)!=uint64_t(rev)||boundary.decode_u32(16)!=uint64_t(cancel))return status=-4;
        uint32_t vertices=boundary.decode_u32(20),indices=boundary.decode_u32(24);
        if(boundary.decode_u32(4)==48){
            if(vertices||indices||boundary.size()!=96)return status=-2;
            const float value=boundary.decode_float(28);
            if(!std::isfinite(value))return status=-2;
            density.fill(value);cursor=729;floor.fill(value>0?0:500);ceiling.fill(500);
            if(value>0)for(int i=0;i<512;++i){
                const int x=i%8,y=(i/8)%8,z=i/64;
                if(coord.y*8+y<2||coord.y*8+y>=509||boundary[32+x/2+4*(y/2)+16*(z/2)])floor[i]=500;
            }
            classify_uniform_terrain();boundary=PackedByteArray();terrain_prepared=true;return prepare_structures();
        }
        if(vertices>4096||indices>24576||indices%3||boundary.size()!=28+int64_t(vertices)*12+int64_t(indices)*4+(boundary.decode_u32(4)==43?729*4+64:0))return status=-2;
        const uint8_t *indices_at=boundary.ptr()+28+vertices*12;
        for(uint32_t i=0;i<indices;++i)if(water_u32(indices_at+i*4)>=vertices)return status=-2;
    }
    const bool local_packet=boundary.decode_u32(4)==43;
    if(local_packet){
        const int at=boundary.size()-64-729*4;
        const auto *raw=boundary.ptr();
        for(int i=0;i<729;++i){density[i]=water_f32(raw+at+i*4);if(!std::isfinite(density[i]))return status=-2;}
        cursor=729;
        // One sign across the pinned lattice and no boundary triangles
        // certify the whole patch. Explicit cubes and structure hulls still
        // clip open cells, including at the world's vertical limits.
        if(boundary.decode_u32(24)==0){
            const bool air=std::all_of(density.begin(),density.end(),[](float v){return v>0;});
            const bool solid=!air&&std::all_of(density.begin(),density.end(),[](float v){return v<=0;});
            if(air||solid){
                floor.fill(solid?500:0);ceiling.fill(500);
                if(air)for(int i=0;i<512;++i){
                    const int x=(i%8)/2,y=(i/8)%8,z=i/64,cell_y=coord.y*8+y;
                    if(cell_y<2||cell_y>=509||raw[at+729*4+x+4*(y/2)+16*(z/2)])floor[i]=500;
                }
                classify_uniform_terrain();boundary=PackedByteArray();terrain_prepared=true;
                return prepare_structures();
            }
        }
    }else{
        // The backend pins the terrain revision and cancel epoch around every call.
        // One native interpolated batch (<=256 points), rather than a script call per sample.
        const uint64_t started=Time::get_singleton()->get_ticks_usec();
        const int count=std::min({int(budget),512,729-cursor});
        PackedByteArray command;command.resize(12+count*12);command.encode_u32(0,31);command.encode_u32(4,rev);command.encode_u32(8,count);
        for(int j=0;j<count;++j){int i=cursor+j;Vector3 p=Vector3(coord)*4.0+Vector3(i%9,(i/9)%9,i/81)*0.5;
            p.y=std::clamp(double(p.y),1.0,255.0);
            // The last region owns lattice nodes on x/z=2000, while the terrain
            // probe protocol accepts positions strictly inside its domain. Sample
            // the one-ULP interior limit; exact contact geometry still comes from
            // the authoritative boundary packet. Never retry this as a stale edit.
            p.x=std::min(p.x,std::nextafter(2000.f,0.f));
            p.z=std::min(p.z,std::nextafter(2000.f,0.f));
            command.encode_float(12+j*12,p.x);command.encode_float(16+j*12,p.y);command.encode_float(20+j*12,p.z);}
        const PackedByteArray reply=core->call("execute",command);
        if(!reply_ok(reply,20+count*4)||reply.decode_u32(12)!=uint64_t(rev)||reply.decode_u32(16)!=uint64_t(count))return status=-4;
        for(int j=0;j<count;++j){float d=reply.decode_float(20+j*4);if(!std::isfinite(d))return status=-2;density[cursor++]=d;}
        if(cursor<729){if(budget>count&&Time::get_singleton()->get_ticks_usec()-started<1500)return sample_terrain(core,budget-count,rev,cancel);return 0;}
    }
    // The raw trilinear density can protrude beyond its extracted boundary
    // (particularly a single deposited lattice sample). Reconstruct its narrow
    // band from the same terrain triangles rendered/collided by the game.
    // Triangle-local lattice bounds keep this off the scene thread and bounded.
    std::array<float,729> nearest;nearest.fill(.75f*.75f);
    std::array<float,729> signed_distance{};
    const uint32_t mesh_vertices=boundary.decode_u32(20),mesh_indices=boundary.decode_u32(24);
    const auto *raw=boundary.ptr(),*indices_at=raw+28+12*mesh_vertices;
    std::vector<Vector3> positions(mesh_vertices);
    for(uint32_t i=0;i<mesh_vertices;++i){
        const int at=28+12*i;
        positions[i]=Vector3(water_f32(raw+at),water_f32(raw+at+4),water_f32(raw+at+8));
        if(!positions[i].is_finite())return status=-2;
    }
    const Vector3 origin=Vector3(coord)*4;
    const uint32_t words=(mesh_indices/3+63)/64;
    // A 4 m receiver has 64 horizontal water columns. Index the projected
    // support once while visiting the real triangles for distance queries.
    // One bit per triangle per column bounds scratch to 64 KiB at the
    // packet limit. Bit order is the canonical terrain triangle order.
    std::vector<uint64_t> floor_candidates(64*words);
    for(uint32_t triangle=0;triangle<mesh_indices;triangle+=3){
        Vector3 p[3];for(int j=0;j<3;++j)p[j]=positions[water_u32(indices_at+(triangle+j)*4)]-origin;
        const auto minimum=p[0].min(p[1]).min(p[2]),maximum=p[0].max(p[1]).max(p[2]);
        const int left=int(std::floor(std::clamp(double(minimum.x)*2.,0.,8.)));
        const int right=int(std::ceil(std::clamp(double(maximum.x)*2.,0.,8.)));
        const int north=int(std::floor(std::clamp(double(minimum.z)*2.,0.,8.)));
        const int south=int(std::ceil(std::clamp(double(maximum.z)*2.,0.,8.)));
        const uint32_t id=triangle/3;
        for(int z=north;z<south;++z)for(int x=left;x<right;++x)
            floor_candidates[(x+8*z)*words+id/64]|=uint64_t(1)<<(id%64);
        auto normal=(p[2]-p[0]).cross(p[1]-p[0]);if(normal.length_squared()<1e-16)continue;normal.normalize();
        const WaterContactTriangle contact(p[0],p[1],p[2]);
        auto lo=((minimum-Vector3(.75,.75,.75))*2).ceil().max(Vector3());
        auto hi=((maximum+Vector3(.75,.75,.75))*2).floor().min(Vector3(8,8,8));
        for(int z=int(lo.z);z<=int(hi.z);++z)for(int y=int(lo.y);y<=int(hi.y);++y){
            contact.row(int(lo.x),int(hi.x),y,z,[&](int x,Vector3 match){
                const int i=x+9*y+81*z;
                const auto delta=Vector3(x,y,z)*.5f-match;
                const float distance=delta.length_squared();
                if(distance<nearest[i]-1e-8){nearest[i]=distance;signed_distance[i]=delta.dot(normal);}
                else if(std::abs(distance-nearest[i])<1e-8)signed_distance[i]+=delta.dot(normal);
            });
        }
    }
    for(int i=0;i<729;++i)if(nearest[i]<.75f*.75f)
        density[i]=(signed_distance[i]<0?-1.f:1.f)*std::sqrt(nearest[i]);
    const WaterLatticeSigns signs(density);
    for(int z=0;z<8;++z)for(int y=0;y<8;++y)for(int x=0;x<8;++x){
        const int i=x+8*y+64*z;
        if(coord.y*8+y<2||coord.y*8+y>=509){floor[i]=ceiling[i]=500;continue;}
        if(!(signs.mixed[i/8]&(1u<<x))){
            floor[i]=(signs.air[i/8]&(1u<<x))?0:500;
            ceiling[i]=500;
            continue;
        }
        // Intersection of the four vertical air intervals. This deliberately
        // errs toward solid support: no leakage through a thin diagonal wall.
        // A 0.5 m grid cannot resolve sub-cell tunnels or overhangs.
        double lo=0,hi=500;
        for(int dz=0;dz<2;++dz)for(int dx=0;dx<2;++dx){
            double a=density[x+dx+9*y+81*(z+dz)],b=density[x+dx+9*(y+1)+81*(z+dz)];
            if(a<=0&&b<=0){lo=500;hi=0;}
            else if(a<=0)lo=std::max(lo,500*(-a)/(b-a));
            else if(b<=0)hi=std::min(hi,500*a/(a-b));
        }
        floor[i]=uint16_t(std::clamp(int(std::ceil(lo)),0,500));
        ceiling[i]=uint16_t(std::clamp(int(std::floor(hi)),int(floor[i]),500));
        // The four-column intersection may be empty even when a sloping
        // floor leaves a large triangular air wedge in this cell. Preserve
        // that shaped interval; explicit cubes are closed separately below.
        float corners[8];for(int c=0;c<8;++c)corners[c]=density[x+(c&1)+9*(y+((c>>1)&1))+81*(z+((c>>2)&1))];
        const auto shaped=WaterCellProfile::make(corners,true,floor[i],ceiling[i]);
        if(shaped.cut&&shaped.capacity()>0){floor[i]=0;ceiling[i]=500;}
        if(!shaped.cut){
            floor[i]=0;ceiling[i]=500;general_terrain=true;general_rows[i/8]|=1u<<x;
        }
    }
    // Explicit one-metre terrain cubes are separate from smooth density.
    // Query cell centres on the same pinned worker revision.
    if(local_packet){
        const int at=boundary.size()-64;
        for(int i=0;i<512;++i){
            int x=(i%8)/2,y=((i/8)%8)/2,z=(i/64)/2;
            if(raw[at+x+4*y+16*z])floor[i]=ceiling[i]=500;
        }
    }else{
        PackedByteArray blocks;blocks.resize(12+512*12);blocks.encode_u32(0,33);blocks.encode_u32(4,rev);blocks.encode_u32(8,512);
        for(int i=0;i<512;++i){Vector3 p=Vector3(coord)*4.0+Vector3(i%8,(i/8)%8,i/64)*.5+Vector3(.25,.25,.25);
            blocks.encode_float(12+i*12,p.x);blocks.encode_float(16+i*12,p.y);blocks.encode_float(20+i*12,p.z);}
        PackedByteArray occupied=core->call("execute",blocks);
        if(!reply_ok(occupied,20+512*4)||occupied.decode_u32(12)!=uint64_t(rev))return status=-4;
        for(int i=0;i<512;++i)if(occupied.decode_float(20+i*4)>0)floor[i]=ceiling[i]=500;
    }
    // Retain the terrain triangles themselves, clipped only in X/Z. No
    // conversion to another density grid or four-corner floor approximation.
    auto prepared=std::make_shared<TerrainWaterContacts>();
    using Point=WaterCellProfile::Point;using Triangle=WaterCellProfile::Triangle;
    for(int z=0;z<8;++z)for(int x=0;x<8;++x){
        std::vector<Triangle> column;double area=0,min_y=1e30,max_y=-1e30;
        for(uint32_t word=0;word<words;++word){
          auto mask=floor_candidates[(x+8*z)*words+word];
          while(mask){
            const uint32_t i=3*(64*word+__builtin_ctzll(mask));
            mask&=mask-1;
            Point polygon[12],next[12];int count=3;
            for(int j=0;j<3;++j){Vector3 p=positions[water_u32(indices_at+(i+j)*4)];polygon[j]={(p.x-coord.x*4)*2-x,(p.z-coord.z*4)*2-z,p.y*1000};}
            double det=(polygon[1].x-polygon[0].x)*(polygon[2].z-polygon[0].z)-(polygon[1].z-polygon[0].z)*(polygon[2].x-polygon[0].x);
            if(det<=1e-10)continue; // Only floor-facing terrain; ceilings remain closed by occupancy.
            for(int plane=0;plane<4&&count;++plane){
                auto distance=[&](Point p){return plane==0?p.x:plane==1?1-p.x:plane==2?p.z:1-p.z;};
                int size=0;for(int j=0;j<count;++j){Point a=polygon[j],b=polygon[(j+1)%count];double av=distance(a),bv=distance(b);
                    if(av>=0)next[size++]=a;
                    if((av>=0)!=(bv>=0)){double t=av/(av-bv);next[size++]={a.x+t*(b.x-a.x),a.z+t*(b.z-a.z),a.y+t*(b.y-a.y)};}}
                count=size;std::copy(next,next+count,polygon);
            }
            for(int j=1;j+1<count;++j){Triangle t{polygon[0],polygon[j],polygon[j+1]};auto a=t[0],b=t[1],c=t[2];double part=std::abs((b.x-a.x)*(c.z-a.z)-(b.z-a.z)*(c.x-a.x))*0.5;
                if(part<1e-12)continue;area+=part;column.push_back(t);for(auto p:t){min_y=std::min(min_y,p.y);max_y=std::max(max_y,p.y);}}
          }
        }
        // Multiple floors in one column and incomplete/vertical boundaries need
        // full solid clipping; never pretend their overlapping projections fit.
        if(std::abs(area-1)>1e-5||column.size()>128)continue;
        for(int y=0;y<8;++y){double bottom=(coord.y*8+y)*500.0;
            if(min_y>=bottom+1500||max_y<=bottom-1000)continue;
            float d[8];for(int c=0;c<8;++c)d[c]=density[x+(c&1)+9*(y+((c>>1)&1))+81*(z+((c>>2)&1))];
            int cell=x+8*y+64*z;if(floor[cell]==ceiling[cell])continue;auto original=WaterCellProfile::make(d,true,floor[cell],ceiling[cell]);if(!original.cut)continue;
            if(max_y<=bottom&&original.maximum()<=0&&original.ceiling==500)continue;
            if(min_y>=bottom+500&&original.capacity()==0)continue;
            auto out=column;for(auto &t:out)for(auto &p:t)p.y-=bottom;
            // Contact packets store float32 vertices. Compute capacities from
            // that same geometry before assigning water: rounding only on save
            // can reduce a cell by one ml and falsely wake a whole lake on load.
            for(auto &triangle:out)for(auto &point:triangle){point.x=float(point.x);point.z=float(point.z);point.y=float(point.y);}
            prepared->add(cell,std::move(out));
        }
    }
    if(!prepared->floors.empty()){prepared->seal();contacts=prepared;}
    boundary=PackedByteArray();terrain_prepared=true;
    return prepare_structures();
}
void NativeWaterTerrainPatch::cancel_cached(){cached_cancelled.store(true,std::memory_order_relaxed);}
void NativeWaterTerrainPatch::prepare_cached(){
    cached_started_us=Time::get_singleton()->get_ticks_usec();
    if(!structure_only||!terrain_prepared||status!=0){status=-2;return;}
    // Immutable cached terrain and private hulls only: no live terrain core,
    // world store, scene tree or inventory access from the pool worker.
    while(status==0)prepare_structures();
    cached_worker_us=Time::get_singleton()->get_ticks_usec()-cached_started_us;
}
Dictionary NativeWaterTerrainPatch::statistics() const {Dictionary d;d["status"]=status;d["coordinate"]=coord;d["sampled_nodes"]=cursor;d["cached_started_us"]=int64_t(cached_started_us);d["cached_worker_us"]=int64_t(cached_worker_us);return d;}


void NativeRegionalWater::_bind_methods(){
    ClassDB::bind_method(D_METHOD("set_replay_capture","enabled"),&NativeRegionalWater::set_replay_capture);
    ClassDB::bind_method(D_METHOD("capture_replay_delta","coordinates"),&NativeRegionalWater::capture_replay_delta);
    ClassDB::bind_method(D_METHOD("freeze_replay_delta","coordinates"),&NativeRegionalWater::freeze_replay_delta);
    ClassDB::bind_method(D_METHOD("prepare_replay_delta","data"),&NativeRegionalWater::prepare_replay_delta);
    ClassDB::bind_method(D_METHOD("water_patch_state"),&NativeRegionalWater::water_patch_state);
    ClassDB::bind_method(D_METHOD("capture_water_patch","origin","size","revision","owner"),&NativeRegionalWater::capture_water_patch);
    ClassDB::bind_method(D_METHOD("validate_water_patch","data"),&NativeRegionalWater::validate_water_patch);
    ClassDB::bind_method(D_METHOD("restore_water_patch","data","revision","owner"),&NativeRegionalWater::restore_water_patch);
    ClassDB::bind_method(D_METHOD("set_surrounding_ocean","enabled"),&NativeRegionalWater::set_surrounding_ocean);
    ClassDB::bind_method(D_METHOD("ocean_publication_mask"),&NativeRegionalWater::ocean_publication_mask);
    ClassDB::bind_method(D_METHOD("update_ocean_residency","center","budget"),&NativeRegionalWater::update_ocean_residency);
    ClassDB::bind_method(D_METHOD("prepare_ocean_edit","bounds"),&NativeRegionalWater::prepare_ocean_edit);
    ClassDB::bind_method(D_METHOD("prepare_ocean_edit_status","bounds"),&NativeRegionalWater::prepare_ocean_edit_status);
    ClassDB::bind_method(D_METHOD("get_ocean_edit_remaining"),&NativeRegionalWater::get_ocean_edit_remaining);
    ClassDB::bind_method(D_METHOD("raycast_vacancy","from","to"),&NativeRegionalWater::raycast_vacancy);
    ClassDB::bind_method(D_METHOD("cell_geometry","point"),&NativeRegionalWater::cell_geometry);
    ClassDB::bind_method(D_METHOD("next_requests","limit","ocean_only"),&NativeRegionalWater::next_requests,DEFVAL(true));
    ClassDB::bind_method(D_METHOD("pending_edit_patches"),&NativeRegionalWater::pending_edit_patches);
    ClassDB::bind_method(D_METHOD("capture_local_edit","wide","planned"),&NativeRegionalWater::capture_local_edit,DEFVAL(false),DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("owns_edit_input","edit"),&NativeRegionalWater::owns_edit_input);
    ClassDB::bind_method(D_METHOD("accept_local_edit","edit"),&NativeRegionalWater::accept_local_edit);
    ClassDB::bind_method(D_METHOD("next_request"),&NativeRegionalWater::next_request);
    ClassDB::bind_method(D_METHOD("accept_patch","patch"),&NativeRegionalWater::accept_patch);
    ClassDB::bind_method(D_METHOD("set_western_ocean","enabled"),&NativeRegionalWater::set_western_ocean);
    ClassDB::bind_method(D_METHOD("invalidate","bounds","replace_water","ticket"),&NativeRegionalWater::invalidate,DEFVAL(false),DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("invalidate_buildings","bounds"),&NativeRegionalWater::invalidate_buildings);
    ClassDB::bind_method(D_METHOD("reuse_building_occupancy","patch"),&NativeRegionalWater::reuse_building_occupancy);
    ClassDB::bind_method(D_METHOD("advance","budget","seconds"),&NativeRegionalWater::advance,DEFVAL(1.0/60.0));
    ClassDB::bind_method(D_METHOD("settle_after_edit","bounds"),&NativeRegionalWater::settle_after_edit);
    ClassDB::bind_method(D_METHOD("begin_equilibrium","budget_usec","local_response"),&NativeRegionalWater::begin_equilibrium,DEFVAL(0),DEFVAL(false));
    ClassDB::bind_method(D_METHOD("interrupt_relaxation"),&NativeRegionalWater::interrupt_relaxation);
    ClassDB::bind_method(D_METHOD("finish_equilibrium","job"),&NativeRegionalWater::finish_equilibrium);
    ClassDB::bind_method(D_METHOD("advance_settling","budget"),&NativeRegionalWater::advance_settling,DEFVAL(256));
    ClassDB::bind_method(D_METHOD("configure_settling_profile","enabled"),&NativeRegionalWater::configure_settling_profile);
    ClassDB::bind_method(D_METHOD("begin_fill","bounds","level","seed","amount"),&NativeRegionalWater::begin_fill);
    ClassDB::bind_method(D_METHOD("remove_bounds","bounds"),&NativeRegionalWater::remove_bounds);
    ClassDB::bind_method(D_METHOD("brush","point","radius","amount"),&NativeRegionalWater::brush);
    ClassDB::bind_method(D_METHOD("place_water","point","amount_ml"),&NativeRegionalWater::place_water);
    ClassDB::bind_method(D_METHOD("transfer_bucket","from","to","pour","inventory","slot","revision"),&NativeRegionalWater::transfer_water);
    ClassDB::bind_method(D_METHOD("surface_near","point","radius"),&NativeRegionalWater::surface_near);
    ClassDB::bind_method(D_METHOD("depth_at","point"),&NativeRegionalWater::depth_at);
    ClassDB::bind_method(D_METHOD("capture_local_snapshot","bounds"),&NativeRegionalWater::capture_local_snapshot);
    ClassDB::bind_method(D_METHOD("dry_footprint","from","middle","to","radius","vertical_offset"),&NativeRegionalWater::dry_footprint);
    ClassDB::bind_method(D_METHOD("survey_columns","cursor","expected_revision","region_budget"),&NativeRegionalWater::survey_columns);
    ClassDB::bind_method(D_METHOD("survey_cache_identity"),&NativeRegionalWater::survey_cache_identity);
    ClassDB::bind_method(D_METHOD("survey_revision_id"),&NativeRegionalWater::survey_revision_id);
    ClassDB::bind_method(D_METHOD("survey_ocean","cursor","expected_revision"),&NativeRegionalWater::survey_ocean);
    ClassDB::bind_method(D_METHOD("survey_surfaces","cursor","expected_revision","region_budget"),&NativeRegionalWater::survey_surfaces);
    ClassDB::bind_method(D_METHOD("overlaps_occupied","bounds"),&NativeRegionalWater::overlaps_occupied);
    ClassDB::bind_method(D_METHOD("placement_mask","transforms"),&NativeRegionalWater::placement_mask);
    ClassDB::bind_method(D_METHOD("raycast_surface","from","to"),&NativeRegionalWater::raycast_surface);
    ClassDB::bind_method(D_METHOD("commit_mesh_batch","id","retiring","revealing"),&NativeRegionalWater::commit_mesh_batch,DEFVAL(Array()),DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("next_mesh_batch","background","indexed_only","prepared_only","joint_edit"),&NativeRegionalWater::next_mesh_batch,DEFVAL(false),DEFVAL(false),DEFVAL(false),DEFVAL(false));
    ClassDB::bind_method(D_METHOD("next_mesh","include_contacts"),&NativeRegionalWater::next_mesh,DEFVAL(false));
    ClassDB::bind_method(D_METHOD("statistics"),&NativeRegionalWater::statistics);
    ClassDB::bind_method(D_METHOD("total_water_ml"),&NativeRegionalWater::total_water_ml);
    ClassDB::bind_method(D_METHOD("runtime_state"),&NativeRegionalWater::runtime_state);
    ClassDB::bind_method(D_METHOD("query_revision"),&NativeRegionalWater::query_revision);
    ClassDB::bind_method(D_METHOD("capacity_usage","catalog_bytes","empty_catalog_bytes"),&NativeRegionalWater::capacity_usage);
    ClassDB::bind_method(D_METHOD("capture_snapshot","catalog"),&NativeRegionalWater::capture_snapshot);
    ClassDB::bind_method(D_METHOD("retire_region","receipt","expected_revision"),&NativeRegionalWater::retire_region);
    ClassDB::bind_method(D_METHOD("register_deferred_regions","coordinates","digests"),&NativeRegionalWater::register_deferred_regions);
    ClassDB::bind_method(D_METHOD("has_deferred_overlap","bounds"),&NativeRegionalWater::has_deferred_overlap);
    ClassDB::bind_method(D_METHOD("deferred_region_page","cursor","limit"),&NativeRegionalWater::deferred_region_page);
    ClassDB::bind_method(D_METHOD("edited_region_coordinates"),&NativeRegionalWater::edited_region_coordinates);
    ClassDB::bind_method(D_METHOD("capture_unarchived_snapshot","catalog"),&NativeRegionalWater::capture_unarchived_snapshot);
    ClassDB::bind_method(D_METHOD("capture_region_snapshot","coordinate"),&NativeRegionalWater::capture_region_snapshot);
    ClassDB::bind_method(D_METHOD("restore_region_snapshot","coordinate","packet","expected_revision","reuse_occupancy"),&NativeRegionalWater::restore_region_snapshot);
    ClassDB::bind_method(D_METHOD("capture_streaming_snapshot","catalog"),&NativeRegionalWater::capture_streaming_snapshot);
    ClassDB::bind_method(D_METHOD("inspect_streaming_snapshot","bytes"),&NativeRegionalWater::inspect_streaming_snapshot);
    ClassDB::bind_method(D_METHOD("capture_storage_snapshot","catalog"),&NativeRegionalWater::capture_storage_snapshot);
    ClassDB::bind_method(D_METHOD("capture_region_checkpoint","catalog"),&NativeRegionalWater::capture_region_checkpoint);
    ClassDB::bind_method(D_METHOD("restore_prepared","prepared","public_identity"),&NativeRegionalWater::restore_prepared,DEFVAL(PackedByteArray()));
    ClassDB::bind_method(D_METHOD("plan_public_regions","bounds"),&NativeRegionalWater::plan_public_regions);
    ClassDB::bind_method(D_METHOD("is_public_region_ready","bounds"),&NativeRegionalWater::is_public_region_ready);
    ClassDB::bind_method(D_METHOD("install_public_regions","batch"),&NativeRegionalWater::install_public_regions);
    ClassDB::bind_method(D_METHOD("is_public_projection"),&NativeRegionalWater::is_public_projection);
    ClassDB::bind_method(D_METHOD("restore_snapshot","bytes"),&NativeRegionalWater::restore_snapshot);
    ClassDB::bind_method(D_METHOD("validate_snapshot","bytes"),&NativeRegionalWater::validate_snapshot);
    ClassDB::bind_method(D_METHOD("snapshot_catalog","bytes"),&NativeRegionalWater::snapshot_catalog);
}
NativeRegionalWater::Key NativeRegionalWater::key(const Vector3i &p){return (uint64_t(p.x)<<24)|(uint64_t(p.y)<<12)|uint64_t(p.z);}
Vector3i NativeRegionalWater::position(Key k){return Vector3i((k>>24)&4095,(k>>12)&4095,k&4095);}
Vector3i NativeRegionalWater::cell(const Vector3 &p){return Vector3i((p*2.0).floor());}
NativeRegionalWater::Key NativeRegionalWater::region_key(const Vector3i &p){return key(Vector3i(p.x/8,p.y/8,p.z/8));}
int NativeRegionalWater::index(const Vector3i &p){return (p.x&7)+8*(p.y&7)+64*(p.z&7);}
bool NativeRegionalWater::in_domain(const Vector3i &p){return p.x>=0&&p.x<4000&&p.z>=0&&p.z<4000&&p.y>=2&&p.y<509;}
void NativeRegionalWater::trim_ocean_cache(uint64_t incoming){
    while(!ocean_cache.empty()&&(ocean_cache_bytes+incoming>32*1024*1024||ocean_cache.size()>=1024||regions.size()+ocean_cache.size()>=MAX_REGIONS)){
        auto oldest=ocean_cache.begin();for(auto it=ocean_cache.begin();it!=ocean_cache.end();++it)if(it->second.stamp<oldest->second.stamp)oldest=it;
        ocean_cache_bytes-=oldest->second.bytes;ocean_cache.erase(oldest);
    }
}
bool NativeRegionalWater::restore_ocean_cache(Key k){
    auto found=ocean_cache.find(k);if(found==ocean_cache.end())return false;
    preserve_mesh_region(k);invalidate_snapshot(false);ocean_cache_bytes-=found->second.bytes;
    Region r=std::move(found->second.region);ocean_cache.erase(found);
    for(auto amount:r.water)total+=amount;
    if(r.structures)solid_cache_bytes+=r.structures->bytes;
    regions.emplace(k,std::move(r));++ocean_cache_hits;
    auto p=position(k);
    for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){
        auto n=p+Vector3i(x,y,z);if(n.x<0||n.z<0||n.y<0||n.x>=500||n.z>=500||n.y>=64)continue;
        Key other=key(n);if(mesh_set.insert(other).second)meshes.push_back(other);
    }
    return true;
}
void NativeRegionalWater::retire_pristine_ocean(Key k){
    auto it=regions.find(k);auto &r=it->second;
    preserve_mesh_region(k);
    for(auto amount:r.water)total-=amount;
    if(r.structures)solid_cache_bytes-=r.structures->bytes;
    request_set.erase(k);requests.erase(std::remove(requests.begin(),requests.end(),k),requests.end());
    restored_cache.erase(k);invalidate_snapshot(false);
    // Publish an empty replacement through the normal batch path; don't
    // leave stale pick triangles or remove scene geometry independently.
    if(mesh_set.insert(k).second)meshes.push_back(k);
    uint64_t bytes=sizeof(Region)+Region::payload_bytes+64+r.vacancies.capacity()*sizeof(uint32_t);
    if(r.contacts)bytes+=r.contacts->bytes;
    if(r.structures)bytes+=r.structures->bytes;
    if(r.valid&&r.has_density&&!r.structures&&bytes<=32*1024*1024){
        trim_ocean_cache(bytes);ocean_cache.emplace(k,OceanCached{std::move(r),bytes,++ocean_cache_clock});ocean_cache_bytes+=bytes;
    }
    regions.erase(it);
}
bool NativeRegionalWater::prepare_ocean_edit(const AABB &bounds){
    return prepare_ocean_edit_status(bounds)==OK;
}
static constexpr size_t MAX_OCEAN_EDIT_REGIONS=512;
int NativeRegionalWater::prepare_ocean_edit_status(const AABB &bounds){
    int status=prepare_ocean_regions(bounds,false);
    if(status==ERR_BUSY||status==ERR_OUT_OF_MEMORY)
        ocean_edit_retry_until=Time::get_singleton()->get_ticks_usec()+2000000;
    return status;
}
int NativeRegionalWater::prepare_ocean_regions(const AABB &bounds,bool background){
    ocean_edit_remaining=0;
    if(!surrounding_ocean)return OK;
    if(!bounds.position.is_finite()||!bounds.size.is_finite())return ERR_INVALID_PARAMETER;
    const AABB area=bounds.grow(4.0);
    Vector3i lo=Vector3i((area.position/4.0).floor()).max(Vector3i(0,7,0));
    Vector3i hi=Vector3i(((area.position+area.size)/4.0).floor()).min(Vector3i(499,10,499));
    if(lo.x>hi.x||lo.y>hi.y||lo.z>hi.z)return OK;
    // The ocean presentation switches one XZ column at a time. A cut at the
    // waterline needs the complete four-layer collar used by that switch.
    if(bounds.position.y<=40.0 && bounds.position.y+bounds.size.y>=40.0 &&
       (hi.x-lo.x+1)*(hi.z-lo.z+1)<=int(MAX_OCEAN_EDIT_REGIONS/4)){lo.y=7;hi.y=10;}
    std::vector<Key> keys;
    for(int z=lo.z;z<=hi.z;++z)for(int x=lo.x;x<=hi.x;++x){
        if(std::min({x,z,499-x,499-z})>=35)continue;
        for(int y=lo.y;y<=hi.y;++y){keys.push_back(key(Vector3i(x,y,z)));if(keys.size()>MAX_OCEAN_EDIT_REGIONS)return ERR_PARAMETER_RANGE_ERROR;}
    }
    const uint64_t now=Time::get_singleton()->get_ticks_usec();
    const uint64_t until=now+2000000;
    size_t missing=0;
    auto &interests=background?ocean_settlement_interests:ocean_edit_interests;
    for(Key k:keys){
        if(deferred_regions.count(k))return ERR_UNAVAILABLE;
        interests[k]=until;
        if(!regions.count(k))++missing;
    }
    size_t wanted=std::min<size_t>(16,missing);
    if(wanted && regions.size()+wanted>MAX_REGIONS){
        // Camera residency and older craters may already occupy the reserved
        // slots. Reclaim only reproducible ocean outside current edit leases.
        if(fill.running)return ERR_BUSY;
        size_t needed=regions.size()+wanted-MAX_REGIONS;
        std::vector<Key> candidates;
        for(const auto &[k,r]:regions){
            if(r.ocean_state!=1||!r.valid||r.settle_pending||request_set.count(k)||
               local_edit_regions.count(k)||local_receiver_regions.count(k)||local_occupancy_regions.count(k)||
               equilibrium_dependencies.count(k)||relaxation_before.count(k)||urgent_meshes.count(k))continue;
            auto lease=ocean_edit_interests.find(k);
            if(lease!=ocean_edit_interests.end()&&lease->second>now)continue;
            // A background solve keeps its own reconstruction collar together.
            // Foreground edits may reuse pristine pages from that collar.
            auto settlement=ocean_settlement_interests.find(k);
            if(background&&settlement!=ocean_settlement_interests.end()&&settlement->second>now)continue;
            candidates.push_back(k);
        }
        if(candidates.size()<needed){
            const size_t shortage=needed-candidates.size();
            if(shortage>=wanted){limit=true;return ERR_OUT_OF_MEMORY;}
            wanted-=shortage;
            needed=candidates.size();
        }
        const Vector3i center=(lo+hi)/2;
        std::partial_sort(candidates.begin(),candidates.begin()+needed,candidates.end(),[&](Key a,Key b){
            return position(a).distance_squared_to(center)>position(b).distance_squared_to(center);
        });
        // In-flight solves must recapture their membership after displacement.
        if(needed)invalidate_snapshot();
        for(size_t i=0;i<needed;++i)retire_pristine_ocean(candidates[i]);
    }
    bool ready=true;int admitted=0;
    for(Key k:keys){
        if(!regions.count(k)){
            if(size_t(admitted)>=wanted){ready=false;++ocean_edit_remaining;continue;}
            ++admitted;
            if(!restore_ocean_cache(k)){
                trim_ocean_cache();
                Region r;r.ocean_state=1;regions.emplace(k,std::move(r));request(k);invalidate_snapshot(false);
            }
        }
        if(!regions.at(k).valid){ready=false;++ocean_edit_remaining;request(k);}
    }
    if(!ready){
        // Prepare the requested excavation before unrelated streaming work.
        // Workers return patches by coordinate, independent of deque order.
        std::stable_partition(requests.begin(),requests.end(),[&](Key k){
            const auto p=position(k);
            return p.x>=lo.x&&p.x<=hi.x&&p.y>=lo.y&&p.y<=hi.y&&p.z>=lo.z&&p.z<=hi.z;
        });
    }
    return ready?OK:ERR_BUSY;
}
Dictionary NativeRegionalWater::update_ocean_residency(const Vector3 &center,int64_t budget){
    Dictionary out;out["ok"]=false;
    if(!center.is_finite()||center.x< -1500||center.x>3500||center.z< -1500||center.z>3500||budget<1||budget>32)return out;
    out["ok"]=true;out["admitted"]=0;out["retired"]=0;
    if(batch_active||publish_pending||fill.running||equilibrium_capture.is_valid()){out["pending"]=true;return out;}
    const int cx=int(std::floor(center.x/4)),cz=int(std::floor(center.z/4));
    int retired=0,admitted=0;
    const uint64_t now=Time::get_singleton()->get_ticks_usec();
    for(auto it=ocean_edit_interests.begin();it!=ocean_edit_interests.end();)if(it->second<now)it=ocean_edit_interests.erase(it);else ++it;
    for(auto it=ocean_settlement_interests.begin();it!=ocean_settlement_interests.end();)if(it->second<now)it=ocean_settlement_interests.erase(it);else ++it;
    // A pin protects every depth in a column. Build the mask only if
    // pristine water can actually retire. Edited owners cannot be removed
    // during this pass, so every candidate sees the same protected halo.
    constexpr int width=500, edge=35, radius=6;
    std::optional<std::bitset<width*width>> protected_columns;
    bool indexed=false;
    // Hysteresis keeps near-boundary travel from continuously resampling roots.
    // Only pristine generated data may retire. Edited/ordinary regions survive.
    for(auto it=regions.begin();it!=regions.end()&&retired<budget;){
        const auto coordinate=position(it->first);auto &r=it->second;
        if(r.ocean_state!=1||(std::abs(coordinate.x-cx)<=8&&std::abs(coordinate.z-cz)<=8)){++it;continue;}
        if(ocean_edit_interests.count(it->first)||ocean_settlement_interests.count(it->first)||equilibrium_dependencies.count(it->first)){++it;continue;}
        if(!indexed){
            for(const auto &[k,region]:regions)if(region.ocean_state==2){
                if(!protected_columns)protected_columns.emplace();
                const auto p=position(k);
                for(int z=std::max(0,p.z-2);z<=std::min(width-1,p.z+2);++z)
                    for(int x=std::max(0,p.x-2);x<=std::min(width-1,p.x+2);++x)
                        (*protected_columns)[z*width+x]=true;
            }
            indexed=true;
        }
        if(protected_columns && coordinate.x<width && coordinate.z<width &&
           (*protected_columns)[coordinate.z*width+coordinate.x]){++it;continue;}
        retire_pristine_ocean((it++)->first);++retired;
    }
    // Center-out admission gives the target/feet priority, bounded per call.
    // A complete camera window inside the inland rectangle cannot admit
    // ocean. Retirements above must still run after a trip from the shore.
    const int distance=std::min({cx,cz,width-1-cx,width-1-cz});
    const int last_ring=distance>=edge+radius ? -1 : radius;
    for(int ring=0;ring<=last_ring&&admitted<budget;++ring)
    for(int dz=-ring;dz<=ring&&admitted<budget;++dz)
    for(int dx=-ring;dx<=ring&&admitted<budget;++dx){
        if(std::max(std::abs(dx),std::abs(dz))!=ring)continue;
        const int x=cx+dx,z=cz+dz;
        if(x<0||x>=width||z<0||z>=width||std::min({x,z,width-1-x,width-1-z})>=edge)continue;
        for(int y=7;y<=10&&admitted<budget;++y){
            Key k=key(Vector3i(x,y,z));if(regions.count(k)||deferred_regions.count(k))continue;
            // Pristine camera streaming is optional. Keep room for one
            // supported edit even if the camera never moves to release pages.
            if(regions.size()>=MAX_REGIONS-MAX_OCEAN_EDIT_REGIONS)break;
            if(restore_ocean_cache(k)){++admitted;continue;}
            trim_ocean_cache();
            Region r;r.ocean_state=1;regions.emplace(k,std::move(r));request(k);
            invalidate_snapshot(false);++admitted;
        }
    }
    out["admitted"]=admitted;out["retired"]=retired;out["pending"]=!requests.empty();return out;
}
bool NativeRegionalWater::ocean_column_published(int x,int z) const {
    if(x<0||z<0||x>=500||z>=500)return false;
    // Keep one fully published reconstruction halo outside the visible switch.
    // The finite volume at the outer streaming edge must never be displayed.
    for(int dz=-1;dz<=1;++dz)for(int dx=-1;dx<=1;++dx){
        int nx=x+dx,nz=z+dz;if(nx<0||nz<0||nx>=500||nz>=500)continue;
        if(std::min({nx,nz,499-nx,499-nz})>=35)continue;
        for(int y=7;y<=10;++y)if(!published_regions.count(key(Vector3i(nx,y,nz))))return false;
    }
    return true;
}
PackedByteArray NativeRegionalWater::ocean_publication_mask() const {
    PackedByteArray bytes;bytes.resize(500*500);bytes.fill(0);auto out=bytes.ptrw();
    for(Key k:published_regions){const auto p=position(k);if(p.y==7&&ocean_column_published(p.x,p.z))out[p.x+500*p.z]=255;}
    return bytes;
}
void NativeRegionalWater::request(Key k){if(request_set.insert(k).second)requests.push_back(k);}
void NativeRegionalWater::invalidate_snapshot(bool map_changed) const {
    if(map_changed&&!generating_ocean){++map_revision;survey_saved_identity=String();}
    ++survey_revision;
    if(!snapshot_cached&&saved_frozen.is_null()&&saved_checkpoint.is_null())return;
    saved_checkpoint.unref();checkpoint_catalog=PackedByteArray();
    snapshot_cached=false;saved_snapshot=PackedByteArray();saved_catalog=PackedByteArray();
    saved_frozen.unref();frozen_catalog=PackedByteArray();
}
NativeRegionalWater::Region *NativeRegionalWater::get(const Vector3i &p,bool ask){
    if(!in_domain(p))return nullptr;
    Key k=region_key(p);if(deferred_regions.count(k))return nullptr;if(ask&&ocean_cache.count(k))restore_ocean_cache(k);auto it=regions.find(k);
    if(it==regions.end()){
        if(!ask)return nullptr;
        trim_ocean_cache();
        if(regions.size()>=MAX_REGIONS){limit=true;return nullptr;}
        invalidate_snapshot();preserve_mesh_region(k);it=regions.emplace(k,Region{}).first;
    }
    if(!it->second.valid){if(ask)request(k);return nullptr;}
    invalidate_snapshot();preserve_mesh_region(k);return &it->second;
}
const NativeRegionalWater::Region *NativeRegionalWater::get(const Vector3i &p) const {
    if(!in_domain(p))return nullptr;auto it=regions.find(region_key(p));return it!=regions.end()&&it->second.valid?&it->second:nullptr;
}
WaterCellProfile NativeRegionalWater::surface_profile(const Vector3i &p,bool snapshot) const {
    const Region *r=surface_region(region_key(p),snapshot);
    if(!r||!r->valid)return WaterCellProfile::make(nullptr,false,500,500);
    // Static material has an explicit local fill height. Neighbour edits must
    // not tilt an unchanged cell's surface or silently change its connections.
    return profile(*r,index(p));
}
// Each bit represents one owner in the 3x3x3 neighbourhood. Union the
// two-cell reconstruction halos of the actual edits, including diagonal seams.
uint32_t NativeRegionalWater::mesh_owner_mask(int cell_index){
    static constexpr auto masks=[](){
        std::array<uint32_t,512> result{};
        for(int i=0;i<512;++i){
            int x=i%8,y=(i/8)%8,z=i/64;
            for(int dz=-(z<2);dz<=(z>=6);++dz)
                for(int dy=-(y<2);dy<=(y>=6);++dy)
                    for(int dx=-(x<2);dx<=(x>=6);++dx)
                        result[i]|=1u<<((dz+1)*9+(dy+1)*3+dx+1);
        }
        return result;
    }();
    return masks[cell_index];
}
void NativeRegionalWater::changed(const Vector3i &p){
    changed_owners(region_key(p),mesh_owner_mask(index(p)));
}
void NativeRegionalWater::changed_owners(Key k,uint32_t owners){
    surface_budget_failed=false;
    if(!generating_ocean)note_replay_region(k);
    auto found=regions.find(k);
    if(!generating_ocean&&found!=regions.end()&&found->second.ocean_state==1)found->second.ocean_state=2;
    invalidate_snapshot();++changes;
    const bool urgent=!generating_ocean&&!background_change&&!fill.running;
    const Vector3i center=position(k);
    for(int bit=0;owners;++bit,owners>>=1){
        if(!(owners&1))continue;
        Vector3i p=center+Vector3i(bit%3-1,(bit/3)%3-1,bit/9-1);
        if(p.x<0||p.x>=500||p.z<0||p.z>=500||p.y<0||p.y>=64)continue;
        Key other=key(p);
        if(other!=k&&!batch_active&&!publish_pending&&!(surrounding_ocean&&std::min({p.x,p.z,499-p.x,499-p.z})<35)
            &&!regions.count(other)&&!published_regions.count(other)&&!published_surfaces.count(other))continue;
        if(urgent)urgent_meshes.insert(other);
        if(mesh_set.insert(other).second)meshes.push_back(other);
    }
}
Array NativeRegionalWater::next_requests(int64_t limit,bool ocean_only){
    Array result;if(limit<1||limit>(ocean_only?8:32))return result;
    for(Key k:requests){
        auto it=regions.find(k);
        if(it==regions.end()||(ocean_only&&(it->second.ocean_state!=1||it->second.has_density)))break;
        result.push_back(position(k));if(result.size()==limit)break;
    }
    return result;
}
Array NativeRegionalWater::pending_edit_patches() const{
    Array coordinates;
    // Preserve reservations until acceptance. A wide edit takes bounded
    // batches from its own footprint ahead of unrelated world requests.
    std::unordered_set<Key> selected;
    for(Key k:local_edit_regions){
        auto r=regions.find(k);
        if(r==regions.end()||r->second.valid)continue;
        if(!request_set.count(k))continue;
        coordinates.push_back(position(k));selected.insert(k);
        if(coordinates.size()==64)return coordinates;
    }
    // At a newly streamed shore a published mask column also reads the
    // unchanged neighbouring occupancy. Include those outstanding samples
    // with the edit so the detailed mesh can be built in the same transaction.
    if(wide_edit_bounds.empty()&&!local_edit_regions.empty()){
        for(Key k:requests){
            if(selected.count(k))continue;
            const auto found=regions.find(k);
            if(found==regions.end()||found->second.valid)continue;
            const auto p=position(k);
            bool adjacent=false;
            for(int z=-1;z<=1&&!adjacent;++z)for(int y=-1;y<=1&&!adjacent;++y)for(int x=-1;x<=1&&!adjacent;++x){
                auto q=p+Vector3i(x,y,z);
                if(q.x<0||q.y<0||q.z<0||q.x>=500||q.y>=64||q.z>=500)continue;
                adjacent=urgent_meshes.count(key(q))||local_edit_regions.count(key(q));
            }
            if(adjacent)coordinates.push_back(p);
            if(coordinates.size()==64)break;
        }
    }
    return coordinates;
}
Dictionary NativeRegionalWater::next_request(){
    Dictionary d;if(requests.empty())return d;Key k=requests.front();
    // Keep reservation until accepted. A stale worker can simply retry it.
    d["coordinate"]=position(k);return d;
}
bool NativeRegionalWater::reuse_building_occupancy(const Ref<NativeWaterTerrainPatch> &patch){
    if(patch.is_null()||patch->status!=0||patch->cursor||patch->terrain_prepared)return false;
    auto it=regions.find(key(patch->coord));if(it==regions.end())return false;const Region &r=it->second;
    // Mixed/terrain invalidations cannot reuse old terrain contacts. This is
    // called before dispatch; the worker only sees immutable cached cell data.
    if(r.valid||!r.has_density||!r.limited_building_edit)return false;
    patch->density=r.density;patch->floor=r.floor;patch->ceiling=r.ceiling;patch->contacts=r.contacts;
    patch->structures=r.structures?std::make_shared<StructureWaterContacts>(*r.structures):std::make_shared<StructureWaterContacts>();
    patch->structure_edit_bounds=r.building_edit_bounds;patch->structure_only=true;patch->terrain_prepared=true;patch->cursor=729;
    return true;
}
bool NativeRegionalWater::accept_patch(const Ref<NativeWaterTerrainPatch> &patch){
    if(patch.is_null()||patch->status!=1)return false;Key k=key(patch->coord);auto it=regions.find(k);if(it==regions.end())return false;
    const bool retained=patch->retained_edit>=0;
    if(retained&&(it->second.valid_before_edit!=patch->retained_edit||!it->second.has_density||it->second.valid))return false;
    // Construction can claim a newly admitted ocean region before its first
    // terrain sample arrives. Edited ownership does not mean that its initial
    // sea quantity has been installed. Preserve existing water/removal history.
    const auto &initial=static_cast<const Region&>(it->second);
    const bool seed_ocean=initial.ocean_state!=0&&!initial.has_density&&initial.vacancies.empty()&&
        std::none_of(initial.water.begin(),initial.water.end(),[](uint64_t ml){return ml!=0;});
    uint64_t old_bytes=it->second.structures?it->second.structures->bytes:0,new_bytes=retained?old_bytes:(patch->structures?patch->structures->bytes:0);
    if(solid_cache_bytes-old_bytes+new_bytes>64*1024*1024)return false;
    // Resampling a region is not an edit of all its cells. Compare the exact
    // contact fragments too: density corners alone miss thin shoreline cuts.
    uint32_t changed_owners_mask=0;
    const auto &old=it->second;
    const bool uniform=old.has_density&&old.brick_geometry!=WaterBrickGeometry::mixed&&
        patch->brick_geometry!=WaterBrickGeometry::mixed&&!old.structures&&!patch->structures&&
        !old.contacts&&!patch->contacts;
    if(!retained&&uniform&&old.brick_geometry!=patch->brick_geometry)changed_owners_mask=(1u<<27)-1;
    for(int i=0;!retained&&!uniform&&i<512;++i){
        bool different=!old.has_density||old.floor[i]!=patch->floor[i]||old.ceiling[i]!=patch->ceiling[i];
        const int x=i%8,y=(i/8)%8,z=i/64;
        // SDF magnitudes change throughout the terrain's narrow band, even
        // where the occupied boundary does not. Compare the consumed profile,
        // not those irrelevant distances in wholly empty/solid cells.
        if(!different&&!(old.contacts&&old.contacts->floor(i))&&!(patch->contacts&&patch->contacts->floor(i))){
            float d[8];for(int c=0;c<8;++c)d[c]=patch->density[x+(c&1)+9*(y+((c>>1)&1))+81*(z+((c>>2)&1))];
            auto a=profile(old,i),b=WaterCellProfile::make(d,patch->floor[i]!=patch->ceiling[i],patch->floor[i],patch->ceiling[i]);
            different=a.floor!=b.floor||a.ceiling!=b.ceiling||a.open_bottom!=b.open_bottom;
        }
        if(!different&&old.contacts!=patch->contacts){
            const auto *a=old.contacts?old.contacts->floor(i):nullptr;
            const auto *b=patch->contacts?patch->contacts->floor(i):nullptr;
            size_t na=a?a->size():0,nb=b?b->size():0;different=na!=nb;
            for(size_t t=0;t<na&&!different;++t)for(int v=0;v<3;++v){
                const auto &p=(*a)[t][v],&q=(*b)[t][v];
                if(p.x!=q.x||p.y!=q.y||p.z!=q.z){different=true;break;}
            }
        }
        if(!different&&old.structures!=patch->structures){
            auto a=old.structures?old.structures->cells[i]:nullptr;
            auto b=patch->structures?patch->structures->cells[i]:nullptr;
            different=a!=b; // New immutable solid profiles conservatively rebuild.
        }
        if(different)changed_owners_mask|=mesh_owner_mask(i);
    }
    invalidate_snapshot(!seed_ocean||it->second.ocean_state!=1);preserve_mesh_region(k);if(restored_cache.count(k))++cache_rebuilds;
    // Occupancy edits never own water destruction. Quantities remain in their
    // cells until conservative displacement can find receiving capacity.
    if(!retained){
        solid_cache_bytes=solid_cache_bytes-old_bytes+new_bytes;it->second.structures=patch->structures;
        it->second.density=patch->density;it->second.has_density=true;it->second.occupancy_version=13;it->second.contacts=patch->contacts;
        it->second.brick_geometry=patch->brick_geometry;
        it->second.floor=patch->floor;it->second.ceiling=patch->ceiling;sampled+=patch->structure_only?0:729;
        it->second.index_intervals();
    }
    it->second.valid=true;it->second.valid_before_edit=-1;
    if(mesh_set.insert(k).second)meshes.push_back(k);
    request_set.erase(k);requests.erase(std::remove(requests.begin(),requests.end(),k),requests.end());
    Vector3i base=patch->coord*8;
    if(seed_ocean){
        generating_ocean=true;
        for(int i=0;i<512;++i){
            const int y=base.y+(i/8)%8;
            const auto shape=profile(it->second,i);
            // Preserve the terrain-only integral capacity even when a building
            // arrived first. Its displaced water remains owned, just as when
            // the same hull is added after initial sampling.
            const auto terrain_capacity=patch->terrain_ocean_capacity.find(i);
            const uint64_t amount=terrain_capacity!=patch->terrain_ocean_capacity.end()?terrain_capacity->second:
                std::min(shape.capacity(),uint64_t(std::max(0.0,std::round(shape.volume(std::clamp(40000-y*500,0,500))))));
            it->second.water[i]=amount;total+=amount;
        }
    }

    const auto &quantities=static_cast<const Region&>(it->second).water;
    const bool wet=!quantities.is_initial_zero()&&std::any_of(quantities.begin(),quantities.end(),[](uint64_t ml){return ml!=0;});
    if(changed_owners_mask&&local_edit_regions.count(k))local_occupancy_regions.insert(k);
    if(wet&&changed_owners_mask)changed_owners(k,changed_owners_mask);
    generating_ocean=false;
    it->second.limited_building_edit=false;
    it->second.replace_water=false;
    prioritize_mesh(k);
    return true;
}
void NativeRegionalWater::invalidate(const AABB &bounds,bool replace_water,int64_t ticket){
    wet_frontier={};
    if(!bounds.position.is_finite()||!bounds.size.is_finite())return;
    invalidate_regions(bounds.grow(0.5),replace_water,false,ticket);
}
bool NativeRegionalWater::invalidate_buildings(const AABB &bounds){
    // Building hulls affect only intersected volume, unlike terrain sampling.
    // accept_patch/changed still invalidate adjacent mesh owners for seams.
    const auto before=survey_revision_id();
    invalidate_regions(bounds,true,true);
    return survey_revision_id()!=before;
}
void NativeRegionalWater::invalidate_regions(const AABB &bounds,bool replace_water,bool buildings,int64_t ticket){
    if(!bounds.position.is_finite()||!bounds.size.is_finite()||bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0)return;
    // Look up resident and cached regions by coordinate for local edits.
    // A map-wide invalidation still walks sparse entries only.
    const Vector3 span(2000,256,2000);
    const Vector3i lo=Vector3i((bounds.position.clamp(Vector3(),span)/4).floor());
    const Vector3i end=Vector3i((bounds.get_end().clamp(Vector3(),span)/4).ceil());
    const Vector3i size=end-lo;
    const uint64_t boxes=uint64_t(size.x)*size.y*size.z;
    auto overlaps=[&](Key k){return AABB(Vector3(position(k))*4.0,Vector3(4,4,4)).intersects(bounds);};
    std::vector<Key> affected;
    if(boxes<=regions.size()+ocean_cache.size()){
        for(int z=lo.z;z<end.z;++z)for(int y=lo.y;y<end.y;++y)for(int x=lo.x;x<end.x;++x){
            Key k=key(Vector3i(x,y,z));if(!overlaps(k))continue;
            if(ocean_cache.count(k))restore_ocean_cache(k);
            if(regions.count(k))affected.push_back(k);
        }
    }else{
        for(const auto &[k,cached]:ocean_cache)if(overlaps(k))affected.push_back(k);
        for(Key k:affected)restore_ocean_cache(k);
        affected.clear();
        for(const auto &[k,r]:regions)if(overlaps(k))affected.push_back(k);
    }
    if(!affected.empty())cancel_mesh_batch();
    for(Key k:affected){
        Region &r=regions.at(k);
        if(r.valid||r.valid_before_edit!=ticket)r.valid_before_edit=r.valid&&!buildings?ticket:-1;
        if(r.ocean_state==1)r.ocean_state=2;
        invalidate_snapshot();
        // Only narrow mesh notifications when every pending invalidation is a
        // building edit. Terrain edits and restored unfinished regions retain
        // full-region notifications. Multiple building edits merge their bounds.
        if(buildings&&r.valid){r.limited_building_edit=true;r.building_edit_bounds=bounds;}
        else if(buildings&&r.limited_building_edit)r.building_edit_bounds=r.building_edit_bounds.merge(bounds);
        else r.limited_building_edit=false;
        if(replace_water&&!r.vacancies.empty())for(int i=0;i<512;i++){
            Vector3i p=position(k)*8+Vector3i(i%8,(i/8)%8,i/64);
            if(AABB(Vector3(p)*.5,Vector3(.5,.5,.5)).intersects(bounds))r.vacancies[i]=0;
        }
        r.valid=false;r.replace_water|=replace_water;request(k);
    }
}
bool NativeRegionalWater::begin_fill(const AABB &bounds,double level,const Vector3 &seed,int64_t amount){
    if(has_deferred_overlap(bounds))return false;
    if(fill.running||!bounds.position.is_finite()||!bounds.size.is_finite()||!seed.is_finite()||!std::isfinite(level)||amount<-1||amount>int64_t(MAX_TOTAL-total))return false;
    Vector3i lo=cell(bounds.position),hi=cell(bounds.position+bounds.size);Vector3i start=cell(seed);
    if(!in_domain(lo)||!in_domain(hi)||hi.x<=lo.x||hi.y<=lo.y||hi.z<=lo.z||int64_t(hi.x-lo.x)*(hi.y-lo.y)*(hi.z-lo.z)>2097152||!bounds.has_point(seed)||seed.y>=level)return false;
    fill=Fill{};fill.running=true;fill.low=lo;fill.high=hi;fill.level=int(std::round(level*1000));fill.remaining=amount;fill.seed=key(start);fill.queue.push_back(key(start));fill.seen.insert(key(start));return true;
}
void NativeRegionalWater::process_fill(){
    if(fill.queue.empty()||fill.remaining==0){
        // Legacy finite saves retain every millilitre even when a coarser grid
        // has less capacity. Excess remains owned; static water never auto-drains.
        if(fill.remaining>0){Vector3i p=position(fill.seed);auto it=regions.find(region_key(p));if(it!=regions.end()){preserve_mesh_region(region_key(p));it->second.water[index(p)]+=fill.remaining;total+=fill.remaining;changed(p);fill.remaining=0;}}
        fill.running=false;fill.seen.clear();fill.queue.clear();return;}
    Vector3i p=position(fill.queue.front());Region *r=get(p,true);if(!r)return;
    fill.queue.pop_front();int i=index(p);int head=fill.level-p.y*500;
    auto shape=profile(*r,i);uint64_t target=uint64_t(std::floor(shape.volume(head)));if(!target)return;
    if(target>r->water[i]){uint64_t add=target-r->water[i];if(fill.remaining>=0)add=std::min(add,uint64_t(fill.remaining));add=std::min(add,MAX_TOTAL-total);r->water[i]+=add;if(!r->vacancies.empty())r->vacancies[i]-=std::min<uint64_t>(r->vacancies[i],add);total+=add;if(fill.remaining>=0)fill.remaining-=add;changed(p);}
    bool retry=false;
    for(int direction=0;direction<6;++direction){Vector3i q=p+directions[direction];
        if(q.x<fill.low.x||q.x>=fill.high.x||q.y<fill.low.y||q.y>=fill.high.y||q.z<fill.low.z||q.z>=fill.high.z||q.y*500>=fill.level)continue;
        Region *other=get(q,true);if(!other){retry=true;continue;}int j=index(q);
        auto next=profile(*other,j);if(!next.capacity())continue;
        const int next_head=fill.level-q.y*500;
        if(WaterCellProfile::connected(shape,head,next,next_head,direction)&&fill.seen.insert(key(q)).second)fill.queue.push_back(key(q));}
    // Revisit just this frontier after missing terrain arrives. Already assigned
    // amounts are idempotent; a disconnected air interval is never a fill edge.
    if(retry)fill.queue.push_back(key(p));
}
void NativeRegionalWater::advance(int64_t budget,double seconds){
    // Only authored lake preparation advances. Existing water never flows,
    // spills or settles; edits and bucket transfers are explicit operations.
    if(budget<1||budget>8192||!std::isfinite(seconds)||seconds<=0)return;
    last_us=0;if(!fill.running)return;
    uint64_t start=Time::get_singleton()->get_ticks_usec();
    for(int n=0;n<budget&&fill.running;++n){
        size_t before=fill.queue.size();process_fill();
        if(fill.running&&fill.queue.size()==before&&!requests.empty())break;
        if((n&7)==7&&Time::get_singleton()->get_ticks_usec()-start>=1000)break;
    }
    last_us=Time::get_singleton()->get_ticks_usec()-start;max_us=std::max(max_us,last_us);
}

void NativeRegionalWater::wake_settling(Key k,int cell_index){
    auto it=regions.find(k);if(it==regions.end())return;
    auto &r=it->second;
    const auto &water=static_cast<const Region&>(r).water;
    bool work=false;
    auto mark=[&](int i){
        // Dry receivers cannot donate water. They are woken when a transfer
        // actually fills them; terrain edits still wake every wet neighbour.
        if(!water[i])return;
        work=true;
        const int bit=i*5,word=bit/64,shift=bit%64;
        r.settle_mask[word]|=uint64_t(31)<<shift;
        if(shift>59)r.settle_mask[word+1]|=uint64_t(31)>>(64-shift);
    };
    if(!water.is_initial_zero()){
        if(cell_index<0){for(int i=0;i<512;++i)mark(i);}else mark(cell_index);
    }
    // A dry coastal edit is still a receiver. Include its occupancy in the
    // reservoir transaction even though it has no finite donor cells to mark.
    if(!work&&!(surrounding_ocean&&r.ocean_state==2))return;
    if(!r.settle_pending){invalidate_snapshot();r.settle_pending=true;}
    // Pending work must not be discarded as regenerable ocean data.
    if(r.ocean_state==1)r.ocean_state=2;
    if(settling_set.insert(k).second)settling.push_back(k);
    note_replay_region(k);
}
void NativeRegionalWater::settle_after_edit(const AABB &bounds){
    wet_frontier={};
    if(!bounds.position.is_finite()||!bounds.size.is_finite()||bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0)return;
    // A bounded spatial query, not a full lake scan. The halo wakes the water
    // above/beside newly opened cells even if the edited cells were dry.
    Vector3i lo=cell(bounds.position-Vector3(.5,.5,.5)),hi=cell(bounds.position+bounds.size+Vector3(.5,.5,.5));
    lo=lo.max(Vector3i(0,0,0));hi=hi.min(Vector3i(3999,511,3999));
    if(hi.x<lo.x||hi.y<lo.y||hi.z<lo.z)return;
    lo=position(region_key(lo));hi=position(region_key(hi));
    const bool wide=int64_t(hi.x-lo.x+1)*(hi.y-lo.y+1)*(hi.z-lo.z+1)>512;
    if(wide){
        // Large bounds describe eligibility, not a demand to allocate every
        // dry voxel. Start with resident owners. The worker requests unknown
        // neighbours through reachable faces below the available water head.
        auto inside=[&](Key k){
            const auto p=position(k);
            return p.x>=lo.x&&p.x<=hi.x&&p.y>=lo.y&&p.y<=hi.y&&p.z>=lo.z&&p.z<=hi.z;
        };
        const Key first=key(Vector3i(lo.x,0,0)),end=key(Vector3i(hi.x+1,0,0));
        std::vector<Key> cached;
        for(auto it=ocean_cache.lower_bound(first);it!=ocean_cache.end()&&it->first<end;++it)
            if(inside(it->first))cached.push_back(it->first);
        for(Key k:cached)restore_ocean_cache(k);
        bool wet=false;
        for(auto it=regions.lower_bound(first);it!=regions.end()&&it->first<end;++it){
            if(!inside(it->first))continue;
            wake_settling(it->first);
            if(it->second.settle_pending){local_edit_regions.insert(it->first);wet=true;}
        }
        EditRegionBox box{lo,hi};
        if(wet&&std::find(wide_edit_bounds.begin(),wide_edit_bounds.end(),box)==wide_edit_bounds.end())
            wide_edit_bounds.push_back(box);
        if(surrounding_ocean&&bounds.position.y<=40.0&&bounds.get_end().y>=40.0){
            const Key collar_first=key(Vector3i(std::max(0,lo.x-1),0,0));
            const Key collar_end=key(Vector3i(std::min(500,hi.x+2),0,0));
            for(auto it=regions.lower_bound(collar_first);it!=regions.end()&&it->first<collar_end;++it){
                const auto p=position(it->first);
                if(p.y<7||p.y>10||p.z<lo.z-1||p.z>hi.z+1||
                   std::min({p.x,p.z,499-p.x,499-p.z})>=35||published_regions.count(it->first))continue;
                urgent_meshes.insert(it->first);
                if(mesh_set.insert(it->first).second)meshes.push_back(it->first);
            }
        }
        return;
    }
    // A resident shoreline also depends on the published ocean mask. Include
    // its unpublished reconstruction collar in this edit's priority queue,
    // even when a collar region did not change its own quantity or surface.
    if(surrounding_ocean && bounds.position.y<=40.0 && bounds.position.y+bounds.size.y>=40.0){
        for(int z=std::max(0,lo.z-1);z<=std::min(499,hi.z+1);++z)
        for(int x=std::max(0,lo.x-1);x<=std::min(499,hi.x+1);++x){
            if(std::min({x,z,499-x,499-z})>=35)continue;
            for(int y=7;y<=10;++y){
                Key k=key(Vector3i(x,y,z));
                if(!regions.count(k)||published_regions.count(k))continue;
                urgent_meshes.insert(k);
                if(mesh_set.insert(k).second)meshes.push_back(k);
            }
        }
    }
    // A shoreline cut can expose terrain on the dry side of the last stored
    // water region. Sample those receivers up to the highest nearby wet layer.
    // The connected-face solve decides whether any of them may actually fill.
    int highest_wet_layer=-1;
    for(int z=lo.z;z<=hi.z;++z)for(int y=lo.y;y<=hi.y;++y)for(int x=lo.x;x<=hi.x;++x){
        if(y<=highest_wet_layer)continue;
        auto found=regions.find(key(Vector3i(x,y,z)));
        if(found==regions.end()||found->second.ocean_state)continue;
        const Region &r=found->second;
        if(std::any_of(r.water.begin(),r.water.end(),[](uint64_t ml){return ml>0;}))highest_wet_layer=y;
    }
    for(int z=lo.z;z<=hi.z;++z)for(int y=lo.y;y<=hi.y;++y)for(int x=lo.x;x<=hi.x;++x){
        Key k=key(Vector3i(x,y,z));if(ocean_cache.count(k))restore_ocean_cache(k);wake_settling(k);
        if(y<=highest_wet_layer&&!regions.count(k)&&!(surrounding_ocean&&std::min({x,z,499-x,499-z})<35)){
            get(Vector3i(x*8,std::max(2,y*8),z*8),true);
            if(regions.count(k))local_receiver_regions.insert(k);
        }
        if(regions.count(k))local_edit_regions.insert(k);
    }
}
void NativeRegionalWater::settle_cell(const Vector3i &p,int direction){
    auto from=regions.find(region_key(p));if(from==regions.end()||!from->second.valid)return;
    const int i=index(p);if(!from->second.water[i])return;
    // Terrain replacement can leave owned water above the new capacity, even
    // in a fully occupied cell. Treat it as displaced quantity, not a source
    // at an invented head. A blocked remainder stays serialized in its cell.
    if(direction==0){
        const uint64_t capacity=profile(from->second,i).capacity();
        for(const auto &step:directions){
            if(from->second.water[i]<=capacity)break;
            const Vector3i q=p+step;if(!in_domain(q))continue;
            auto to=regions.find(region_key(q));
            if(to==regions.end()||!to->second.valid){get(q,true);wake_settling(from->first,i);continue;}
            const int j=index(q);const auto receiver=profile(to->second,j);
            const uint64_t receiver_capacity=receiver.capacity();
            if(to->second.water[j]>=receiver_capacity)continue;
            // Only a receiving air interval touching the donor cell may take
            // displacement. Never send it through a receiver's solid wall.
            const WaterCellProfile displaced_cell;
            bool open=false;
            if(step.y>0)open=receiver.open_bottom&&WaterCellProfile::vertical_overlap(displaced_cell,500,receiver,500);
            else if(step.y<0)open=receiver.ceiling==500&&WaterCellProfile::vertical_overlap(receiver,500,displaced_cell,500);
            else{const int axis=step.x?0:2,side=step[axis]>0?0:1;
                open=WaterCellProfile::face_overlap(receiver,500,displaced_cell,500,axis,side);}
            if(!open)continue;
            const uint64_t amount=std::min(from->second.water[i]-capacity,receiver_capacity-to->second.water[j]);
            preserve_mesh_region(from->first);preserve_mesh_region(to->first);
            from->second.water[i]-=amount;to->second.water[j]+=amount;
            if(!from->second.vacancies.empty())from->second.vacancies[i]=0;
            if(!to->second.vacancies.empty())to->second.vacancies[j]=0;
            changed(p);changed(q);++settle_transfers;
            for(const auto &center:{p,q}){
                wake_settling(region_key(center),index(center));
                for(const auto &neighbor:directions)if(in_domain(center+neighbor))wake_settling(region_key(center+neighbor),index(center+neighbor));
            }
        }
    }
    // Down first, then communicating horizontal faces. Never teleport through
    // solid profiles or borrow quantities from a procedural source.
    const Vector3i steps[]={Vector3i(0,-1,0),Vector3i(-1,0,0),Vector3i(1,0,0),Vector3i(0,0,-1),Vector3i(0,0,1)};
    for(int d=direction;d==direction&&from->second.water[i];++d){
        const auto a=profile(from->second,i);const uint64_t av=from->second.water[i];
        const WaterVolumeQuery aq(a);
        if(!aq.capacity())continue;
        if(d==0&&!a.open_bottom)continue;
        const Vector3i q=p+steps[d];if(!in_domain(q))continue;
        auto to=regions.find(region_key(q));
        if(to==regions.end()||!to->second.valid){
            get(q,true);wake_settling(from->first,i);continue;
        }
        const int j=index(q);const auto b=profile(to->second,j);
        const WaterVolumeQuery bq(b);
        const uint64_t bv=to->second.water[j],capacity=bq.capacity();
        if(bv>=capacity)continue;
        uint64_t amount=std::min(av,capacity-bv);
        if(d==0){
            if(b.ceiling<500||!WaterCellProfile::vertical_overlap(b,500,a,aq.head(av)))continue;
        }else{
            const int axis=d<3?0:2,side=(d==2||d==4)?1:0;
            const double head=aq.head(av);
            if(head<=bq.head(bv)||!WaterCellProfile::face_overlap(a,head,b,head,axis,side))continue;
            // Solve in head space rather than nesting quantity bisection
            // around two expensive inverse-volume queries at every step.
            double low=0,high=head;
            for(int n=0;n<26;++n){const double mid=(low+high)*.5;
                const double volume=aq.volume(std::min(mid,a.ceiling))+bq.volume(std::min(mid,b.ceiling));
                if(volume<double(av)+double(bv))low=mid;else high=mid;}
            // A dry receiver below a sill can accept falling water. Stop the
            // donor at the sill; don't require an already-wet receiving face.
            if(!WaterCellProfile::face_overlap(a,high,b,high,axis,side)){
                low=high;high=head;
                for(int n=0;n<26;++n){const double mid=(low+high)*.5;
                    if(WaterCellProfile::face_overlap(a,mid,b,mid,axis,side))high=mid;else low=mid;}
            }
            const uint64_t maximum=amount;
            amount=std::min(maximum,uint64_t(std::max(0.0,std::floor(double(av)-aq.volume(high)))));
            // Bisection's upper endpoint can undershoot an exact integer by
            // a fraction of a millilitre. Certify that final unit directly.
            if(amount<maximum){const double donor=aq.head(av-amount-1);
                if(donor>=bq.head(bv+amount+1)&&WaterCellProfile::face_overlap(a,donor,b,donor,axis,side))++amount;}
        }
        if(!amount)continue;
        preserve_mesh_region(from->first);preserve_mesh_region(to->first);
        from->second.water[i]-=amount;to->second.water[j]+=amount;
        // Vacancies describe explicit static scoops; a flowed cell now owns
        // its actual quantity instead of a historical return reservation.
        if(!from->second.vacancies.empty())from->second.vacancies[i]=0;
        if(!to->second.vacancies.empty())to->second.vacancies[j]=0;
        changed(p);changed(q);++settle_transfers;
        for(const auto &center:{p,q}){
            wake_settling(region_key(center),index(center));
            for(const auto &step:directions)if(in_domain(center+step))wake_settling(region_key(center+step),index(center+step));
        }
    }
}
int64_t NativeRegionalWater::advance_settling(int64_t budget){
    if(budget<1||budget>2048||fill.running)return 0;
    settle_us=0;if(settling.empty())return 0;
    const uint64_t start=Time::get_singleton()->get_ticks_usec();
    for(int64_t n=0;n<budget&&!settling.empty();++n){
        Key k=settling.front();settling.pop_front();
        auto it=regions.find(k);if(it==regions.end()){settling_set.erase(k);continue;}
        auto &r=it->second;
        if(!r.valid){request(k);settling.push_back(k);break;}
        int bit=-1;
        // Rotate the cursor so a waiting boundary cannot starve other faces.
        const int first=r.settle_cursor/64,shift=r.settle_cursor%64;
        for(int n=0;n<=40;++n){const int word=(first+n)%40;uint64_t bits=r.settle_mask[word];
            if(n==0)bits&=~uint64_t(0)<<shift;
            if(n==40)bits&=shift?(uint64_t(1)<<shift)-1:0;
            if(!bits)continue;
            bit=word*64+__builtin_ctzll(bits);r.settle_mask[word]&=~(uint64_t(1)<<(bit%64));r.settle_cursor=(bit+1)%2560;break;}
        if(bit>=0){const int i=bit/5;
            // Empty donor faces need no profile or geometry queries.
            if(r.water[i]){
                const Vector3i p=position(k)*8+Vector3i(i%8,(i/8)%8,i/64);
                const uint64_t face_start=settle_profiling?Time::get_singleton()->get_ticks_usec():0;
                settle_cell(p,bit%5);
                if(settle_profiling){const uint64_t elapsed=Time::get_singleton()->get_ticks_usec()-face_start;
                    settle_face_us+=elapsed;++settle_profiled_faces;
                    if(elapsed>settle_max_face_us){settle_max_face_us=elapsed;settle_slowest_cell=p;settle_slowest_direction=bit%5;}}
            }
            ++settle_steps;}
        bool pending=false;for(auto word:r.settle_mask)pending|=word!=0;
        if(!pending){r.settle_pending=false;invalidate_snapshot();}
        settling_set.erase(k);
        if(r.settle_pending&&settling_set.insert(k).second)settling.push_back(k);
        if(Time::get_singleton()->get_ticks_usec()-start>=1000)break;
    }
    settle_us=Time::get_singleton()->get_ticks_usec()-start;
    return int64_t(settle_us);
}
int64_t NativeRegionalWater::remove_bounds(const AABB &bounds){
    if(has_deferred_overlap(bounds))return 0;
    if(fill.running||!bounds.position.is_finite()||!bounds.size.is_finite())return 0;
    uint64_t removed=0;
    for(auto &[k,r]:regions){Vector3i base=position(k)*8;if(!AABB(Vector3(base)*0.5,Vector3(4,4,4)).intersects(bounds))continue;preserve_mesh_region(k);
        for(int i=0;i<512;++i)if(r.water[i]){Vector3i p=base+Vector3i(i%8,(i/8)%8,i/64);if(bounds.has_point(Vector3(p)*0.5+Vector3(0.25,0.25,0.25))){removed+=r.water[i];r.water[i]=0;changed(p);}}}
    total-=removed;return removed;
}
bool NativeRegionalWater::plan_connected_scoop(Placement &cells,uint64_t amount,Dictionary &out,double floor_level) const {
    // The caller supplies at most the existing 9^3 local connected cells, in
    // aim-priority order. Peel this body without stranding disconnected pieces.
    // Only the six edges incident to a trial cell need geometric reevaluation.
    struct Cell {Vector3i p;WaterCellProfile shape;uint64_t water;int neighbour[6];unsigned links=0;bool boundary=false;};
    std::vector<Cell> graph;graph.reserve(cells.size());std::unordered_map<Key,int> ids;
    uint64_t total_here=0;
    for(const auto &[p,water]:cells){ids[key(p)]=int(graph.size());graph.push_back({p,surface_profile(p),water,{-1,-1,-1,-1,-1,-1},0});total_here+=water;}
    if(total_here<amount){out["reason"]="Not enough connected water to fill one voxel unit";return false;}
    static constexpr int opposite[6]={5,2,1,4,3,0};
    auto connected=[&](int a,int b,int d,uint64_t av){
        const auto &x=graph[a];const auto &y=graph[b];if(!av||!y.water)return false;
        return d==0?joined_vertical(y.shape,y.water,x.shape,av):d==5?joined_vertical(x.shape,av,y.shape,y.water):
            joined(x.shape,av,y.shape,y.water,d<=2?0:2,d==1||d==3);
    };
    for(int n=0;n<int(graph.size());n++)for(int d=0;d<6;d++){
        Vector3i q=graph[n].p+directions[d];auto found=ids.find(key(q));
        if(found==ids.end()){
            const Region *outside=get(q);if(!outside||!outside->water[index(q)])continue;
            auto a=graph[n].shape,b=surface_profile(q);uint64_t av=graph[n].water,bv=outside->water[index(q)];
            bool linked=d==0?joined_vertical(b,bv,a,av):d==5?joined_vertical(a,av,b,bv):joined(a,av,b,bv,d<=2?0:2,d==1||d==3);
            graph[n].boundary|=linked;continue;
        }
        graph[n].neighbour[d]=found->second;
        if(connected(n,found->second,d,graph[n].water))graph[n].links|=1u<<d;
    }
    bool touches_outside=false;for(const auto &c:graph)touches_outside|=c.boundary;
    if(total_here==amount&&!touches_outside)return true;
    // Retain all connections leaving the bounded search. Connectivity inside
    // this local graph alone cannot prove that a distant body stays connected.
    std::vector<int> visited(graph.size(),0),queue(graph.size());int generation=0,alive=int(graph.size()),connectivity_visits=0;
    // Match the eight half-step density samples owned by each storage cell.
    // Geometric contact alone can be thinner than the rendered lattice.
    auto sample_mask=[](const WaterCellProfile &shape,uint64_t water){
        unsigned mask=0;if(!water)return mask;double head=shape.head(water);
        for(int i=0;i<8;i++){double x=(i&1)?.75:.25,z=(i&4)?.75:.25,y=(i&2)?375:125;
            if(shape.field(x*.5,y*.001,z*.5,head)<0)mask|=1u<<i;}
        return mask;
    };
    std::vector<unsigned> masks;for(const auto &c:graph)masks.push_back(sample_mask(c.shape,c.water));
    std::vector<int> sample_seen(graph.size()*8,0),sample_queue(graph.size()*8);int sample_generation=0;
    auto visible_connected=[&](int changed,unsigned replacement){
        ++sample_generation;int expected=0,head=0,count=0;
        for(int n=0;n<int(graph.size());n++){unsigned mask=n==changed?replacement:masks[n];
            for(int bit=0;bit<8;bit++)if(mask&(1u<<bit)){expected++;
                if(!count){sample_queue[count++]=n*8+bit;sample_seen[n*8+bit]=sample_generation;}}}
        while(head<count){
            if(++connectivity_visits>131072)return false;
            int node=sample_queue[head++],n=node/8,bit=node%8;
            for(int axis=0;axis<3;axis++)for(int step:{-1,1}){
                int target=n,next=bit^(1<<axis),side=(bit>>axis)&1;
                if((side==0&&step<0)||(side==1&&step>0)){
                    int d=axis==0?(step>0?1:2):axis==1?(step>0?5:0):(step>0?3:4);
                    target=graph[n].neighbour[d];if(target<0)continue;}
                unsigned mask=target==changed?replacement:masks[target];int id=target*8+next;
                if((mask&(1u<<next))&&sample_seen[id]!=sample_generation){sample_seen[id]=sample_generation;sample_queue[count++]=id;}
            }
        }
        // Legacy refill can leave less than one representable unit. Preserve
        // that saved quantity; normal whole-unit gameplay never takes this path.
        return count==expected&&(expected>0||(amount<1000000&&total_here-amount<1000000));
    };
    Placement selected;uint64_t remaining=amount;
    while(remaining){
        bool progress=false;
        for(int n=0;n<int(graph.size())&&remaining;n++){
            auto &c=graph[n];if(!c.water||c.boundary)continue;
            uint64_t retained=uint64_t(std::max(0.0,std::floor(c.shape.volume(std::clamp(floor_level-c.p.y*500.0,0.0,500.0))+1e-6)));
            uint64_t debit=std::min(remaining,c.water>retained?c.water-retained:0);if(!debit)continue;
            uint64_t left=c.water-debit;unsigned trial=0;
            for(int d=0;d<6;d++)if(c.neighbour[d]>=0&&connected(n,c.neighbour[d],d,left))trial|=1u<<d;
            int expected=alive-(left==0),count=0,head=0;
            ++generation;
            for(int seed=0;seed<int(graph.size());seed++)if((seed==n?left:graph[seed].water)>0){queue[count++]=seed;visited[seed]=generation;break;}
            while(head<count){
                if(++connectivity_visits>131072){out["reason"]="Scoop connectivity limit reached; aim at an outer surface";return false;}
                int a=queue[head++];unsigned links=a==n?trial:graph[a].links;
                for(int d=0;d<6;d++){int b=graph[a].neighbour[d];if(b<0||visited[b]==generation)continue;
                    bool linked=b==n?(trial&(1u<<opposite[d])):(links&(1u<<d));
                    if(linked){visited[b]=generation;queue[count++]=b;}}
            }
            if(count!=expected)continue;
            unsigned mask=sample_mask(c.shape,left);
            if(expected>0&&!visible_connected(n,mask)){
                if(connectivity_visits>131072){out["reason"]="Scoop connectivity limit reached; aim at an outer surface";return false;}
                continue;
            }
            masks[n]=mask;
            selected.emplace_back(c.p,debit);c.water=left;c.links=trial;remaining-=debit;alive=expected;progress=true;
            for(int d=0;d<6;d++)if(c.neighbour[d]>=0){auto &other=graph[c.neighbour[d]];
                other.links&=~(1u<<opposite[d]);if(trial&(1u<<d))other.links|=1u<<opposite[d];}
        }
        if(!progress){out["reason"]="Aim at an outer surface to scoop without leaving disconnected water";return false;}
    }
    cells=std::move(selected);return true;
}
bool NativeRegionalWater::bucket_footprint(Vector3i target,const Vector3 &aim,uint64_t amount,bool collect,int &x0,int &z0,Dictionary &out){
    x0=target.x-(aim.x-target.x*.5<.25?1:0);z0=target.z-(aim.z-target.z*.5<.25?1:0);
    const int preferred_x=x0,preferred_z=z0;
    // Four one-metre footprints contain the aimed half-metre cell. Prefer the
    // nearest; near a wall choose the first that can hold the complete unit.
    // This is bounded selection, not spreading or a volume-fitting iteration.
    for(int choice=0;choice<4;choice++){
        int x=choice&1?2*target.x-1-preferred_x:preferred_x;
        int z=choice&2?2*target.z-1-preferred_z:preferred_z;
        uint64_t available=0;
        std::array<Key,8> missing;
        size_t missing_count=0;
        for(int dz=0;dz<2;dz++)for(int dx=0;dx<2;dx++)
        for(int y=target.y-(collect?1:2);y<=target.y+(collect?0:4);y++){
            Vector3i p(x+dx,y,z+dz);if(!in_domain(p))continue;
            const Region *r=static_cast<const NativeRegionalWater *>(this)->get(p);
            if(!r&&!collect)r=get(p,true);
            if(!r){
                if(!collect&&!limit){
                    const Key brick=region_key(p);
                    if(std::find(missing.begin(),missing.begin()+missing_count,brick)==missing.begin()+missing_count)
                        missing[missing_count++]=brick;
                }
                continue;
            }
            auto cap=profile(*r,index(p)).capacity();auto stored=r->water[index(p)];
            available+=collect?std::min(cap,stored):(cap>stored?cap-stored:0);
        }
        if(missing_count){
            Array missing_regions;
            for(size_t i=0;i<missing_count;++i)missing_regions.push_back(position(missing[i]));
            out["pending"]=true;out["reason"]="Preparing water at this location";
            out["occupancy_regions"]=missing_regions;
            return false;
        }
        if(available>=amount){x0=x;z0=z;return true;}
    }
    // Irregular shallow sources still use the bounded connected scoop search;
    // placement performs its existing exact capacity/connectivity validation.
    return true;
}
// An explicit nearby pour restores connected missing volume before stacking.
// Read only prepared local cells: no simulation, global search, or remote loads.
bool NativeRegionalWater::plan_vacancy_refill(Vector3i target,const Vector3 &aim,uint64_t amount,Placement &take) const {
    struct Site {Vector3i p;uint64_t missing;double distance;};
    std::vector<Site> sites;uint64_t available=0;double nearest=1e30;bool below_aim=false;
    // Bounded 9*13*9 search reaches deep vacancies under refilled upper cells.
    // No region requests, history search, physics, or per-frame work.
    for(int z=-4;z<=4;z++)for(int y=-6;y<=6;y++)for(int x=-4;x<=4;x++){
        Vector3i p=target+Vector3i(x,y,z);if(!in_domain(p))continue;
        const Region *r=get(p);if(!r||r->vacancies.empty())continue;int i=index(p);
        uint64_t cap=profile(*r,i).capacity(),stored=r->water[i];
        uint64_t missing=std::min<uint64_t>(r->vacancies[i],cap>stored?cap-stored:0);if(!missing)continue;
        Vector3 lo=Vector3(p)*.5,hi=lo+Vector3(.5,.5,.5);
        Vector3 closest=aim.clamp(lo,hi);double distance=aim.distance_squared_to(closest);
        // Earlier pours may cover a deeper vacancy. It remains a valid return
        // target directly below the aimed surface, without redirecting a pour
        // upward to a remote raised shape.
        below_aim|=hi.y<=aim.y+0.001&&Vector2(aim.x-closest.x,aim.z-closest.z).length_squared()<=0.25;
        sites.push_back({p,missing,distance});available+=missing;nearest=std::min(nearest,distance);
    }
    if(available<amount||(nearest>1.0&&!below_aim))return false;
    std::sort(sites.begin(),sites.end(),[](const Site&a,const Site&b){return a.distance!=b.distance?a.distance<b.distance:key(a.p)<key(b.p);});
    // Select the aimed vacancy component before ranking individual cells.
    // Otherwise a near edge of a second hole can outrank the far edge of the
    // aimed hole, splitting one bucket between unrelated targets.
    std::unordered_map<Key,size_t> ids;
    for(size_t i=0;i<sites.size();++i)ids.emplace(key(sites[i].p),i);
    std::vector<bool> connected(sites.size(),false);std::vector<size_t> queue{0};connected[0]=true;
    uint64_t component_capacity=0;
    constexpr int directions[6][3]={{1,0,0},{-1,0,0},{0,1,0},{0,-1,0},{0,0,1},{0,0,-1}};
    for(size_t next=0;next<queue.size();++next){
        const auto &site=sites[queue[next]];component_capacity+=site.missing;
        for(const auto &d:directions){Vector3i p=site.p+Vector3i(d[0],d[1],d[2]);if(!in_domain(p))continue;
            auto found=ids.find(key(p));if(found==ids.end()||connected[found->second])continue;
            connected[found->second]=true;queue.push_back(found->second);}
    }
    if(component_capacity<amount)return false;
    uint64_t remaining=amount;
    for(size_t i=0;i<sites.size();++i){if(!connected[i])continue;const auto &s=sites[i];
        uint64_t give=std::min(remaining,s.missing);take.emplace_back(s.p,give);remaining-=give;if(!remaining)break;}
    return true;
}
bool NativeRegionalWater::plan_local_refill(Vector3i target,const Vector3 &aim,uint64_t amount,Placement &take) const{
    struct Site{Vector3i p;WaterCellProfile shape;uint64_t stored=0,desired=0,added=0;bool body=false,queued=false;};
    constexpr int R=4,N=9;std::vector<Site> sites;sites.reserve(N*N*N);
    std::array<int,N*N*N> ids;ids.fill(-1);
    auto at=[&](Vector3i p){Vector3i d=p-target+Vector3i(R,R,R);return d.x<0||d.y<0||d.z<0||d.x>=N||d.y>=N||d.z>=N?-1:d.x+N*(d.y+N*d.z);};
    auto find=[&](Vector3i p){int i=at(p);return i<0?-1:ids[i];};
    int seed=-1;double best=1e30;
    for(int z=-R;z<=R;z++)for(int y=-R;y<=R;y++)for(int x=-R;x<=R;x++){
        Vector3i p=target+Vector3i(x,y,z);const Region *r=get(p);if(!r)continue;
        auto shape=profile(*r,index(p));if(!shape.capacity())continue;
        uint64_t stored=r->water[index(p)];int id=int(sites.size());ids[at(p)]=id;sites.push_back({p,shape,stored});
        if(stored){Vector3 center=Vector3(p)*.5+Vector3(.25,.25,.25);double distance=center.distance_squared_to(aim);
            if(distance<best){best=distance;seed=id;}}
    }
    // A separate dry placement must not be redirected to a distant lake.
    if(seed<0||best>1.0)return false;
    auto connects=[&](const Site&a,uint64_t av,const Site&b,uint64_t bv){
        if(!av||!bv)return false;Vector3i d=b.p-a.p;
        return d.y<0?joined_vertical(b.shape,bv,a.shape,av):d.y>0?joined_vertical(a.shape,av,b.shape,bv):
            joined(a.shape,av,b.shape,bv,d.x?0:2,d.x?d.x>0:d.z>0);
    };
    std::vector<int> body;body.push_back(seed);sites[seed].body=true;double level=-1e30;
    for(size_t q=0;q<body.size();q++){
        auto &a=sites[body[q]];level=std::max(level,a.p.y*500.0+a.shape.head(a.stored));
        for(int d=0;d<6;d++){int j=find(a.p+directions[d]);if(j<0||sites[j].body)continue;
            if(connects(a,a.stored,sites[j],sites[j].stored)){sites[j].body=true;body.push_back(j);}}
    }
    std::map<Key,double> surrounding;
    for(int id:body){const auto &s=sites[id];
        if(std::abs(s.p.x-target.x)<=1&&std::abs(s.p.z-target.z)<=1)continue;
        Key column=key(Vector3i(s.p.x,0,s.p.z));double head=s.p.y*500.0+s.shape.head(s.stored);
        auto found=surrounding.find(column);if(found==surrounding.end()||head>found->second)surrounding[column]=head;
    }
    if(!surrounding.empty()){std::vector<double> heads;for(const auto &[column,head]:surrounding)heads.push_back(head);
        std::sort(heads.begin(),heads.end());level=heads[heads.size()/2];}
    for(auto &s:sites){double volume=s.shape.volume(std::clamp(level-s.p.y*500.0,0.0,500.0));
        s.desired=std::min(s.shape.capacity(),uint64_t(std::max(0.0,std::floor(volume+1e-6))));}
    auto rank=[&](int i){return (Vector3(sites[i].p)*.5+Vector3(.25,.25,.25)).distance_squared_to(aim);};
    auto farther=[&](int a,int b){auto ra=rank(a),rb=rank(b);return ra!=rb?ra>rb:key(sites[a].p)>key(sites[b].p);};
    std::priority_queue<int,std::vector<int>,decltype(farther)> queue(farther);
    // Refill a gap inside the body, not unused ground around a separate pool.
    auto bounded_gap=[&](int i){
        if(sites[i].body)return true;
        for(int axis: {0,2}){bool sides[2]={false,false};
            for(int side=0;side<2;side++)for(int step=1;step<=R;step++){
                Vector3i p=sites[i].p;p[axis]+=(side?1:-1)*step;int j=find(p);
                if(j<0){
                    // A solid bank bounds a refill hole just as existing water
                    // does. Missing/unprepared cells do not establish a bank.
                    const Region *r=get(p);
                    if(at(p)>=0&&r&&!profile(*r,index(p)).capacity())sides[side]=true;
                    break;
                }
                if(sites[j].body){sides[side]=true;break;}}
            if(sides[0]&&sides[1])return true;}
        return false;
    };
    auto enqueue=[&](int i){if(i>=0&&!sites[i].queued&&sites[i].desired>sites[i].stored+sites[i].added&&bounded_gap(i)){sites[i].queued=true;queue.push(i);}};
    for(int i:body){enqueue(i);for(int d=0;d<6;d++)enqueue(find(sites[i].p+directions[d]));}
    uint64_t remaining=amount;Placement proposed;
    while(!queue.empty()&&remaining){
        int i=queue.top();queue.pop();auto &a=sites[i];a.queued=false;
        uint64_t give=std::min(remaining,a.desired-a.stored-a.added);if(!give)continue;
        bool connected=a.body;
        for(int d=0;d<6&&!connected;d++){int j=find(a.p+directions[d]);if(j<0)continue;const auto &b=sites[j];
            if((b.body||b.added)&&connects(a,a.stored+a.added+give,b,b.stored+b.added))connected=true;}
        if(!connected)continue;
        a.added+=give;remaining-=give;proposed.emplace_back(a.p,give);
        for(int d=0;d<6;d++)enqueue(find(a.p+directions[d]));
    }
    if(remaining)return false;
    take=std::move(proposed);return true;
}
bool NativeRegionalWater::plan_placement(Vector3i target,const Vector3 &aim,uint64_t amount,Placement &take,Dictionary &out,bool allow_refill){
    if(has_deferred_overlap(AABB(Vector3(target)*.5-Vector3(2,3,2),Vector3(4.5,6.5,4.5)))){out["pending"]=true;out["reason"]="Loading saved water near the target";return false;}
    Region *origin=get(target,true);
    if(!origin){
        out["pending"]=in_domain(target)&&!limit;out["reason"]="Preparing water at this location";
        // The first dry pour already knows its nearest two-by-two footprint.
        // Request its missing bricks together before returning to the renderer.
        int x0,z0;
        if(bool(out["pending"]))bucket_footprint(target,aim,amount,false,x0,z0,out);
        return false;
    }
    if(allow_refill&&plan_vacancy_refill(target,aim,amount,take))return true;
    if(allow_refill&&plan_local_refill(target,aim,amount,take))return true;
    uint64_t held=origin->water[index(target)],capacity=profile(*origin,index(target)).capacity();
    // A top-up that fits its existing cell needs no neighbouring region work.
    if(held>0&&held<=capacity&&amount<=capacity-held){take.emplace_back(target,amount);return true;}
        // A static pour has a compact footprint and one final surface height.
        struct Site{Vector3i p;WaterCellProfile shape;uint64_t stored,room;};
        std::vector<Site> sites;std::deque<Vector3i> pending;std::unordered_set<Key> visited;
        int x0,z0;if(!bucket_footprint(target,aim,amount,false,x0,z0,out))return false;
        pending.push_back(target);visited.insert(key(target));uint64_t space=0;
        while(!pending.empty()){
            Vector3i p=pending.front();pending.pop_front();
            Region *current=get(p,true);if(!current){out["pending"]=!limit;out["reason"]="Preparing water at this location";return false;}
            auto shape=profile(*current,index(p));uint64_t cap=shape.capacity(),stored=current->water[index(p)];
            if(!cap)continue;
            uint64_t room=cap>stored?cap-stored:0;sites.push_back({p,shape,stored,room});space+=room;
            for(int d=0;d<6;d++){
                Vector3i q=p+directions[d];
                if(!in_domain(q)||q.x<x0||q.x>x0+1||q.z<z0||q.z>z0+1||q.y<target.y-2||q.y>target.y+4||visited.count(key(q)))continue;
                Region *other=get(q,true);if(!other){out["pending"]=!limit;out["reason"]="Preparing water at this location";return false;}
                auto next=profile(*other,index(q));if(!next.capacity())continue;
                bool connected=d==0?(shape.open_bottom&&next.ceiling==500):d==5?(shape.ceiling==500&&next.open_bottom):
                    WaterCellProfile::face_overlap(shape,shape.ceiling,next,next.ceiling,q.x!=p.x?0:2,q.x!=p.x?q.x>p.x:q.z>p.z);
                if((shape.solid||next.solid)&&(d==0||d==5))connected=d==0?WaterCellProfile::vertical_overlap(next,next.ceiling,shape,shape.ceiling):WaterCellProfile::vertical_overlap(shape,shape.ceiling,next,next.ceiling);
                if(connected&&visited.insert(key(q)).second)pending.push_back(q);
            }
        }
        if(space<amount){out["reason"]="Not enough connected space near the pour target";return false;}
        auto allocation=[](const Site&s,double level){
            double volume=s.shape.volume(std::clamp(level-s.p.y*500.0,0.0,500.0));
            uint64_t desired=uint64_t(std::max(0.0,std::floor(volume)));
            return std::min(s.room,desired>s.stored?desired-s.stored:0);
        };
        double low=(target.y-2)*500.0,high=(target.y+5)*500.0;
        for(int iteration=0;iteration<32;iteration++){
            double middle=(low+high)*0.5;uint64_t sum=0;for(const auto&s:sites)sum+=allocation(s,middle);
            if(sum>amount)high=middle;else low=middle;
        }
        uint64_t remaining=amount;
        for(const auto&s:sites){uint64_t give=std::min(remaining,allocation(s,low));take.emplace_back(s.p,give);remaining-=give;}
        // Exact integer quantity; distribute only the final rounding millilitres.
        for(size_t n=0;n<sites.size()&&remaining;n++)if(take[n].second<sites[n].room&&allocation(sites[n],high)>take[n].second){take[n].second++;remaining--;}
        if(remaining){out["reason"]="Water placement could not retain its full quantity";return false;}
        // Reject disconnected pockets instead of creating several small pieces.
        std::unordered_map<Key,size_t> lookup;for(size_t n=0;n<sites.size();n++)lookup[key(sites[n].p)]=n;
        std::vector<size_t> reached;std::unordered_set<size_t> seen;
        for(size_t n=0;n<take.size();n++)if(take[n].second){reached.push_back(n);seen.insert(n);break;}
        for(size_t at=0;at<reached.size();at++){
            size_t n=reached[at];const auto&a=sites[n];uint64_t av=a.stored+take[n].second;
            for(int d=0;d<6;d++){
                auto found=lookup.find(key(a.p+directions[d]));if(found==lookup.end()||seen.count(found->second))continue;
                size_t j=found->second;const auto&b=sites[j];uint64_t bv=b.stored+take[j].second;if(!bv)continue;
                bool connected=d==0?joined_vertical(b.shape,bv,a.shape,av):d==5?joined_vertical(a.shape,av,b.shape,bv):
                    joined(a.shape,av,b.shape,bv,b.p.x!=a.p.x?0:2,b.p.x!=a.p.x?b.p.x>a.p.x:b.p.z>a.p.z);
                if(connected){seen.insert(j);reached.push_back(j);}
            }
        }
        for(size_t n=0;n<take.size();n++)if(take[n].second&&!seen.count(n)){out["reason"]="Aim at one connected open area";return false;}
        // Do not debit a bucket into a completely invisible isolated body.
        // These are the same eight owned lattice points used by build_surface:
        // .125/.375 metres, or 125/375 mm in the cached half-metre profile.
        // Existing bodies may receive small surface-height additions normally.
        bool existing_body=false,represented=false;
        for(size_t n=0;n<sites.size();n++){
            const auto &site=sites[n];existing_body|=site.stored>0;
            uint64_t filled=site.stored+take[n].second;if(!filled)continue;
            double head=site.shape.head(filled);
            for(double z:{.25,.75})for(double x:{.25,.75}){
                represented|=site.shape.field(x*.5,.125,z*.5,head)<0||site.shape.field(x*.5,.375,z*.5,head)<0;
            }
        }
        if(!existing_body&&!represented){out["reason"]="Too little water to form a visible volume here; water kept in bucket";return false;}
        take.erase(std::remove_if(take.begin(),take.end(),[](const auto&entry){return entry.second==0;}),take.end());

    return true;
}
void NativeRegionalWater::apply_placement(const Placement &take){
    for(const auto &[p,give]:take){preserve_mesh_region(region_key(p));auto &r=regions.at(region_key(p));int i=index(p);r.water[i]+=give;
        if(!r.vacancies.empty())r.vacancies[i]-=std::min<uint64_t>(r.vacancies[i],give);
        total+=give;changed(p);}
}
Dictionary NativeRegionalWater::place_water(const Vector3 &point,int64_t amount){
    Dictionary out;out["ok"]=false;out["pending"]=false;
    if(fill.running||!point.is_finite()||amount<=0||amount>1000000||uint64_t(amount)>MAX_TOTAL-total){out["reason"]="Water placement is unavailable";return out;}
    Vector3i target=cell(point);
    if(!in_domain(target)){out["reason"]="Water target is outside the world";return out;}
    Placement take;if(!plan_placement(target,point,uint64_t(amount),take,out))return out;
    apply_placement(take);prioritize_mesh(region_key(target));
    out["ok"]=true;out["water_ml"]=amount;out["reason"]="Placed water";return out;
}
int64_t NativeRegionalWater::brush(const Vector3 &point,double radius,int64_t amount){
    if(!point.is_finite()||!std::isfinite(radius)||radius<0||radius>16||fill.running)return 0;
    if(amount>0){Dictionary result=place_water(point,amount);return bool(result["ok"])?amount:0;}
    if(amount==0)return 0;
    if(has_deferred_overlap(AABB(point-Vector3(radius,radius,radius),Vector3(radius*2,radius*2,radius*2))))return 0;
    uint64_t removed=0,requested=amount==INT64_MIN?MAX_TOTAL:uint64_t(-amount);
    Vector3i lo=cell(point-Vector3(radius,radius,radius)),hi=cell(point+Vector3(radius,radius,radius));
    for(int z=lo.z;z<=hi.z;++z)for(int y=lo.y;y<=hi.y;++y)for(int x=lo.x;x<=hi.x;++x){Vector3i p(x,y,z);if(!in_domain(p)||(Vector3(p)*0.5+Vector3(0.25,0.25,0.25)-point).length()>radius)continue;
        auto it=regions.find(region_key(p));if(it==regions.end())continue;preserve_mesh_region(region_key(p));uint64_t &v=it->second.water[index(p)];uint64_t take=std::min(v,requested-removed);if(take){v-=take;total-=take;removed+=take;changed(p);}if(removed==requested){prioritize_mesh(region_key(cell(point)));return removed;}}
    if(removed)prioritize_mesh(region_key(cell(point)));
    return int64_t(removed);
}
Dictionary NativeRegionalWater::raycast_vacancy(const Vector3 &from,const Vector3 &to) const {
    Dictionary out;out["hit"]=false;
    if(!from.is_finite()||!to.is_finite()||from.distance_to(to)>5)return out;
    Vector3 delta=to-from;Vector3i low=cell(from.min(to)),high=cell(from.max(to));
    struct Interval {double enter,leave;Vector3i cell;};
    std::vector<Interval> intervals;
    // At most 11^3 half-metre cells for a five-metre interaction ray. Slab
    // intersection catches thin diagonal crossings without sampling gaps.
    for(int z=low.z;z<=high.z;z++)for(int y=low.y;y<=high.y;y++)for(int x=low.x;x<=high.x;x++){
        Vector3i p(x,y,z);if(!in_domain(p))continue;const Region *r=get(p);
        if(!r||r->vacancies.empty()||!r->vacancies[index(p)])continue;
        auto shape=profile(*r,index(p));uint64_t stored=r->water[index(p)];if(stored>=shape.capacity())continue;
        Vector3 lo=Vector3(p)*.5,hi=lo+Vector3(.5,.5,.5);
        lo.y+=shape.head(stored)*.001;
        hi.y=p.y*.5+shape.head(std::min<uint64_t>(shape.capacity(),stored+r->vacancies[index(p)]))*.001;
        double enter=0,leave=1;
        for(int axis=0;axis<3;axis++){
            if(std::abs(delta[axis])<1e-9){if(from[axis]<lo[axis]||from[axis]>hi[axis]){leave=-1;break;}continue;}
            double a=(lo[axis]-from[axis])/delta[axis],b=(hi[axis]-from[axis])/delta[axis];
            enter=std::max(enter,std::min(a,b));leave=std::min(leave,std::max(a,b));
        }
        if(enter<=leave)intervals.push_back({enter,leave,p});
    }
    // Pick entrances into the union of vacant cells, not internal cell faces.
    // A camera inside a scooped cavity must not select its own position or
    // the next half-metre cell as an invisible foreground target.
    std::sort(intervals.begin(),intervals.end(),[](const Interval&a,const Interval&b){return a.enter<b.enter;});
    for(size_t i=0;i<intervals.size();){
        const auto first=intervals[i++];double leave=first.leave;
        while(i<intervals.size()&&intervals[i].enter<=leave+1e-7){leave=std::max(leave,intervals[i].leave);++i;}
        if(first.enter<=1e-7)continue;
        out["hit"]=true;out["cell"]=first.cell;out["point"]=from+delta*first.enter;break;
    }
    return out;
}
Dictionary NativeRegionalWater::transfer_water(const Vector3 &from,const Vector3 &to,bool pour,Object *inventory,int64_t slot,int64_t revision){
    Dictionary out;out["ok"]=false;out["pending"]=false;
    if(fill.running||!from.is_finite()||!to.is_finite()||from.distance_to(to)>5||!inventory||!inventory->has_method("exchange_water")){out["reason"]="Water is preparing, or target is out of reach";return out;}
    if(!inventory->has_method("snapshot")){out["reason"]="Invalid bucket transfer";return out;}
    Dictionary state=inventory->call("snapshot");Array slots=state.get("slots",Array());
    if(int64_t(state.get("revision",-1))!=revision||slot<0||slot>=slots.size()){out["reason"]="Selected item changed";return out;}
    Dictionary stack=slots[slot];int64_t item=stack.get("item",0);
    if(item<401||item>411||int64_t(stack.get("count",0))!=1){out["reason"]="Select a bucket";return out;}
    int64_t held=stack.get("water_ml",int64_t(-1)),capacity=stack.get("water_capacity_ml",int64_t(0));
    if(held<0||capacity!=1000000||held>capacity){out["reason"]="Invalid water container state";return out;}
    // Gameplay moves one terrain-sized unit, never a fractional new bucket.
    // A legacy partial bucket may finish filling without losing saved contents.
    if(pour&&held>0&&held<capacity){out["reason"]="Refill this older partial bucket before placing one water unit";return out;}
    uint64_t amount=uint64_t(pour?held:capacity-held);
    if(!amount){out["reason"]=pour?"Bucket empty":"Bucket full";return out;}
    if(has_deferred_overlap(AABB(from.min(to),from.max(to)-from.min(to)).grow(3.5))){out["pending"]=true;out["reason"]="Loading saved water near the target";return out;}
    Dictionary surface=raycast_surface(from,to);
    if(pour){Dictionary vacancy=raycast_vacancy(from,to);
        if(bool(vacancy["hit"])&&(!bool(surface["hit"])||from.distance_squared_to(Vector3(vacancy["point"]))<from.distance_squared_to(Vector3(surface["point"]))))surface=vacancy;}
    bool hit=bool(surface["hit"]);
    Vector3i target=hit?Vector3i(surface["cell"]):cell(to);
    if(!pour&&!hit){out["reason"]="Aim at nearby water";return out;}
    Region *r=get(target,true);
    if(!r){
        out["pending"]=in_domain(target)&&!limit;out["reason"]="Preparing water at this location";
        if(pour&&bool(out["pending"])){
            int x0,z0;
            bucket_footprint(target,hit?Vector3(surface["point"]):to,amount,false,x0,z0,out);
        }
        return out;
    }
    // A terrain ray can end inside a conservative shoreline cell. Pour into
    // the first open cell just back along the unobstructed aiming segment,
    // instead of rejecting a valid bucket action against a sloping surface.
    if(pour&&!profile(*r,index(target)).capacity()){
        Vector3 back=(from-to).normalized();
        for(int step=1;step<=10;++step){Vector3i p=cell(to+back*(step*0.1));Region *candidate=get(p,true);
            if(!candidate){out["pending"]=in_domain(p)&&!limit;out["reason"]="Preparing water at this location";return out;}
            if(profile(*candidate,index(p)).capacity()>0){target=p;r=candidate;break;}}
    }
    int i=index(target);
    std::vector<std::pair<Vector3i,uint64_t>> take;
    if(!pour){
        uint64_t remaining=amount;
        // A full cubic metre can spread into a shallow local puddle. Search
        // at most 9^3 cells (2 m sideways, 1 m down, 3 m up), following wet connections.
        // Prefer a one-metre cube immediately beneath the aimed surface.
        // The bounded connected search can expand for shallow sources, but its
        // traversal order must not dictate cross-shaped excavations.
        Vector3 aim=surface["point"];
        int x0,z0;if(!bucket_footprint(target,aim,amount,true,x0,z0,out))return out;
        Vector3i center2(2*x0+1,2*target.y-1,2*z0+1);
        auto rank=[&](Vector3i p){Vector3i delta=p*2-center2;return delta.length_squared();};
        auto farther=[&](Vector3i a,Vector3i b){auto ra=rank(a),rb=rank(b);return ra!=rb?ra>rb:key(a)>key(b);};
        std::priority_queue<Vector3i,std::vector<Vector3i>,decltype(farther)> candidates(farther);
        std::unordered_set<Key> visited;candidates.push(target);visited.insert(key(target));
        while(!candidates.empty()){Vector3i p=candidates.top();candidates.pop();const Region *other=get(p);if(!other)continue;int j=index(p);
            uint64_t available=other->water[j];if(!available||!profile(*other,j).capacity())continue;
            take.emplace_back(p,available);
            for(int d=0;d<6;++d){Vector3i q=p+directions[d];Vector3i distance=q-target;
                if(std::abs(distance.x)>4||std::abs(distance.z)>4||distance.y< -2||distance.y>6||!in_domain(q))continue;
                const Region *next=get(q);if(!next||!next->water[index(q)])continue;int n=index(q);bool connected=false;
                auto a=surface_profile(p),b=surface_profile(q);
                if(d==0)connected=joined_vertical(b,next->water[n],a,other->water[j]);
                else if(d==5)connected=joined_vertical(a,other->water[j],b,next->water[n]);
                else {int axis=q.x!=p.x?0:2;connected=joined(a,other->water[j],b,next->water[n],axis,q[axis]>p[axis]);}
                if(connected&&visited.insert(key(q)).second)candidates.push(q);
            }
        }
        // Peel the aimed raised columns from their exposed top first. The old
        // distance-only order carved out the support and even the lake below,
        // leaving an overhang that the next side click could no longer reach.
        // Stay within one half-metre cell of the aimed column in X/Z; distant
        // high water in the connected search is not a preferred scoop target.
        std::map<Key,double> surrounding;
        for(const auto &[p,water]:take){
            if(std::abs(p.x-target.x)<=1&&std::abs(p.z-target.z)<=1)continue;
            double head=p.y*500.0+surface_profile(p).head(water);Key column=key(Vector3i(p.x,0,p.z));
            auto found=surrounding.find(column);if(found==surrounding.end()||head>found->second)surrounding[column]=head;
        }
        double floor_level=-1e30;
        if(!surrounding.empty()){
            std::vector<double> heads;for(const auto &[column,head]:surrounding)heads.push_back(head);
            std::sort(heads.begin(),heads.end());double level=heads[heads.size()/2];uint64_t excess=0;
            for(const auto &[p,water]:take){uint64_t retained=uint64_t(std::max(0.0,std::floor(surface_profile(p).volume(std::clamp(level-p.y*500.0,0.0,500.0))+1e-6)));
                if(water>retained)excess+=water-retained;}
            if(aim.y*1000>level+1&&excess>=amount)floor_level=level;
        }
        auto raised=[&](Vector3i p){return p.y>=target.y&&std::abs(p.x-target.x)<=1&&std::abs(p.z-target.z)<=1;};
        if(surrounding.empty()||floor_level> -1e20)std::stable_sort(take.begin(),take.end(),[&](const auto&a,const auto&b){
            bool ar=raised(a.first),br=raised(b.first);if(ar!=br)return ar;
            return ar&&a.first.y!=b.first.y?a.first.y>b.first.y:false;
        });
        if(!take.empty()){if(!plan_connected_scoop(take,amount,out,floor_level))return out;remaining=0;}
        amount-=remaining;
        if(!amount){
            // An explicit edit can empty the owner before its new mesh is published.
            // Retry the same click after publication instead of taking unrelated
            // nearby water or reporting a miss against a still-visible surface.
            if(publication_enabled&&(batch_active||publish_pending||mesh_set.count(region_key(target)))){
                prioritize_mesh(region_key(target));out["pending"]=true;out["reason"]="Updating displayed water";
            }else out["reason"]="No water within bucket reach";
            return out;
        }
    }
    if(pour&&!plan_placement(target,hit?Vector3(surface["point"]):to,amount,take,out,hit))return out;
    if(pour&&(!profile(*r,i).capacity()||total>MAX_TOTAL-amount)){out["reason"]="Aim at open space just above terrain";return out;}
    if(!bool(inventory->call("exchange_water",slot,pour,revision,int64_t(amount)))){out["reason"]="Bucket full / empty, or selected item changed";return out;}
    if(pour){apply_placement(take);}else{
        uint64_t remaining=amount;
        for(const auto &[p,available]:take){uint64_t debit=std::min(remaining,available);if(!debit)break;
            preserve_mesh_region(region_key(p));auto &region=regions.at(region_key(p));int cell_index=index(p);
            if(region.vacancies.empty())region.vacancies.resize(512,0);
            region.vacancies[cell_index]=uint32_t(std::min<uint64_t>(125000,uint64_t(region.vacancies[cell_index])+debit));
            region.water[cell_index]-=debit;changed(p);remaining-=debit;}
        total-=amount;
    }
    changed(target);prioritize_mesh(region_key(target));out["ok"]=true;out["water_ml"]=int64_t(amount);out["units"]=1;out["reason"]=pour?"Placed one water unit (1 m3)":"Bucket filled: one water unit (1 m3)";out["point"]=Vector3(target)*0.5;return out;
}
Vector3 NativeRegionalWater::surface_near(const Vector3 &point,double radius) const {
    Vector3 best(INFINITY,INFINITY,INFINITY);if(!point.is_finite()||!std::isfinite(radius)||radius<0||radius>3)return best;
    Vector3 margin(radius+0.5,radius+0.5,radius+0.5);
    Vector3i lo=Vector3i(((point-margin)/4.0).floor()),hi=Vector3i(((point+margin)/4.0).floor());double distance=radius*radius;
    for(int z=std::max(0,lo.z);z<=std::min(499,hi.z);++z)for(int y=std::max(0,lo.y);y<=std::min(63,hi.y);++y)for(int x=std::max(0,lo.x);x<=std::min(499,hi.x);++x){
        const bool proxy=surrounding_ocean&&std::min({x,z,499-x,499-z})<35&&!ocean_column_published(x,z);
        if(proxy&&(!publication_enabled||y<9||y>10))continue;
        Key k=key(Vector3i(x,y,z));if(!publication_enabled&&!surface_ready(k))continue;QuerySurface temporary;const QuerySurface *selected=query_surface(k,temporary);if(!selected)continue;const QuerySurface &mesh=*selected;
        Vector3 origin=Vector3(position(k))*4,local=point-origin;
        auto consider=[&](Vector3 q){double d=local.distance_squared_to(q);if(d<distance){distance=d;best=q+origin;}};
        for(int i=0;i<mesh.indices.size();i+=3){
            if(proxy&&!mesh.on_ocean_proxy(i,y))continue;
            if((mesh.vertex(i+2)-mesh.vertex(i)).cross(mesh.vertex(i+1)-mesh.vertex(i)).y<=0)continue;
            Vector3 a=mesh.vertex(i),b=mesh.vertex(i+1),c=mesh.vertex(i+2);
            Vector3 u=b-a,v=c-a,n=u.cross(v);double n2=n.length_squared();if(n2<1e-16)continue;
            Vector3 q=local-n*(n.dot(local-a)/n2),w=q-a;
            double uu=u.dot(u),uv=u.dot(v),vv=v.dot(v),wu=w.dot(u),wv=w.dot(v),denom=uu*vv-uv*uv;
            if(denom>1e-16){double bu=(vv*wu-uv*wv)/denom,bv=(uu*wv-uv*wu)/denom;if(bu>=0&&bv>=0&&bu+bv<=1)consider(q);}
            for(int edge=0;edge<3;++edge){Vector3 start=mesh.vertex(i+edge),delta=mesh.vertex(i+(edge+1)%3)-start;
                double length=delta.length_squared();if(length>1e-16)consider(start+delta*std::clamp(double((local-start).dot(delta))/length,0.0,1.0));}
        }
    }
    return best;
}

Dictionary NativeRegionalWater::cell_geometry(const Vector3 &point) const {
    Dictionary out;if(!point.is_finite())return out;Vector3i p=cell(point);const Region *r=get(p);if(!r)return out;
    int i=index(p);auto shape=surface_profile(p);double h=shape.head(r->water[i]);auto footprint=shape.footprint(h);
    out["bottom"]=p.y*0.5+shape.bottom(point.x*2-p.x,point.z*2-p.z)*0.001;
    out["head"]=p.y*0.5+shape.surface(h,point.x*2-p.x,point.z*2-p.z)*0.001;out["slope_x"]=0.0;out["slope_z"]=0.0;out["capacity_ml"]=int64_t(shape.capacity());out["cut"]=shape.cut;
    out["wet_centroid"]=Vector3(p)*0.5+Vector3(footprint.x*0.5,shape.bottom(footprint.x,footprint.z)*0.001,footprint.z*0.5);
    int connections=0;
    for(int d=0;d<6;++d){Vector3i q=p+directions[d];const Region *other=get(q);if(!other||!other->water[index(q)])continue;
        auto next=surface_profile(q);uint64_t amount=other->water[index(q)];bool linked=false;
        if(d==0)linked=joined_vertical(next,amount,shape,r->water[i]);
        else if(d==5)linked=joined_vertical(shape,r->water[i],next,amount);
        else{int axis=q.x!=p.x?0:2;linked=joined(shape,r->water[i],next,amount,axis,q[axis]>p[axis]);}
        if(linked)connections|=1<<d;
    }
    out["connections"]=connections;
    return out;
}
bool NativeRegionalWater::has_deferred_overlap(const AABB &bounds) const {
    if(!bounds.position.is_finite()||!bounds.size.is_finite()||bounds.size.x<0||bounds.size.y<0||bounds.size.z<0)return true;
    if(deferred_regions.empty())return false;
    Vector3 end=bounds.position+bounds.size;
    if(!end.is_finite())return true;
    Vector3 lo=bounds.position.max(Vector3(0,0,0)),hi=end.min(Vector3(2000,256,2000));
    if(lo.x>hi.x||lo.y>hi.y||lo.z>hi.z)return false;
    // Key order is x/y/z. Seek each intersected row, never scan all edits.
    int x0=int(lo.x/4),x1=std::min(499,int(hi.x/4));
    int y0=int(lo.y/4),y1=std::min(63,int(hi.y/4));
    int z0=int(lo.z/4),z1=std::min(499,int(hi.z/4));
    for(int x=x0;x<=x1;++x)for(int y=y0;y<=y1;++y){
        auto it=deferred_regions.lower_bound(key(Vector3i(x,y,z0)));
        if(it!=deferred_regions.end()&&it->first<=key(Vector3i(x,y,z1)))return true;
    }
    return false;
}
bool NativeRegionalWater::is_public_region_ready(const AABB &bounds) const {
    if(!is_public_projection()||!bounds.position.is_finite()||!bounds.size.is_finite()||
       bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0||!(bounds.position+bounds.size).is_finite()||
       fill.running||surface_budget_failed)return false;
    const auto end=bounds.position+bounds.size;
    const double lo_x=std::max(0.0,double(bounds.position.x)),lo_z=std::max(0.0,double(bounds.position.z));
    const double hi_x=std::min(2000.0,double(end.x)),hi_z=std::min(2000.0,double(end.z));
    if(lo_x>=hi_x||lo_z>=hi_z)return false;
    // Depth can follow touching wet intervals above the actor. Certify the
    // complete local column, rather than treating an unknown upper layer as dry.
    const int x0=std::max(0,int(std::floor((lo_x-4)/4))),x1=std::min(499,int(std::ceil((hi_x+4)/4))-1);
    const int z0=std::max(0,int(std::floor((lo_z-4)/4))),z1=std::min(499,int(std::ceil((hi_z+4)/4))-1);
    // Faces belong to their minimum endpoint and can extend half a metre past
    // an owner's positive edge; include that predecessor in publication checks.
    const int ox0=std::max(0,int(std::floor((lo_x-.5)/4))),ox1=std::min(499,int(std::ceil(hi_x/4))-1);
    const int oz0=std::max(0,int(std::floor((lo_z-.5)/4))),oz1=std::min(499,int(std::ceil(hi_z/4))-1);
    auto in_window=[](Key k,int a,int b,int c,int d){const auto p=position(k);return p.x>=a&&p.x<=b&&p.z>=c&&p.z<=d;};
    auto owner=[&](Key k){return in_window(k,ox0,ox1,oz0,oz1);};
    // Key order is x/y/z. Seek relevant x columns in bounded native maps;
    // neither scene code nor this query walks every cell of a world volume.
    auto visit=[&](const auto &records,const auto &accept){
        for(int x=x0;x<=x1;++x){
            auto it=records.lower_bound(key(Vector3i(x,0,z0)));const Key last=key(Vector3i(x,63,z1));
            for(;it!=records.end()&&it->first<=last;++it){
                const auto p=position(it->first);
                if(p.z>=z0&&p.z<=z1&&!accept(it->first,it->second))return false;
            }
        }return true;
    };
    if(!visit(deferred_regions,[](Key,const auto &){return false;}))return false;
    if(!visit(regions,[&](Key k,const Region &r){return r.valid&&r.has_density&&(!owner(k)||published_regions.count(k));}))return false;
    for(Key k:request_set)if(in_window(k,x0,x1,z0,z1))return false;
    for(Key k:mesh_set)if(owner(k))return false;
    if(batch_active||publish_pending)for(Key k:batch_owners)if(owner(k))return false;
    return true;
}
bool NativeRegionalWater::overlaps_occupied(const AABB &bounds) const {
    // Conservative edit admission against authoritative occupancy, including
    // temporarily invalid contacts. No terrain sampling or mesh work is needed.
    if(!bounds.position.is_finite()||!bounds.size.is_finite()||bounds.size.x<0||bounds.size.y<0||bounds.size.z<0)return true;
    if(is_public_projection()&&has_deferred_overlap(bounds))return true;
    if(!total)return false;
    for(const auto &[k,r]:regions){Vector3i base=position(k)*8;
        if(!AABB(Vector3(base)*.5,Vector3(4,4,4)).intersects(bounds))continue;
        for(int i=0;i<512;i++)if(r.water[i]){
            Vector3i p=base+Vector3i(i%8,(i/8)%8,i/64);
            if(AABB(Vector3(p)*.5,Vector3(.5,.5,.5)).intersects(bounds))return true;
        }
    }
    return false;
}
PackedByteArray NativeRegionalWater::capture_local_snapshot(const AABB &bounds) const {
    if(!bounds.position.is_finite()||!bounds.size.is_finite()||bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0)return {};
    if(is_public_projection()&&has_deferred_overlap(bounds))return {};
    Ref<NativeRegionalWater> copy;copy.instantiate();
    for(const auto &[k,r]:regions)if(bounds.intersects(AABB(Vector3(position(k))*4,Vector3(4,4,4)))){
        if(copy->regions.size()>=256)return {};
        copy->regions.emplace(k,r);for(auto amount:r.water)copy->total+=amount;
    }
    Ref<NativeLakeCatalog> catalog;catalog.instantiate();return copy->capture_snapshot(catalog->encode(Array()));
}
double NativeRegionalWater::depth_at(const Vector3 &point) const {
    if(is_public_projection()&&has_deferred_overlap(AABB(point,Vector3())))return std::numeric_limits<double>::quiet_NaN();
    auto visible=[&](Vector3i p)->const Region*{
        if(!publication_enabled)return get(p);
        auto found=published_occupancy.find(region_key(p));
        return found==published_occupancy.end()?nullptr:&found->second;
    };
    auto head=[&](Vector3i p,const WaterCellProfile &shape,uint64_t amount){
        if(publication_enabled){auto surface=published_surfaces.find(region_key(p));
            if(surface!=published_surfaces.end()){const auto &records=surface->second.reconstructed;const auto i=index(p);
                auto record=std::lower_bound(records.begin(),records.end(),i,[](const ReconstructedCell &r,int value){return r.index<value;});
                if(record!=records.end()&&record->index==i){const auto &h=record->heights;double x=(point.x-p.x*.5)*2,z=(point.z-p.z*.5)*2;
                    return 1000*(x>=z?h[0]+(h[1]-h[0])*x+(h[3]-h[1])*z:h[0]+(h[3]-h[2])*x+(h[2]-h[0])*z);}
            }
        }
        return shape.head(amount);
    };
    if(!point.is_finite())return 0;Vector3i p=cell(point);const Region *r=visible(p);if(!r)return 0;int i=index(p);
    auto shape=profile(*r,i);if(!shape.capacity()||head(p,shape,r->water[i])<=0)return 0;
    double bottom=0,top=0,lx=point.x-p.x*.5,lz=point.z-p.z*.5;
    if(!shape.wet_interval(lx,point.y-p.y*.5,lz,head(p,shape,r->water[i]),bottom,top))return 0;
    top+=p.y*.5;
    // Follow only touching wet intervals, never through an occupied ceiling.
    for(int y=p.y+1;y<509;++y){Vector3i q(p.x,y,p.z);
        if(is_public_projection()&&top>=y*.5-.00001&&deferred_regions.count(region_key(q)))return std::numeric_limits<double>::quiet_NaN();
        const Region *above=visible(q);if(!above||top<y*.5-.00001)break;
        int j=index(q);auto shape_above=profile(*above,j);double lo=0,hi=0;
        if(!shape_above.wet_interval(lx,0,lz,head(q,shape_above,above->water[j]),lo,hi)||lo>0)break;
        top=y*.5+hi;}
    return std::max(0.0,top-point.y);
}
PackedByteArray NativeRegionalWater::placement_mask(const TypedArray<Transform3D> &transforms) const {
    PackedByteArray result;if(transforms.size()>512)return result;result.resize(transforms.size());
    // Vegetation roots are sunk into terrain (ground cover by 3 cm). Probe the
    // root and just above it; a solid root alone must not admit submerged grass.
    // Only local occupancy matters here, not the full swimming-depth column.
    auto wet=[&](Vector3 point){
        if(!point.is_finite())return true;
        Vector3i p=cell(point);if(is_public_projection()&&deferred_regions.count(region_key(p)))return true;
        const Region *r=get(p);if(!r)return false;
        int j=index(p);if(!r->water[j])return false;
        auto shape=surface_profile(p);double lo=0,hi=0;
        return shape.wet_interval(point.x-p.x*.5,point.y-p.y*.5,point.z-p.z*.5,shape.head(r->water[j]),lo,hi)&&hi>point.y-p.y*.5;
    };
    for(int i=0;i<transforms.size();++i){Transform3D t=transforms[i];result.set(i,wet(t.origin)||wet(t.origin+Vector3(0,.08,0))?1:0);}
    return result;
}
void NativeRegionalWater::preserve_mesh_region(Key k){
    if(!batch_active||!mesh_snapshot_dependencies.count(k)||mesh_snapshot.count(k)||mesh_snapshot_absent.count(k))return;
    auto found=regions.find(k);
    if(found==regions.end())mesh_snapshot_absent.insert(k);else mesh_snapshot.emplace(k,found->second);
}
const NativeRegionalWater::Region *NativeRegionalWater::surface_region(Key k,bool snapshot) const {
    if(snapshot){
        if(mesh_snapshot_absent.count(k))return nullptr;
        auto saved=mesh_snapshot.find(k);if(saved!=mesh_snapshot.end())return &saved->second;
    }
    auto live=regions.find(k);return live==regions.end()?nullptr:&live->second;
}
void NativeRegionalWater::prioritize_mesh(Key k){
    if(!mesh_set.count(k)||meshes.empty()||meshes.front()==k)return;
    auto found=std::find(meshes.begin(),meshes.end(),k);
    if(found!=meshes.end()){meshes.erase(found);meshes.push_front(k);}
}
void NativeRegionalWater::cancel_mesh_batch(){
    if(pending_mesh_job.is_valid()){pending_mesh_job->cancel();pending_mesh_job.unref();}
    if(!batch_active&&!publish_pending)return;
    for(Key k:batch_owners){if(mesh_set.insert(k).second)meshes.push_back(k);if(batch_urgent)urgent_meshes.insert(k);}
    batch_active=false;publish_pending=false;staged_surface_bytes=0;staged_surface_delta=0;staged_ready.clear();staged_occupancy.clear();staged_surfaces.clear();batch_queue.clear();batch_owners.clear();mesh_snapshot.clear();mesh_snapshot_absent.clear();mesh_snapshot_dependencies.clear();
}
int64_t NativeRegionalWater::interrupt_relaxation(){
    cancel_mesh_batch();equilibrium_capture.unref();
    int64_t delta=0;
    if(!relaxation_before.empty()){
        for(auto &[k,old]:relaxation_before){auto live=regions.find(k);if(live==regions.end())continue;
            const Region &r=live->second;const auto &saved=static_cast<const SnapshotArray<uint64_t,512>&>(old.water);
            for(int i=0;i<512;++i)delta+=int64_t(saved[i])-int64_t(r.water[i]);
            live->second.water=old.water;live->second.vacancies=std::move(old.vacancies);live->second.ocean_state=old.ocean_state;
            wake_settling(k);
        }
        total=uint64_t(int64_t(total)+delta);relaxation_before.clear();
        // The wider solve started only after the previous edit publication.
        // Its discarded dirty owners must not delay the incoming local edit.
        mesh_set=std::move(relaxation_dirty_before);meshes.assign(mesh_set.begin(),mesh_set.end());
        urgent_meshes.clear();invalidate_snapshot();
    }
    return delta;
}
Dictionary NativeRegionalWater::next_mesh_batch(bool background,bool indexed_only,bool prepared_only,bool joint_edit){
    return advance_mesh_batch(background,indexed_only,prepared_only,joint_edit,false);
}
Dictionary NativeRegionalWater::advance_mesh_batch(bool background,bool indexed_only,bool prepared_only,bool joint_edit,bool sealed){
    Dictionary result;publication_enabled=true;
    if(prepared_only && (!batch_active || pending_mesh_job.is_null() || !indexed_only))return result;
    if(surface_budget_failed){result["batch"]=int64_t(batch_id);result["complete"]=false;result["failure"]="Water boundary preparation budget exceeded; last published water retained";return result;}
    if(publish_pending){result["batch"]=int64_t(batch_id);result["complete"]=true;return result;}
    if(!batch_active){
        if(meshes.empty())return result;
        // Only dirty owners with overlapping reconstruction halos must publish
        // together. Distant pools must not wait for one global mesh batch.
        for(auto it=urgent_meshes.begin();it!=urgent_meshes.end();)if(!mesh_set.count(*it))it=urgent_meshes.erase(it);else ++it;
        batch_urgent=!urgent_meshes.empty();
        // A joint terrain edit publishes its dirty water owners together,
        // including separate wet pockets within the changed terrain. Wider
        // equilibrium stays in the ordinary queue.
        if(joint_edit&&!batch_urgent)return result;
        if(joint_edit){
            for(Key k:urgent_meshes)if(!surface_ready(k,false))return result;
            batch_owners.assign(urgent_meshes.begin(),urgent_meshes.end());
            for(Key k:batch_owners)mesh_set.erase(k);
            urgent_meshes.clear();
        }else{
        auto dry_before_and_after=[&](Key k){
            if(published_surfaces.count(k)||!dry_surface_owner(k,false))return false;
            auto old=published_occupancy.find(k);
            if(old==published_occupancy.end())return true;
            const Region &prior=old->second;
            return std::none_of(prior.water.begin(),prior.water.end(),[](uint64_t ml){return ml!=0;});
        };
        Key seed=batch_urgent?*urgent_meshes.begin():meshes.front();
        bool has_surface=false;
        if(batch_urgent){
            auto wet=std::find_if(urgent_meshes.begin(),urgent_meshes.end(),[&](Key k){return !dry_before_and_after(k);});
            if(wet!=urgent_meshes.end()){seed=*wet;has_surface=true;}
        }
        mesh_set.erase(seed);urgent_meshes.erase(seed);batch_owners.push_back(seed);
        for(size_t i=0;i<batch_owners.size();++i){
            // Include a dry neighbour's occupancy in this revision. Its empty
            // surface cannot connect this mesh to a second pool across it.
            if(has_surface && dry_before_and_after(batch_owners[i]))continue;
            Vector3i p=position(batch_owners[i]);
            for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){
                Vector3i n=p+Vector3i(x,y,z);
                if(n.x<0||n.x>=500||n.y<0||n.y>=64||n.z<0||n.z>=500)continue;
                Key k=key(n);if(batch_urgent&&!urgent_meshes.count(k))continue;
                if(mesh_set.erase(k)){urgent_meshes.erase(k);batch_owners.push_back(k);}
            }
        }
        }
        // Reconstruction and readiness read only each owner's one-region halo.
        // Copy-on-write must not retain mutations elsewhere in the world.
        if(!sealed)for(Key owner:batch_owners){
            Vector3i p=position(owner);
            for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){
                Vector3i n=p+Vector3i(x,y,z);
                if(n.x>=0&&n.x<500&&n.y>=0&&n.y<64&&n.z>=0&&n.z<500)mesh_snapshot_dependencies.insert(key(n));
            }
        }
        batch_queue.assign(batch_owners.begin(),batch_owners.end());
        meshes.erase(std::remove_if(meshes.begin(),meshes.end(),[&](Key k){return !mesh_set.count(k);}),meshes.end());
        batch_active=true;++batch_id;
    }
    result["batch"]=int64_t(batch_id);result["complete"]=false;
    uint64_t start=Time::get_singleton()->get_ticks_usec();
    auto stage_dry=[&](Key owner){
        if(published_surfaces.count(owner)||!dry_surface_owner(owner,true))return false;
        staged_ready.insert(owner);
        if(const Region *r=surface_region(owner,true))staged_occupancy.insert_or_assign(owner,*r);
        return true;
    };
    for(int attempt=0;attempt<8&&(!batch_queue.empty()||pending_mesh_job.is_valid());++attempt){
        Key k=0;SurfaceMesh mesh;
        if(pending_mesh_job.is_valid()){
            if(prepared_only){
                auto &job=*pending_mesh_job.ptr();
                std::lock_guard<std::mutex> lock(job.delivery_mutex);
                auto item=job.deliverable.find(job.consumed);
                // Keep one completed successor. Only the joined job knows the
                // final prefix that fits its reservation and can release it.
                if(item==job.deliverable.end() || !job.deliverable.count(job.consumed+1)){
                    result["pending"]=true;return result;
                }
                k=job.owners[job.consumed++];mesh=std::move(item->second);job.deliverable.erase(item);
            }else{
                if(!pending_mesh_job->is_ready()){result["pending"]=true;return result;}
                k=pending_mesh_job->owners[pending_mesh_job->consumed];
                mesh=std::move(pending_mesh_job->results[pending_mesh_job->consumed++]);
            }
            // Callers can request the expanded diagnostic stream even after dispatch.
            if(mesh.valid&&!indexed_only&&pending_mesh_job->indexed_only&&!mesh.render_indices.is_empty()){
                mesh=SurfaceMesh{};
                mesh=build_surface(k,true);
            }
            if(!prepared_only){mesh_worker_us=pending_mesh_job->elapsed_us;max_mesh_worker_us=std::max(max_mesh_worker_us,mesh_worker_us);}
            if(!prepared_only && pending_mesh_job->consumed==pending_mesh_job->results.size()){
                // A dense group can fill its output allowance before all owners.
                // Resume the untouched suffix instead of failing the whole lake.
                batch_queue.insert(batch_queue.begin(),pending_mesh_job->owners.begin()+pending_mesh_job->consumed,pending_mesh_job->owners.end());
                pending_mesh_job->release_reservation();pending_mesh_job.unref();
            }
        }else{
            k=batch_queue.front();batch_queue.pop_front();
            if(!sealed&&!surface_ready(k,true)){if(mesh_set.insert(k).second)meshes.push_back(k);if(batch_urgent)urgent_meshes.insert(k);continue;}
            if(background){
                if(stage_dry(k))continue;
                // At most two retained jobs globally: one cancelled predecessor
                // and one current job. The script starts only one task at once.
                constexpr uint64_t charge=128*1024*1024,limit=2*charge;
                uint64_t prior=NativeWaterMeshJob::pending_bytes.load();
                do{if(prior>limit-charge){batch_queue.push_front(k);result["pending"]=true;return result;}}
                while(!NativeWaterMeshJob::pending_bytes.compare_exchange_weak(prior,prior+charge));
                Ref<NativeWaterMeshJob> job;job.instantiate();job->reserved_bytes=charge;job->indexed_only=indexed_only;job->foreground=joint_edit;job->owners.push_back(k);job->batch=batch_id;
                if(sealed)job->sealed_store=this;else job->frozen.instantiate();
                // Amortize worker dispatch and frame latency across a bounded
                // group; packets still upload under the main-thread budget.
                // Keep a local edit together when it fits the immutable
                // snapshot. Background rebuilds retain their smaller slices.
                const size_t owner_limit=batch_urgent?128:64;
                for(size_t examined=0;examined<2*owner_limit&&job->owners.size()<owner_limit&&!batch_queue.empty();++examined){
                    Key next=batch_queue.front();batch_queue.pop_front();
                    if(sealed||surface_ready(next,true)){if(!stage_dry(next))job->owners.push_back(next);}
                    else {if(mesh_set.insert(next).second)meshes.push_back(next);if(batch_urgent)urgent_meshes.insert(next);}
                }
                uint64_t halo_bytes=0;
                for(size_t owner_index=0;!sealed&&owner_index<job->owners.size();++owner_index){
                Key owner=job->owners[owner_index];Vector3i c=position(owner);
                std::array<std::pair<Key,const Region*>,27> additions;
                size_t count=0;
                uint64_t additional=0;
                for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){
                    Vector3i p=c+Vector3i(x,y,z);if(p.x<0||p.y<0||p.z<0||p.x>=500||p.y>=64||p.z>=500)continue;
                    Key neighbor=key(p);if(job->frozen->regions.count(neighbor))continue;
                    if(const Region *region=surface_region(neighbor,true)){
                        additions[count++]={neighbor,region};
                        additional+=sizeof(Region)+Region::payload_bytes;
                        if(region->contacts)additional+=region->contacts->bytes;
                        if(region->structures)additional+=region->structures->bytes;
                    }
                }
                if(owner_index&&halo_bytes+additional>charge/2){
                    batch_queue.insert(batch_queue.begin(),job->owners.begin()+owner_index,job->owners.end());
                    job->owners.resize(owner_index);break;
                }
                halo_bytes+=additional;
                // The live store cannot change during this main-thread call.
                // Copy only newly admitted halo regions, once per snapshot.
                for(size_t i=0;i<count;++i)
                    job->frozen->regions.emplace(additions[i].first,*additions[i].second);
                }
                if(!sealed){job->frozen->western_ocean=western_ocean;job->frozen->surrounding_ocean=surrounding_ocean;}
                pending_mesh_job=job;result["job"]=job;result["pending"]=true;
                mesh_us=Time::get_singleton()->get_ticks_usec()-start;max_mesh_us=std::max(max_mesh_us,mesh_us);return result;
            }
            mesh=build_surface(k,true,false,nullptr,nullptr,indexed_only?SurfaceStreams::Indexed:SurfaceStreams::All);
        }
        if(!mesh.valid){cancel_mesh_batch();surface_budget_failed=true;result["failure"]="Water boundary preparation failed at "+String(position(k))+": "+String(mesh.faces.get("failure","unspecified geometry failure"));return result;}
        const PackedByteArray digest=mesh.faces.get("render_digest",PackedByteArray());
        const uint64_t bytes=uint64_t(mesh.query_vertices.size())*sizeof(Vector3)+uint64_t(mesh.query_indices.size())*sizeof(int32_t)+mesh.owners.size()*sizeof(uint16_t)+mesh.reconstructed.size()*sizeof(ReconstructedCell)+digest.size();
        const auto old=published_surfaces.find(k);
        const uint64_t old_bytes=old==published_surfaces.end()?0:old->second.bytes();
        const int64_t projected=int64_t(query_cache_bytes)+staged_surface_delta+int64_t(bytes)-int64_t(old_bytes);
        if(staged_surface_bytes+bytes>MAX_SURFACE_CACHE_BYTES||projected>int64_t(MAX_SURFACE_CACHE_BYTES)){
            cancel_mesh_batch();surface_budget_failed=true;result["failure"]="Water surface cache budget exceeded; last published water retained";return result;
        }
        staged_surface_bytes+=bytes;staged_surface_delta+=int64_t(bytes)-int64_t(old_bytes);
        staged_ready.insert(k);
        if(const Region *region=surface_region(k,true))staged_occupancy.insert_or_assign(k,*region);
        // Empty geometry only needs publication when retiring an existing mesh.
        if(mesh.query_vertices.is_empty()&&!published_surfaces.count(k))continue;
        Array arrays;arrays.resize(Mesh::ARRAY_MAX);
        arrays[Mesh::ARRAY_VERTEX]=mesh.vertices;arrays[Mesh::ARRAY_NORMAL]=mesh.normals;arrays[Mesh::ARRAY_TEX_UV]=mesh.uv;arrays[Mesh::ARRAY_COLOR]=mesh.colors;
        staged_surfaces[k]={mesh.query_vertices,mesh.query_indices,std::move(mesh.owners),std::move(mesh.reconstructed),digest};
        Array compact;compact.resize(Mesh::ARRAY_MAX);
        compact[Mesh::ARRAY_VERTEX]=mesh.render_vertices;compact[Mesh::ARRAY_NORMAL]=mesh.render_normals;compact[Mesh::ARRAY_TEX_UV]=mesh.render_uv;compact[Mesh::ARRAY_COLOR]=mesh.render_colors;compact[Mesh::ARRAY_INDEX]=mesh.render_indices;
        result["render_arrays"]=compact;result["coordinate"]=position(k);result["origin"]=Vector3(position(k))*4;result["faces"]=mesh.faces;result["arrays"]=indexed_only?compact:arrays;result["vertices"]=mesh.render_indices.size();break;
    }
    if(batch_queue.empty()&&pending_mesh_job.is_null()){
        result["complete"]=true;batch_active=false;publish_pending=true;mesh_snapshot.clear();mesh_snapshot_absent.clear();mesh_snapshot_dependencies.clear();
    }
    mesh_us=Time::get_singleton()->get_ticks_usec()-start;max_mesh_us=std::max(max_mesh_us,mesh_us);return result;
}
bool NativeRegionalWater::commit_mesh_batch(int64_t id,const Array &retiring,const Array &revealing){
    if(!publish_pending||id<0||uint64_t(id)!=batch_id)return false;
    for(Key k:staged_ready){if(regions.count(k))published_regions.insert(k);else published_regions.erase(k);relaxation_before.erase(k);}
    if(relaxation_before.empty())relaxation_dirty_before.clear();
    for(Key k:staged_ready){auto found=staged_occupancy.find(k);if(found==staged_occupancy.end())published_occupancy.erase(k);else published_occupancy.insert_or_assign(k,std::move(found->second));}
    staged_occupancy.clear();staged_ready.clear();
    for(auto &[k,surface]:staged_surfaces){
        auto old=published_surfaces.find(k);
        if(old!=published_surfaces.end())query_cache_bytes-=old->second.bytes();
        if(surface.vertices.is_empty())published_surfaces.erase(k);
        else{
            query_cache_bytes+=surface.bytes();
            published_surfaces[k]=std::move(surface);
        }
    }
    staged_surfaces.clear();staged_surface_bytes=0;staged_surface_delta=0;batch_owners.clear();publish_pending=false;published_batch=batch_id;
    // One main-thread transaction publishes queries and visibility. Nodes were
    // constructed and all script bookkeeping prepared in prior budgeted slices.
    for(int i=0;i<retiring.size();++i){Object *object=retiring[i];if(auto *node=Object::cast_to<MeshInstance3D>(object))node->set_visible(false);}
    for(int i=0;i<revealing.size();++i){Object *object=revealing[i];if(auto *node=Object::cast_to<MeshInstance3D>(object))node->set_visible(true);}
    return true;
}
const NativeRegionalWater::QuerySurface *NativeRegionalWater::query_surface(Key k,QuerySurface &temporary) const {
    if(publication_enabled){
        auto found=published_surfaces.find(k);if(found==published_surfaces.end())return nullptr;
        ++query_cache_hits;return &found->second;
    }
    // Immediate native diagnostics have no renderer. The game enables published
    // queries with its first batch and never rebuilds geometry to target water.
    SurfaceMesh mesh=build_surface(k,false,false,nullptr,nullptr,SurfaceStreams::Query);++query_builds;if(!mesh.valid)return nullptr;
    temporary={mesh.query_vertices,mesh.query_indices,std::move(mesh.owners),std::move(mesh.reconstructed)};return &temporary;
}
bool NativeRegionalWater::surface_ready(Key k,bool snapshot) const {
    Vector3i c=position(k);const bool projected=is_public_projection();
    for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){
        Vector3i n=c+Vector3i(x,y,z);if(n.x<0||n.y<0||n.z<0)continue;
        // An indexed owner is unavailable until authenticated arrival. Only
        // absent index membership certifies an empty reconstruction neighbour.
        if(projected&&deferred_regions.count(key(n)))return false;
        const Region *neighbour=surface_region(key(n),snapshot);if(neighbour&&!neighbour->valid)return false;
    }
    return true;
}
Dictionary NativeRegionalWater::raycast_surface(const Vector3 &from,const Vector3 &to) const {
    Dictionary result;result["hit"]=false;
    if(!from.is_finite()||!to.is_finite()||from.distance_to(to)>5.0)return result;
    Vector3 direction=to-from;if(direction.length_squared()<1e-12)return result;
    Vector3 low=from.min(to)-Vector3(0.5,0.5,0.5),high=from.max(to)+Vector3(0.5,0.5,0.5);
    Vector3i lo=Vector3i((low/4.0).floor()),hi=Vector3i((high/4.0).floor());
    double nearest=2.0;Vector3 point,normal;Vector3i owner;
    // The five-metre reach bounds the candidate owner box. Build from precisely
    // the rendering source; never use an independent shoreline polygon or level.
    for(int z=std::max(0,lo.z);z<=std::min(499,hi.z);++z)for(int y=std::max(0,lo.y);y<=std::min(63,hi.y);++y)for(int x=std::max(0,lo.x);x<=std::min(499,hi.x);++x){
        const bool proxy=surrounding_ocean&&std::min({x,z,499-x,499-z})<35&&!ocean_column_published(x,z);
        if(proxy&&(!publication_enabled||y<9||y>10))continue;
        Key k=key(Vector3i(x,y,z));if(!publication_enabled&&!surface_ready(k))continue;
        QuerySurface temporary;const QuerySurface *selected=query_surface(k,temporary);if(!selected)continue;const QuerySurface &mesh=*selected;
        Vector3 local_from=from-Vector3(position(k))*4;
        for(int i=0;i<mesh.indices.size();i+=3){
            if(mesh.owners[i/3]&0x8000)continue; // Buried contact is not a bucket target.
            if(proxy&&!mesh.on_ocean_proxy(i,y))continue;
            Vector3 a=mesh.vertex(i),e1=mesh.vertex(i+1)-a,e2=mesh.vertex(i+2)-a;
            Vector3 h=direction.cross(e2);double determinant=e1.dot(h);if(std::abs(determinant)<1e-12)continue;
            double inverse=1.0/determinant;Vector3 offset=local_from-a;double u=offset.dot(h)*inverse;if(u< -1e-6||u>1.000001)continue;
            Vector3 q=offset.cross(e1);double v=direction.dot(q)*inverse;if(v< -1e-6||u+v>1.000001)continue;
            double t=e2.dot(q)*inverse;if(t<0||t>1||t>=nearest)continue;
            nearest=t;point=from+direction*t;normal=e2.cross(e1).normalized();const int cell=mesh.owners[i/3]&511;owner=position(k)*8+Vector3i(cell%8,(cell/8)%8,cell/64);
        }
    }
    if(nearest<=1){result["hit"]=true;result["point"]=point;result["normal"]=normal;result["cell"]=owner;}
    return result;
}
Dictionary NativeRegionalWater::next_mesh(bool include_contacts){
    Dictionary result;if(meshes.empty())return result;uint64_t start=Time::get_singleton()->get_ticks_usec();
    // Invalid occupancy is unknown, not empty space. Retain the last published
    // surface until its bounded reconstruction neighbourhood is sampled again.
    // Rotate only a bounded number of entries so blocked shores do not starve
    // independent water or turn a frame into an unbounded queue scan.
    Key k=0;bool ready=false;const size_t attempts=std::min<size_t>(meshes.size(),8);
    for(size_t attempt=0;attempt<attempts;++attempt){
        k=meshes.front();meshes.pop_front();
        if(surface_ready(k)){ready=true;mesh_set.erase(k);break;}
        meshes.push_back(k);
    }
    if(!ready)return result;
    SurfaceMesh mesh=build_surface(k,false,include_contacts);
    if(!mesh.valid){surface_budget_failed=true;if(mesh_set.insert(k).second)meshes.push_back(k);return result;}
    if(include_contacts){Array owners;for(int encoded:mesh.owners){int owner=encoded&511;owners.push_back(position(k)*8+Vector3i(owner%8,(owner/8)%8,owner/64));}result["owners"]=owners;}
    result["coordinate"]=position(k);result["origin"]=Vector3(position(k))*4;result["faces"]=mesh.faces;Array arrays;arrays.resize(Mesh::ARRAY_MAX);
    arrays[Mesh::ARRAY_VERTEX]=mesh.vertices;arrays[Mesh::ARRAY_NORMAL]=mesh.normals;arrays[Mesh::ARRAY_TEX_UV]=mesh.uv;arrays[Mesh::ARRAY_COLOR]=mesh.colors;result["arrays"]=arrays;result["vertices"]=mesh.vertices.size();
    mesh_us=Time::get_singleton()->get_ticks_usec()-start;max_mesh_us=std::max(max_mesh_us,mesh_us);return result;
}
// Each worker lane owns this cache only for one immutable mesh job. Adjacent
// owners share clipping halos; inverse volume must not be solved again for
// every occurrence of the same cell. No pointers outlive the frozen input.
struct WaterSurfaceProfileCache {
    static constexpr size_t MAX_CELLS=8192;
    struct Entry {WaterCellProfile shape;uint64_t amount=0;double head=0;bool full=false;uint64_t key=UINT64_MAX;};
    std::vector<Entry> cells=std::vector<Entry>(MAX_CELLS);
    Entry &slot(uint64_t k){return cells[(k*11400714819323198485ull)>>(64-13)];}
    struct Reconstruction {
        uint64_t key=UINT64_MAX;
        std::array<double,4> heights{};
        bool has_head=false,changed=false;
    };
    std::vector<Reconstruction> reconstructions=std::vector<Reconstruction>(MAX_CELLS);
    Reconstruction &surface(uint64_t k){return reconstructions[(k*11400714819323198485ull)>>(64-13)];}
    struct SaturatedRows {
        uint64_t valid=0;
        std::array<uint8_t,64> masks{};
    };
    std::unordered_map<uint64_t,SaturatedRows> saturated;
};
bool NativeRegionalWater::dry_surface_owner(Key k,bool snapshot) const {
    const auto coordinate=position(k);
    const Region *owner=surface_region(k,snapshot);
    if(!owner)return !(surrounding_ocean&&std::min({coordinate.x,coordinate.z,499-coordinate.x,499-coordinate.z})<35);
    if(!owner->valid||std::any_of(owner->water.begin(),owner->water.end(),[](uint64_t ml){return ml!=0;}))return false;
    const Region *below=coordinate.y>0?surface_region(key(coordinate-Vector3i(0,1,0)),snapshot):nullptr;
    if(below&&below->valid)for(int z=0;z<8;++z)for(int x=0;x<8;++x)
        if(below->water[x+56+64*z])return false; // Reconstruction can cross the owner's lower face.
    return true;
}
NativeRegionalWater::SurfaceMesh NativeRegionalWater::build_surface(Key k,bool snapshot,bool include_contacts,const std::atomic<bool> *cancel,WaterSurfaceProfileCache *profiles,SurfaceStreams streams) const {
    const bool query_only=streams==SurfaceStreams::Query;
    const bool indexed_only=streams!=SurfaceStreams::All;
    auto clock=Time::get_singleton();
    const auto began=clock->get_ticks_usec();
    using B=WaterBoundary;using C=WaterSolidClip;
    SurfaceMesh output;
    output.faces["top"]=0;output.faces["bottom"]=0;output.faces["side"]=0;output.faces["triangles"]=0;output.faces["exact_cut_cell_boundary"]=true;
    // Empty owners emit no boundary and need no clipping halo.
    const Region *owner_region=surface_region(k,snapshot);
    const auto owner_coordinate=position(k);
    // Empty finite-water owners cannot emit a face: each clipped boundary is
    // owned by its occupied cell. Only the procedural coastal reservoir can
    // supply an absent owner; avoid constructing a halo for every dry dirty key.
    if(dry_surface_owner(k,snapshot))return output;
    if(!include_contacts&&profiles&&owner_region){
        // A filled cut cell touching terrain has no rendered or selectable
        // solid contact. A two-cell collar also proves that free-surface
        // reconstruction cannot enter this owner from the neighbouring layer.
        // Cache exact capacity comparisons once per immutable worker lane.
        auto buried_brick=[&](int dx,int dy,int dz){
            auto coord=owner_coordinate+Vector3i(dx,dy,dz);
            if(coord.x<0||coord.x>=500||coord.y<0||coord.y>=64||coord.z<0||coord.z>=500)return false;
            auto neighbour=key(coord);const Region *r=surface_region(neighbour,snapshot);
            if(!r||!r->valid)return false;
            auto &rows=profiles->saturated[neighbour];
            const uint8_t required=dx<0?0xc0:dx>0?3:255;
            for(int z=dz<0?6:0;z<(dz>0?2:8);++z)for(int y=dy<0?6:0;y<(dy>0?2:8);++y){
                int row=z*8+y;
                if(!(rows.valid&(uint64_t(1)<<row))){
                    uint8_t mask=0;
                    for(int x=0;x<8;++x){
                        int i=row*8+x;const auto ml=r->water[i];
                        if(r->floor[i]==r->ceiling[i]||ml>=125000||(ml&&ml>=profile(*r,i).capacity()))
                            mask|=uint8_t(1u<<x);
                    }
                    rows.masks[row]=mask;rows.valid|=uint64_t(1)<<row;
                }
                if((rows.masks[row]&required)!=required)return false;
            }
            return true;
        };
        if(buried_brick(0,0,0)){
            bool enclosed=true;
            for(int z=-1;z<=1&&enclosed;++z)for(int y=-1;y<=1&&enclosed;++y)for(int x=-1;x<=1&&enclosed;++x)
                if((x||y||z)&&!buried_brick(x,y,z))enclosed=false;
            if(enclosed)return output;
        }
    }
    std::array<const Region*,27> region_halo{};
    for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){auto q=owner_coordinate+Vector3i(x,y,z);
        if(q.x>=0&&q.x<500&&q.y>=0&&q.y<64&&q.z>=0&&q.z<500)region_halo[x+1+3*(y+1+3*(z+1))]=surface_region(key(q),snapshot);
    }
    if(streams==SurfaceStreams::Indexed&&!include_contacts&&
       (build_open_sheet(k,region_halo,output)||build_level_surface(k,region_halo,output))){
        identify_render_surface(output);
        return output;
    }
    auto region_at=[&](Vector3i p)->const Region*{if(!in_domain(p))return nullptr;auto q=position(region_key(p))-owner_coordinate+Vector3i(1,1,1);return region_halo[q.x+3*(q.y+3*q.z)];};
    if(owner_region&&owner_region->valid&&std::none_of(owner_region->water.begin(),owner_region->water.end(),[](uint64_t ml){return ml!=0;})){
        bool crossing=false;
        for(int z=-1;z<=1;++z)for(int x=-1;x<=1;++x){const Region *neighbor=region_halo[x+1+3*(1+3*(z+1))];
            if(neighbor&&neighbor->valid)for(int dz=0;dz<8;++dz)for(int dx=0;dx<8;++dx)crossing|=neighbor->water[dx+64*dz]>0;
        }
        if(!crossing)return output;
    }
    auto full_air_region=[](const Region *r){
        if(!r||!r->valid)return false;
        for(int i=0;i<512;++i){
            if(r->water[i]!=125000||r->floor[i]!=0||r->ceiling[i]!=500)return false;
            if(r->contacts&&r->contacts->floor(i))return false;
            if(r->structures&&r->structures->cells[i])return false;
        }
        if(r->has_density)for(float value:r->density)if(value<=0)return false;
        return true;
    };
    if(full_air_region(owner_region)){
        bool enclosed=true;const auto coordinate=position(k);
        for(auto offset:directions){auto n=coordinate+offset;
            if(n.x<0||n.y<0||n.z<0||n.x>=500||n.y>=64||n.z>=500||!full_air_region(surface_region(key(n),snapshot))){enclosed=false;break;}}
        if(enclosed)return output;
    }
    // A 2^-22 metre shared grid is exactly representable in every 4 m owner.
    // Absolute-world rounding would destroy small contact faces prematurely.
    constexpr double grid=4194304.;
    auto canonical=[](C::Point p){
        auto coordinate=[](double value){
            double scaled=value*4194304.;double halfway=std::floor(scaled)+.5;
            if(std::abs(scaled-halfway)<=4*WaterSolidClip::EPS*4194304.)scaled=halfway;
            return std::floor(scaled+.5)/4194304.;
        };
        return C::Point{coordinate(p.x),coordinate(p.y),coordinate(p.z)};
    };
    struct BoundaryPolygon {C::Face polygon;C::Plane plane;};
    struct HeadSample { double reference=-1e30,height=-1e30; };
    struct Heads {std::array<double,5> candidates;int count=-1;};
    struct FaceVertex {C::Point position;uint8_t sides;};
    struct CellBoundary {
        WaterCellProfile shape;uint64_t amount=0;
        double head=0,bottom=0,top=0,free_head=-1e30;
        Heads column;std::array<double,4> heights{};
        bool reconstructed=false,has_head=false,rectangular=false,examined=false;
        C::Pieces pieces;std::vector<BoundaryPolygon> boundary;
        std::vector<FaceVertex> features;
        bool built=false,boundary_built=false,features_ready=false,full=false;
    };
    std::array<uint16_t,3136> cell_ids{};
    std::vector<CellBoundary> cells;
    cells.reserve(cell_ids.size()); // Stable references throughout this owner and its halo.
    const Vector3i base=position(k)*8;
    auto raw_at=[&](Vector3i p)->CellBoundary&{
        auto q=p-base+Vector3i(3,4,3);auto &id=cell_ids[q.x+14*(q.y+16*q.z)];
        if(id)return cells[id-1];
        auto &c=cells.emplace_back();id=uint16_t(cells.size());
        auto *cached=profiles&&in_domain(p)?&profiles->slot(key(p)):nullptr;
        if(cached&&cached->key==key(p)){
            c.shape=cached->shape;c.amount=cached->amount;c.head=cached->head;c.full=cached->full;
        }else{
        const Region *r=region_at(p);
        if(r&&r->valid){c.shape=profile(*r,index(p));c.amount=r->water[index(p)];}
        else if((surrounding_ocean&&std::min({p.x,p.z,3999-p.x,3999-p.z})<280)||(western_ocean&&p.x<0)){
            c.shape=WaterCellProfile{};c.amount=uint64_t(std::clamp(40-p.y*.5,0.,.5)*250000.);
        }
        if(c.amount)c.head=c.shape.head(c.amount);
        c.full=c.amount>=125000&&c.shape.capacity()==125000;
        if(cached)*cached={c.shape,c.amount,c.head,c.full,key(p)};
        }
        if(c.amount&&!c.shape.solid&&!c.shape.contact&&std::all_of(c.shape.floor.begin(),c.shape.floor.end(),[&](double value){return value==c.shape.floor[0];})){
            c.bottom=std::max(0.,c.shape.floor[0])*.001;c.top=std::min(c.head,c.shape.ceiling)*.001;c.rectangular=c.top>c.bottom;
        }
        if(c.amount&&!c.shape.solid){
            auto above=p+Vector3i(0,1,0);const Region *r=region_at(above);
            bool exposed=c.head<499.9999||!r||!r->water[index(above)];
            // A filled cell underneath a solid ceiling ends at a contact face.
            // Interpolating that face into the neighbouring free surface
            // pulls a level lake down around a partially submerged block.
            if(exposed&&c.head>=499.9999&&r&&r->valid){
                const int i=index(above);
                if(r->floor[i]==r->ceiling[i]||(r->structures&&r->structures->cells[i]&&!profile(*r,i).capacity()))exposed=false;
            }
            if(exposed)c.free_head=p.y*.5+c.head*.001;
        }
        return c;
    };
    auto build=[&](CellBoundary &c){
        if(c.built)return true;c.built=true;
        if(!c.amount&&!c.reconstructed)return true;
        if(!c.reconstructed)return B::occupied(c.shape,c.head,c.pieces);
        C::Pieces terrain;if(!B::occupied(c.shape,500,terrain))return false;
        const C::Point corners[4]={{0,c.heights[0],0},{.5,c.heights[1],0},{0,c.heights[2],.5},{.5,c.heights[3],.5}};
        for(int side=0;side<2;++side){
            const auto a=corners[0],b=corners[side?3:1],d=corners[side?2:3];
            auto normal=(b-a).cross(d-a);if(normal.y<0)normal=normal*(-1);normal=normal*(1/B::length(normal));
            C::Plane cap{normal,normal.dot(a)},diagonal{{side?.7071067811865475:-.7071067811865475,0,side?-.7071067811865475:.7071067811865475},0};
            for(const auto &piece:terrain){C::Polyhedron half,clipped;
                if(!C::clip(piece,diagonal,half)||!C::clip(half,cap,clipped))return false;
                if(C::volume(clipped)>1e-12)c.pieces.push_back(std::move(clipped));
            }
        }
        return true;
    };
    auto full=[](const CellBoundary &c){return c.full;};
    // Reconstruct shared corner heights BEFORE intersecting terrain. Moving an
    // already clipped shoreline vertex would detach it from the terrain plane.
    auto column_head=[&](Vector3i p,double reference){
        auto &sample=raw_at(p).column;
        if(sample.count<0){
            sample.count=0;
            for(int dy=-2;dy<=2;++dy){
                const auto level=raw_at(p+Vector3i(0,dy,0)).free_head;
                if(level>-1e20)sample.candidates[sample.count++]=level;
            }
        }
        double selected=-1e30,distance=.75001;
        for(int i=0;i<sample.count;++i){const double level=sample.candidates[i],d=std::abs(level-reference);
            if(d<distance){distance=d;selected=level;}
        }
        return selected;
    };
    auto corner_height=[&](Vector3i p,C::Point v,double reference){
        const int ox=int(std::floor(v.x*2-.5)),oz=int(std::floor(v.z*2-.5));
        const double tx=v.x*2-.5-ox,tz=v.z*2-.5-oz;
        double heights[4]{},floors[4]{},low=1e30,high=-1e30,sum=0;bool missing[4]{};int count=0;
        for(int z=0;z<2;++z)for(int x=0;x<2;++x){
            double head=column_head(p+Vector3i(ox+x,0,oz+z),reference);
            if(head< -1e20){
                const auto &land=raw_at(p+Vector3i(ox+x,0,oz+z));if(land.shape.solid)return v.y;
                missing[x+2*z]=true;floors[x+2*z]=p.y*.5+land.shape.minimum()*.001;continue;
            }
            heights[x+2*z]=head;low=std::min(low,head);high=std::max(high,head);sum+=head;++count;
        }
        if(!count||high-low>.5)return reference-p.y*.5;
        double mean=sum/count;
        for(int i=0;i<4;++i)if(missing[i]){if(floors[i]<mean-1e-5)return v.y;heights[i]=mean;}
        double level=(heights[0]*(1-tx)+heights[1]*tx)*(1-tz)+(heights[2]*(1-tx)+heights[3]*tx)*tz;
        return level-p.y*.5;
    };
    // A shared corner can belong to four columns. Cache the exact
    // reconstruction for this immutable owner, keyed by lattice position and
    // reference head so stacked pockets still select their own layer.
    std::array<HeadSample,13*12*13> corner_samples;
    // Demand the reconstruction only for an occupied cell or a neighbour
    // consulted by its exposed boundary. Overlapping owners on this lane
    // share results from the same sealed field, including dry upper cells.
    auto at=[&](Vector3i p)->CellBoundary&{
        auto &c=raw_at(p);
        if(c.examined)return c;
        c.examined=true;
        const auto offset=p-base;
        const int x=offset.x,y=offset.y,z=offset.z;
        if(x< -2||x>9||y< -2||y>9||z< -2||z>9)return c;
        auto *entry=profiles&&in_domain(p)?&profiles->surface(key(p)):nullptr;
        if(entry&&entry->key==key(p)){
            c.heights=entry->heights;c.has_head=entry->has_head;c.reconstructed=entry->changed;
            if(c.reconstructed){c.rectangular=false;c.full=false;}
            return c;
        }
        const Region *known=region_at(p);
        if(!known||!known->valid)return c;
        if(!known->water[index(p)]){
            const auto below=p-Vector3i(0,1,0);
            const Region *lower=region_at(below);
            if(lower&&lower->valid){if(!lower->water[index(below)])return c;}
            else if(!raw_at(below).amount)return c;
        }
        // Anchor to this occupied column, never a separate perched pocket below
        // it. An empty cell can only receive the continuation of its wet layer
        // immediately below; meshing must not fill air underneath floating water.
        double reference=-1e30;
        if(c.amount){
            for(int dy=0;dy<=1;++dy){const auto &source=raw_at(p+Vector3i(0,dy,0));
                if(!source.amount||source.shape.solid)break;
                if(source.head<499.9999||!raw_at(p+Vector3i(0,dy+1,0)).amount){reference=(p.y+dy)*.5+source.head*.001;break;}
            }
        }else{const auto &below=raw_at(p-Vector3i(0,1,0));
            if(below.amount&&!below.shape.solid)reference=(p.y-1)*.5+below.head*.001;
        }
        if(reference< p.y*.5-.50001||reference>p.y*.5+1.00001)return c;
        if(c.shape.solid||!c.shape.capacity())return c;
        c.has_head=true;
        for(int corner=0;corner<4;++corner){
            const int dx=corner&1,dz=corner>>1;
            auto &sample=corner_samples[x+2+dx+13*(y+2+12*(z+2+dz))];
            if(sample.reference!=reference)sample={reference,corner_height(p,{dx*.5,reference-p.y*.5,dz*.5},reference)};
            c.heights[corner]=sample.height;
            // An open column on the free surface shares the same four corner
            // heights with its neighbours even if their ledgers differ by a
            // single millilitre. Stacked/clipped cells keep the contact tolerance.
            const double tolerance=c.amount&&c.head<500&&c.shape.is_full_air()?1e-12:.00001;
            c.reconstructed|=std::abs(std::clamp(c.heights[corner],0.,.5)-c.head*.001)>tolerance;
        }
        if(c.reconstructed){c.rectangular=false;c.full=false;}
        if(entry)*entry={key(p),c.heights,c.has_head,c.reconstructed};
        return c;
    };
    std::array<std::optional<std::array<C::Point,4>>,512> normal_cache;
    const auto reconstructed_at=clock->get_ticks_usec();
    auto surface_normal=[&](Vector3i p,C::Point v){
        auto &entry=normal_cache[index(p)];const bool inserted=!entry;
        auto &normals=inserted?entry.emplace():*entry;
        if(inserted)for(int corner=0;corner<4;++corner){int count=0,cx=corner&1,cz=(corner>>1)&1;double h[4],sum=0;
            const auto &owner=at(p);double reference=p.y*.5+(owner.has_head?owner.heights[corner]:owner.head*.001);
            for(int dz=0;dz<2;++dz)for(int dx=0;dx<2;++dx){int i=dx+2*dz;
                h[i]=column_head(p+Vector3i(cx+dx-1,0,cz+dz-1),reference);
                if(h[i]>-1e20){sum+=h[i];++count;}
            }
            for(auto &height:h)if(height< -1e20)height=count?sum/count:reference;
            normals[corner]={-(h[1]+h[3]-h[0]-h[2]),1,-(h[2]+h[3]-h[0]-h[1])};
        }
        double x=v.x*2,z=v.z*2;auto n=normals[0]*((1-x)*(1-z))+normals[1]*(x*(1-z))+normals[2]*((1-x)*z)+normals[3]*(x*z);
        return Vector3(n.x,n.y,n.z).normalized();
    };
    // Cache the clipped boundary, including vertices introduced by polygon
    // subtraction. Original solid vertices alone miss T-junctions at contacts.
    int monotone_cells=0,solid_sections=0,oblique_cells=0;
    auto exposed_monotone_faces=[&](Vector3i p,CellBoundary &cell){
        if(streams!=SurfaceStreams::Indexed||include_contacts)return false;
        if(!cell.shape.solid&&cell.shape.ceiling!=500)return false;
        // Oblique hulls can own selectable submerged side fragments in the
        // general boundary. Preserve them and their shared edge subdivisions.
        if(cell.shape.solid&&!cell.shape.solid->is_orthogonal()){++oblique_cells;return false;}
        for(auto d:directions){
            const auto *solid=at(p+d).shape.solid;
            if(solid&&!solid->is_orthogonal())return false;
        }
        auto levels=[](const CellBoundary &c){
            auto h=c.heights;
            if(!c.reconstructed)h.fill(c.amount?(c.shape.solid?c.head:std::min(c.shape.ceiling,c.head))*.001:0.);
            return h;
        };
        const auto heights=levels(cell);
        auto face=[&](C::Face f,C::Plane plane){cell.boundary.push_back({std::move(f),plane});};
        if(cell.shape.solid){
            const double h=heights[0];
            if(!cell.shape.solid->visit_water_cap(h,[&](const WaterFaceClip::Polygon &cap){
                C::Face polygon;polygon.reserve(cap.count);
                for(size_t i=0;i<cap.count;++i)polygon.push_back({cap[i].x,h,cap[i].y});
                face(std::move(polygon),{{0,1,0},h});
            })){cell.boundary.clear();return false;}
            ++solid_sections;
        }else{
            const double low=*std::min_element(heights.begin(),heights.end());
            const double high=*std::max_element(heights.begin(),heights.end());
            if(low>0&&high<.5&&(cell.shape.is_full_air()||cell.shape.maximum()*.001<low)){
                const C::Point a{0,heights[0],0},b{.5,heights[1],0},d{0,heights[2],.5},e{.5,heights[3],.5};
                if(low==high)face({a,d,e,b},{{0,1,0},low});
                else{
                    for(auto f:{C::Face{a,b,e},C::Face{a,e,d}}){
                        auto n=(f[2]-f[0]).cross(f[1]-f[0]);n=n*(1./B::length(n));
                        face(std::move(f),{n,n.dot(a)});
                    }
                }
            }else water_cap_sections(cell.shape,heights,face);
            ++monotone_cells;
        }
        for(int top=0;top<=1;++top){
            const auto &n=at(p+Vector3i(0,top?1:-1,0));
            if(n.shape.floor[0]==n.shape.ceiling&&!n.shape.cut&&!n.shape.contact&&!n.shape.solid)continue;
            water_open_horizontal(cell.shape,n.shape,heights,levels(n),top,face);
        }
        const int pairs[4][4]={{1,3,0,2},{0,2,1,3},{2,3,0,1},{0,1,2,3}};
        const Vector3i sides[]={{1,0,0},{-1,0,0},{0,0,1},{0,0,-1}};
        for(int side=0;side<4;++side){
            auto &n=at(p+sides[side]);const auto &edge=pairs[side];
            if(n.shape.floor[0]==n.shape.ceiling&&!n.shape.cut&&!n.shape.contact&&!n.shape.solid)continue;
            auto h=levels(n);
            water_open_side(cell.shape,n.shape,side<2?0:2,!(side&1),heights[edge[0]],heights[edge[1]],
                            h[edge[2]],h[edge[3]],face);
        }
        return true;
    };
    // Axis-aligned water intervals have six known planes. Remove overlapping
    // intervals before allocating polygons. Preserve the same box face and
    // vertex order used by the convex reference, including buried contacts
    // needed for adjoining cells' boundary subdivisions.
    auto rectangle_faces=[&](Vector3i p,CellBoundary &cell){
        if(!cell.rectangular||include_contacts||streams!=SurfaceStreams::Indexed)return false;
        const Vector3i neighbors[]={{0,-1,0},{0,1,0},{0,0,-1},{0,0,1},{-1,0,0},{1,0,0}};
        for(int i=0;i<6;++i){
            if((i==0&&cell.bottom>0)||(i==1&&cell.top<.5))continue;
            const auto &n=at(p+neighbors[i]);
            if(!full(n)&&!n.rectangular&&(n.amount||n.reconstructed))return false;
        }
        auto side=[&](int i,double lo,double hi){
            if((hi-lo)*.5<=B::MIN_AREA)return;
            const C::Point a{0,lo,0},b{.5,lo,0},c{.5,lo,.5},d{0,lo,.5};
            const C::Point e{0,hi,0},f{.5,hi,0},g{.5,hi,.5},h{0,hi,.5};
            if(i==2)cell.boundary.push_back({{a,e,f,b},{{0,0,-1},0}});
            else if(i==3)cell.boundary.push_back({{d,c,g,h},{{0,0,1},.5}});
            else if(i==4)cell.boundary.push_back({{a,d,h,e},{{-1,0,0},0}});
            else cell.boundary.push_back({{b,f,g,c},{{1,0,0},.5}});
        };
        for(int i=0;i<6;++i){
            const auto &n=at(p+neighbors[i]);
            const double lo=cell.bottom,hi=cell.top;
            if(i==0){
                if(lo==0&&(full(n)||(n.rectangular&&n.top==.5)))continue;
                cell.boundary.push_back({{{0,lo,0},{.5,lo,0},{.5,lo,.5},{0,lo,.5}},{{0,-1,0},-lo}});
            }else if(i==1){
                if(hi==.5&&(full(n)||(n.rectangular&&n.bottom==0)))continue;
                cell.boundary.push_back({{{0,hi,0},{0,hi,.5},{.5,hi,.5},{.5,hi,0}},{{0,1,0},hi}});
            }else if(!full(n)){
                if(n.rectangular){side(i,lo,std::min(hi,n.bottom));side(i,std::max(lo,n.top),hi);}
                else side(i,lo,hi);
            }
        }
        return true;
    };
    auto prepare_boundary=[&](Vector3i p){
        auto &cell=at(p);if(cell.boundary_built)return true;cell.boundary_built=true;
        if(!cell.amount&&!cell.reconstructed)return true;
        if(full(cell)&&std::all_of(directions,directions+6,[&](Vector3i d){return full(at(p+d));}))return true;
        if(rectangle_faces(p,cell)||exposed_monotone_faces(p,cell))return true;
        if(!build(cell)){output.faces["failure"]="occupied-cell clipping at "+String(p);return false;}
        for(size_t piece_index=0;piece_index<cell.pieces.size();++piece_index){
            const auto &piece=cell.pieces[piece_index];
            for(size_t face_index=0;face_index<piece.faces.size();++face_index){
                const auto &face=piece.faces[face_index];if(B::area(face)<=B::MIN_AREA)continue;
                C::Plane plane=piece.face_planes[face_index];
                double length=B::length(plane.normal);plane.normal=plane.normal*(1/length);plane.offset/=length;
                std::vector<C::Face> remaining{face};
                for(size_t other=0;other<cell.pieces.size()&&!remaining.empty();++other)if(other!=piece_index)
                    if(!B::subtract(remaining,cell.pieces[other],{},plane)){output.faces["failure"]="interior polygon subtraction at "+String(p);return false;}
                int neighbor_axis=-1,neighbor_side=0;
                for(int axis=0;axis<3;++axis){
                    double n=WaterFaceClip::component(plane.normal,axis);
                    if(std::abs(n)>1-1e-9){double coordinate=plane.offset/n;
                        if(std::abs(coordinate)<1e-9||std::abs(coordinate-.5)<1e-9){neighbor_axis=axis;neighbor_side=coordinate>.25?1:-1;}}
                }
                if(neighbor_axis>=0&&!remaining.empty()){
                    Vector3i d;d[neighbor_axis]=neighbor_side;auto &neighbor=at(p+d);
                    // A full neighbour covers this whole cell-face fragment.
                    if(full(neighbor)){remaining.clear();continue;}
                    if(cell.rectangular&&neighbor.rectangular){
                        if(neighbor_axis==1){
                            if((neighbor_side>0&&neighbor.bottom==0)||(neighbor_side<0&&neighbor.top==.5))remaining.clear();
                        }else{
                            // Rectangular water columns overlap over one vertical
                            // interval. Subtract that interval directly, preserving
                            // the same exact faces without six-plane polygon work.
                            remaining.clear();
                            for(auto interval:{std::make_pair(cell.bottom,std::min(cell.top,neighbor.bottom)),std::make_pair(std::max(cell.bottom,neighbor.top),cell.top)}){
                                if(interval.second<=interval.first)continue;
                                auto exposed=face;
                                for(auto &v:exposed)v.y=v.y==cell.bottom?interval.first:interval.second;
                                if(B::area(exposed)>B::MIN_AREA)remaining.push_back(std::move(exposed));
                            }
                        }
                        for(auto &polygon:remaining)if(B::area(polygon)>B::MIN_AREA)cell.boundary.push_back({std::move(polygon),plane});
                        continue;
                    }
                    if(!build(neighbor)){output.faces["failure"]="face-neighbour clipping at "+String(p+d);return false;}
                    C::Point translation{d.x*.5,d.y*.5,d.z*.5};
                    for(const auto &other:neighbor.pieces)if(!remaining.empty())
                        if(!B::subtract(remaining,other,translation,plane)){output.faces["failure"]="neighbour polygon subtraction at "+String(p);return false;}
                }
                for(auto &polygon:remaining)if(B::area(polygon)>B::MIN_AREA)cell.boundary.push_back({std::move(polygon),plane});
            }
        }
        return true;
    };
    // Build and repair triangles in contiguous native memory. Crossing the
    // extension API for each vertex attribute makes dense crater meshes costly.
    struct {
        std::vector<Vector3> vertices,normals,render_vertices,render_normals,query_vertices;
        std::vector<Vector2> uv,render_uv;
        std::vector<Color> colors,render_colors;
        std::vector<int32_t> render_indices,query_indices;
    } buffers;
    std::unordered_map<std::array<int64_t,7>,int,WaterMeshKeyHash> render_ids;
    std::unordered_map<std::array<float,3>,int,WaterMeshKeyHash> query_ids;
    std::unordered_map<std::array<std::array<int64_t,3>,3>,std::pair<int,bool>,WaterMeshKeyHash> emitted_triangles;
    std::vector<bool> removed_triangles;
    int tops=0,bottoms=0,sides=0;
    auto buried=[&](Vector3i p,const BoundaryPolygon &face){
        C::Point center;for(auto v:face.polygon)center=center+v;center=center*(1./face.polygon.size());
        auto outside=center+face.plane.normal*1e-6;Vector3i other=p;auto local=outside;
        for(int axis=0;axis<3;++axis){double value=WaterFaceClip::component(outside,axis);int step=value<0?-1:(value>.5?1:0);other[axis]+=step;
            if(axis==0)local.x-=step*.5;else if(axis==1)local.y-=step*.5;else local.z-=step*.5;}
        const auto &shape=at(other).shape;return shape.field(local.x,local.y,local.z,shape.ceiling)>=1e-7;
    };
    // Inside a connected sheet of open columns, the reconstructed caps meet
    // on four identical edges. The surrounding liquid hides the floor and
    // sides. In that domain the two canonical free-surface triangles are the
    // complete exposed boundary, including gently changing heads. Certify
    // the surrounding columns before discarding any clipping dependencies.
    auto regular_cap=[&](Vector3i p,std::array<C::Point,4> &corners){
        if(!indexed_only||include_contacts)return false;
        auto &c=at(p);
        if(!c.reconstructed||c.shape.solid||c.shape.ceiling!=500||!c.has_head)return false;
        std::array<std::array<double,4>,9> heights;
        for(int dz=-1;dz<=1;++dz)for(int dx=-1;dx<=1;++dx){
            const auto q=p+Vector3i(dx,0,dz);
            auto &n=at(q);auto &above=at(q+Vector3i(0,1,0));
            auto &below=at(q-Vector3i(0,1,0));
            if(!n.amount||!n.has_head||n.shape.solid||n.shape.ceiling!=500||above.amount||above.reconstructed||
               below.reconstructed||(!full(below)&&below.amount<below.shape.capacity()))return false;
            auto &h=heights[(dz+1)*3+dx+1];
            for(int i=0;i<4;++i){
                h[i]=n.reconstructed?n.heights[i]:n.head*.001;
                if(h[i]<=0||h[i]>=.5)return false;
            }
            // The entire triangular bed, including every clipped terrain
            // contact, lies strictly below both cap triangles. The saturated
            // or solid cell below closes its underside. No land or exposed
            // edge intersects these four shared free-surface corners.
            if(*std::min_element(h.begin(),h.end())<=n.shape.maximum()*.001+3./grid)return false;
        }
        // Neighbours using a different perched layer, or a rounded constant
        // column, still use the general boundary union and edge subdivision.
        for(int z=0;z<3;++z)for(int x=0;x<3;++x){
            const int i=3*z+x;
            if(x<2&&(heights[i][1]!=heights[i+1][0]||heights[i][3]!=heights[i+1][2]))return false;
            if(z<2&&(heights[i][2]!=heights[i+3][0]||heights[i][3]!=heights[i+3][1]))return false;
        }
        for(int i=0;i<4;++i)corners[i]={(i&1)*.5,heights[4][i],(i>>1)*.5};
        return true;
    };
    struct Division {double t;size_t order;C::Point point;};
    std::vector<Division> divisions;
    using EdgeSample=std::pair<std::array<int64_t,3>,C::Point>;
    std::vector<EdgeSample> edge_points;
    std::vector<std::pair<std::array<double,3>,C::Point>> projection_cache;
    std::vector<C::Point> projected_points;
    // Neighbours ask for the same vertices at every shared edge. Preserve
    // exact traversal order and classify each point against the six voxel
    // faces once. This includes the vertices of buried contact polygons.
    auto features=[&](CellBoundary &cell)->const std::vector<FaceVertex>&{
        if(cell.features_ready)return cell.features;
        cell.features.clear();cell.features_ready=true;
        for(const auto &face:cell.boundary)for(auto v:face.polygon){
            bool known=false;
            for(const auto &point:cell.features){
                const auto &q=point.position;
                if(v.x==q.x&&v.y==q.y&&v.z==q.z){known=true;break;}
            }
            if(known)continue;
            uint8_t faces=0;
            for(int axis=0;axis<3;++axis){
                double value=WaterFaceClip::component(v,axis);
                if(value<=1./grid)faces|=1u<<(2*axis);
                if(value>=.5-1./grid)faces|=2u<<(2*axis);
            }
            cell.features.push_back({v,faces});
        }
        return cell.features;
    };
    auto append_divisions=[&](C::Face &result,C::Point first){
        if(result.empty()||(result.back()-first).dot(result.back()-first)>1e-24)result.push_back(first);
        std::sort(divisions.begin(),divisions.end(),[](const Division &a,const Division &b){
            return a.t==b.t?a.order<b.order:a.t<b.t;
        });
        double previous=0;
        for(const auto &d:divisions){
            if(d.t!=previous&&(result.back()-d.point).dot(result.back()-d.point)>1e-24)result.push_back(d.point);
            previous=d.t;
        }
        divisions.clear();
    };
    // Broad phase for a flooded solid or liquid cell. Reconstruction can
    // only select a head in this cell or the tier immediately above it.
    // Two saturated full-height tiers with water above them have no head
    // to reconstruct. A closed cell has no water surface either. If all
    // six neighbours also satisfy that proof, only buried contacts exist.
    // Keep those contacts available to the edge stitcher when it asks.
    std::array<uint8_t,1000> submergence{};
    auto interior=[&](Vector3i p){
        const auto q=p-base+Vector3i(1,1,1);auto &state=submergence[q.x+10*(q.y+10*q.z)];
        if(state)return state==2;
        state=1;
        const auto *r=region_at(p);
        if(!r||!r->valid)return false;
        const int i=index(p);
        if(r->floor[i]==r->ceiling[i]&&!r->water[i]){state=2;return true;}
        auto full_tier=[&](const Region &region,int at){
            if(!region.water[at]||region.ceiling[at]!=500)return false;
            if(region.structures&&region.structures->cells[at])return false;
            if(region.water[at]==125000)return true;
            const auto shape=profile(region,at);
            return region.water[at]>=shape.capacity()&&shape.head(region.water[at])>=499.9999;
        };
        auto up=p+Vector3i(0,1,0),over=up+Vector3i(0,1,0);
        const auto *a=region_at(up),*b=region_at(over);
        if(!a||!a->valid||!b||!b->valid||!b->water[index(over)]||!full_tier(*r,i)||!full_tier(*a,index(up)))return false;
        state=2;return true;
    };
    int buried_voxels=0;
    for(int z=0;z<8;++z)for(int y=0;y<8;++y)for(int x=0;x<8;++x){
        if(cancel&&cancel->load(std::memory_order_relaxed)){output.valid=false;return output;}
        Vector3i p=base+Vector3i(x,y,z);
        if(owner_region&&owner_region->valid&&!owner_region->water[index(p)]){
            const auto below=p-Vector3i(0,1,0);const Region *lower=region_at(below);
            if(lower&&lower->valid&&!lower->water[index(below)])continue;
        }
        if(indexed_only&&!include_contacts&&interior(p)&&std::all_of(directions,directions+6,[&](Vector3i d){return interior(p+d);})){
            ++buried_voxels;continue;
        }
        auto &cell=at(p);if(!cell.amount&&!cell.reconstructed)continue;
        if(cell.reconstructed)output.reconstructed.push_back({uint16_t(index(p)),cell.heights});
        if(full(cell)&&std::all_of(directions,directions+6,[&](Vector3i d){return full(at(p+d));}))continue;
        if(!include_contacts){
            // A completely flooded cut cell surrounded by flooded/solid cells
            // has only buried solid contacts. Prove that from capacities before
            // allocating its terrain polyhedra; retain full geometry for audits.
            bool buried_cell=!cell.reconstructed&&cell.amount>=cell.shape.capacity();
            for(auto d:directions){if(!buried_cell)break;const auto &n=at(p+d);buried_cell=!n.reconstructed&&n.amount>=n.shape.capacity();}
            if(buried_cell)continue;
        }
        // The interior of a level sheet has the same two triangles after a
        // change of level. Only the exposed height changes. Prove that every
        // edge still meets that sheet before using its fixed connectivity.
        bool level_sheet=indexed_only&&!query_only&&!include_contacts&&cell.rectangular&&cell.bottom==0&&cell.top<.5;
        for(int dz=-1;dz<=1&&level_sheet;++dz)for(int dx=-1;dx<=1&&level_sheet;++dx){
            auto q=p+Vector3i(dx,0,dz);
            const auto &n=at(q),&above=at(q+Vector3i(0,1,0));
            level_sheet=n.rectangular&&n.bottom==0&&n.top==cell.top&&full(at(q-Vector3i(0,1,0)))&&!above.amount&&!above.reconstructed;
        }
        if(level_sheet&&!cell.boundary_built){
            const double h=cell.top;
            cell.boundary.push_back({{{0,h,0},{0,h,.5},{.5,h,.5},{.5,h,0}},{{0,1,0},h}});
            cell.boundary_built=true;
        }
        std::array<C::Point,4> cap;
        const bool sheet_interior=regular_cap(p,cap);
        if(sheet_interior){
            cell.boundary.clear();
            cell.features_ready=false;
            for(const auto &indices:{std::array<int,3>{0,1,3},std::array<int,3>{0,3,2}}){
                auto a=cap[indices[0]],b=cap[indices[1]],c=cap[indices[2]];
                auto n=(c-a).cross(b-a);n=n*(1./B::length(n));
                cell.boundary.push_back({{a,b,c},{n,n.dot(a)}});
            }
            cell.boundary_built=true;
        }
        if(!prepare_boundary(p)){output.valid=false;return output;}
        // Contact polygons remain available to neighbouring edge subdivision,
        // but a runtime render/picking surface never consumes buried triangles.
        // Full closed-volume audits explicitly request include_contacts.
        std::vector<const BoundaryPolygon*> exposed;
        C::Point edge_min{1,1,1},edge_max{-1,-1,-1};
        for(const auto &boundary:cell.boundary){
            if(!include_contacts&&buried(p,boundary))continue;
            exposed.push_back(&boundary);
            for(const auto &v:boundary.polygon){
                edge_min.x=std::min(edge_min.x,v.x);edge_max.x=std::max(edge_max.x,v.x);
                edge_min.y=std::min(edge_min.y,v.y);edge_max.y=std::max(edge_max.y,v.y);
                edge_min.z=std::min(edge_min.z,v.z);edge_max.z=std::max(edge_max.z,v.z);
            }
        }
        if(exposed.empty())continue;
        // A neighbour's partial height may end in the middle of this cell's
        // edge. Share those edge vertices before triangulation; otherwise an
        // exact polygon union would still contain T-junctions between owners.
        edge_points.clear();
        // An interior level-air patch has only one unsplit top quad. Its 3x3
        // neighbourhood proves that no contact/subtraction vertex can touch
        // these edges; avoid reconstructing 27 neighbouring polyhedra.
        bool flat_interior=cell.rectangular&&cell.bottom==0&&cell.boundary.size()==1&&cell.boundary.front().polygon.size()==4&&cell.boundary.front().plane.normal.y>1-1e-9;
        if(flat_interior)for(int dz=-1;dz<=1&&flat_interior;++dz)for(int dx=-1;dx<=1&&flat_interior;++dx){
            const auto &n=at(p+Vector3i(dx,0,dz));
            flat_interior=n.rectangular&&n.bottom==0&&n.top==cell.top&&full(at(p+Vector3i(dx,-1,dz)))&&!at(p+Vector3i(dx,1,dz)).amount;
        }
        const bool local_edges=streams==SurfaceStreams::Indexed&&!include_contacts;
        if(!flat_interior&&!sheet_interior)for(int dz=-1;dz<=1;++dz)for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx){
            // Subdivisions can only fall on exposed polygon edges. Include
            // both raw and projected neighbours and the half-grid projection
            // tie. For a cap between layers this skips both entire Y collars.
            constexpr double pad=3./grid;
            if(local_edges&&((dx<0&&edge_min.x>pad)||(dx>0&&edge_max.x<.5-pad)||
               (dy<0&&edge_min.y>pad)||(dy>0&&edge_max.y<.5-pad)||
               (dz<0&&edge_min.z>pad)||(dz>0&&edge_max.z<.5-pad)))continue;
            Vector3i delta(dx,dy,dz);auto &neighbor=at(p+delta);
            if(!prepare_boundary(p+delta)){output.valid=false;return output;}
            C::Point shift{dx*.5,dy*.5,dz*.5};
            const int needed=(dx<0?2:dx>0?1:0)|(dy<0?8:dy>0?4:0)|(dz<0?32:dz>0?16:0);
            for(const auto &feature:features(neighbor)){
                if((feature.sides&needed)!=needed)continue;
                auto point=feature.position+shift;
                // Rounding to the shared grid can move a point by at most
                // one grid step. Most vertices of a neighbouring polygon
                // are strictly outside this cell and need no projection.
                constexpr double margin=1./grid;
                if(point.x < -margin || point.x > .5+margin ||
                   point.y < -margin || point.y > .5+margin ||
                   point.z < -margin || point.z > .5+margin)continue;
                if(local_edges&&(point.x<edge_min.x-pad||point.x>edge_max.x+pad||
                   point.y<edge_min.y-pad||point.y>edge_max.y+pad||
                   point.z<edge_min.z-pad||point.z>edge_max.z+pad))continue;
                C::Point local=canonical(point);
                if(local.x<0||local.x>.5||local.y<0||local.y>.5||local.z<0||local.z>.5)continue;
                edge_points.emplace_back(std::array<int64_t,3>{llround(point.x*1e9),llround(point.y*1e9),llround(point.z*1e9)},point);
            }
        }
        // Numerically equivalent intersections from adjacent terrain samples
        // can straddle a rounding boundary. Pick one shared representative
        // within half a render-grid unit before projecting either face.
        // Keep the first raw representative of each nanometre key, exactly
        // as the ordered edge map did. Scratch capacity is reused by the owner.
        const auto key_less=[](const EdgeSample &a,const EdgeSample &b){return a.first<b.first;};
        std::stable_sort(edge_points.begin(),edge_points.end(),key_less);
        edge_points.erase(std::unique(edge_points.begin(),edge_points.end(),[](const EdgeSample &a,const EdgeSample &b){
            return a.first==b.first;
        }),edge_points.end());
        projection_cache.clear();
        auto project=[&](C::Point point){
            std::array<double,3> identity{point.x,point.y,point.z};
            for(const auto &saved:projection_cache)if(saved.first==identity)return saved.second;
            auto result=canonical(point);
            // The map is ordered by rounded nanometres. Restrict the exact
            // distance test to the x interval that can contain a match.
            const int64_t first_x=llround((point.x-.5/grid)*1e9)-1;
            const int64_t last_x=llround((point.x+.5/grid)*1e9)+1;
            auto first=std::lower_bound(edge_points.begin(),edge_points.end(),first_x,
                [](const EdgeSample &v,int64_t x){return v.first[0]<x;});
            for(auto it=first;it!=edge_points.end()&&it->first[0]<=last_x;++it){
                const auto candidate=it->second;
                auto delta=candidate-point;
                if(delta.dot(delta)>.25/(grid*grid))continue;
                auto q=canonical(candidate);
                if(std::tie(q.x,q.y,q.z)<std::tie(result.x,result.y,result.z))result=q;
            }
            projection_cache.emplace_back(identity,result);return result;
        };
        // Every edge of this cell uses the same ordered candidates. Project
        // them once, preserving insertion order for coincident subdivisions.
        projected_points.clear();
        projected_points.reserve(edge_points.size());
        for(const auto &[key,raw]:edge_points)projected_points.push_back(project(raw));
        for(const auto *boundary:exposed){
                    auto polygon=boundary->polygon;auto plane=boundary->plane;
                    if(B::area(polygon)<=B::MIN_AREA)continue;
                    C::Face split;
                    for(size_t edge=0;edge<polygon.size();++edge){
                        auto a=polygon[edge],b=polygon[(edge+1)%polygon.size()],d=b-a;double norm=d.dot(d);
                        if(norm>1e-20)for(const auto &[key,v]:edge_points){double t=(v-a).dot(d)/norm;
                            if(t>1e-8&&t<1-1e-8){auto error=v-(a+d*t);if(error.dot(error)<.25/(grid*grid))divisions.push_back({t,divisions.size(),v});}}
                        append_divisions(split,a);
                    }
                    polygon=std::move(split);
                    C::Face projected;for(auto v:polygon){v=project(v);if(projected.empty()||(projected.back()-v).dot(projected.back()-v)>0)projected.push_back(v);}
                    if(projected.size()>1&&(projected.front()-projected.back()).dot(projected.front()-projected.back())==0)projected.pop_back();
                    polygon=std::move(projected);if(polygon.size()<3)continue;
                    // Quantization can put a previously separate neighbour
                    // vertex exactly on an edge. Share that subdivision too.
                    C::Face conforming;
                    for(size_t edge=0;edge<polygon.size();++edge){
                        auto a=polygon[edge],b=polygon[(edge+1)%polygon.size()],d=b-a;double norm=d.dot(d);
                        if(norm>0)for(const auto &v:projected_points){double t=(v-a).dot(d)/norm;
                            if(t>0&&t<1){auto cross=(v-a).cross(d);if(cross.dot(cross)==0)divisions.push_back({t,divisions.size(),v});}}
                        append_divisions(conforming,a);
                    }
                    polygon=std::move(conforming);
                    bool simplified=true;
                    while(simplified&&polygon.size()>=3){simplified=false;
                        for(size_t i=0;i<polygon.size();++i){size_t next=(i+1)%polygon.size(),after=(i+2)%polygon.size();
                            auto a=polygon[i],b=polygon[next],c=polygon[after];
                            if((a-b).dot(a-b)==0){polygon.erase(polygon.begin()+next);simplified=true;break;}
                            if((a-c).dot(a-c)==0){
                                if(next>after){polygon.erase(polygon.begin()+next);polygon.erase(polygon.begin()+after);}
                                else{polygon.erase(polygon.begin()+after);polygon.erase(polygon.begin()+next);}
                                simplified=true;break;
                            }
                        }
                    }
                    if(polygon.size()<3)continue;

                    C::Point center;for(auto v:polygon)center=center+v;center=center*(1./polygon.size());
                    C::Point outside=center+plane.normal*1e-6;
                    Vector3i other=p;C::Point local=outside;
                    for(int axis=0;axis<3;++axis){double value=WaterFaceClip::component(outside,axis);int step=value<0?-1:(value>.5?1:0);other[axis]+=step;
                        if(axis==0)local.x-=step*.5;else if(axis==1)local.y-=step*.5;else local.z-=step*.5;}
                    const auto &geometry=at(other).shape;
                    bool contact=geometry.field(local.x,local.y,local.z,geometry.ceiling)>=0;
                    Vector3 normal(plane.normal.x,plane.normal.y,plane.normal.z);
                    C::Point cross;for(size_t i=0;i<polygon.size();++i)cross=cross+(polygon[i]-center).cross(polygon[(i+1)%polygon.size()]-center);
                    // Godot's front faces use clockwise winding.
                    if(cross.dot(plane.normal)>0)std::reverse(polygon.begin(),polygon.end());
                    auto emit_triangle=[&](C::Point a,C::Point b,C::Point c){
                        a=canonical(a);b=canonical(b);c=canonical(c);
                        if((b-a).cross(c-a).dot((b-a).cross(c-a))==0)return;
                        auto shaded=(c-a).cross(b-a);double shaded_length=B::length(shaded);
                        Vector3 normal(shaded.x/shaded_length,shaded.y/shaded_length,shaded.z/shaded_length);

                        std::array<std::array<int64_t,3>,3> identity;int corner=0;
                        for(auto v:{a,b,c})identity[corner++]={int64_t(p.x)*2097152+llround(v.x*grid),int64_t(p.y)*2097152+llround(v.y*grid),int64_t(p.z)*2097152+llround(v.z*grid)};
                        bool forward=((identity[0]>identity[1])+(identity[0]>identity[2])+(identity[1]>identity[2]))%2;
                        std::sort(identity.begin(),identity.end());
                        auto duplicate=emitted_triangles.find(identity);
                        if(duplicate!=emitted_triangles.end()){
                            // Opposite faces enclose zero thickness after float
                            // projection and cancel; repeated outward skin is one
                            // face. Never keep half of an internal contact pair.
                            if(duplicate->second.second!=forward){removed_triangles[duplicate->second.first]=true;emitted_triangles.erase(duplicate);}
                            return;
                        }
                        emitted_triangles.emplace(identity,std::make_pair(int(output.owners.size()),forward));removed_triangles.push_back(false);
                        for(auto v:{a,b,c}){
                            Vector3 vertex((p.x-base.x)*.5+v.x,(p.y-base.y)*.5+v.y,(p.z-base.z)*.5+v.z);
                            std::array<float,3> query_key{vertex.x,vertex.y,vertex.z};auto [qi,new_query]=query_ids.try_emplace(query_key,int(buffers.query_vertices.size()));
                            if(new_query)buffers.query_vertices.push_back(vertex);
                            int query_id=qi->second;
                            buffers.query_indices.push_back(query_id);
                            if(query_only||(contact&&!include_contacts))continue;
                            Vector3 vertex_normal=normal;
                            if(normal.y>.5&&!contact)vertex_normal=surface_normal(p,v);
                            Vector3 world(float(p.x*.5+v.x),float(p.y*.5+v.y),float(p.z*.5+v.z));
                            Color color(contact?0.f:1.f,1,1,1);Vector2 uv(world.x,world.z);
                            if(!indexed_only){buffers.vertices.push_back(vertex);buffers.normals.push_back(vertex_normal);buffers.uv.push_back(uv);buffers.colors.push_back(color);}
                            std::array<int64_t,7> key{int64_t(p.x)*2097152+llround(v.x*grid),int64_t(p.y)*2097152+llround(v.y*grid),int64_t(p.z)*2097152+llround(v.z*grid),llround(vertex_normal.x*1000000),llround(vertex_normal.y*1000000),llround(vertex_normal.z*1000000),int(contact)};
                            auto [ri,new_render]=render_ids.try_emplace(key,int(buffers.render_vertices.size()));
                            if(new_render){buffers.render_vertices.push_back(vertex);buffers.render_normals.push_back(vertex_normal);buffers.render_uv.push_back(uv);buffers.render_colors.push_back(color);}
                            buffers.render_indices.push_back(ri->second);
                        }
                        output.owners.push_back(uint16_t(index(p)|(contact?0x8000:0)));if(normal.y>.001)++tops;else if(normal.y<-.001)++bottoms;else ++sides;
                    };
                    bool triangulated=true;
                    if(level_sheet&&flat_interior&&polygon.size()==4){
                        emit_triangle(polygon[3],polygon[0],polygon[1]);
                        emit_triangle(polygon[1],polygon[2],polygon[3]);
                    }else triangulated=B::triangulate(polygon,emit_triangle);
                    if(!triangulated){output.valid=false;output.faces["failure"]="non-convex rounded boundary at "+String(p);return output;}
        }
    }
    const auto clipped_at=clock->get_ticks_usec();
    if(std::find(removed_triangles.begin(),removed_triangles.end(),true)!=removed_triangles.end()){
        int kept=0,render_read=0,render_write=0;
        for(int i=0;i<int(output.owners.size());++i){
            const auto owner=output.owners[i];bool rendered=!query_only&&(include_contacts||!(owner&0x8000));
            if(!removed_triangles[i]){
                for(int e=0;e<3;++e)buffers.query_indices[kept*3+e]=buffers.query_indices[i*3+e];
                output.owners[kept++]=owner;
                if(rendered){for(int e=0;e<3;++e){
                    if(!indexed_only){buffers.vertices[render_write+e]=buffers.vertices[render_read+e];buffers.normals[render_write+e]=buffers.normals[render_read+e];
                    buffers.uv[render_write+e]=buffers.uv[render_read+e];buffers.colors[render_write+e]=buffers.colors[render_read+e];}
                    buffers.render_indices[render_write+e]=buffers.render_indices[render_read+e];
                }render_write+=3;}
            }
            if(rendered)render_read+=3;
        }
        output.owners.resize(kept);buffers.query_indices.resize(kept*3);buffers.render_indices.resize(render_write);
        if(!indexed_only){buffers.vertices.resize(render_write);buffers.normals.resize(render_write);buffers.uv.resize(render_write);buffers.colors.resize(render_write);}
    }
    // Float projection can invert an extremely narrow contact triangle while
    // leaving its vertices shared correctly. Orient each connected component
    // from its largest face, preserving the outward geometric anchor rather
    // than independently trusting a collapsed clipping-plane normal.
    struct EdgeUses {int first=-1,second=-1;bool forward=false,same=false;};
    std::unordered_map<uint64_t,EdgeUses> edges;
    const int triangles=int(output.owners.size());
    const auto *indices=buffers.query_indices.data();
    edges.reserve(triangles*2);
    int inconsistent=0;
    for(int i=0;i<triangles;++i){
        for(int e=0;e<3;++e){int u=indices[i*3+e],v=indices[i*3+(e+1)%3];
            auto &uses=edges[(uint64_t(std::min(u,v))<<32)|uint32_t(std::max(u,v))];
            if(uses.first<0){uses.first=i;uses.forward=u<v;}
            else if(uses.second==-1){uses.second=i;uses.same=uses.forward==(u<v);inconsistent+=uses.same;}
            else if(uses.second>=0){inconsistent-=uses.same;uses.second=-2;} // Only manifold pairs constrain winding.
        }
    }
    if(inconsistent){
        std::vector<std::vector<std::pair<int,bool>>> links(triangles);
        for(const auto &[key,uses]:edges)if(uses.second>=0){
            links[uses.first].push_back({uses.second,uses.same});links[uses.second].push_back({uses.first,uses.same});
        }
        std::vector<std::pair<double,int>> order;order.reserve(triangles);
        const auto *vertices=buffers.query_vertices.data();
        for(int i=0;i<triangles;++i){
            auto a=vertices[indices[i*3]],b=vertices[indices[i*3+1]],c=vertices[indices[i*3+2]];
            order.push_back({double((b-a).cross(c-a).length_squared()),i});
        }
        std::sort(order.begin(),order.end(),std::greater<std::pair<double,int>>());
        std::vector<int8_t> flip(triangles,-1);std::vector<int> queue;
        for(const auto &[area,seed]:order)if(flip[seed]<0){
            queue.clear();queue.push_back(seed);flip[seed]=0;
            for(size_t at=0;at<queue.size();++at){int i=queue[at];
                for(auto [j,same]:links[i]){int value=flip[i]^int(same);
                    if(flip[j]<0){flip[j]=int8_t(value);queue.push_back(j);}
                    else if(flip[j]!=value){output.valid=false;output.faces["failure"]="non-orientable rounded boundary";return output;}
                }
            }
        }
        int render_offset=0;
        for(int i=0;i<triangles;++i){
            bool rendered=!query_only&&(include_contacts||!(output.owners[i]&0x8000));
            if(flip[i]){
                int second=buffers.query_indices[i*3+1];buffers.query_indices[i*3+1]=buffers.query_indices[i*3+2];buffers.query_indices[i*3+2]=second;
                if(rendered){
                    for(int e=0;e<3;++e){int old=buffers.render_indices[render_offset+e],id=buffers.render_vertices.size();
                        buffers.render_vertices.push_back(buffers.render_vertices[old]);buffers.render_normals.push_back(-buffers.render_normals[old]);
                        buffers.render_uv.push_back(buffers.render_uv[old]);buffers.render_colors.push_back(buffers.render_colors[old]);buffers.render_indices[render_offset+e]=id;
                        if(!indexed_only)buffers.normals[render_offset+e]=-buffers.normals[render_offset+e];}
                    auto swap_values=[&](auto &values){std::swap(values[render_offset+1],values[render_offset+2]);};
                    if(!indexed_only){swap_values(buffers.vertices);swap_values(buffers.normals);swap_values(buffers.uv);swap_values(buffers.colors);}
                    swap_values(buffers.render_indices);
                }
            }
            if(rendered)render_offset+=3;
        }
    }
    // Publish each final stream in one copy and release its working capacity
    // before allocating the next packed array.
    auto pack=[](auto &source,auto &destination){
        if(source.empty())return;
        destination.resize(source.size());
        std::copy(source.begin(),source.end(),destination.ptrw());
        std::decay_t<decltype(source)>().swap(source);
    };
    pack(buffers.vertices,output.vertices);
    pack(buffers.normals,output.normals);
    pack(buffers.uv,output.uv);
    pack(buffers.colors,output.colors);
    pack(buffers.render_vertices,output.render_vertices);
    pack(buffers.render_normals,output.render_normals);
    pack(buffers.render_uv,output.render_uv);
    pack(buffers.render_colors,output.render_colors);
    pack(buffers.render_indices,output.render_indices);
    pack(buffers.query_vertices,output.query_vertices);
    pack(buffers.query_indices,output.query_indices);
    if(streams==SurfaceStreams::Indexed)identify_render_surface(output);
    output.faces["top"]=tops;output.faces["bottom"]=bottoms;output.faces["side"]=sides;
    output.faces["triangles"]=tops+bottoms+sides;output.faces["exact_cut_cell_boundary"]=true;
    output.faces["monotone_cells"]=monotone_cells;
    output.faces["solid_sections"]=solid_sections;
    output.faces["oblique_cells"]=oblique_cells;
    output.faces["buried_voxels"]=buried_voxels;
    output.faces["reconstruct_us"]=int64_t(reconstructed_at-began);
    output.faces["boundary_us"]=int64_t(clipped_at-reconstructed_at);
    output.faces["topology_pack_us"]=int64_t(clock->get_ticks_usec()-clipped_at);
    return output;
}
void NativeRegionalWater::identify_render_surface(SurfaceMesh &output){
    if(!output.render_indices.is_empty()){
        // Render ownership is independent of subsurface picking and immersion.
        // All attribute streams have one element per vertex; framing the two
        // counts also makes the boundary of every hashed stream unambiguous.
        Ref<HashingContext> hash;hash.instantiate();
        PackedByteArray counts;counts.resize(16);
        counts.encode_u64(0,output.render_vertices.size());counts.encode_u64(8,output.render_indices.size());
        if(hash->start(HashingContext::HASH_SHA256)==OK&&hash->update(counts)==OK&&
           hash->update(output.render_vertices.to_byte_array())==OK&&hash->update(output.render_normals.to_byte_array())==OK&&
           hash->update(output.render_uv.to_byte_array())==OK&&hash->update(output.render_colors.to_byte_array())==OK&&
           hash->update(output.render_indices.to_byte_array())==OK)output.faces["render_digest"]=hash->finish();
    }
}
Dictionary NativeRegionalWater::query_revision() const {
    // Keep these semantics here, beside the actual state. Callers compare the
    // opaque identity, never maintain a parallel revision-field schema. This
    // avoids the residency/memory audit performed by statistics().
    Dictionary out;
    out["schema"]=int64_t(1);out["source"]=int64_t(get_instance_id());
    out["storage"]=int64_t(survey_revision);out["view"]=int64_t(published_batch);
    out["published"]=publication_enabled;
    return out;
}
Dictionary NativeRegionalWater::runtime_state() const {
    // Frame scheduling only needs scalar state, not a full residency/memory audit.
    Dictionary d;
    d["fill_active"]=fill.running;d["settling_regions"]=int64_t(settling.size());
    d["urgent_meshes"]=int64_t(urgent_meshes.size());d["urgent_batch"]=batch_urgent&&(batch_active||publish_pending);
    d["pending_regions"]=int64_t(requests.size());d["capacity_reached"]=limit;
    d["dirty_meshes"]=int64_t(meshes.size());
    d["changes"]=int64_t(changes);d["mesh_batch_active"]=batch_active;d["mesh_publish_pending"]=publish_pending;
    return d;
}
Dictionary NativeRegionalWater::statistics() const {
    uint64_t rollback_bytes=relaxation_before.size()*(sizeof(RelaxationBefore)+512*sizeof(uint64_t)+sizeof(Key)+4*sizeof(void*));
    for(const auto &[k,r]:relaxation_before)rollback_bytes+=r.vacancies.capacity()*sizeof(uint32_t);
    rollback_bytes+=relaxation_dirty_before.size()*(sizeof(Key)+3*sizeof(void*));
    uint64_t contact_bytes=0;for(const auto &[k,r]:regions)if(r.contacts)contact_bytes+=r.contacts->bytes;
    int ocean_clean=0,ocean_edited=0;for(const auto &[k,r]:regions){ocean_clean+=r.ocean_state==1;ocean_edited+=r.ocean_state==2;}
    Dictionary d;d["staged_surface_bytes"]=int64_t(staged_surface_bytes);d["surface_cache_limit_bytes"]=int64_t(MAX_SURFACE_CACHE_BYTES);d["published_occupancy_regions"]=int64_t(published_occupancy.size());d["mesh_worker_us"]=int64_t(mesh_worker_us);d["max_mesh_worker_us"]=int64_t(max_mesh_worker_us);d["mesh_worker_reserved_bytes"]=int64_t(NativeWaterMeshJob::pending_bytes.load());d["surface_budget_failed"]=surface_budget_failed;d["deferred_regions"]=int64_t(deferred_regions.size());d["ocean_cache_regions"]=int64_t(ocean_cache.size());d["ocean_cache_bytes"]=int64_t(ocean_cache_bytes);d["ocean_cache_hits"]=int64_t(ocean_cache_hits);d["ocean_clean_regions"]=ocean_clean;d["ocean_edited_regions"]=ocean_edited;d["structure_contact_bytes"]=int64_t(solid_cache_bytes);d["terrain_contact_bytes"]=int64_t(contact_bytes);d["pending_vertical"]=int64_t(0);d["vertical_steps"]=int64_t(0);d["water_ml"]=int64_t(total);d["active_cells"]=int64_t(0);d["regions"]=int64_t(regions.size());d["pending_regions"]=int64_t(requests.size());d["dirty_meshes"]=int64_t(meshes.size()+batch_queue.size()+(pending_mesh_job.is_valid()?pending_mesh_job->owners.size()-pending_mesh_job->consumed:0));d["mesh_batch_active"]=batch_active;d["mesh_publish_pending"]=publish_pending;d["published_mesh_batch"]=int64_t(published_batch);d["query_cache_bytes"]=int64_t(query_cache_bytes);d["query_builds"]=int64_t(query_builds);d["query_cache_hits"]=int64_t(query_cache_hits);d["mesh_snapshot_bytes"]=int64_t(mesh_snapshot.size()*(sizeof(Region)+Region::payload_bytes));d["fill_active"]=fill.running;d["fill_remaining_ml"]=fill.remaining;d["sampled_nodes"]=int64_t(sampled);d["cache_hits"]=int64_t(cache_hits);d["cached_region_rebuilds"]=int64_t(cache_rebuilds);d["cell_steps"]=int64_t(0);d["changes"]=int64_t(changes);d["step_us"]=int64_t(last_us);d["max_step_us"]=int64_t(max_us);d["mesh_us"]=int64_t(mesh_us);d["max_mesh_us"]=int64_t(max_mesh_us);d["capacity_reached"]=limit;uint64_t vacancy_bytes=0;for(const auto &[k,r]:regions)vacancy_bytes+=r.vacancies.capacity()*sizeof(uint32_t);
    d["map_identity_scene_hash_us"]=int64_t(survey_identity_scene_hash_us);d["map_identity_hash_us"]=int64_t(survey_identity_hash_us);d["snapshot_cache_bytes"]=saved_snapshot.size()+saved_catalog.size();d["snapshot_pending_bytes"]=int64_t(NativeWaterSnapshot::pending_bytes.load());d["snapshot_builds"]=int64_t(snapshot_builds);d["snapshot_hits"]=int64_t(snapshot_hits);
    d["settling_regions"]=int64_t(settling.size());d["settling_steps"]=int64_t(settle_steps);d["settling_transfers"]=int64_t(settle_transfers);d["settling_us"]=int64_t(settle_us);
    d["settling_profiled_faces"]=int64_t(settle_profiled_faces);d["settling_face_us"]=int64_t(settle_face_us);d["settling_max_face_us"]=int64_t(settle_max_face_us);d["settling_slowest_cell"]=settle_slowest_cell;d["settling_slowest_direction"]=settle_slowest_direction;
    d["relaxation_rollback_bytes"]=int64_t(rollback_bytes);
    d["vacancy_bytes"]=int64_t(vacancy_bytes);d["resident_cell_bytes"]=int64_t(regions.size()*(sizeof(Region)+Region::payload_bytes)+contact_bytes+solid_cache_bytes+vacancy_bytes+rollback_bytes);return d;
}
// Self-contained compound snapshot: authoritative amounts + derived occupancy.
// Occupancy is valid only for the terrain captured in the SAME world archive.
// Accepted edits invalidate it before capture. Invalid regions are re-sampled on
// reopen. All data has strict bounds; the outer world archive supplies checksums.
static constexpr uint32_t OLD_REGION_BYTES=16+512*12,REGION_BYTES=OLD_REGION_BYTES+729*4;
uint64_t NativeRegionalWater::Region::encoded_contacts_bytes() const {
    uint64_t bytes=8; // Terrain contact presence and structure cell count.
    if(contacts){
        bytes+=512*4;
        for(const auto &cell:contacts->floors)bytes+=cell.triangles.size()*36;
    }
    if(structures)for(const auto &cell:structures->cells)if(cell)bytes+=8+cell->encoded_size()*8;
    return bytes;
}
uint32_t NativeRegionalWater::Region::encoded_vacancies() const {
    return std::count_if(vacancies.begin(),vacancies.end(),[](uint32_t amount){return amount!=0;});
}
Dictionary NativeRegionalWater::capacity_usage(int64_t catalog_bytes,int64_t empty_catalog_bytes) const {
    Dictionary usage;
    usage["regions"]=int64_t(regions.size());
    usage["region_limit"]=int64_t(MAX_REGIONS);
    usage["contiguous_limit"]=MAX_EXPANDED_BYTES; // Legacy byte-array API only.
    usage["expanded_bytes"]=int64_t(-1);
    if(!deferred_regions.empty()||catalog_bytes<=0||catalog_bytes>1100000||empty_catalog_bytes<=0||empty_catalog_bytes>1100000)return usage;
    if(usage_revision!=survey_revision){
        // Pack storage writes an empty base and one individually framed
        // snapshot per retained region. Canonicalization sets a common version.
        bool upgraded=true;
        for(const auto &[k,r]:regions)if(r.ocean_state!=1&&r.occupancy_version<12){upgraded=false;break;}
        packed_region_count=0;packed_region_bytes=0;
        for(const auto &[k,r]:regions){
            if(r.ocean_state==1)continue;
            ++packed_region_count;
            packed_region_bytes+=32+REGION_BYTES+r.encoded_contacts_bytes();
            auto vacancies=r.encoded_vacancies();
            if(upgraded||r.ocean_state||r.settle_pending||vacancies)packed_region_bytes+=4+8*vacancies;
        }
        usage_revision=survey_revision;
    }
    usage["expanded_bytes"]=32+catalog_bytes+packed_region_bytes+packed_region_count*empty_catalog_bytes;
    return usage;
}

std::atomic<uint64_t> NativeWaterMeshJob::pending_bytes{0};
void NativeWaterMeshJob::_bind_methods(){
    ClassDB::bind_method(D_METHOD("prepare"),&NativeWaterMeshJob::prepare);
    ClassDB::bind_method(D_METHOD("cancel"),&NativeWaterMeshJob::cancel);
    ClassDB::bind_method(D_METHOD("is_ready"),&NativeWaterMeshJob::is_ready);
}
void NativeWaterMeshJob::release_reservation(){if(reserved_bytes){pending_bytes.fetch_sub(reserved_bytes);reserved_bytes=0;}}
NativeWaterMeshJob::~NativeWaterMeshJob(){release_reservation();}
void NativeWaterMeshJob::prepare(){
    using Streams=NativeRegionalWater::SurfaceStreams;
    bool expected=false;if(!started.compare_exchange_strong(expected,true))return;
    uint64_t start=Time::get_singleton()->get_ticks_usec();
    uint64_t retained=0;
    const auto *source=sealed_store?sealed_store:frozen.ptr();
    if(frozen.is_valid())for(const auto &[key,region]:frozen->regions){
        retained+=sizeof(NativeRegionalWater::Region)+NativeRegionalWater::Region::payload_bytes;
        if(region.contacts)retained+=region.contacts->bytes;
        if(region.structures)retained+=region.structures->bytes;
    }
    auto surface_bytes=[](const NativeRegionalWater::SurfaceMesh &surface){
        constexpr uint64_t vertex_bytes=2*sizeof(Vector3)+sizeof(Vector2)+sizeof(Color);
        return uint64_t(surface.vertices.size())*vertex_bytes+
            uint64_t(surface.render_vertices.size())*vertex_bytes*2+
            uint64_t(surface.render_indices.size())*sizeof(int32_t)*2+
            uint64_t(surface.query_vertices.size())*sizeof(Vector3)+
            uint64_t(surface.query_indices.size())*sizeof(int32_t)+surface.owners.size()*sizeof(uint16_t)+surface.reconstructed.size()*sizeof(NativeRegionalWater::ReconstructedCell);
    };
    // Each lane owns clipping scratch. Leave CPU capacity for rendering,
    // terrain and physics, and deduct scratch from this job's reservation.
    constexpr uint64_t lane_bytes=12*1024*1024;
    const int cpu_lanes=std::clamp(OS::get_singleton()->get_processor_count()/3,1,4);
    const int memory_lanes=reserved_bytes>retained?int((reserved_bytes-retained-1)/lane_bytes):0;
    const int lanes=std::min({cpu_lanes,memory_lanes,owners.size()>=32?4:2});
    if(!cancelled.load()&&source&&owners.size()>=8&&lanes>=2){
        struct Group {
            NativeWaterMeshJob *job;
            const NativeRegionalWater *source;
            std::atomic<uint64_t> retained;
            std::atomic<size_t> first_overflow;
            uint64_t limit;
            decltype(surface_bytes) *bytes;
            std::atomic<size_t> next_owner{0};
        } group{this,source,retained,owners.size(),reserved_bytes-lanes*lane_bytes,&surface_bytes};
        results.resize(owners.size());
        auto task=[](void *context,uint32_t){
            auto &g=*static_cast<Group*>(context);auto &job=*g.job;
            WaterSurfaceProfileCache profiles;
            // A cut shoreline owner costs much more than a flooded interior.
            // Give the next owner to whichever existing lane finishes first.
            while(!job.cancelled.load()){
            const size_t index=g.next_owner.fetch_add(1,std::memory_order_relaxed);
            if(index>=g.first_overflow.load())return;
            auto surface=g.source->build_surface(job.owners[index],false,false,&job.cancelled,&profiles,job.indexed_only?Streams::Indexed:Streams::All);
            uint64_t bytes=(*g.bytes)(surface),prior=g.retained.load();bool admitted=false;
            while(prior<=g.limit&&bytes<=g.limit-prior){
                if(g.retained.compare_exchange_weak(prior,prior+bytes)){admitted=true;break;}
            }
            if(admitted){
                std::lock_guard<std::mutex> lock(job.delivery_mutex);
                job.deliverable.emplace(index,std::move(surface));
            }
            else{
                size_t first=g.first_overflow.load();while(index<first&&!g.first_overflow.compare_exchange_weak(first,index)){}
                if(index==0){job.results[0].valid=false;job.results[0].faces["failure"]="Water mesh owner exceeds reserved output capacity";}
            }
            }
        };
        auto *pool=WorkerThreadPool::get_singleton();
        auto id=pool->add_native_group_task(task,&group,lanes,lanes,foreground,"Water boundary owners");
        if(id>=0)pool->wait_for_group_task_completion(id);
        else task(&group,0);
        {
            std::lock_guard<std::mutex> lock(delivery_mutex);
            for(auto &[index,surface]:deliverable)results[index]=std::move(surface);
            deliverable.clear();
        }
        if(group.first_overflow.load()==0&&!cancelled.load()){
            // Faster later owners may consume the group allowance before owner
            // zero finishes. Retry that owner alone under the original budget;
            // concurrency must not invent a failure for a serially valid mesh.
            results.clear();auto surface=source->build_surface(owners.front(),false,false,&cancelled,nullptr,indexed_only?Streams::Indexed:Streams::All);
            if(retained+surface_bytes(surface)>reserved_bytes){surface=NativeRegionalWater::SurfaceMesh{};surface.valid=false;surface.faces["failure"]="Water mesh owner exceeds reserved output capacity";}
            results.push_back(std::move(surface));
        }else results.resize(std::max(size_t(1),group.first_overflow.load()));
    }else if(!cancelled.load()&&source)for(auto owner:owners){
        if(cancelled.load())break;
        auto surface=source->build_surface(owner,false,false,&cancelled,nullptr,indexed_only?Streams::Indexed:Streams::All);
        retained+=surface_bytes(surface);
        if(retained>reserved_bytes){
            if(results.empty()){surface.valid=false;surface.faces["failure"]="worker reservation exceeded: "+String::num_uint64(retained)+" bytes";results.push_back(std::move(surface));}
            break;
        }
        results.push_back(std::move(surface));
    }
    frozen.unref();
    if(cancelled.load()){results.clear();release_reservation();}
    elapsed_us=Time::get_singleton()->get_ticks_usec()-start;
    ready.store(true,std::memory_order_release);
}

std::atomic<uint64_t> NativeWaterSnapshot::pending_bytes{0};
void NativeWaterSnapshot::_bind_methods(){
    ClassDB::bind_method(D_METHOD("is_region_checkpoint"),&NativeWaterSnapshot::is_region_checkpoint);
    ClassDB::bind_method(D_METHOD("serialize_snapshot"),&NativeWaterSnapshot::serialize_snapshot);ClassDB::bind_method(D_METHOD("serialize_replay_delta"),&NativeWaterSnapshot::serialize_replay_delta);}
NativeWaterSnapshot::~NativeWaterSnapshot(){if(reserved_bytes)pending_bytes.fetch_sub(reserved_bytes);}
PackedByteArray NativeWaterSnapshot::serialize_snapshot(){
    std::lock_guard<std::mutex> lock(serialization);
    if(frozen.is_valid()&&serialized.is_empty()){
        // Only retained (non-regenerable) regions belong to this archive. Sum
        // their immutable amounts on the save worker, not during frame capture.
        frozen->total=0;
        for(const auto &[coordinate,region]:frozen->regions)
            for(auto amount:region.water)frozen->total+=amount;
        serialized=frozen->capture_streaming_snapshot(catalog);
        // A diagnostic byte export must not consume a regional capture that
        // the publication worker can still use (including after a retry).
        if(!regional){frozen.unref();catalog=PackedByteArray();}
    }
    return serialized;
}
Variant NativeRegionalWater::capture_storage_snapshot(const PackedByteArray &catalog) const {
    if(fill.running||is_public_projection())return PackedByteArray();
    bool has_generated_ocean=false;
    for(const auto &[coordinate,region]:regions)has_generated_ocean|=region.ocean_state==1;
    if(!has_generated_ocean&&snapshot_cached&&catalog==saved_catalog){++snapshot_hits;return saved_snapshot;}
    if(saved_frozen.is_valid()&&catalog==frozen_catalog){++snapshot_hits;return saved_frozen;}
    Ref<NativeLakeCatalog> validator;validator.instantiate();if(!validator->validate_snapshot(catalog))return PackedByteArray();
    // Account retained immutable contacts conservatively too. Fail closed when
    // queued snapshots exhaust this bound; the backend retains the canonical save.
    uint64_t bytes=catalog.size()+deferred_regions.size()*128;
    for(const auto &[coordinate,region]:regions){
        if(region.ocean_state==1)continue;
        bytes+=sizeof(Region)+Region::payload_bytes+64+region.vacancies.capacity()*sizeof(uint32_t);
        if(region.contacts)bytes+=region.contacts->bytes;
        if(region.structures)bytes+=region.structures->bytes;
    }
    uint64_t previous=NativeWaterSnapshot::pending_bytes.load();
    do{if(bytes>MAX_FROZEN_BYTES||previous>MAX_FROZEN_BYTES-bytes)return PackedByteArray();}
    while(!NativeWaterSnapshot::pending_bytes.compare_exchange_weak(previous,previous+bytes));
    Ref<NativeWaterSnapshot> snapshot;snapshot.instantiate();snapshot->reserved_bytes=bytes;
    snapshot->catalog=catalog;snapshot->frozen.instantiate();
    for(const auto &[coordinate,region]:regions){
        if(region.ocean_state==1)continue;
        snapshot->frozen->regions.emplace(coordinate,region);
    }
    snapshot->frozen->deferred_regions=deferred_regions;
    saved_frozen=snapshot;frozen_catalog=catalog;
    return snapshot;
}
Variant NativeRegionalWater::capture_region_checkpoint(const PackedByteArray &catalog) const {
    if(fill.running||is_public_projection())return PackedByteArray();
    // Edited ocean pages that already have a retirement receipt still use
    // the dedicated TFWT handoff. Never silently omit a deferred owner.
    if(!deferred_regions.empty())return capture_storage_snapshot(catalog);
    if(saved_checkpoint.is_valid()&&checkpoint_catalog==catalog)return saved_checkpoint;
    Ref<NativeLakeCatalog> validator;validator.instantiate();
    if(!validator->validate_snapshot(catalog))return PackedByteArray();
    // Only the map nodes and vacancy vectors are copied here. The immutable
    // contacts and SnapshotArray payloads stay shared until the live owner edits.
    uint64_t bytes=catalog.size();
    for(const auto &[k,r]:regions)if(r.ocean_state!=1)
        bytes+=sizeof(Region)+64+r.vacancies.size()*sizeof(uint32_t);
    uint64_t prior=NativeWaterSnapshot::pending_bytes.load();
    do{if(bytes>MAX_FROZEN_BYTES||prior>MAX_FROZEN_BYTES-bytes)return PackedByteArray();}
    while(!NativeWaterSnapshot::pending_bytes.compare_exchange_weak(prior,prior+bytes));
    Ref<NativeWaterSnapshot> snapshot;snapshot.instantiate();
    snapshot->reserved_bytes=bytes;snapshot->catalog=catalog;snapshot->regional=true;
    snapshot->frozen.instantiate();
    for(const auto &[k,r]:regions)if(r.ocean_state!=1)snapshot->frozen->regions.emplace(k,r);
    saved_checkpoint=snapshot;checkpoint_catalog=catalog;
    return snapshot;
}
PackedByteArray NativeRegionalWater::capture_snapshot(const PackedByteArray &catalog) const {
    return encode_snapshot(catalog,false);
}
PackedByteArray NativeRegionalWater::encode_snapshot(const PackedByteArray &catalog,bool digest_only,uint32_t empty_version) const {
    PackedByteArray out;if(fill.running||is_public_projection()||!deferred_regions.empty())return out;
    if(!digest_only&&snapshot_cached&&catalog==saved_catalog){++snapshot_hits;return saved_snapshot;}
    Ref<NativeLakeCatalog> validator;validator.instantiate();if(!validator->validate_snapshot(catalog))return out;
    ++snapshot_builds;
    uint64_t contact_bytes=0;
    for(const auto &[k,r]:regions)contact_bytes+=r.encoded_contacts_bytes();
    bool ocean=false;for(const auto &[k,r]:regions)ocean|=r.ocean_state!=0;
    bool pending_settle=false;for(const auto &[k,r]:regions)pending_settle|=r.settle_pending;
    bool upgraded=true,prior_upgraded=true;for(const auto &[k,r]:regions){upgraded&=r.occupancy_version>=13;prior_upgraded&=r.occupancy_version>=12;}
    bool vacancies=prior_upgraded||ocean||pending_settle;for(const auto &[k,r]:regions)for(uint32_t missing:r.vacancies)vacancies|=missing!=0;
    if(vacancies){contact_bytes+=regions.size()*4;for(const auto &[k,r]:regions)contact_bytes+=8*r.encoded_vacancies();}
    // TFWG v1 authenticates the canonical order (all fixed records, then
    // terrain, structures and vacancies). Use the very same encoder to feed
    // SHA-256 in bounded chunks without assembling a contiguous world.
    const uint64_t fixed_bytes=32+catalog.size()+regions.size()*REGION_BYTES;
    Ref<HashingContext> hash;
    if(digest_only){
        hash.instantiate();
        if(hash->start(HashingContext::HASH_SHA256)!=OK||out.resize(std::max<int64_t>(256*1024,32+catalog.size()))!=OK)return {};
    }else{
        if(fixed_bytes>MAX_EXPANDED_BYTES||contact_bytes>MAX_EXPANDED_BYTES-fixed_bytes)return {};
        if(out.resize(fixed_bytes+contact_bytes)!=OK)return {};
    }
    int64_t offset=0;uint64_t emitted=0;
    uint8_t *bytes=out.ptrw();
    auto room=[&](int64_t size){
        if(size<=out.size()-offset)return true;
        if(!digest_only||size>8*1024*1024)return false;
        if(offset&&hash->update(out.slice(0,offset))!=OK)return false;
        emitted+=offset;offset=0;
        if(size>out.size()&&out.resize(size)!=OK)return false;
        bytes=out.ptrw();return true;
    };
    auto u16=[&](int64_t at,uint16_t v){for(int n=0;n<2;++n)bytes[at+n]=uint8_t(v>>(8*n));};
    auto u32=[&](int64_t at,uint32_t v){for(int n=0;n<4;++n)bytes[at+n]=uint8_t(v>>(8*n));};
    auto u64=[&](int64_t at,uint64_t v){for(int n=0;n<8;++n)bytes[at+n]=uint8_t(v>>(8*n));};
    auto f32=[&](int64_t at,float v){uint32_t bits;std::memcpy(&bits,&v,sizeof(bits));u32(at,bits);};
    auto f64=[&](int64_t at,double v){uint64_t bits;std::memcpy(&bits,&v,sizeof(bits));u64(at,bits);};
    u32(0,MAGIC);u32(4,upgraded?13:prior_upgraded?12:pending_settle?11:ocean?10:vacancies?9:8);u32(8,catalog.size());u32(12,regions.size());u64(16,total);u64(24,contact_bytes);
    if(regions.empty()&&empty_version)u32(4,empty_version);
    if(catalog.size())std::memcpy(bytes+32,catalog.ptr(),catalog.size());offset=32+catalog.size();
    for(const auto &[k,r]:regions){
        if(!room(REGION_BYTES))return {};
        u64(offset,k);u32(offset+8,r.valid?1:0);u32(offset+12,(r.has_density?1:0)|(r.replace_water?2:0)|(uint32_t(r.ocean_state)<<2)|(r.settle_pending?16:0));offset+=16;
        for(int i=0;i<512;++i){u16(offset,r.floor[i]);u16(offset+2,r.ceiling[i]);u64(offset+4,r.water[i]);offset+=12;}
        for(float value:r.density){f32(offset,value);offset+=4;}}
    for(const auto &[k,r]:regions){
        if(!room(4))return {};
        u32(offset,r.contacts?1:0);offset+=4;if(!r.contacts)continue;
        for(int i=0;i<512;++i){const auto *cell=r.contacts->floor(i);
            if(!room(4+(cell?36*cell->size():0)))return {};
            u32(offset,cell?cell->size():0);offset+=4;
            if(cell)for(const auto &triangle:*cell)for(auto p:triangle){f32(offset,p.x);f32(offset+4,p.z);f32(offset+8,p.y);offset+=12;}}}
    for(const auto &[k,r]:regions){
        if(!room(4))return {};
        uint32_t count=0;if(r.structures)for(const auto &cell:r.structures->cells)if(cell)++count;
        u32(offset,count);offset+=4;if(!count)continue;
        for(int i=0;i<512;++i)if(r.structures->cells[i]){auto data=r.structures->cells[i]->encode();
            if(!room(8+8*data.size()))return {};
            u32(offset,i);u32(offset+4,data.size());offset+=8;
            for(double value:data){f64(offset,value);offset+=8;}}
    }
    if(vacancies)for(const auto &[k,r]:regions){
        uint32_t count=0;for(uint32_t missing:r.vacancies)if(missing)++count;
        if(!room(4+8*count))return {};
        u32(offset,count);offset+=4;
        for(int i=0;i<int(r.vacancies.size());i++)if(r.vacancies[i]){u32(offset,i);u32(offset+4,r.vacancies[i]);offset+=8;}
    }
    if(emitted+offset!=fixed_bytes+contact_bytes)return {};
    if(digest_only){
        if(offset&&hash->update(out.slice(0,offset))!=OK)return {};
        return hash->finish();
    }
    // Serialization changes only derived snapshot caches. It must not advance
    // the logical map revision or discard a certified, unchanged water identity.
    saved_frozen.unref();frozen_catalog=PackedByteArray();
    saved_snapshot=PackedByteArray();saved_catalog=PackedByteArray();snapshot_cached=false;
    if(out.size()+catalog.size()<=64*1024*1024){saved_snapshot=out;saved_catalog=catalog;snapshot_cached=true;}
    return out;
}
bool NativeRegionalWater::decode(const PackedByteArray &data,bool install,bool prepare_render){
    if(data.size()<32||data.size()>MAX_EXPANDED_BYTES||data.decode_u32(0)!=MAGIC||(data.decode_u32(4)<1||data.decode_u32(4)>13)||(data.decode_u32(4)<6&&data.decode_u64(24)!=0))return false;
    const bool shaped=data.decode_u32(4)>=2;
    const uint32_t record_bytes=shaped?REGION_BYTES:OLD_REGION_BYTES;
    uint32_t bytes=data.decode_u32(8),count=data.decode_u32(12);uint64_t expected=data.decode_u64(16);
    const int64_t fixed_bytes=32+int64_t(bytes)+int64_t(count)*record_bytes;
    if(bytes>1100000||count>MAX_REGIONS||expected>MAX_TOTAL||data.size()<fixed_bytes||data.decode_u64(24)!=uint64_t(data.size()-fixed_bytes))return false;
    Ref<NativeLakeCatalog> validator;validator.instantiate();if(!validator->validate_snapshot(data.slice(32,32+bytes)))return false;
    std::map<Key,Region> staged;int64_t offset=32+bytes;uint64_t sum=0;Key previous=0;
    const uint8_t *records=data.ptr();
    for(uint32_t n=0;n<count;++n){Key k=data.decode_u64(offset);uint32_t valid=data.decode_u32(offset+8),shape=data.decode_u32(offset+12);Vector3i p=position(k);
        if(k!=key(p)||(n&&k<=previous)||p.x>=500||p.z>=500||p.y>=64||valid>1||shape>(data.decode_u32(4)>=11?27u:data.decode_u32(4)>=10?11u:data.decode_u32(4)>=7?3u:shaped?1u:0u))return false;previous=k;offset+=16;
        Region r;r.occupancy_version=data.decode_u32(4)>=12?data.decode_u32(4):11;r.valid=valid;r.has_density=shape&1;r.replace_water=shape&2;r.ocean_state=uint8_t((shape>>2)&3);r.settle_pending=(shape&16)!=0;if(r.ocean_state>2)return false;
        std::array<uint64_t,512> amounts;
        auto floor=r.floor.begin(),ceiling=r.ceiling.begin();
        const auto initial=sum;
        for(int i=0;i<512;++i){
            const auto *p=records+offset;
            floor[i]=water_u16(p);ceiling[i]=water_u16(p+2);
            const auto encoded=water_u64(p+4);
            const auto amount=encoded&~(uint64_t(1)<<63);
            if((encoded&&!amount)||floor[i]>ceiling[i]||ceiling[i]>500||amount>MAX_TOTAL-sum)return false;
            amounts[i]=amount;sum+=amount;offset+=12;
        }
        if(sum!=initial)r.water=amounts;
        if(shaped)for(float &value:r.density){
            value=water_f32(records+offset);offset+=4;
            if(!std::isfinite(value))return false;
        }
        // Old saved amounts are authoritative, including over-capacity cells.
        // Restore cached profiles without simulation or quantity changes.
        if(install||data.decode_u32(4)>=6)staged.emplace(k,std::move(r));
    }
    if(data.decode_u32(4)>=6){
        for(auto &[k,r]:staged){if(offset+4>data.size())return false;uint32_t present=data.decode_u32(offset);offset+=4;if(present>1)return false;if(!present)continue;
            auto contacts=std::make_shared<TerrainWaterContacts>();
            for(int i=0;i<512;++i){if(offset+4>data.size())return false;uint32_t count=data.decode_u32(offset);offset+=4;
                if(count>128||offset+int64_t(count)*36>data.size())return false;double area=0;
                TerrainWaterContacts::Floor cell;cell.reserve(count);
                for(uint32_t n=0;n<count;++n){WaterCellProfile::Triangle triangle;
                    for(auto &p:triangle){p={data.decode_float(offset),data.decode_float(offset+4),data.decode_float(offset+8)};offset+=12;
                        if(!std::isfinite(p.x)||!std::isfinite(p.z)||!std::isfinite(p.y)||p.x< -1e-6||p.x>1+1e-6||p.z< -1e-6||p.z>1+1e-6||std::abs(p.y)>10000)return false;}
                    auto a=triangle[0],b=triangle[1],c=triangle[2];area+=std::abs((b.x-a.x)*(c.z-a.z)-(b.z-a.z)*(c.x-a.x))*0.5;cell.push_back(triangle);}
                if(count&&std::abs(area-1)>1e-4)return false;
                contacts->add(i,std::move(cell));
            }
            contacts->seal();
            r.contacts=contacts;
        }
    }
    uint64_t structure_bytes=0;
    if(data.decode_u32(4)>=8)for(auto &[k,r]:staged){
        if(offset+4>data.size())return false;uint32_t count=data.decode_u32(offset);offset+=4;if(count>512)return false;
        if(!count)continue;auto contacts=std::make_shared<StructureWaterContacts>();int previous=-1;
        // V8+ stores each profile inline. Reuse exact duplicate payloads
        // on reload, including in old saves, before charging region memory.
        std::unordered_multimap<uint64_t,std::pair<int64_t,int>> decoded_profiles;
        for(uint32_t n=0;n<count;++n){
            if(offset+8>data.size())return false;uint32_t index=data.decode_u32(offset),size=data.decode_u32(offset+4);offset+=8;
            if(index>=512||int(index)<=previous||size<5||size>131072||offset+int64_t(size)*8>data.size())return false;previous=int(index);
            const int64_t start=offset;
            const uint8_t *raw=data.ptr()+offset;
            uint64_t hash=14695981039346656037ULL;
            for(size_t j=0;j<size_t(size)*8;++j)hash=(hash^raw[j])*1099511628211ULL;
            auto range=decoded_profiles.equal_range(hash);
            for(auto it=range.first;it!=range.second;++it){
                const auto [pos,cell]=it->second;
                if(data.decode_u32(pos-4)==size&&std::memcmp(data.ptr()+pos,raw,size_t(size)*8)==0){
                    contacts->cells[index]=contacts->cells[cell];break;
                }
            }
            if(contacts->cells[index]){offset+=int64_t(size)*8;continue;}
            decoded_profiles.emplace(hash,std::make_pair(start,int(index)));
            std::vector<double> values;values.reserve(size);for(uint32_t j=0;j<size;++j){values.push_back(data.decode_double(offset));offset+=8;}
            auto cell=std::make_shared<WaterSolidProfile>();if(!cell->decode(values))return false;
            contacts->bytes+=cell->bytes();if(contacts->bytes>4*1024*1024)return false;contacts->cells[index]=cell;
        }
        structure_bytes+=contacts->bytes;if(structure_bytes>64*1024*1024)return false;r.structures=contacts;
    }
    if(data.decode_u32(4)>=9)for(auto &[k,r]:staged){
        if(offset+4>data.size())return false;uint32_t count=data.decode_u32(offset);offset+=4;
        if(count>512||offset+int64_t(count)*8>data.size())return false;
        if(count)r.vacancies.resize(512,0);int previous=-1;
        for(uint32_t n=0;n<count;n++){uint32_t i=data.decode_u32(offset),missing=data.decode_u32(offset+4);offset+=8;
            if(i>=512||int(i)<=previous||!missing||missing>125000)return false;previous=int(i);r.vacancies[i]=missing;}
    }
    if(offset!=data.size())return false;
    if(sum!=expected)return false;if(!install)return true;
    for(auto &[k,r]:staged)r.index_intervals();
    ocean_edit_interests.clear();ocean_settlement_interests.clear();ocean_edit_retry_until=0;
    wet_frontier={};surface_budget_failed=false;equilibrium_dependencies.clear();wide_edit_bounds.clear();local_edit_regions.clear();local_occupancy_regions.clear();local_receiver_regions.clear();relaxation_before.clear();relaxation_dirty_before.clear();urgent_meshes.clear();batch_urgent=false;deferred_regions.clear();projection_identity.clear();projection_region_bytes.clear();projection_base_bytes=0;settling.clear();settling_set.clear();settle_steps=settle_transfers=settle_us=0;
    ocean_cache.clear();ocean_cache_bytes=0;ocean_cache_hits=0;invalidate_snapshot();cancel_mesh_batch();published_regions.clear();published_occupancy.clear();staged_occupancy.clear();staged_ready.clear();published_surfaces.clear();published_batch=0;query_cache_bytes=0;query_builds=0;query_cache_hits=0;regions.swap(staged);solid_cache_bytes=structure_bytes;restored_cache.clear();cache_rebuilds=0;requests.clear();request_set.clear();meshes.clear();mesh_set.clear();fill=Fill{};total=sum;sampled=0;cache_hits=0;changes=0;last_us=max_us=mesh_us=max_mesh_us=0;limit=false;
    // Storage intermediates need validated records, not meshing/query admission.
    if(prepare_render)stage_restored_regions();
    return true;
}
void NativeRegionalWater::stage_restored_regions(){
    for(auto &[k,r]:regions){
        const auto &quantity=static_cast<const Region &>(r).water;
        // Older coastal caches can contain rounded-up quantities without a
        // pending flag. Preserve every ml and route these cells through the
        // normal displacement transaction instead of clamping saved amounts.
        if(r.valid&&!r.settle_pending&&!quantity.is_initial_zero())for(int i=0;i<512;++i)
            if(quantity[i]&&quantity[i]>profile(r,i).capacity()){r.settle_pending=true;break;}
        if(r.settle_pending)wake_settling(k);if(r.valid){++cache_hits;restored_cache.insert(k);}else request(k);
        // Version 1 remains playable during one-time terrain-shape cache upgrade.
        if(!r.has_density)request(k);
        if(mesh_set.insert(k).second)meshes.push_back(k);
        // A face is owned by the minimum endpoint of a crossing edge. A wet
        // boundary node can therefore add only its negative-axis neighbour,
        // not every region in a 3x3x3 reconstruction halo.
        bool negative[3]={false,false,false};
        for(int i=0;!quantity.is_initial_zero()&&i<512;++i)if(quantity[i]&&profile(r,i).capacity()>0){
            if((i&7)==0)negative[0]=true;
            if(((i>>3)&7)==0)negative[1]=true;
            if((i>>6)==0)negative[2]=true;
        }
        Vector3i p=position(k);
        for(int axis=0;axis<3;++axis)if(negative[axis]&&p[axis]>0){
            Vector3i n=p;--n[axis];Key owner=key(n);if(mesh_set.insert(owner).second)meshes.push_back(owner);
        }
    }
}
void NativeWaterRegionRequest::_bind_methods(){ClassDB::bind_method(D_METHOD("get_region_count"),&NativeWaterRegionRequest::get_region_count);}
void NativeWaterRegionBatch::_bind_methods(){ClassDB::bind_method(D_METHOD("get_region_count"),&NativeWaterRegionBatch::get_region_count);}
void NativeWaterMapIdentity::_bind_methods(){
 ClassDB::bind_method(D_METHOD("prepare","bytes"),&NativeWaterMapIdentity::prepare);
 ClassDB::bind_method(D_METHOD("get_bytes"),&NativeWaterMapIdentity::get_bytes);
 ClassDB::bind_method(D_METHOD("get_catalog"),&NativeWaterMapIdentity::get_catalog);
 ClassDB::bind_method(D_METHOD("get_public_reader"),&NativeWaterMapIdentity::get_public_reader);
 ClassDB::bind_method(D_METHOD("retire"),&NativeWaterMapIdentity::retire);
}
void NativeWaterMapIdentity::retire(){if(consumed){decoded.unref();public_reader.unref();}}
Ref<NativeWaterMapIdentity> NativeWaterMapIdentity::prepare(const PackedByteArray &data) const {
 if(data.is_empty()||data.size()>NativeRegionalWater::MAX_EXPANDED_BYTES)return {};
 Ref<NativeWaterMapIdentity> result;result.instantiate();result->bytes=data;
 result->decoded.instantiate();
 if(!result->decoded->decode(data,true))return {};
 result->catalog=data.slice(32,32+data.decode_u32(8));
 const auto started=Time::get_singleton()->get_ticks_usec();
 Ref<HashingContext> hash;hash.instantiate();hash->start(HashingContext::HASH_SHA256);hash->update(data);
 result->identity="snapshot-v1|"+hash->finish().hex_encode();result->hash_us=Time::get_singleton()->get_ticks_usec()-started;return result;
}
bool NativeRegionalWater::restore_prepared(const Ref<NativeWaterMapIdentity> &prepared,const PackedByteArray &public_identity){
 if(prepared.is_null()||prepared->identity.is_empty()||prepared->consumed||prepared->decoded.is_null()||prepared->public_identity!=public_identity)return false;
 cancel_mesh_batch();surface_budget_failed=false;
 // Single-owner handoff after the loading worker has joined. No decoding,
 // contact reconstruction, or traversal of incoming regions on this thread.
 auto &source=*prepared->decoded.ptr();prepared->consumed=true;
 wet_frontier={};wide_edit_bounds.clear();local_edit_regions.clear();local_occupancy_regions.clear();local_receiver_regions.clear();urgent_meshes.clear();relaxation_before.swap(source.relaxation_before);relaxation_dirty_before.swap(source.relaxation_dirty_before);batch_urgent=false;
 // Derived buffers belong to the old state too. Transfer ownership instead of
 // destructing every triangle, contact and frozen snapshot during installation.
 std::swap(saved_snapshot,source.saved_snapshot);std::swap(saved_catalog,source.saved_catalog);
 std::swap(frozen_catalog,source.frozen_catalog);std::swap(saved_frozen,source.saved_frozen);
 std::swap(checkpoint_catalog,source.checkpoint_catalog);std::swap(saved_checkpoint,source.saved_checkpoint);
 invalidate_snapshot();
 ocean_cache.clear();ocean_cache_bytes=0;ocean_cache_hits=0;
 ocean_edit_interests.clear();ocean_settlement_interests.clear();ocean_edit_retry_until=0;
 published_regions.clear();published_occupancy.swap(source.published_occupancy);staged_occupancy.swap(source.staged_occupancy);staged_ready.clear();
 published_surfaces.swap(source.published_surfaces);staged_surfaces.swap(source.staged_surfaces);
 mesh_snapshot.swap(source.mesh_snapshot);mesh_snapshot_absent.swap(source.mesh_snapshot_absent);
 mesh_snapshot_dependencies.swap(source.mesh_snapshot_dependencies);
 batch_queue.swap(source.batch_queue);batch_owners.swap(source.batch_owners);
 batch_active=false;publish_pending=false;published_batch=0;
 query_cache_bytes=0;query_builds=0;query_cache_hits=0;
 std::swap(projection_identity,source.projection_identity);
 deferred_regions.swap(source.deferred_regions);
 projection_region_bytes.swap(source.projection_region_bytes);std::swap(projection_base_bytes,source.projection_base_bytes);
 regions.swap(source.regions);requests.swap(source.requests);request_set.swap(source.request_set);
 equilibrium_dependencies.clear();
 settling.swap(source.settling);settling_set.swap(source.settling_set);
 settle_steps=settle_transfers=settle_us=0;
 meshes.swap(source.meshes);mesh_set.swap(source.mesh_set);restored_cache.swap(source.restored_cache);
 solid_cache_bytes=source.solid_cache_bytes;total=source.total;cache_hits=source.cache_hits;
 cache_rebuilds=0;std::swap(fill,source.fill);sampled=0;changes=0;last_us=max_us=mesh_us=max_mesh_us=0;limit=false;
 survey_saved_identity=prepared->identity;survey_identity_hash_us=prepared->hash_us;survey_identity_scene_hash_us=0;return true;
}
bool NativeRegionalWater::restore_snapshot(const PackedByteArray &data){
 Ref<NativeWaterMapIdentity> factory;factory.instantiate();auto prepared=factory->prepare(data);
 if(!restore_prepared(prepared))return false;
 survey_identity_scene_hash_us=prepared->hash_us;return true;
}
Ref<NativeWaterRegionRequest> NativeRegionalWater::plan_public_regions(const AABB &bounds) const {
 if(!is_public_projection()||!bounds.position.is_finite()||!bounds.size.is_finite()||
    bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0||!(bounds.position+bounds.size).is_finite())return {};
 const auto closure=bounds.grow(4.0);
 if(!closure.position.is_finite()||!closure.size.is_finite()||!(closure.position+closure.size).is_finite())return {};
 Ref<NativeWaterRegionRequest> request;request.instantiate();
 request->identity=projection_identity;request->revision=map_revision;
 constexpr int64_t budget=16*1024*1024;
 if(!projection_base_bytes||projection_base_bytes>budget)return {};
 int64_t expanded=projection_base_bytes;
 for(const auto &[k,digest]:deferred_regions){
  if(regions.count(k)||!closure.intersects(AABB(Vector3(position(k))*4,Vector3(4,4,4))))continue;
  const auto size=projection_region_bytes.find(k);
  if(size==projection_region_bytes.end()||!size->second||size->second>budget-projection_base_bytes)return {};
  if(size->second>budget-expanded)break;
  expanded+=size->second;
  request->records.emplace(k,digest);if(request->records.size()==256)break;
 }
 return request->records.empty()?Ref<NativeWaterRegionRequest>():request;
}
bool NativeRegionalWater::install_public_regions(const Ref<NativeWaterRegionBatch> &batch){
 if(batch.is_null()||batch->consumed||batch->decoded.is_null()||!is_public_projection()||
    batch->identity!=projection_identity||batch->revision!=map_revision||
    fill.running||batch_active||publish_pending)return false;
 auto &source=*batch->decoded.ptr();
 if(batch->records.empty()||batch->records.size()>256||source.regions.size()!=batch->records.size()||
    source.regions.size()>MAX_REGIONS-regions.size()||source.total>MAX_TOTAL-total||
    source.solid_cache_bytes>64*1024*1024-solid_cache_bytes)return false;
 for(const auto &[k,digest]:batch->records){
  const auto pending=deferred_regions.find(k);
  if(pending==deferred_regions.end()||pending->second!=digest||regions.count(k)||ocean_cache.count(k)||!source.regions.count(k))return false;
 }
 // Every refusal above is mutation-free. Move already decoded native nodes and
 // worker-staged publication work; no cell decoding runs on the live thread.
 invalidate_snapshot();total+=source.total;solid_cache_bytes+=source.solid_cache_bytes;
 regions.merge(source.regions);
 for(const auto &[k,digest]:batch->records)deferred_regions.erase(k);
 for(const auto k:source.requests)if(request_set.insert(k).second)requests.push_back(k);
 for(const auto k:source.meshes)if(mesh_set.insert(k).second)meshes.push_back(k);
 for(const auto k:source.settling)if(settling_set.insert(k).second)settling.push_back(k);
 restored_cache.insert(source.restored_cache.begin(),source.restored_cache.end());
 cache_hits+=source.cache_hits;batch->consumed=true;return true;
}
bool NativeRegionalWater::validate_snapshot(const PackedByteArray &data) const {
    if(data.size()>=4&&data.decode_u32(0)==0x54574654)return bool(inspect_streaming_snapshot(data).get("ok",false));
    if(data.size()>=4&&data.decode_u32(0)==MAGIC){return const_cast<NativeRegionalWater*>(this)->decode(data,false);}Ref<NativeLakeCatalog> legacy;legacy.instantiate();return legacy->validate_snapshot(data);
}
PackedByteArray NativeRegionalWater::snapshot_catalog(const PackedByteArray &data) const {
    if(data.size()>=4&&data.decode_u32(0)==0x54574654){auto parsed=inspect_streaming_snapshot(data);return bool(parsed["ok"])?snapshot_catalog(parsed["base"]):PackedByteArray();}
    if(!validate_snapshot(data))return PackedByteArray();return data.decode_u32(0)==MAGIC?data.slice(32,32+data.decode_u32(8)):data;
}
}

Dictionary terraforest::NativeRegionalWater::survey_columns(int64_t cursor,int64_t expected_revision,int64_t region_budget) const {
    Dictionary out;out["ok"]=false;out["revision"]=int64_t(survey_revision);
    if(cursor<0||region_budget<1||region_budget>16||expected_revision<-1)return out;
    if(expected_revision>=0&&uint64_t(expected_revision)!=survey_revision){out["stale"]=true;return out;}
    const uint64_t begin=Time::get_singleton()->get_ticks_usec();
    auto it=regions.lower_bound(Key(cursor));int processed=0;PackedVector3Array columns;
    uint64_t amount=0;
    while(it!=regions.end()&&processed<region_budget){
        const auto coordinate=position(it->first);const auto &r=it->second;
        // Inspect amounts even while derived terrain contacts are being refreshed.
        // These are occupied voxel envelopes; terrain occlusion is a separate map layer.
        for(int z=0;z<8;++z)for(int x=0;x<8;++x){int highest=-1;
            for(int y=0;y<8;++y){auto value=r.water[x+8*y+64*z];amount+=value;if(value)highest=y;}
            if(highest>=0)columns.push_back(Vector3(coordinate.x*4+x*.5+.25,coordinate.y*4+(highest+1)*.5,coordinate.z*4+z*.5+.25));
        }
        ++it;++processed;
        if(Time::get_singleton()->get_ticks_usec()-begin>=500)break;
    }
    out["ok"]=true;out["complete"]=it==regions.end();out["cursor"]=it==regions.end()?int64_t(0):int64_t(it->first);
    out["regions"]=processed;out["columns"]=columns;out["water_ml"]=int64_t(amount);
    out["worker_us"]=int64_t(Time::get_singleton()->get_ticks_usec()-begin);return out;
}

// Cartographic point samples, not rendered triangles. Cached contact profiles
// supply actual height; occupied cell envelopes are deliberately not used here.
Dictionary terraforest::NativeRegionalWater::survey_surfaces(int64_t cursor,int64_t expected_revision,int64_t region_budget) const {
    Dictionary out;out["ok"]=false;out["revision"]=int64_t(map_revision);
    if(cursor<0||region_budget<1||region_budget>4||expected_revision<-1)return out;
    if(expected_revision>=0&&uint64_t(expected_revision)!=map_revision){out["stale"]=true;return out;}
    const uint64_t begin=Time::get_singleton()->get_ticks_usec();
    auto it=regions.lower_bound(Key(cursor));int processed=0;PackedVector3Array points;bool ready=true;
    while(it!=regions.end()&&processed<region_budget){
        const auto coordinate=position(it->first);const auto &r=it->second;
        if(surrounding_ocean&&r.ocean_state==1){
            auto top=regions.find(key(Vector3i(coordinate.x,9,coordinate.z)));
            if(top==regions.end()||top->second.ocean_state==1){++it;++processed;continue;}
        }
        for(int z=0;z<8;++z)for(int x=0;x<8;++x)for(int y=7;y>=0;--y){
            int i=x+8*y+64*z;if(!r.water[i])continue;
            if(!r.valid){ready=false;break;}
            auto shape=profile(r,i);if(!shape.capacity())continue;
            double h=shape.head(r.water[i]),lo=0,hi=0;
            // Probe immediately below the head: wet_interval requires a point
            // inside the water, and rejects solid/cut-away column centres.
            double probe=std::min(double(shape.ceiling),h)*.001-.0000001;
            if(!shape.wet_interval(.25,probe,.25,h,lo,hi))continue;
            points.push_back(Vector3(coordinate.x*4+x*.5+.25,coordinate.y*4+y*.5+hi,coordinate.z*4+z*.5+.25));break;
        }
        ++it;++processed;if(Time::get_singleton()->get_ticks_usec()-begin>=500)break;
    }
    out["ok"]=true;out["ready"]=ready;out["complete"]=it==regions.end();out["cursor"]=it==regions.end()?int64_t(0):int64_t(it->first);
    out["regions"]=processed;out["points"]=points;out["worker_us"]=int64_t(Time::get_singleton()->get_ticks_usec()-begin);return out;
}

// Map samples describe implicit sea without creating any resident water region.
// Existing edited top-layer regions override it; their actual surfaces are surveyed
// by survey_surfaces. Terrain roofs/excavations are checked by the terrain worker.
godot::Dictionary terraforest::NativeRegionalWater::survey_ocean(int64_t cursor,int64_t expected_revision) const {
    Dictionary out;out["ok"]=false;
    if(cursor<0||cursor>512*512||expected_revision<0)return out;
    if(uint64_t(expected_revision)!=map_revision){out["stale"]=true;return out;}
    PackedVector3Array points;int scans=0;
    if(!surrounding_ocean)cursor=512*512;
    while(cursor<512*512&&points.size()<256&&scans<1024){
        int x=cursor%512,z=cursor/512;++cursor;++scans;
        const double wx=(x+.5)*2000.0/512,wz=(z+.5)*2000.0/512;
        if(wx>=1999||wz>=1999||std::min({wx,wz,2000-wx,2000-wz})>=140)continue;
        auto it=regions.find(key(Vector3i(int(wx/4),9,int(wz/4))));
        if(it!=regions.end()&&it->second.ocean_state!=1)continue;
        points.push_back(Vector3(wx,40,wz));
    }
    out["ok"]=true;out["points"]=points;out["cursor"]=cursor;out["complete"]=cursor==512*512;return out;
}

// Region packets deliberately reuse the strict existing water snapshot codec.
// Empty edited regions remain records: their ownership suppresses procedural sea.
PackedByteArray terraforest::NativeRegionalWater::capture_region_snapshot(const Vector3i &coordinate) const {
    if(coordinate.x<0||coordinate.x>=500||coordinate.y<0||coordinate.y>=64||coordinate.z<0||coordinate.z>=500||fill.running)return {};
    auto found=regions.find(key(coordinate));if(found==regions.end()||found->second.ocean_state!=2)return {};
    Ref<NativeRegionalWater> copy;copy.instantiate();copy->regions.emplace(found->first,found->second);
    for(auto amount:found->second.water)copy->total+=amount;
    Ref<NativeLakeCatalog> catalog;catalog.instantiate();return copy->capture_snapshot(catalog->encode(Array()));
}
bool terraforest::NativeRegionalWater::restore_region_snapshot(const Vector3i &coordinate,const PackedByteArray &packet,int64_t expected_revision,bool reuse_occupancy){
    if(coordinate.x<0||coordinate.x>=500||coordinate.y<0||coordinate.y>=64||coordinate.z<0||coordinate.z>=500||expected_revision<0||uint64_t(expected_revision)!=map_revision)return false;
    const Key k=key(coordinate);
    if(fill.running||batch_active||publish_pending||regions.count(k)||ocean_cache.count(k)||regions.size()>=MAX_REGIONS)return false;
    // Bound allocation before parsing and reject whole-world packets immediately.
    if(packet.size()<32||packet.size()>8*1024*1024||(packet.decode_u32(4)<10||packet.decode_u32(4)>13)||packet.decode_u32(12)!=1)return false;
    auto deferred=deferred_regions.find(k);
    if(deferred!=deferred_regions.end()){Ref<HashingContext> hash;hash.instantiate();hash->start(HashingContext::HASH_SHA256);hash->update(packet);if(hash->finish()!=deferred->second)return false;}
    Ref<NativeRegionalWater> copy;copy.instantiate();if(!copy->decode(packet,true)||copy->regions.size()!=1)return false;
    auto found=copy->regions.find(k);if(found==copy->regions.end()||found->second.ocean_state!=2)return false;
    Ref<NativeLakeCatalog> catalog;catalog.instantiate();
    if(copy->snapshot_catalog(packet)!=catalog->encode(Array()))return false;
    if(copy->total>MAX_TOTAL-total||copy->solid_cache_bytes>64*1024*1024-solid_cache_bytes)return false;
    // All validation precedes mutation. Never overwrite a newer resident edit.
    preserve_mesh_region(k);invalidate_snapshot();
    Region region=std::move(found->second);if(!reuse_occupancy||packet.decode_u32(4)<13)region.valid=false;
    total+=copy->total;solid_cache_bytes+=copy->solid_cache_bytes;
    const bool needs_sample=!region.valid||!region.has_density;
    regions.emplace(k,std::move(region));deferred_regions.erase(k);if(needs_sample)request(k);
    if(regions.at(k).settle_pending)wake_settling(k);
    for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){
        auto p=coordinate+Vector3i(x,y,z);if(p.x<0||p.x>=500||p.z<0||p.z>=500||p.y<0||p.y>=64)continue;
        const Key owner=key(p);if(mesh_set.insert(owner).second)meshes.push_back(owner);
    }
    return true;
}

godot::PackedInt32Array terraforest::NativeRegionalWater::edited_region_coordinates() const {
 PackedInt32Array result;for(const auto &[k,r]:regions)if(r.ocean_state==2){auto p=position(k);result.push_back(p.x);result.push_back(p.y);result.push_back(p.z);}return result;
}
PackedByteArray terraforest::NativeRegionalWater::capture_unarchived_snapshot(const PackedByteArray &catalog) const {
 if(is_public_projection())return {};
 if(fill.running)return {};Ref<NativeRegionalWater> copy;copy.instantiate();
 for(const auto &[k,r]:regions)if(r.ocean_state!=2){copy->regions.emplace(k,r);for(auto amount:r.water)copy->total+=amount;}
 return copy->capture_snapshot(catalog);
}

bool terraforest::NativeRegionalWater::register_deferred_regions(const PackedInt32Array &coordinates,const PackedByteArray &digests){
 if(fill.running||batch_active||publish_pending||coordinates.size()%3||coordinates.size()>768||digests.size()!=coordinates.size()/3*32)return false;
 std::map<Key,PackedByteArray> staged;
 for(int64_t i=0;i<coordinates.size();i+=3){Vector3i p(coordinates[i],coordinates[i+1],coordinates[i+2]);
  if(p.x<0||p.x>=500||p.y<0||p.y>=64||p.z<0||p.z>=500)return false;
  Key k=key(p);auto digest=digests.slice(i/3*32,i/3*32+32);
  if(regions.count(k)||ocean_cache.count(k)||!staged.emplace(k,digest).second)return false;
  auto old=deferred_regions.find(k);if(old!=deferred_regions.end()&&old->second!=digest)return false;
 }
 size_t added=0;for(const auto &[k,d]:staged)added+=!deferred_regions.count(k);
 if(deferred_regions.size()+added>65536)return false;
 if(added){deferred_regions.insert(staged.begin(),staged.end());invalidate_snapshot();}return true;
}
Dictionary terraforest::NativeRegionalWater::deferred_region_page(int64_t cursor,int64_t limit) const {
 Dictionary out;out["ok"]=false;if(cursor<0||limit<1||limit>256)return out;
 auto it=deferred_regions.lower_bound(Key(cursor));PackedInt32Array keys;PackedByteArray digests;
 for(int64_t count=0;it!=deferred_regions.end()&&count<limit;++it,++count){auto p=position(it->first);keys.push_back(p.x);keys.push_back(p.y);keys.push_back(p.z);digests.append_array(it->second);}
 out["ok"]=true;out["coordinates"]=keys;out["digests"]=digests;out["complete"]=it==deferred_regions.end();out["cursor"]=it==deferred_regions.end()?int64_t(0):int64_t(it->first);return out;
}

// Only a verified store receipt can release edited authoritative data. This is
// main-thread publication; the I/O worker never mutates the live water world.
bool terraforest::NativeRegionalWater::retire_region(const Ref<NativeWaterRegionReceipt> &receipt,int64_t expected_revision){
 if(receipt.is_null()||receipt->digest.size()!=32||receipt->packet.is_empty()||expected_revision<0||uint64_t(expected_revision)!=map_revision)return false;
 if(fill.running||batch_active||publish_pending||deferred_regions.size()>=65536)return false;
 const auto p=receipt->coordinate;const Key k=key(p);auto found=regions.find(k);
 if(found==regions.end()||found->second.ocean_state!=2||found->second.settle_pending||deferred_regions.count(k)||ocean_cache.count(k))return false;
 // Includes quantities, contacts, vacancies, and edit flags. A write of an older
 // snapshot is not permission to discard changes made while that write ran.
 if(capture_region_snapshot(p)!=receipt->packet)return false;
 deferred_regions.emplace(k,receipt->digest);
 for(auto amount:found->second.water)total-=amount;
 if(found->second.structures)solid_cache_bytes-=found->second.structures->bytes;
 request_set.erase(k);requests.erase(std::remove(requests.begin(),requests.end(),k),requests.end());
 restored_cache.erase(k);regions.erase(found);invalidate_snapshot(false);limit=false;
 // Retire renderer/picking through the normal coherent mesh publication path.
 for(int z=-1;z<=1;++z)for(int y=-1;y<=1;++y)for(int x=-1;x<=1;++x){
  auto n=p+Vector3i(x,y,z);if(n.x<0||n.x>=500||n.y<0||n.y>=64||n.z<0||n.z>=500)continue;
  Key owner=key(n);if(mesh_set.insert(owner).second)meshes.push_back(owner);
 }
 return true;
}

// Transient save-worker handoff, never the canonical on-disk world component.
PackedByteArray terraforest::NativeRegionalWater::capture_streaming_snapshot(const PackedByteArray &catalog) const {
 if(fill.running||is_public_projection())return {};if(deferred_regions.empty())return capture_snapshot(catalog);
 Ref<NativeRegionalWater> copy;copy.instantiate();copy->regions=regions;copy->total=total;
 auto base=copy->capture_snapshot(catalog);if(base.is_empty()||base.size()+24+deferred_regions.size()*40>64*1024*1024)return {};
 PackedByteArray out;out.resize(24+base.size()+deferred_regions.size()*40);out.fill(0);
 out.encode_u32(0,0x54574654);out.encode_u32(4,1);out.encode_u64(8,base.size());out.encode_u32(16,deferred_regions.size());
 std::memcpy(out.ptrw()+24,base.ptr(),base.size());int64_t at=24+base.size();
 for(const auto &[k,d]:deferred_regions){out.encode_u64(at,k);std::memcpy(out.ptrw()+at+8,d.ptr(),32);at+=40;}
 return out;
}
Dictionary terraforest::NativeRegionalWater::inspect_streaming_snapshot(const PackedByteArray &data) const {
 Dictionary out;out["ok"]=false;
 if(data.size()<24||data.size()>64*1024*1024||data.decode_u32(0)!=0x54574654||data.decode_u32(4)!=1||data.decode_u32(20)!=0)return out;
 uint64_t size=data.decode_u64(8),count=data.decode_u32(16);
 if(size<32||size>64*1024*1024||count==0||count>65536||24+size+count*40!=uint64_t(data.size()))return out;
 PackedByteArray base=data.slice(24,24+size);Ref<NativeRegionalWater> copy;copy.instantiate();if(!copy->decode(base,true))return out;
 PackedInt32Array keys;PackedByteArray digests;Key previous=0;
 for(uint64_t i=0;i<count;++i){int64_t at=24+size+i*40;Key k=data.decode_u64(at);auto p=position(k);
  if(key(p)!=k||p.x>=500||p.y>=64||p.z>=500||(i&&k<=previous)||copy->regions.count(k))return out;
  previous=k;keys.push_back(p.x);keys.push_back(p.y);keys.push_back(p.z);digests.append_array(data.slice(at+8,at+40));
 }
 out["ok"]=true;out["base"]=base;out["coordinates"]=keys;out["digests"]=digests;return out;
}
