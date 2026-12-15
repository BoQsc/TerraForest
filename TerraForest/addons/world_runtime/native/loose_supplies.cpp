// SPDX-License-Identifier: 0BSD
#include "entity_store.hpp"
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/node3d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <algorithm>
#include <set>
#include <vector>

using namespace godot;
namespace terraforest {
// A surface is eligible once, even if it is paged out at first load. The
// outstanding keys, never player inventory, are part of the town loot ledger.
class NativeLooseSupplies : public RefCounted {
    GDCLASS(NativeLooseSupplies,RefCounted)
    struct Surface {const char *name;float top,side,front;};
    static constexpr Surface surfaces[]={
        {"packs/homestead_01/counter/v1",.9f,.46f,.19f},
        {"packs/homestead_06/writing_desk/v1",.8025f,.45f,.13f},
        {"furniture/table/v1",.8f,.59f,.24f},
        {"packs/homestead_07/coffee_table/v1",.4325f,.35f,.09f}
    };
    static constexpr int TYPES=4, PER_TYPE=256, SLICE=8;
    static constexpr uint32_t MAGIC=0x31504654; // TFP1
    using Key=std::pair<int,int64_t>;
    std::set<Key> pending;
    bool started=false;
    Key resume{-1,0};
    static uint64_t mix(uint64_t x){
        x=(x^(x>>30))*0xbf58476d1ce4e5b9ULL;
        x=(x^(x>>27))*0x94d049bb133111ebULL;
        return x^(x>>31);
    }
    static int choose(int group,uint64_t hash){
        static const int reading[]={214,216,214,215,216};
        static const int mixed[]={229,218,214,217,229,216,219,215};
        if(group==0)return 229;
        if(group==1)return reading[hash%5];
        return mixed[hash%8];
    }
    static bool decode(const PackedByteArray &bytes,std::set<Key> &out){
        if(bytes.is_empty())return true;
        if(bytes.size()<8||bytes.decode_u32(0)!=MAGIC)return false;
        uint32_t count=bytes.decode_u32(4);
        if(count>TYPES*PER_TYPE||bytes.size()!=8+9*count)return false;
        int sizes[TYPES]={};
        for(uint32_t n=0;n<count;++n){
            int group=bytes[8+n*9];int64_t id=bytes.decode_u64(9+n*9);
            Key key{group,id};
            if(group>=TYPES||id<=0||++sizes[group]>PER_TYPE||(!out.empty()&&key<=*out.rbegin()))return false;
            out.insert(key);
        }
        return true;
    }
    static Node3D *collection(Node3D *structures,int type){
        Object *node=structures->call("model",surfaces[type].name);
        return Object::cast_to<Node3D>(node);
    }
    static bool near_town(const Vector3 &point,const PackedVector3Array &towns){
        for(const auto &town:towns){
            const auto v=town-point;
            if(v.x*v.x+v.z*v.z<224*224)return true;
        }
        return false;
    }
    static bool clear(const Array &stores,const Vector3 &point){
        for(int i=0;i<stores.size();++i){
            Ref<NativeEntityStore> store=stores[i];
            if(store.is_null())return false;
            Dictionary query=store->query_sphere(point,.46,1,128);
            if(!bool(query["complete"])||!PackedInt64Array(query["ids"]).is_empty())return false;
        }
        return true;
    }
protected:
    static void _bind_methods(){
        ClassDB::bind_method(D_METHOD("advance","structures","pickups","seed","towns"),&NativeLooseSupplies::advance);
        ClassDB::bind_method(D_METHOD("capture_snapshot"),&NativeLooseSupplies::capture_snapshot);
        ClassDB::bind_method(D_METHOD("validate_snapshot","bytes"),&NativeLooseSupplies::validate_snapshot);
        ClassDB::bind_method(D_METHOD("restore_snapshot","bytes"),&NativeLooseSupplies::restore_snapshot);
        ClassDB::bind_method(D_METHOD("complete"),&NativeLooseSupplies::complete);
    }
public:
    bool complete()const{return started&&pending.empty();}
    PackedByteArray capture_snapshot()const{
        PackedByteArray bytes;if(!started)return bytes;
        bytes.resize(8+9*pending.size());bytes.encode_u32(0,MAGIC);bytes.encode_u32(4,pending.size());
        int offset=8;
        for(auto [group,id]:pending){bytes.set(offset,group);bytes.encode_u64(offset+1,id);offset+=9;}
        return bytes;
    }
    bool validate_snapshot(const PackedByteArray &bytes)const{std::set<Key> out;return decode(bytes,out);}
    bool restore_snapshot(const PackedByteArray &bytes){
        std::set<Key> out;if(!decode(bytes,out))return false;
        pending.swap(out);started=!bytes.is_empty();resume={-1,0};return true;
    }
    Dictionary advance(Node3D *structures,Node3D *pickups,int64_t seed,const PackedVector3Array &towns){
        Dictionary result;result["ok"]=false;
        if(!structures||!pickups||towns.is_empty()||towns.size()>256)return result;
        const Dictionary stores=pickups->get("stores"),meshes=pickups->get("meshes");
        if(stores.is_empty()||meshes.is_empty())return result;
        Node3D *owners[TYPES]={};
        for(int i=0;i<TYPES;++i)owners[i]=collection(structures,i);
        bool changed=!started;
        if(!started){
            for(int i=0;i<TYPES;++i)if(owners[i]){
                PackedInt64Array ids=owners[i]->call("get_ids",true);
                ids.sort();
                for(int n=0;n<std::min<int64_t>(ids.size(),PER_TYPE);++n)pending.insert({i,ids[n]});
            }
            started=true;
        }
        // Visit a bounded number even if only distant pages are still pending.
        std::vector<Key> slice;
        auto at=pending.upper_bound(resume);
        for(int n=0;n<SLICE&&n<int(pending.size());++n){
            if(at==pending.end())at=pending.begin();
            slice.push_back(*at++);
        }
        if(!slice.empty())resume=slice.back();
        struct Candidate {Key key;int item;float bottom;int offset;};
        std::vector<Candidate> candidates;
        TypedArray<Transform3D> poses;
        for(auto key:slice){
            auto [type,id]=key;
            auto *owner=owners[type];if(!owner)continue;
            PackedFloat32Array row=owner->call("get_instance",id);
            if(row.size()!=12){
                if(!bool(owner->call("is_instance_paged_out",id))){pending.erase(key);changed=true;}
                continue;
            }
            Basis axes;for(int a=0;a<3;++a)for(int b=0;b<3;++b)axes[a][b]=row[4*a+b];
            const Transform3D table=owner->get_global_transform()*Transform3D(axes,Vector3(row[3],row[7],row[11]));
            const uint64_t hash=mix(uint64_t(seed)^mix(id)^(uint64_t(type+1)<<48));
            if(!near_town(table.origin,towns)||!table.basis.get_column(1).is_equal_approx(Vector3(0,1,0))||
                    (type==3&&hash%3==0)){
                pending.erase(key);changed=true;continue;
            }
            const auto &s=surfaces[type];
            int item=choose(type,hash);
            const Ref<Mesh> mesh=meshes.get(item==229?0:item,Variant());
            if(mesh.is_null())return result;
            const float bottom=item==229?-.17f:mesh->get_aabb().position.y;
            candidates.push_back({key,item,bottom,int(poses.size())});
            const float x=hash&256?s.side:-s.side,z=hash&512?s.front:-s.front;
            for(Vector3 point:{Vector3(x,s.top,z),Vector3(-x,s.top,z),Vector3(0,s.top,-z),Vector3(x,s.top,-z),Vector3(-x,s.top,-z)})
                poses.push_back(Transform3D(Basis(),table.xform(point)));
        }
        int placed=0;
        if(!poses.is_empty()){
            // World drops have no rotation. Probe in world axes, above the
            // supporting face, against both block cells and furnishing proxies.
            PackedByteArray mask=structures->call("overlap_mask",poses,AABB(Vector3(-.18f,.002f,-.18f),Vector3(.36f,.36f,.36f)));
            if(mask.size()==poses.size()){
                const Array batches=stores.values();
                for(const auto &c:candidates){
                    for(int i=c.offset;i<c.offset+5;++i){
                        if(mask[i])continue;
                        const Vector3 point=pickups->to_local(Transform3D(poses[i]).origin+Vector3(0,.001f-c.bottom,0));
                        if(!clear(batches,point))continue;
                        if(int64_t(pickups->call("spawn",c.item,point))>0)++placed;
                        break;
                    }
                    pending.erase(c.key);changed=true;
                }
            }
        }
        result["ok"]=true;result["placed"]=placed;result["changed"]=changed;
        result["remaining"]=int(pending.size());return result;
    }
};
void register_loose_supplies(){GDREGISTER_CLASS(NativeLooseSupplies);}
}
