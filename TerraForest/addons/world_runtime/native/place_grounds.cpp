// SPDX-License-Identifier: 0BSD
// Bounded site-local placement. Never reads the scene or owns renderer RIDs.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/resource.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <algorithm>
#include <array>
#include <cmath>
#include <vector>
#include <cstdint>
#include <godot_cpp/variant/packed_int64_array.hpp>

using namespace godot;
namespace terraforest {
class NativePlaceGrounds : public RefCounted {
    GDCLASS(NativePlaceGrounds,RefCounted)
    static constexpr int limit=2048, budget=512, kinds=9;
    struct Plant {Vector3 root; Basis basis; int radius; uint8_t kind; bool level;};
    struct Hit {int index; Vector3 point;};
    std::vector<Plant> plants;
    std::vector<Hit> hits;
    std::array<std::vector<float>,kinds> beds;
    int next=0,end=0,probes=0;
    bool contacted=false;
protected:
    static void _bind_methods(){
        ClassDB::bind_method(D_METHOD("configure","frame","sheet","pad","walk"),&NativePlaceGrounds::configure,
                             DEFVAL(Vector4()),DEFVAL(Vector4()));
        ClassDB::bind_method(D_METHOD("restart"),&NativePlaceGrounds::restart);
        ClassDB::bind_method(D_METHOD("assemble_approach","inverse","layers","gate"),&NativePlaceGrounds::assemble_approach);
        ClassDB::bind_method(D_METHOD("samples"),&NativePlaceGrounds::samples);
        ClassDB::bind_method(D_METHOD("contact","values"),&NativePlaceGrounds::contact);
        ClassDB::bind_method(D_METHOD("accept","blocked","roads","water"),&NativePlaceGrounds::accept);
        ClassDB::bind_method(D_METHOD("batches"),&NativePlaceGrounds::batches);
    }
public:
    // Test only wild candidates in intersecting cells. Use the same
    // site-local centre line as the material. Leave the scuffed margins
    // and authored player placements alone.
    // The winding trail is expressed in design coordinates with its pad exit
    // at +27. Keep the centre line straight at the gate and taper the apron
    // before joining the winding section. Never touch another storey.
    static bool on_trail(const Vector3 &p,float gate) {
        if(std::abs(p.x)>2.25f||std::abs(p.y)>3.6f||p.z<gate||p.z>49.5f)return false;
        auto smooth=[](float x) {
            const float t=std::clamp(x,0.f,1.f);
            return t*t*(3-2*t);
        };
        const float mix=smooth((p.z-25.f)*.125f);
        const float track=.41f*std::sin(p.z*.68f)*smooth((p.z-gate-1.f)/6.f);
        const float width=1.17f-.22f*mix+.78f*(1.f-smooth((p.z-gate-.8f)/5.2f));
        const float meadow=.79f*std::sin((p.z-34)*.27f)+.13f*std::sin(p.z*.91f);
        return std::abs(p.x-(track+(meadow-track)*mix))<width;
    }
    // Each terrain callback has already produced up to 64 classified rows.
    // Traverse those rows once in source layer order and allocate exactly
    // one pair of final buffers per species. The input dictionaries own
    // their packed arrays throughout this read-only call.
    Dictionary assemble_approach(const Transform3D &inverse,const Array &layers,double entrance)const{
        constexpr int max_layers=16, max_roots=64*max_layers;
        const int64_t count=layers.size();
        if(count<=0||count>max_layers||!inverse.is_finite()||!std::isfinite(entrance)||
           entrance<27.0-128.0||entrance>26.0)return {};
        std::array<Array,max_layers> source;
        for(int i=0;i<count;++i){
            if(layers[i].get_type()!=Variant::ARRAY)return {};
            source[i]=layers[i];
            if(source[i].size()!=kinds)return {};
        }
        // A second nearby site can filter a single already combined row set.
        const int layer_limit=count==1 ? max_roots : 64;
        struct Root {int64_t id; const float *pose;};
        std::array<Root,max_roots> keep;
        int checked=0,removed=0;
        // Reuse the two lookup keys across all 144 dictionaries.
        const Variant ids_key("ids"),poses_key("transforms"),missing;
        Array output;
        if(output.resize(kinds)!=OK)return {};
        std::array<int,max_layers> sizes{};
        for(int k=0;k<kinds;++k){
            int used=0;
            for(int i=0;i<count;++i){
                const Array &layer=source[i];
                const Variant &entry=layer[k];
                if(entry.get_type()!=Variant::DICTIONARY)return {};
                const Dictionary row=entry;
                const Variant keys=row.get(ids_key,missing),values=row.get(poses_key,missing);
                if(keys.get_type()!=Variant::PACKED_INT64_ARRAY||values.get_type()!=Variant::PACKED_FLOAT32_ARRAY)return {};
                const PackedInt64Array ids=keys;
                const PackedFloat32Array poses=values;
                const int64_t n=ids.size();
                if(n>layer_limit-sizes[i]||poses.size()!=12*n)return {};
                if(!n)continue;
                sizes[i]+=int(n);
                if(k!=0)checked+=int(n);
                const auto *id=ids.ptr();
                const auto *data=poses.ptr();
                for(int j=0;j<n;++j){
                    const float *p=data+j*12;
                    const Vector3 root(p[3],p[7],p[11]);
                    if(!root.is_finite())return {};
                    if(k!=0&&on_trail(inverse.xform(root),float(entrance))){
                        ++removed;
                        continue;
                    }
                    keep[used++]={id[j],p};
                }
            }
            PackedInt64Array ids;
            PackedFloat32Array poses;
            if(ids.resize(used)!=OK||poses.resize(used*12)!=OK)return {};
            auto *keys=ids.ptrw();
            auto *data=poses.ptrw();
            for(int i=0;i<used;++i){
                keys[i]=keep[i].id;
                std::copy_n(keep[i].pose,12,data+12*i);
            }
            Dictionary combined;
            combined[ids_key]=ids;
            combined[poses_key]=poses;
            output[k]=combined;
        }
        Dictionary result;
        result["rows"]=output;
        result["counts"]=Vector2i(checked,removed);
        return result;
    }
    void restart(){
        next=end=probes=0;contacted=false;hits.clear();
        for(auto &bed:beds)bed.clear();
    }
    PackedVector3Array configure(const Transform3D &frame,const Ref<Resource> &sheet,
                                 const Vector4 &pad,const Vector4 &walk){
        restart();plants.clear();
        if(sheet.is_null()||!frame.is_finite()||frame.basis.get_column(1)!=Vector3(0,1,0)||
           !frame.basis.is_equal_approx(frame.basis.orthonormalized())||
           int64_t(sheet->get_meta("schema",0))!=1)return {};
        const PackedVector3Array points=sheet->get_meta("positions",PackedVector3Array());
        const int64_t n=points.size();if(n<1||n>limit)return {};
        const PackedInt32Array species=sheet->get_meta("species",PackedInt32Array());
        const PackedFloat32Array sizes=sheet->get_meta("size",PackedFloat32Array());
        const PackedFloat32Array yaw=sheet->get_meta("yaw",PackedFloat32Array());
        const PackedByteArray radius=sheet->get_meta("radius",PackedByteArray());
        if(sizes.size()!=n||species.size()!=n||radius.size()!=n||yaw.size()!=n)return {};
        PackedVector3Array world;world.resize(n);
        Vector3 *out=world.ptrw();
        plants.reserve(n);
        for(int i=0;i<n;++i){
            const auto v=points[i];const float h=sizes[i];
            if(!v.is_finite()||v.y!=0||std::abs(v.x)>64||std::abs(v.z)>64||!std::isfinite(yaw[i])
               ||!(h>=.2f&&h<=4.f)||(radius[i]!=1&&radius[i]!=3)||species[i]<1||species[i]>=kinds){
                plants.clear();return {};
            }
            out[i]=frame.xform(v);
            const Basis basis=Basis(Vector3(0,1,0),yaw[i]).scaled(Vector3(h,h*.91,h));
            // Inside a surveyed bank, the planting height is known. Exclude
            // the interpolated edge where samples can also touch the slope.
            const auto inside=[&](const Vector4 &bank){
                return bank.w>0 && std::abs(v.x)<=bank.z-1 && v.z>=bank.x+1 && v.z<=bank.y-1;
            };
            const bool level=inside(pad)||inside(walk);
            plants.push_back({out[i],basis,level?1:radius[i],uint8_t(species[i]),level});
        }
        return world;
    }
    // Never split a vertical column across requests. The same 512-sample
    // worker limit admits more of the short probes inside a level courtyard.
    PackedVector3Array samples(){
        hits.clear();contacted=false;probes=0;end=next;
        while(end<int(plants.size())){
            const int count=1+2*plants[end].radius;
            if(probes+count>budget)break;
            probes+=count;++end;
        }
        PackedVector3Array points;if(!probes)return points;
        points.resize(probes);Vector3 *p=points.ptrw();
        for(int i=next;i<end;++i){
            const auto &plant=plants[i];
            for(int y=-plant.radius;y<=plant.radius;++y)*p++=plant.root+Vector3(0,y,0);
        }
        return points;
    }
    TypedArray<Transform3D> contact(const PackedFloat32Array &values){
        TypedArray<Transform3D> poses;
        hits.clear();contacted=false;
        if(!probes||values.size()!=probes)return poses;
        const float *data=values.ptr();
        for(int i=0;i<probes;++i)if(!std::isfinite(data[i]))return poses;
        int offset=0;
        for(int i=next;i<end;++i){
            const auto &plant=plants[i];
            const int r=plant.radius,lo=offset,hi=lo+2*r;offset=hi+1;
            if(data[lo]>=0||data[hi]<=0)continue;
            int k=lo;
            while(k+1<hi&&data[k+1]<=0)++k;
            const Vector3 base=plant.root+Vector3(0,k-lo-r,0);
            const float t=-data[k]/(data[k+1]-data[k]);
            const Vector3 point=base.lerp(base+Vector3(0,1,0),t);
            // Never transplant a lawn root onto a newly excavated floor.
            // Ungraded woodland retains the full authored search radius.
            if(!point.is_finite()||std::abs(point.y-plant.root.y)>(plant.level?.15f:r-.18f))continue;
            hits.push_back({i,point});
            poses.push_back(Transform3D(Basis(),point));
        }
        contacted=true;return poses;
    }
    int accept(const PackedByteArray &blocked,const PackedByteArray &roads,const PackedByteArray &water){
        const int n=int(hits.size());
        if(!contacted||blocked.size()!=n||roads.size()!=n||water.size()!=n)return -1;
        for(int i=0;i<n;++i){
            if(blocked[i]||roads[i]||water[i])continue;
            const auto &hit=hits[i];const auto &plant=plants[hit.index];
            auto &bed=beds[plant.kind];
            const Vector3 position=hit.point-Vector3(0,.018,0);
            for(int axis=0;axis<3;++axis){
                const auto row=plant.basis[axis];
                bed.insert(bed.end(),{row.x,row.y,row.z,position[axis]});
            }
        }
        next=end;probes=0;contacted=false;return next;
    }
    Dictionary batches(){
        Dictionary out;
        if(next!=int(plants.size()))return out;
        for(int k=1;k<kinds;++k){
            const auto &data=beds[k];if(data.empty())continue;
            PackedFloat32Array packed;packed.resize(data.size());
            std::copy(data.begin(),data.end(),packed.ptrw());out[k]=packed;
        }
        return out;
    }
};
// The standard woodland meshes render overlapping detail levels. A large
// MultiMesh is culled as one box, including every high-detail fern in the
// opposite courtyard. Only submit representations the shader can display.
// Keep a metre of slack so normal steps require no updates or allocations.
class NativePlaceFoliage : public RefCounted {
    GDCLASS(NativePlaceFoliage,RefCounted)
    static constexpr float margin=1.25f;
    struct Set {
        Ref<MultiMesh> mesh;
        std::vector<int> slots,ids;
        void init(const Ref<MultiMesh> &m,int n){
            mesh=m;slots.assign(n,-1);ids.reserve(n);
            mesh->set_visible_instance_count(0);
        }
        int set(int root,bool visible,const std::vector<Transform3D> &poses){
            int &slot=slots[root];
            if(visible==(slot>=0))return 0;
            if(visible){
                slot=int(ids.size());ids.push_back(root);
                mesh->set_instance_transform(slot,poses[root]);return 1;
            }
            const int last=ids.back();ids.pop_back();
            if(last!=root){
                ids[slot]=last;slots[last]=slot;
                mesh->set_instance_transform(slot,poses[last]);
            }
            slot=-1;return last!=root;
        }
    };
    struct Group {
        float detail,begin,end;
        Set near_set,low_set,proxy_set;
        std::vector<Transform3D> poses;
        std::vector<float> radii;
    };
    std::vector<Group> groups;
    Vector3 previous;
    std::array<Vector3,4> sides{};
    bool directional=false;
    int64_t excluded=0;
    float projection=-1;
    int64_t updates=0,scans=0,writes=0;
protected:
    static void _bind_methods(){
        ClassDB::bind_method(D_METHOD("low_indices","indices","tiers"),&NativePlaceFoliage::low_indices);
        ClassDB::bind_method(D_METHOD("add","matrices","bands","detail","proxy"),&NativePlaceFoliage::add);
        ClassDB::bind_method(D_METHOD("focus","eye","metric"),&NativePlaceFoliage::focus);
        ClassDB::bind_method(D_METHOD("view_focus","camera","metric","projection"),&NativePlaceFoliage::view_focus);
        ClassDB::bind_method(D_METHOD("statistics"),&NativePlaceFoliage::statistics);
    }
public:
    PackedInt32Array low_indices(const PackedInt32Array &indices,const PackedVector2Array &tiers)const{
        const int64_t count=indices.size();
        if(count==0||count>32768||count%3||tiers.size()>32768)return {};
        PackedInt32Array low;low.resize(count);
        int n=0;int32_t *p=low.ptrw();
        const int32_t *ix=indices.ptr();const Vector2 *uv=tiers.ptr();
        for(int i=0;i<count;i+=3){
            for(int j=0;j<3;++j)if(ix[i+j]<0||ix[i+j]>=tiers.size())return {};
            const float tag=uv[ix[i]].x;
            if((tag!=0&&tag!=1)||tag!=uv[ix[i+1]].x||tag!=uv[ix[i+2]].x)return {};
            if(tag==1)for(int j=0;j<3;++j)p[n++]=ix[i+j];
        }
        if(!n||n==count)return {};
        low.resize(n);return low;
    }
    bool add(const PackedFloat32Array &matrices,const Array &bands,double detail,Vector2 proxy){
        const int64_t n=matrices.size()/12;
        if(n<1||n>2048||matrices.size()!=n*12||groups.size()>=2||bands.size()!=3||
           !(detail>0&&detail<proxy.x&&proxy.x<proxy.y&&proxy.y<1))return false;
        std::array<Ref<MultiMesh>,3> m;
        for(int i=0;i<3;++i){
            m[i]=bands[i];
            if(m[i].is_null()||m[i]->get_transform_format()!=MultiMesh::TRANSFORM_3D||m[i]->get_instance_count()!=n)return false;
        }
        if(m[0]==m[1]||m[0]==m[2]||m[1]==m[2])return false;
        Group g{};g.detail=float(detail);g.begin=proxy.x;g.end=proxy.y;g.poses.reserve(n);g.radii.reserve(n);
        for(int i=0;i<n;++i){
            const float *t=matrices.ptr()+12*i;
            Transform3D x(Basis(t[0],t[1],t[2],t[4],t[5],t[6],t[8],t[9],t[10]),Vector3(t[3],t[7],t[11]));
            if(!x.is_finite())return false;
            g.poses.push_back(x);
            // The authored fern and grass fit the 0.8 x 0.75 x 0.8 m bounds.
            // Include filtered coverage, wind and the one-metre update interval.
            g.radii.push_back(margin+1.65f*x.basis.get_column(0).length());
        }
        g.near_set.init(m[0],n);g.low_set.init(m[1],n);g.proxy_set.init(m[2],n);
        groups.push_back(std::move(g));projection=-1;
        return true;
    }
    bool focus(Vector3 eye,double metric){
        return apply(eye,metric,false,{});
    }
    bool view_focus(const Transform3D &camera,double metric,Vector2 focal){
        if(!camera.is_finite()||!focal.is_finite()||focal.x<=0||focal.y<=0)
            return focus(camera.origin,metric);
        const Vector3 x=camera.basis.get_column(0)*focal.x;
        const Vector3 y=camera.basis.get_column(1)*focal.y;
        const Vector3 z=camera.basis.get_column(2);
        // Only a conservative frustum test, never a streamed occluder.
        return apply(camera.origin,metric,true,{(z+x).normalized(),(z-x).normalized(),
                                                 (z+y).normalized(),(z-y).normalized()});
    }
    bool apply(Vector3 eye,double metric,bool use_view,const std::array<Vector3,4> &normals){
        if(!eye.is_finite()||!std::isfinite(metric)||metric<=0)return false;
        if(float(metric)==projection&&eye.distance_squared_to(previous)<1.f&&directional==use_view){
            bool stable=true;
            if(use_view)for(int i=0;i<4;i++)stable&=sides[i].distance_squared_to(normals[i])<.0016f;
            if(stable)return false;
        }
        directional=use_view;sides=normals;excluded=0;
        previous=eye;projection=float(metric);++updates;
        for(auto &g:groups){
            // Use the same thresholds as woodland.gdshader. Within each
            // transition the mesh keeps both tiers and the original dither.
            const float near_end=g.detail*projection+margin;
            const float proxy_begin=std::max(0.f,g.begin*projection-margin);
            const float low_end=g.end*projection+margin;
            for(int i=0;i<int(g.poses.size());++i){
                const Vector3 delta=g.poses[i].origin-eye;
                const float d=delta.length_squared();
                bool visible=true;
                if(directional){
                    // A change of 0.04 in a unit side normal moves the plane
                    // by at most 0.04 * distance at this root. Keep extra slack.
                    const float extent=g.radii[i]+.05f*std::sqrt(d);
                    for(auto normal:sides)if(normal.dot(delta)>extent){visible=false;break;}
                    if(!visible)++excluded;
                }
                const bool high=visible&&d<=near_end*near_end;
                writes+=g.near_set.set(i,high,g.poses);
                writes+=g.low_set.set(i,visible&&!high&&d<=low_end*low_end,g.poses);
                writes+=g.proxy_set.set(i,visible&&d>=proxy_begin*proxy_begin,g.poses);
            }
            scans+=g.poses.size();
            for(auto *set:{&g.near_set,&g.low_set,&g.proxy_set})
                if(set->mesh->get_visible_instance_count()!=int(set->ids.size()))
                    set->mesh->set_visible_instance_count(int(set->ids.size()));
        }
        return true;
    }
    Dictionary statistics()const{
        Dictionary d;d["updates"]=updates;d["checked"]=scans;d["writes"]=writes;
        d["frustum"]=directional;d["outside"]=excluded;
        Array counts;
        for(auto &g:groups){
            PackedInt32Array row;
            row.push_back(g.poses.size());
            for(auto *set:{&g.near_set,&g.low_set,&g.proxy_set})row.push_back(set->ids.size());
            counts.push_back(row);
        }
        d["counts"]=counts;return d;
    }
};
void register_place_grounds(){
    GDREGISTER_CLASS(NativePlaceGrounds);
    GDREGISTER_CLASS(NativePlaceFoliage);
}
}
