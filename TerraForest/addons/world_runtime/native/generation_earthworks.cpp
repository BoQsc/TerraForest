// SPDX-License-Identifier: 0BSD
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/classes/resource.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <algorithm>
#include <cmath>
#include <set>
#include <vector>
using namespace godot;
namespace terraforest {
class NativeGenerationEarthworks : public RefCounted {
    GDCLASS(NativeGenerationEarthworks,RefCounted)
    static Variant canonical(const Variant &value){
        if(value.get_type()==Variant::DICTIONARY){
            const Dictionary input=value;Array keys=input.keys();
            std::vector<Variant> order;order.reserve(keys.size());for(int i=0;i<keys.size();++i)order.push_back(keys[i]);
            std::sort(order.begin(),order.end(),[](const Variant&a,const Variant&b){return UtilityFunctions::str(a)<UtilityFunctions::str(b);});
            Dictionary out;for(const auto &key:order)out[canonical(key)]=canonical(input[key]);return out;
        }
        if(value.get_type()==Variant::ARRAY){const Array input=value;Array out;out.resize(input.size());for(int i=0;i<input.size();++i)out[i]=canonical(input[i]);return out;}
        if(value.get_type()==Variant::STRING_NAME)return String(value);
        return value;
    }
    static void endpoints(PackedByteArray &p,const Vector3 &a,const Vector3 &b){for(int axis=0;axis<3;++axis){p.encode_float(4+axis*4,a[axis]);p.encode_float(16+axis*4,b[axis]);}}
protected:
    static void _bind_methods(){
        ClassDB::bind_method(D_METHOD("arrival_points","roads","reserved","south"),&NativeGenerationEarthworks::arrival_points);
        ClassDB::bind_method(D_METHOD("heights","core","points"),&NativeGenerationEarthworks::heights);
        ClassDB::bind_method(D_METHOD("plan_covered_site","core","asset","candidates","reservations","profile"),&NativeGenerationEarthworks::plan_covered_site);
        ClassDB::bind_method(D_METHOD("plan_covered_region","core","asset","reservations","works","profile","seed"),&NativeGenerationEarthworks::plan_covered_region);
        ClassDB::bind_method(D_METHOD("access_quality","core","paths"),&NativeGenerationEarthworks::access_quality);
        ClassDB::bind_method(D_METHOD("sample_ground","terrain","points"),&NativeGenerationEarthworks::sample_ground);
        ClassDB::bind_method(D_METHOD("compile","segments","deposits"),&NativeGenerationEarthworks::compile);
        ClassDB::bind_method(D_METHOD("ordered","segments"),&NativeGenerationEarthworks::ordered);
        ClassDB::bind_method(D_METHOD("curve_prefix","segment"),&NativeGenerationEarthworks::curve_prefix);
        ClassDB::bind_method(D_METHOD("canonical_value","value"),&NativeGenerationEarthworks::canonical_value);
        ClassDB::bind_method(D_METHOD("prefab_fingerprint","asset"),&NativeGenerationEarthworks::prefab_fingerprint);
    }
public:
    Variant canonical_value(const Variant &value)const{return canonical(value);}
    String prefab_fingerprint(const Ref<Resource> &asset)const{
        if(asset.is_null()||!asset->has_method("get_records")||!asset->has_method("get_model_attachments"))return {};
        PackedStringArray keys=asset->get_meta_list();keys.sort();Array metadata;
        for(int i=0;i<keys.size();++i){Array row;row.push_back(keys[i]);row.push_back(asset->get_meta(keys[i]));metadata.push_back(row);}
        Array fields;fields.push_back(asset->call("get_records"));fields.push_back(asset->call("get_model_attachments"));fields.push_back(metadata);
        if(asset->has_method("get_covered_cells")){
            const PackedInt32Array roof=asset->call("get_covered_cells");
            if(!roof.is_empty())fields.push_back(roof);
        }
        Ref<HashingContext> hash;hash.instantiate();hash->start(HashingContext::HASH_SHA256);hash->update(UtilityFunctions::var_to_bytes(canonical(fields)));return hash->finish().hex_encode();
    }
    Dictionary access_quality(const Ref<RefCounted> &core,const Array &paths) const {
        auto reject=[](const char *reason){Dictionary d;d["status"]="rejected";d["reason"]=reason;return d;};
        if(paths.size()>32)return reject("Invalid access span");
        PackedVector3Array probes;
        for(int i=0;i<paths.size();++i){
            if(paths[i].get_type()!=Variant::DICTIONARY)return reject("Invalid access span");const Dictionary path=paths[i];
            if(path.get("start",Variant()).get_type()!=Variant::VECTOR3||path.get("finish",Variant()).get_type()!=Variant::VECTOR3)return reject("Invalid access span");
            const Vector3 start=path["start"],finish=path["finish"];const double width=path.get("half_width",0.);
            if(!start.is_finite()||!finish.is_finite()||!std::isfinite(width)||width<0)return reject("Invalid access span");
            const Vector2 span(finish.x-start.x,finish.z-start.z);const double length=span.length();
            if(length<=0||length>64)return reject("Invalid access span");const int steps=int(std::ceil(length*2));
            const Vector3 across=Vector3(-span.y,0,span.x).normalized();
            if(std::abs(double(finish.y)-start.y)>length*.25)return reject("Approach exceeds 25% grade");
            for(int index=0;index<=steps;++index)for(double side:{-1.,0.,1.})probes.push_back(start.lerp(finish,double(index)/steps)+across*width*side);
        }
        const auto raw=heights(core,probes);if(raw.size()!=probes.size())return reject("Incomplete approach survey");
        double fill=0,cut=0;
        for(int i=0;i<raw.size();++i){fill=std::max(fill,double(probes[i].y)-raw[i]);cut=std::max(cut,double(raw[i])-probes[i].y);}
        Dictionary out;out["status"]=fill<=2&&cut<=3?"pass":"rejected";out["max_fill"]=fill;out["max_cut"]=cut;out["samples"]=raw.size();return out;
    }
    Array arrival_points(const Array &roads,const Array &reserved,bool south) const {
        if(roads.size()>32768||reserved.size()>4096)return {};
        std::vector<Rect2> exclusions;exclusions.reserve(reserved.size());
        for(int i=0;i<reserved.size();++i){if(reserved[i].get_type()!=Variant::RECT2)return {};Rect2 area=reserved[i];exclusions.push_back(area.grow(6));}
        std::set<Vector3> seen;std::vector<Vector3> points;
        for(int i=0;i<roads.size();++i){
            if(roads[i].get_type()!=Variant::DICTIONARY)return {};const Dictionary road=roads[i];
            for(const char *key:{"start","finish"}){
                if(!road.has(key)||road[key].get_type()!=Variant::VECTOR3)return {};const Vector3 point=road[key];
                if(!point.is_finite())return {};if(!seen.insert(point).second)continue;
                bool blocked=false;for(const auto &area:exclusions)if(area.has_point(Vector2(point.x,point.z))){blocked=true;break;}
                if(!blocked)points.push_back(point);
            }
        }
        std::sort(points.begin(),points.end(),[south](const Vector3&a,const Vector3&b){return a.z==b.z?a.x>b.x:south?a.z>b.z:a.z<b.z;});
        Array out;for(size_t i=0;i<std::min<size_t>(8,points.size());++i)out.push_back(points[i]);return out;
    }
    PackedFloat32Array heights(const Ref<RefCounted> &core,const PackedVector3Array &points) const {
        return survey(core,points,false);
    }
    PackedFloat32Array survey(const Ref<RefCounted> &core,const PackedVector3Array &points,bool prepared) const {
        if(core.is_null()||!core->is_class("TerrainCore")||points.size()>131072)return {};
        PackedFloat32Array out;out.resize(points.size());
        for(int offset=0;offset<points.size();offset+=256){
            const int count=std::min<int>(256,points.size()-offset);PackedByteArray packet;packet.resize(8);packet.encode_u32(0,37);packet.encode_u32(4,count);
            packet.append_array(points.slice(offset,offset+count).to_byte_array());const PackedByteArray reply=core->call("execute",packet);
            if(reply.size()!=12+count*8||reply.decode_u32(0)!=0x32505254||reply.decode_u32(8)!=0)return {};
            for(int i=0;i<count;++i)out.set(offset+i,reply.decode_float((prepared?16:12)+i*8));
        }
        return out;
    }
    // The survey point sits on the centre of a real road section. Use its
    // normal for the lip, not the lot's axis: roads commonly cross a site at
    // a slight angle. Leave unsurveyed, steep or occupied verges alone.
    Dictionary verge_landing(const Ref<RefCounted> &core,const Dictionary &drive,
            const Array &works,const Array &excluded,int index) const {
        const Dictionary road=works[index];
        const Vector3 a=road["start"],b=road["finish"];
        const float width=road.get("half_width",0);
        if(width<1||width>6||double(road.get("shoulder",0))!=0)return {};
        const Vector3 deck=drive["finish"],axis=deck-Vector3(drive["start"]);
        const Vector3 forward=axis.normalized();
        Vector3 normal=Vector3(b.z-a.z,0,a.x-b.x).normalized();
        if(normal.dot(forward)<0)normal=-normal;
        const float alignment=normal.dot(forward);
        if(alignment<.92f||std::abs(a.y-b.y)>.25f)return {};
        Vector3 station=(a+b)*.5f;
        if(road.has("coefficients")){
            const PackedFloat64Array coefficients=road["coefficients"];
            const int64_t n=road.get("curve_index",-1);
            if(n<0||n>=coefficients.size()/4)return {};
            const double *c=coefficients.ptr()+4*n;
            station.y=((c[0]*.5+c[1])*.5+c[2])*.5+c[3];
        }
        const float run=((station-deck).dot(normal)-width-.4f)/alignment;
        if(!station.is_finite()||run<12||run>22||std::abs(station.y-deck.y)>3)return {};
        Vector3 lip=deck+forward*run;
        lip.y=station.y;
        const float radius=std::min(2.f,float(drive["half_width"]));
        constexpr float shoulder=6.5f, span=1.25f;
        const Vector3 start=lip-normal*span;
        const Vector3 across(-normal.z,0,normal.x);
        Rect2 apron(Vector2(start.x,start.z),Vector2());
        for(float side:{-1.f,1.f}){
            const Vector3 offset=across*(side*(radius+shoulder));
            for(Vector3 point:{start-normal*shoulder+offset,lip+offset})
                apron.expand_to(Vector2(point.x,point.z));
        }
        // Exclusions retain the reservations first, then one per segment.
        // Narrow-phase tests include adjacent street sections and junctions.
        struct Lane {Vector3 a,axis;float inverse,radius2;};
        std::vector<Lane> nearby;
        std::vector<int> supports;
        const int base=excluded.size()-works.size();
        for(int i=0;i<excluded.size();++i){
            if(!apron.intersects(Rect2(excluded[i]),true))continue;
            if(i<base)return {};
            const Dictionary piece=works[i-base];
            if(int64_t(piece.get("material",0))!=4){supports.push_back(i-base);continue;}
            const Vector3 begin=piece["start"],end=piece["finish"];
            const Vector3 v(end.x-begin.x,0,end.z-begin.z);
            const float r=float(piece.get("half_width",0))+float(piece.get("shoulder",0))+.1f;
            nearby.push_back({begin,v,1.f/std::max(.0001f,v.length_squared()),r*r});
        }
        // A road can have a wider earth bed as well as a paved course.
        // Match their actual endpoints. Its support is the only earthwork
        // we may reshape. Broad curve bounds include unrelated neighbours,
        // so protect their own extents (including the grading margin).
        std::vector<Rect2> keep;
        for(int id:supports){
            const Dictionary piece=works[id];
            const Vector3 u=piece["start"],v=piece["finish"];
            if(int64_t(piece.get("material",0))==1&&float(piece.get("shoulder",0))>0&&
               std::any_of(nearby.begin(),nearby.end(),[&](const Lane &lane){
                   return lane.a==u&&lane.axis==Vector3(v.x-u.x,0,v.z-u.z);
               }))continue;
            Rect2 area(Vector2(u.x,u.z),Vector2());area.expand_to(Vector2(v.x,v.z));
            keep.push_back(area.grow(float(piece.get("half_width",0))+float(piece.get("shoulder",0))+2.f));
        }
        PackedVector3Array points;
        for(int z=int(std::floor(apron.position.y));z<=apron.get_end().y;++z){
            for(int x=int(std::floor(apron.position.x));x<=apron.get_end().x;++x){
                const Vector3 p(x,0,z),offset=p-start;
                const float along=offset.dot(normal);
                const float side=std::max(0.f,std::abs(offset.dot(across))-radius);
                const float cap=std::max(0.f,-along);
                if(along>span||side*side+cap*cap>=shoulder*shoulder)continue;
                for(const auto &zone:keep)if(zone.has_point(Vector2(x,z)))return {};
                for(const auto &lane:nearby){
                    Vector3 delta=p-lane.a;delta.y=0;
                    delta-=lane.axis*std::clamp(delta.dot(lane.axis)*lane.inverse,0.f,1.f);
                    if(delta.length_squared()<=lane.radius2)return {};
                }
                points.push_back(p);
            }
        }
        if(points.is_empty())return {};
        const auto heights=survey(core,points,true);
        if(heights.size()!=points.size())return {};
        for(int i=0;i<heights.size();++i){
            const float cut=heights[i]-lip.y;
            if(!std::isfinite(cut)||cut>2.875f||cut< -2.f)return {};
        }
        Dictionary s;
        s["start"]=start;s["finish"]=lip;s["half_width"]=radius;s["shoulder"]=shoulder;
        s["depth"]=4.;s["clearance"]=4.;s["material"]=1;s["rectangular"]=true;
        s["level_caps"]=true;s["blend_shoulder"]=true;s["stop_at_road"]=true;
        s["bounds"]=AABB(Vector3(apron.position.x,lip.y-5,apron.position.y),
                         Vector3(apron.size.x,10,apron.size.y));
        return s;
    }
    // Sample road verges first, then independent interior points. This
    // stream never consumes town, exploration or vegetation RNG state.
    Dictionary plan_covered_region(const Ref<RefCounted> &core,const Ref<Resource> &asset,
            const Array &reserved,const Array &works,const PackedFloat32Array &profile,int64_t seed) const {
        Dictionary bad;bad["ok"]=false;bad["reason"]="Invalid covered region";
        if(seed<0||seed>2147483647||works.size()>16384||reserved.size()>4096||profile.size()<14||
           !std::isfinite(profile[8])||std::abs(profile[8])>96)return bad;
        // The street buffer starts at this recipe's approach exit.
        const double setback=profile[8]+19.;
        Array excluded=reserved.duplicate();
        struct Verge { Vector3 point; int segment; };
        std::vector<Verge> verge;
        for(int i=0;i<works.size();++i){
            if(works[i].get_type()!=Variant::DICTIONARY)return bad;
            const Dictionary s=works[i];
            if(s.get("start",Variant()).get_type()!=Variant::VECTOR3||s.get("finish",Variant()).get_type()!=Variant::VECTOR3)return bad;
            const Vector3 a=s["start"],b=s["finish"];
            const double width=double(s.get("half_width",0))+double(s.get("shoulder",0));
            if(!a.is_finite()||!b.is_finite()||!std::isfinite(width)||width<0)return bad;
            Rect2 area(Vector2(a.x,a.z),Vector2());area.expand_to(Vector2(b.x,b.z));
            area=area.grow(width+3);
            if(s.get("bounds",Variant()).get_type()==Variant::AABB){
                const AABB box=s["bounds"];
                area=area.merge(Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z)));
            }
            excluded.push_back(area);
            if(int64_t(s.get("material",0))!=4||a.distance_squared_to(b)<4)continue;
            const Vector3 station=(a+b)*.5;
            const int axis=std::abs(a.x-b.x)>=std::abs(a.z-b.z)?0:1;
            for(int turn:{axis,axis+2}){
                const Vector3 forward=turn==0?Vector3(0,0,1):turn==1?Vector3(-1,0,0):turn==2?Vector3(0,0,-1):Vector3(1,0,0);
                Vector3 c=(station-forward*(setback+width)).round();c.y=turn;verge.push_back({c,i});
            }
        }
        uint32_t state=uint32_t(seed)^0x93d1be7bu;
        auto next=[&](){state=state*1664525u+1013904223u;return state;};
        PackedVector3Array points;
        const size_t count=std::min<size_t>(128,verge.size());
        for(size_t n=0;n<count;++n){
            std::swap(verge[n],verge[n+next()%(verge.size()-n)]);
            points.push_back(verge[n].point);
        }
        while(points.size()<256){
            int x=144+(next()>>8)%1712;
            int z=144+(next()>>8)%1712;
            points.push_back(Vector3(x,next()>>30,z));
        }
        Dictionary plan=plan_covered_site(core,asset,points,excluded,profile);
        if(!bool(plan.get("ok",false)))return plan;
        const Rect2 footprint=plan["reservation"];
        const Vector3i origin=plan["origin"];
        const AABB region(Vector3(footprint.position.x,origin.y-12,footprint.position.y),
                          Vector3(footprint.size.x,24,footprint.size.y));
        Array segments=plan["segments"];
        for(int i=0;i<segments.size();++i){
            Dictionary s=segments[i];if(!s.has("bounds"))s["bounds"]=region;
        }
        plan["bounds"]=region;
        const size_t selected=int64_t(plan["attempts"])-1;
        plan["roadside"]=selected<count;
        if(selected<count&&profile[13]>0){
            const Dictionary lip=verge_landing(core,segments[1],works,excluded,verge[selected].segment);
            if(!lip.is_empty()){
                segments.push_back(lip);
                plan["verge_bounds"]=lip["bounds"];
            }
        }
        return plan;
    }
    // Local longitudinal strips: start Z, end Z, height, half-width,
    // clearance, phase (bed or excavation), transition shoulder. Inspect
    // the complete apron and full access width before returning any edits.
    Dictionary plan_covered_site(const Ref<RefCounted> &core,const Ref<Resource> &asset,
            const PackedVector3Array &candidates,const Array &reserved,const PackedFloat32Array &profile) const {
        Dictionary result;result["ok"]=false;result["reason"]="Invalid covered site";
        if(asset.is_null()||!asset->is_class("NativeBlockPrefab")||!asset->has_method("terrain_cover_sample_count")||
           candidates.is_empty()||candidates.size()>256||
           reserved.size()>20480||profile.size()<14||profile.size()>7*64||profile.size()%7)return result;
        // A surface site has only a bed and approach. Excavations always
        // require roof ownership. A roof must never lose its clearance cuts.
        const int64_t caps=asset->call("terrain_cover_sample_count",0);
        if(caps<0||(caps==0)!=(profile.size()==14)||
           (caps==0&&int64_t(asset->call("terrain_surface_sample_count",0))<=0))return result;
        std::vector<Rect2> excluded;
        for(int i=0;i<reserved.size();++i){
            if(reserved[i].get_type()!=Variant::RECT2)return result;
            Rect2 r=reserved[i];if(!r.position.is_finite()||!r.size.is_finite()||r.size.x<0||r.size.y<0)return result;
            excluded.push_back(r);
        }
        for(int i=0;i<profile.size();i+=7){
            for(int k=0;k<7;++k)if(!std::isfinite(profile[i+k])||std::abs(profile[i+k])>96)return result;
            // Only the first, level soil pad has a wide packet. Road access
            // and excavations retain their existing footprint and protocol.
            if(i==0&&profile[3]>16&&(profile[6]<=0||profile[2]!=0||profile[4]>16||
               std::floor(profile[3])!=profile[3]||std::floor(profile[0])!=profile[0]||
               std::floor(profile[1])!=profile[1]||profile[1]-profile[0]>128))return result;
            if(profile[i+1]<=profile[i]||profile[i+3]<=0||profile[i+3]>(i==0?48:16)||profile[i+4]<=0||
               profile[i+5]!=(i<14?0:1)||profile[i+6]<0||profile[i+6]>8||(i>=14&&profile[i+6]!=0))return result;
        }
        PackedVector3Array local;
        for(int j:{0,7}){
            // First strip contains the occupied site and apron. The
            // approach is surveyed every half metre, including both ends.
            const float step=j?.5f:1.f;
            for(float x=-profile[j+3];x<=profile[j+3];x+=step)
                for(float z=profile[j];z<=profile[j+1];z+=step)local.push_back(Vector3(x,0,z));
        }
        if(local.is_empty()||local.size()>8192)return result;
        const AABB box=asset->call("get_bounds");
        if(box.position.x< -profile[3]||box.get_end().x>profile[3]||box.position.z<profile[0]||box.get_end().z>profile[1])return result;
        result["reason"]="No surveyed site meets clearance and grading budgets";
        for(int n=0;n<candidates.size();++n){
            const Vector3 candidate=candidates[n];
            if(!candidate.is_finite()||candidate.floor()!=candidate||candidate.y<0||candidate.y>3)return result;
            if(candidate.x<100||candidate.x>1900||candidate.z<100||candidate.z>1900)continue;
            const int turns=int(candidate.y);
            Vector3 p(candidate.x,0,candidate.z);
            auto transform=[&](Vector3 q){for(int k=0;k<turns;++k)q=Vector3(1-q.z,q.y,q.x);return q+p;};
            if(profile[3]>16){
                // Command 28 bounds both endpoints before applying the
                // shoulder. Ignore a border candidate instead of publishing
                // an edit which would fail later in the terrain worker.
                const float margin=profile[3]+profile[6]+5;
                const auto inside=[&](Vector3 q){return q.x>=margin&&q.z>=margin&&q.x<=2000-margin&&q.z<=2000-margin;};
                if(!inside(transform(Vector3(0,0,profile[0])))||!inside(transform(Vector3(0,0,profile[1]))))continue;
            }
            Rect2 footprint(Vector2(p.x,p.z),Vector2());
            PackedVector3Array points;points.resize(local.size());
            for(int i=0;i<local.size();++i){
                Vector3 v=transform(local[i]);points.set(i,v);footprint.expand_to(Vector2(v.x,v.z));
            }
            footprint=footprint.grow(std::max(profile[6],profile[13])+1);
            if(std::any_of(excluded.begin(),excluded.end(),[&](const Rect2 &area){return area.intersects(footprint,true);}))continue;
            const auto samples=survey(core,points,true);
            if(samples.size()!=points.size())return result;
            double lo=256,hi=0;
            for(int i=0;i<samples.size();++i){
                if(!std::isfinite(samples[i]))return result;
                lo=std::min(lo,double(samples[i]));hi=std::max(hi,double(samples[i]));
            }
            const double bottom=std::ceil(hi-2.875),top=std::floor(lo+2);
            if(lo<=32||bottom>top||hi>235)continue;
            p.y=std::clamp(std::round((lo+hi)*.5),bottom,top);
            const Vector3i origin(p);
            const Dictionary mask=asset->call("terrain_surface_clearance",origin,turns,0,true);
            if(!bool(mask.get("ok",false)))return result;
            Array edits;
            for(int i=0;i<profile.size();i+=7){
                const bool cut=i>=14;Dictionary s;
                s["start"]=transform(Vector3(0,profile[i+2],profile[i]));
                s["finish"]=transform(Vector3(0,profile[i+2],profile[i+1]));
                s["half_width"]=profile[i+3];s["depth"]=cut?1.:4.;s["clearance"]=profile[i+4];
                s["shoulder"]=profile[i+6];s["rectangular"]=true;s["level_caps"]=true;s["material"]=1;
                // Only surface supports meet the surrounding hillside. The
                // crypt, stairs and walk clearance must retain exact edges.
                if(!cut&&profile[i+6]>0)s["blend_shoulder"]=true;
                s["cut_only"]=cut;s["phase"]=cut?"excavation":"";
                edits.push_back(s);
            }
            edits.append_array(Array(mask["segments"]));
            result["ok"]=true;result.erase("reason");result["origin"]=origin;result["rotation"]=turns;
            result["reservation"]=footprint;result["segments"]=edits;result["survey_count"]=samples.size();
            result["max_fill"]=std::max(0.,p.y-lo);result["max_cut"]=std::max(0.,hi-p.y+.125);
            result["attempts"]=n+1;return result;
        }
        return result;
    }
    Dictionary sample_ground(Object *terrain,const PackedVector3Array &points) const {
        Dictionary out;out["ok"]=false;
        if(!terrain||points.is_empty()||points.size()>32||!bool(terrain->get("world_ready"))||!bool(terrain->get("diagnostics_pause_streaming"))||bool(terrain->get("pending_edit"))||bool(terrain->get("stopping")))return out;
        Object *backend=terrain->get("backend");if(!backend)return out;
        Ref<RefCounted> core=backend->get("native");if(core.is_null()||!core->is_class("TerrainCore"))return out;
        const int64_t revision=terrain->get("density_revision"),epoch=backend->get("build_epoch");
        PackedVector3Array surfaces,normals;
        for(int i=0;i<points.size();++i){
            if(!points[i].is_finite())return out;
            Vector3 top=points[i],bottom=points[i];top.y=std::min(249.,double(top.y)+8);bottom.y=std::max(1.,double(bottom.y)-8);
            PackedByteArray packet;packet.resize(36);packet.encode_u32(0,24);endpoints(packet,top,bottom);packet.encode_u32(28,64);packet.encode_u32(32,epoch);
            const PackedByteArray reply=core->call("execute",packet);
            if(reply.size()!=52||reply.decode_u32(0)!=0x32505254||reply.decode_u32(4)!=24||reply.decode_u32(8)!=0||reply.decode_u32(12)!=revision||reply.decode_u32(20)>64)return out;
            if(reply.decode_u32(16)==1){out["ok"]=true;out["supported"]=false;return out;}
            if(reply.decode_u32(16)!=0)return out;
            Vector3 point,normal;for(int axis=0;axis<3;++axis){point[axis]=reply.decode_float(28+axis*4);normal[axis]=reply.decode_float(40+axis*4);}
            if(!point.is_finite()||!normal.is_finite())return out;surfaces.push_back(point);normals.push_back(normal);
        }
        out["ok"]=true;out["supported"]=true;out["points"]=surfaces;out["normals"]=normals;return out;
    }
    Array ordered(const Array &segments) const {
        if(segments.size()>16384)return {};
        Array phases[4];
        for(int i=0;i<segments.size();++i){
            if(segments[i].get_type()!=Variant::DICTIONARY)return {};
            const Dictionary s=segments[i];const String phase=s.get("phase",String());
            if(phase!=""&&phase!="excavation"&&phase!="surface_clearance")return {};
            if(bool(s.get("arched",false))&&(phase!="excavation"||!bool(s.get("cut_only",false))||bool(s.get("rectangular",false))||bool(s.get("level_caps",false))||double(s.get("shoulder",0))!=0||s.has("coefficients")))return {};
            if(phase=="surface_clearance"&&(!bool(s.get("cut_only",false))||!bool(s.get("rectangular",false))))return {};
            if(!s.has("material"))return {};
            phases[phase=="excavation"?2:phase=="surface_clearance"?3:int64_t(s["material"])==4?1:0].push_back(s);
        }
        Array out;for(const auto &phase:phases)out.append_array(phase);return out;
    }
    PackedFloat64Array curve_prefix(const Dictionary &s) const {
        const PackedFloat64Array coefficients=s.get("coefficients",PackedFloat64Array());
        int64_t index=s.get("curve_index",-1);
        if(coefficients.size()%4||coefficients.size()>256||index<0||index>=coefficients.size()/4)return coefficients;
        const Vector3 a=s.get("start",Vector3()),b=s.get("finish",Vector3());
        // GDScript promotes vector components to doubles before subtraction,
        // then narrows into Vector2. Preserve that boundary for exact packets.
        const double span=Vector2(double(b.x)-double(a.x),double(b.z)-double(a.z)).length();
        if(span<1)return coefficients;
        const int following=int(std::ceil(std::sqrt(2.)*(double(s.get("half_width",0))+double(s.get("shoulder",0))+6.)/span))+2;
        return coefficients.slice(0,std::min(int64_t(coefficients.size()),(index+following)*4));
    }
    Array compile(const Array &segments,const Array &deposits) const {
        if((segments.is_empty()&&deposits.is_empty())||segments.size()+deposits.size()>16384)return {};
        const Array sorted=ordered(segments);if(sorted.size()!=segments.size())return {};
        Array out;int64_t total=0;
        for(int i=0;i<sorted.size();++i){
            const Dictionary s=sorted[i];
            for(const char *name:{"start","finish","half_width","depth","clearance","material","shoulder"})if(!s.has(name))return {};
            if(s["start"].get_type()!=Variant::VECTOR3||s["finish"].get_type()!=Variant::VECTOR3)return {};
            PackedByteArray p;const bool curved=s.has("coefficients");
            const int profile=(bool(s.get("rectangular",false))?1:0)|(bool(s.get("level_caps",false))?2:0)|(bool(s.get("cut_only",false))?4:0)|(bool(s.get("arched",false))?8:0);
            const bool stop=bool(s.get("stop_at_road",false));
            if(stop&&!bool(s.get("blend_shoulder",false)))return {};
            if(bool(s.get("blend_shoulder",false))){
                const Vector3 a=s["start"],b=s["finish"];
                if(curved||profile!=3||a.y!=b.y||int64_t(s["material"])!=1||
                   !(double(s["shoulder"])>0&&double(s["shoulder"])<=8&&double(s["clearance"])>0))return {};
                // A separate tagged form leaves the old flat, curved and
                // vaulted profile encodings unchanged. "BANK" in little endian.
                p.resize(56);p.encode_u32(48,profile|(stop?16:0));p.encode_u32(52,0x4b4e4142);
            }else if(curved){
                const PackedFloat64Array coefficients=curve_prefix(s);const int64_t index=s.get("curve_index",-1);
                if(coefficients.size()<4||coefficients.size()>256||coefficients.size()%4||index<0||index>=coefficients.size()/4)return {};
                p.resize(56+coefficients.size()*4);p.encode_u32(48,coefficients.size()/4);p.encode_u32(52,index);
                for(int k=0;k<coefficients.size();++k)p.encode_float(56+k*4,coefficients[k]);
            }else{p.resize(profile?52:double(s["shoulder"])!=0?48:44);if(profile)p.encode_u32(48,profile);}
            p.encode_u32(0,28);endpoints(p,s["start"],s["finish"]);
            p.encode_float(28,s["half_width"]);p.encode_float(32,s["depth"]);p.encode_float(36,s["clearance"]);p.encode_u32(40,s["material"]);
            if(p.size()>=48)p.encode_float(44,s["shoulder"]);
            total+=p.size();if(total>4*1024*1024)return {};out.push_back(p);
        }
        for(int i=0;i<deposits.size();++i){
            if(deposits[i].get_type()!=Variant::DICTIONARY)return {};const Dictionary d=deposits[i];
            for(const char *name:{"position","start","finish","material"})if(!d.has(name))return {};
            if(d["position"].get_type()!=Variant::VECTOR3||d["start"].get_type()!=Variant::VECTOR3||d["finish"].get_type()!=Variant::VECTOR3)return {};
            PackedByteArray p;p.resize(44);p.encode_u32(0,41);endpoints(p,Vector3(d["position"])+Vector3(0,.25,0),(Vector3(d["start"])+Vector3(d["finish"]))*.5f);
            p.encode_float(28,1.6);p.encode_u32(32,4);p.encode_u32(36,1);p.encode_u32(40,d["material"]);
            total+=p.size();if(total>4*1024*1024)return {};out.push_back(p);
        }
        return out;
    }
};
void register_place_grounds();
void register_generation_earthworks(){GDREGISTER_CLASS(NativeGenerationEarthworks);register_place_grounds();}
}
