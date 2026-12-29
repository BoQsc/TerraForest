// SPDX-License-Identifier: 0BSD
#pragma once
#include "scatter.hpp"
#include <algorithm>
#include <array>
#include <cstring>
#include <godot_cpp/variant/utility_functions.hpp>
namespace terraforest {
class NativeGroundCover : public RefCounted {
    GDCLASS(NativeGroundCover,RefCounted)
    static uint32_t hash(uint32_t v){v^=v>>16;v*=0x7feb352du;v^=v>>15;v*=0x846ca68bu;return v^(v>>16);}
    // The generator assigns each layer 64 consecutive IDs. A single word
    // verifies any permutation or subset, including reverse delivery.
    // Other callers may mix layers, so a shared bit alone cannot reject an ID.
    static bool valid_reply(const int64_t *keys,int count) {
        uint64_t occupied=0;
        for(int i=0;i<count;++i) {
            if(keys[i]<1||keys[i]>63*63*1024)return false;
            const uint64_t bit=uint64_t(1)<<(keys[i]&63);
            if(occupied&bit) {
                std::array<int64_t,64> sorted;
                std::copy_n(keys,count,sorted.begin());
                auto end=sorted.begin()+count;
                std::sort(sorted.begin(),end);
                return sorted[0]>=1&&sorted[count-1]<=63*63*1024&&
                       std::adjacent_find(sorted.begin(),end)==end;
            }
            occupied|=bit;
        }
        return true;
    }
protected:
    static void _bind_methods(){
        ClassDB::bind_method(D_METHOD("wanted","center"),&NativeGroundCover::wanted);
        ClassDB::bind_method(D_METHOD("wanted_view","eye","forward","fov","aspect","preload"),&NativeGroundCover::wanted_view,DEFVAL(false));
        ClassDB::bind_method(D_METHOD("candidates","cell","seed","layer","shelter","irregular"),&NativeGroundCover::candidates,DEFVAL(0),DEFVAL(PackedVector3Array()),DEFVAL(false));
        ClassDB::bind_method(D_METHOD("place","ids","points","normals"),&NativeGroundCover::place);
        ClassDB::bind_method(D_METHOD("pack","ids","transforms","excluded","shelter"),&NativeGroundCover::pack,DEFVAL(PackedVector3Array()));
        ClassDB::bind_method(D_METHOD("pack_masked","ids","transforms","removed","structures","water","roads","shelter"),&NativeGroundCover::pack_masked);
        ClassDB::bind_method(D_METHOD("filter_packed","row","mask","road_probes"),&NativeGroundCover::filter_packed);
        ClassDB::bind_method(D_METHOD("boulder_rows","row","large"),&NativeGroundCover::boulder_rows,DEFVAL(true));
        ClassDB::bind_method(D_METHOD("boulder_candidates","owner","seed"),&NativeGroundCover::boulder_candidates);
        ClassDB::bind_method(D_METHOD("pack_boulders","ids","transforms","excluded","shelters"),&NativeGroundCover::pack_boulders);
        ClassDB::bind_method(D_METHOD("boulder_road_probes","transforms"),&NativeGroundCover::boulder_road_probes);
        ClassDB::bind_method(D_METHOD("boulder_exclusion_mask","removed","structures","water","roads"),&NativeGroundCover::boulder_exclusion_mask);
    }
public:
    TypedArray<Transform3D> boulder_road_probes(const TypedArray<Transform3D> &poses) const {
        TypedArray<Transform3D> probes;if(poses.size()>64)return probes;
        // Use the engine-native trig once for exact legacy rounding at the axes.
        // Cache the eight offsets; no per-object trig or script callbacks.
        static const auto offsets=[] {std::array<Vector3,8> out;for(int i=0;i<8;++i)out[i]=Vector3(UtilityFunctions::cos(i*6.283185307179586/8),0,UtilityFunctions::sin(i*6.283185307179586/8))*4.0;return out;}();
        probes.resize(poses.size()*9);
        for(int i=0;i<poses.size();++i){
            Transform3D pose=poses[i];if(!pose.is_finite())return {};
            probes[i*9]=Transform3D(Basis(),pose.origin);
            for(int side=0;side<8;++side)probes[i*9+side+1]=Transform3D(Basis(),pose.origin+offsets[side]);
        }
        return probes;
    }
    PackedByteArray boulder_exclusion_mask(const PackedByteArray &removed,const PackedByteArray &structures,const PackedByteArray &water,const PackedByteArray &roads) const {
        const auto count=removed.size();
        if(count>64||(!structures.is_empty()&&structures.size()!=count)||(!water.is_empty()&&water.size()!=count)||(!roads.is_empty()&&roads.size()!=count*9))return {};
        PackedByteArray mask=removed;auto *out=mask.ptrw();
        for(int64_t i=0;i<count;++i){
            if((!structures.is_empty()&&structures[i])||(!water.is_empty()&&water[i]))out[i]=1;
            if(!roads.is_empty())for(int p=0;p<9;++p)if(roads[i*9+p]){out[i]=1;break;}
        }
        return mask;
    }
    Dictionary boulder_candidates(Vector2i owner,int64_t seed) const {
        PackedInt64Array ids;PackedVector3Array points;
        if(owner.x>=0&&owner.y>=0&&owner.x<32&&owner.y<32) {
            for(int row=0;row<2;++row)for(int column=0;column<2;++column) {
                Dictionary source=candidates(owner*2+Vector2i(column,row),seed);
                PackedInt64Array source_ids=source["ids"];PackedVector3Array source_points=source["points"];
                for(int index=0;index<source_ids.size();++index) {
                    const auto identity=source_ids[index];
                    if(hash(uint32_t(identity))%10||hash(uint32_t(identity)^0xb017de5u)%24)continue;
                    ids.append(identity);points.append(source_points[index]);
                }
            }
        }
        Dictionary result;result["ids"]=ids;result["points"]=points;return result;
    }
    Dictionary pack_boulders(const PackedInt64Array &ids,const TypedArray<Transform3D> &transforms,const PackedByteArray &excluded,const Array &shelters) const {
        if(ids.size()>64||ids.size()!=transforms.size()||ids.size()!=excluded.size()||shelters.size()!=4)return {};
        for(int index=0;index<4;++index)if(shelters[index].get_type()!=Variant::PACKED_VECTOR3_ARRAY||PackedVector3Array(shelters[index]).size()>144)return {};
        PackedInt64Array selected,owner_ids[4];PackedFloat32Array values,owner_values[4];std::unordered_set<int64_t> seen;
        for(int index=0;index<ids.size();++index) {
            if(ids[index]<1||ids[index]>63*63*64||!seen.insert(ids[index]).second)return {};
            const int cell=int((ids[index]-1)/64),owner=(cell%63)%2+2*((cell/63)%2);
            PackedInt64Array single;single.append(ids[index]);TypedArray<Transform3D> pose;pose.append(transforms[index]);
            PackedByteArray mask;mask.append(excluded[index]);
            Array packed=pack(single,pose,mask,shelters[owner]);
            if(packed.size()!=9)return {};
            Dictionary row=boulder_rows(packed[0]);
            selected.append_array(row["ids"]);values.append_array(row["transforms"]);
            owner_ids[owner].append_array(row["ids"]);owner_values[owner].append_array(row["transforms"]);
        }
        Array owners;for(int index=0;index<4;++index){Dictionary row;row["ids"]=owner_ids[index];row["transforms"]=owner_values[index];owners.append(row);}
        Dictionary result;result["ids"]=selected;result["transforms"]=values;result["owners"]=owners;return result;
    }
    TypedArray<Vector2i> wanted(Vector2i center) const {
        TypedArray<Vector2i> out;
        if(center.x<-4||center.y<-4||center.x>66||center.y>66)return out;
        struct Cell{Vector2i p;int d;};std::vector<Cell> cells;
        for(int z=std::max(0,center.y-4);z<=std::min(62,center.y+4);++z)
            for(int x=std::max(0,center.x-4);x<=std::min(62,center.x+4);++x)
                cells.push_back({Vector2i(x,z),(x-center.x)*(x-center.x)+(z-center.y)*(z-center.y)});
        std::sort(cells.begin(),cells.end(),[](const Cell&a,const Cell&b){return a.d!=b.d?a.d<b.d:(a.p.y!=b.p.y?a.p.y<b.p.y:a.p.x<b.p.x);});
        for(const auto &c:cells)out.append(c.p);return out;
    }
    Dictionary wanted_view(Vector3 eye,Vector3 forward,double fov,double aspect,bool preload=false) const {
        Dictionary result;TypedArray<Vector2i> cells;result["range"]=124.0;result["cells"]=cells;
        if(!eye.is_finite()||!forward.is_finite()||!std::isfinite(fov)||!std::isfinite(aspect)||fov<1||fov>=179||aspect<=0||aspect>4||eye.x<-128||eye.z<-128||eye.x>2144||eye.z>2144)return result;
        Vector2i center(int(std::floor(eye.x/32)),int(std::floor(eye.z/32)));
        double zoom=std::clamp(std::tan(75.0*3.141592653589793/360.0)/std::tan(fov*3.141592653589793/360.0),1.0,2.0);
        Vector2 direction(forward.x,forward.z);
        if(zoom<=1.05||direction.length_squared()<0.04){
            if(!preload){result["cells"]=wanted(center);return result;}
            // Cover the entire visible disk plus travel lead, not a square whose
            // near edge can fall inside the 124m visible distance. Existing IDs
            // and density are unchanged; this only schedules off-screen owners.
            struct Cell{Vector2i p;double d;};std::vector<Cell> pending;
            for(int z=std::max(0,center.y-6);z<=std::min(62,center.y+6);++z)
                for(int x=std::max(0,center.x-6);x<=std::min(62,center.x+6);++x){
                    double dx=std::max({double(x*32-eye.x),0.0,double(eye.x-(x+1)*32)});
                    double dz=std::max({double(z*32-eye.z),0.0,double(eye.z-(z+1)*32)});
                    if(dx*dx+dz*dz>160.0*160.0)continue;
                    double cx=x*32+16-eye.x,cz=z*32+16-eye.z;
                    pending.push_back({Vector2i(x,z),x==center.x&&z==center.y?-1.0:cx*cx+cz*cz});
                }
            std::sort(pending.begin(),pending.end(),[](const Cell&a,const Cell&b){return a.d!=b.d?a.d<b.d:(a.p.y!=b.p.y?a.p.y<b.p.y:a.p.x<b.p.x);});
            for(const auto &c:pending)cells.append(c.p);
            result["cells"]=cells;return result;
        }
        direction=direction.normalized();
        const double reach=124.0*zoom;
        // Expanded horizontal cone covers cell corners and small yaw changes.
        const double tangent=std::tan(std::atan(std::tan(fov*3.141592653589793/360.0)*aspect)+0.10);
        struct Candidate{Vector2i p;double distance;};std::vector<Candidate> candidates;
        int radius=int(std::ceil((reach+48)/32));
        for(int z=std::max(0,center.y-radius);z<=std::min(62,center.y+radius);++z)
            for(int x=std::max(0,center.x-radius);x<=std::min(62,center.x+radius);++x){
                Vector2 delta(x*32+16-eye.x,z*32+16-eye.z);
                double distance=delta.length(),along=delta.dot(direction),side=std::abs(delta.x*direction.y-delta.y*direction.x);
                if(distance>reach+24)continue;
                if(distance>72&&(along<0||side>along*tangent+32))continue;
                candidates.push_back({Vector2i(x,z),distance});
            }
        std::sort(candidates.begin(),candidates.end(),[](const Candidate&a,const Candidate&b){return a.distance!=b.distance?a.distance<b.distance:(a.p.y!=b.p.y?a.p.y<b.p.y:a.p.x<b.p.x);});
        double visible=reach;
        if(candidates.size()>81)visible=std::min(visible,std::max(124.0,candidates[81].distance-24.0));
        for(size_t i=0;i<std::min(size_t(81),candidates.size());++i)cells.append(candidates[i].p);
        result["cells"]=cells;result["range"]=visible;return result;
    }
    Dictionary candidates(Vector2i cell,int64_t seed,int layer=0,const PackedVector3Array &shelter=PackedVector3Array(),bool irregular=false) const {
        PackedVector3Array points;PackedInt64Array ids;
        if(cell.x>=0&&cell.y>=0&&cell.x<63&&cell.y<63&&seed>=0&&seed<=0x7fffffff&&layer>=0&&layer<16&&shelter.size()<=144){
            // Validate/copy the bounded anchor set once per batch, not per plant.
            Vector3 anchors[144];int anchor_count=0;
            for(int a=0;a<shelter.size();++a) {
                const Vector3 tree=shelter[a];
                if(tree.is_finite())anchors[anchor_count++]=tree;
            }
            for(int i=0;i<64;++i){
                int64_t id=layer==0?1+(cell.y*63+cell.x)*64+i:1+63*63*64+(cell.y*63+cell.x)*960+(layer-1)*64+i;uint32_t h=hash(uint32_t(id)^uint32_t(seed));
                float x=cell.x*32+(i%8+.15f+.7f*(h&65535)/65535.f)*4;
                float z=cell.y*32+(i/8+.15f+.7f*(h>>16)/65535.f)*4;
                if(layer>0){x=cell.x*32+(i%8)*4+(layer%4)+.15f+.7f*(h&65535)/65535.f;z=cell.y*32+(i/8)*4+(layer/4)+.15f+.7f*(h>>16)/65535.f;}
                if(layer>0) {
                    // Redistribute existing detail identities, never add candidates.
                    // Variable-strength pockets avoid a uniformly spaced lawn.
                    const float bx=cell.x*32+(i%8)*4,bz=cell.y*32+(i/8)*4;
                    if(irregular){
                        // Full subcell jitter removes the previous layer-aligned 1m
                        // lattice. Stable IDs, owner bounds and base stones are unchanged.
                        const uint32_t random=hash(h^0x51e2a9bdu);
                        x=cell.x*32+.04f+31.92f*(random&65535)/65535.f;
                        z=cell.y*32+.04f+31.92f*(random>>16)/65535.f;
                    }

                    const uint32_t pocket=hash(uint32_t((cell.y*8+i/8)*504+cell.x*8+i%8)^uint32_t(seed));
                    float ax=bx+1.0f+2.0f*(pocket&65535)/65535.f;
                    float az=bz+1.0f+2.0f*(pocket>>16)/65535.f;
                    const int64_t base_id=1+(cell.y*63+cell.x)*64+i;
                    // Existing stone positions are untouched; nearby plants gather around them.
                    if(hash(uint32_t(base_id))%10==0) {
                        const auto rock=hash(uint32_t(base_id)^uint32_t(seed));
                        ax=bx+(.15f+.7f*(rock&65535)/65535.f)*4;
                        az=bz+(.15f+.7f*(rock>>16)/65535.f)*4;
                    }
                    const float field=.5f+.25f*std::sin(bx*.083f+bz*.047f)+.25f*std::sin(bz*.139f-bx*.063f);
                    const float strength=irregular?.10f+.56f*field:.12f+.48f*float(pocket%997)/996.f;
                    if(irregular){
                        // Continuous world-space displacement creates natural pockets;
                        // taper only at ownership boundaries to retain local picking.
                        float edge=std::clamp(std::min({x-cell.x*32,z-cell.y*32,(cell.x+1)*32-x,(cell.y+1)*32-z})/3.f,0.f,1.f);
                        const float dx=1.2f*std::sin(z*.23f+x*.061f),dz=1.2f*std::sin(x*.19f-z*.073f);
                        x+=dx*edge;z+=dz*edge;
                    }else{x+=(ax-x)*strength;z+=(az-z)*strength;}
                    // Potential tree anchors use the same persisted grove recipe, not
                    // currently resident trees: visit order/harvesting cannot shuffle plants.
                    float nearest=25.f;Vector3 anchor;
                    for(int a=0;a<anchor_count;++a) {
                        const Vector3 &tree=anchors[a];
                        float dx=x-tree.x,dz=z-tree.z,d=dx*dx+dz*dz;
                        if(d<nearest){nearest=d;anchor=tree;}
                    }
                    if(nearest>1.f&&nearest<25.f) {
                        float distance=std::sqrt(nearest),pull=.22f*(1.f-distance/5.f);
                        float edge=std::clamp(std::min({x-cell.x*32,z-cell.y*32,(cell.x+1)*32-x,(cell.y+1)*32-z})/2.f,0.f,1.f);
                        x+=(anchor.x-x)*pull*edge;z+=(anchor.z-z)*pull*edge;
                    }
                }
                if(x<2||z<2||x>=1998||z>=1998)continue;
                ids.append(id);points.append(Vector3(x,0,z));
            }
        }
        Dictionary out;out["ids"]=ids;out["points"]=points;return out;
    }
    Dictionary place(const PackedInt64Array &ids,const PackedVector3Array &points,const PackedVector3Array &normals) const {
        Dictionary out;out["ok"]=false;
        // One surface reply contains at most one 64-point layer. Validate
        // every ID, including those whose eventual support will be rejected.
        const int64_t count=ids.size();
        if(count>64||points.size()!=count||normals.size()!=count)return out;
        const auto *keys=ids.ptr();
        const auto *positions=points.ptr();
        const auto *support=normals.ptr();
        if(!valid_reply(keys,int(count)))return out;

        // Record only indices and the decisions needed for the transform
        // pass. Allocate both output arrays once, in source order.
        struct Sample { int index; uint32_t hash; bool boulder; };
        std::array<Sample,64> selected;
        int used=0;
        for(int i=0;i<count;++i) {
            const Vector3 &normal=support[i];
            if(!positions[i].is_finite()||!normal.is_finite()||normal.length_squared()<1e-12f)continue;
            const auto up=normal.normalized().y;
            if(up<.82f)continue;
            const uint32_t h=hash(uint32_t(keys[i]));
            const bool boulder=keys[i]<=63*63*64&&h%10==0&&hash(uint32_t(keys[i])^0xb017de5u)%24==0;
            if(boulder&&up<=.96f)continue;
            selected[used++]={i,h,boulder};
        }
        PackedInt64Array accepted;
        TypedArray<Transform3D> transforms;
        if(used&&(accepted.resize(used)!=OK||transforms.resize(used)!=OK))return out;
        auto *output=used?accepted.ptrw():nullptr;
        for(int slot=0;slot<used;++slot) {
            const auto [i,h,boulder]=selected[slot];
            const float scale=.7f+.6f*(h&65535)/65535.f;
            Basis basis(Vector3(0,1,0),float(h>>16)/65535.f*6.283185307f);
            basis=basis.scaled(Vector3(scale,scale,scale));
            // Apply shape variation before support/exclusion validation and packing.
            // Base-layer stones retain their existing shape and position.
            if(keys[i]>63*63*64 || h%10!=0){
                const uint32_t shape=hash(uint32_t(keys[i])^0xa92d33b1u);
                basis=basis.scaled_local(Vector3(.86f+.28f*float(shape&255)/255.f,
                    .90f+.20f*float((shape>>8)&255)/255.f,
                    .88f+.24f*float((shape>>16)&255)/255.f));
            }
            Vector3 origin=positions[i]-Vector3(0,.03f,0);
            // A sparse subset of existing base stone identities becomes a
            // gathering boulder. Saved removals and all other plant IDs survive.
            if(boulder){
                float size=10.f+4.f*float(hash(uint32_t(keys[i])^0x79a3u)&65535)/65535.f;
                basis=basis.scaled_local(Vector3(size,size*(.9f+.2f*float(h&255)/255.f),size*.92f));
                origin.y+=basis.get_column(1).length()*.12f;
            }
            transforms[slot]=Transform3D(basis,origin);
            output[slot]=keys[i];
        }
        out["ok"]=true;out["ids"]=accepted;out["transforms"]=transforms;return out;
    }
private:
    static bool is_large(const float *p) {
        return p[0]*p[0]+p[4]*p[4]+p[8]*p[8]>=36.f;
    }
    // Keep source order and the original float bits. Allocate at most one pair
    // of output buffers, and share the packed arrays if every row survives.
    template<class Accept>
    static Dictionary select_rows(const Dictionary &row,Accept accept) {
        if(row.get("ids",Variant()).get_type()!=Variant::PACKED_INT64_ARRAY ||
           row.get("transforms",Variant()).get_type()!=Variant::PACKED_FLOAT32_ARRAY)return {};
        const PackedInt64Array ids=row["ids"];
        const PackedFloat32Array values=row["transforms"];
        const auto count=ids.size();
        if(values.size()!=count*12)return {};
        const float *input=values.ptr();
        PackedInt64Array selected;PackedFloat32Array packed;
        int64_t written=0;
        for(int64_t i=0;i<count;++i) {
            if(!accept(i,input+i*12))continue;
            if(written!=i) {
                if(selected.is_empty()) {
                    if(selected.resize(count)!=OK || packed.resize(values.size())!=OK)return {};
                    if(written) {
                        std::memcpy(selected.ptrw(),ids.ptr(),written*sizeof(int64_t));
                        std::memcpy(packed.ptrw(),input,written*12*sizeof(float));
                    }
                }
                selected[written]=ids[i];
                std::memcpy(packed.ptrw()+written*12,input+i*12,12*sizeof(float));
            }
            ++written;
        }
        Dictionary result;
        if(written==count) {
            result["ids"]=ids;result["transforms"]=values;
        } else {
            if(selected.is_empty() && written) {
                selected=ids.slice(0,written);packed=values.slice(0,written*12);
            } else if(selected.resize(written)!=OK || packed.resize(written*12)!=OK)return {};
            result["ids"]=selected;result["transforms"]=packed;
        }
        return result;
    }
public:
    Dictionary boulder_rows(const Dictionary &row,bool large=true) const {
        return select_rows(row,[large](int64_t,const float *p){return is_large(p)==large;});
    }
    Dictionary filter_packed(const Dictionary &row,const PackedByteArray &mask,bool road_probes) const {
        // A road footprint has nine probes per large boulder. Small stones
        // remain interleaved but consume no probes. Tall cover uses one each.
        const int stride=road_probes?9:1;
        int64_t cursor=0;
        auto out=select_rows(row,[&](int64_t,const float *p) {
            if(road_probes && !is_large(p))return true;
            cursor+=stride;
            if(cursor>mask.size())return false;
            for(int j=0;j<stride;++j)if(mask[cursor-stride+j])return false;
            return true;
        });
        return cursor==mask.size()?out:Dictionary();
    }
    Array pack_masked(const PackedInt64Array &ids,const TypedArray<Transform3D> &poses,
                      const PackedByteArray &removed,const PackedByteArray &structures,
                      const PackedByteArray &water,const PackedByteArray &roads,
                      const PackedVector3Array &shelter) const {
        const auto count=ids.size();
        if(count>64 || removed.size()!=count)return {};
        PackedByteArray mask=removed;
        for(const auto *layer:{&structures,&water,&roads}) {
            if(layer->is_empty())continue;
            if(layer->size()!=count)return {};
            const auto *flags=layer->ptr();
            for(int64_t i=0;i<count;++i)if(flags[i])mask[i]=1;
        }
        return pack(ids,poses,mask,shelter);
    }
    Array pack(const PackedInt64Array &ids,const TypedArray<Transform3D> &transforms,const PackedByteArray &excluded,const PackedVector3Array &shelter=PackedVector3Array()) const {
        Array out;
        if(shelter.size()>144||ids.size()>64||ids.size()!=transforms.size()||ids.size()!=excluded.size())return out;
        // A terrain reply has at most 64 candidates. Validate even masked
        // identities before publishing any rows. Sort only the scratch copy.
        const int64_t count=ids.size();
        std::array<int64_t,64> sorted;
        if(count>0) {
            std::copy_n(ids.ptr(),count,sorted.begin());
            auto end=sorted.begin()+count;
            std::sort(sorted.begin(),end);
            if(sorted[0]<1 || sorted[count-1]>63*63*1024 || std::adjacent_find(sorted.begin(),end)!=end)return {};
        }

        // Classify once in source order. Each species owns one final pair of
        // packed buffers. No growing transform arrays inside the placement loop.
        struct Sample { int species; int64_t id; float pose[12]; };
        std::array<Sample,64> accepted;
        std::array<int,9> sizes{};
        int used=0;
        for(int64_t i=0;i<count;++i){
            Transform3D t=transforms[i];if(!t.origin.is_finite()||!t.basis.is_finite()||std::abs(t.basis.determinant())<1e-12)return Array();
            if(excluded[i])continue;
            int pick=hash(uint32_t(ids[i]))%10;int species=pick==0?0:(pick<3?1:2);
            if(species==0&&t.basis.get_column(0).length_squared()>=36.f){
                bool overlaps=false;double radius=.34*t.basis.get_column(0).length()+.6;
                for(int j=0;j<shelter.size();++j){Vector3 offset=t.origin-shelter[j];offset.y=0;if(offset.length_squared()<radius*radius){overlaps=true;break;}}
                if(overlaps)continue;
            }
            // Preserve stones/ferns and all identities; enrich a small subset of grass.
            uint32_t accent=hash(uint32_t(ids[i])^0x739ac51du)%1000;
            if(species==2){if(accent<15)species=3+accent/5;else if(accent<40)species=6;else if(accent<70)species=7;}
            if(ids[i]>63*63*64) {
                // Detail layers formerly forced every candidate to grass, overwhelming
                // the sparse base species. Small coherent understory pockets retain
                // the same candidate count, identities and persisted removal masks.
                const float patch=std::sin(t.origin.x*.17f)*std::cos(t.origin.z*.13f);
                species=2;
                if(accent<(patch>.25f?140u:20u))species=1;
                else if(accent>=150&&accent<165&&patch>0.0f)species=6;
                else if(accent>=170&&accent<175)species=7;
                else if(accent>=180&&accent<(patch>.35f?189u:180u))species=3+int(hash(uint32_t(std::floor(t.origin.x/8))*504+uint32_t(std::floor(t.origin.z/8)))%3);
            }
            if(species==2&&accent>=190&&accent<195)species=8;
            Sample &sample=accepted[used++];
            sample.species=species;
            sample.id=ids[i];
            ++sizes[species];
            for(int row=0;row<3;++row) {
                for(int col=0;col<3;++col)sample.pose[4*row+col]=t.basis[row][col];
                sample.pose[4*row+3]=t.origin[row];
            }
        }
        PackedInt64Array keys[9];
        PackedFloat32Array values[9];
        int64_t *next_id[9]{};
        float *next_pose[9]{};
        for(int i=0;i<9;++i) {
            if(!sizes[i])continue;
            if(keys[i].resize(sizes[i])!=OK || values[i].resize(12*sizes[i])!=OK)return {};
            next_id[i]=keys[i].ptrw();
            next_pose[i]=values[i].ptrw();
        }
        for(int i=0;i<used;++i) {
            const Sample &sample=accepted[i];
            const int species=sample.species;
            *next_id[species]++=sample.id;
            std::memcpy(next_pose[species],sample.pose,sizeof(sample.pose));
            next_pose[species]+=12;
        }
        for(int i=0;i<9;++i){Dictionary row;row["ids"]=keys[i];row["transforms"]=values[i];out.append(row);}return out;
    }
};
}
