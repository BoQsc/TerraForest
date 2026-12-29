// SPDX-License-Identifier: 0BSD
#pragma once
#include "scatter.hpp"
#include "ground_cell_ids.hpp"
#include <map>
namespace terraforest {
// Resident interaction proxies, not physics bodies. Queries use semantic clump bounds.
class NativeGroundCoverPicker : public RefCounted {
    GDCLASS(NativeGroundCoverPicker,RefCounted)
    struct Item {int64_t id;int species;Transform3D inverse;bool large;};
    std::map<int,std::vector<Item>> cells;
    int owner_limit=121;
    static bool valid_cell(Vector2i key){return key.x>=0&&key.y>=0&&key.x<63&&key.y<63;}
protected:
    static void _bind_methods(){
        ClassDB::bind_method(D_METHOD("configure_owner_limit","limit"),&NativeGroundCoverPicker::configure_owner_limit);
        ClassDB::bind_method(D_METHOD("replace_cell","cell","species"),&NativeGroundCoverPicker::replace_cell);
        ClassDB::bind_method(D_METHOD("remove_cell","cell"),&NativeGroundCoverPicker::remove_cell);
        ClassDB::bind_method(D_METHOD("remove_roots","cell","ids"),&NativeGroundCoverPicker::remove_roots);
        ClassDB::bind_method(D_METHOD("pick","from","to"),&NativeGroundCoverPicker::pick);
        ClassDB::bind_method(D_METHOD("pick_filtered","from","to","species_mask"),&NativeGroundCoverPicker::pick_filtered);
    }
public:
    bool configure_owner_limit(int limit){if(!cells.empty()||limit<1||limit>3969)return false;owner_limit=limit;return true;}
    bool remove_roots(Vector2i key,const PackedInt64Array &ids){
        if(!valid_cell(key)||ids.size()>1280)return false;
        if(ids.is_empty())return true;
        auto found=cells.find(key.y*63+key.x);if(found==cells.end())return ids.is_empty();
        std::unordered_set<int64_t> removed(ids.ptr(),ids.ptr()+ids.size());
        auto &items=found->second;
        items.erase(std::remove_if(items.begin(),items.end(),[&](const Item &item){return removed.count(item.id)>0;}),items.end());return true;
    }
    bool replace_cell(Vector2i key,const Array &species){
        if(!valid_cell(key)||species.size()!=9)return false;
        int owner=key.y*63+key.x;
        if(!cells.count(owner)&&cells.size()>=size_t(owner_limit))return false;
        // Keep the packed buffers alive for one atomic replacement. Validate
        // all nine row lengths before allocating any interaction records.
        struct Row {
            PackedInt64Array ids;
            PackedFloat32Array poses;
            int count;
        };
        std::array<Row,9> rows;
        const Variant ids_key("ids"), poses_key("transforms");
        int count=0;
        for(int s=0;s<9;++s){
            if(species[s].get_type()!=Variant::DICTIONARY)return false;
            const Dictionary row=species[s];
            const Variant ids=row.get(ids_key,Variant()), poses=row.get(poses_key,Variant());
            if(ids.get_type()!=Variant::PACKED_INT64_ARRAY||poses.get_type()!=Variant::PACKED_FLOAT32_ARRAY)return false;
            auto &input=rows[s];
            input.ids=PackedInt64Array(ids);
            input.poses=PackedFloat32Array(poses);
            const auto size=input.ids.size();
            if(size>1280-count||input.poses.size()!=size*12)return false;
            input.count=int(size);
            count+=input.count;
        }
        GroundCellIds seen(owner);
        std::vector<Item> staged;
        staged.reserve(count);
        for(int s=0;s<9;++s){
            const auto &input=rows[s];
            if(!input.count)continue;
            const auto *ids=input.ids.ptr();
            const auto *values=input.poses.ptr();
            for(int i=0;i<input.count;++i){
                if(!seen.insert(ids[i]))return false;
                const float *p=values+i*12;
                Transform3D t;for(int r=0;r<3;++r){for(int c=0;c<3;++c)t.basis[r][c]=p[r*4+c];t.origin[r]=p[r*4+3];}
                if(!t.is_finite()||std::abs(t.basis.determinant())<.001||t.origin.x<key.x*32||t.origin.x>=(key.x+1)*32||t.origin.z<key.y*32||t.origin.z>=(key.y+1)*32)return false;
                // Row norm bounds guarantee the proxy never extends beyond the 8m query padding, even for shear.
                for(int r=0;r<3;++r)if(t.basis[r].length_squared()>(s==0?576.f:(s==8?40.f:48.f)))return false;
                staged.push_back({ids[i],s,t.affine_inverse(),s==0&&t.basis.get_column(0).length_squared()>=36.f});
            }
        }
        cells[owner]=std::move(staged);return true;
    }
    void remove_cell(Vector2i key){if(valid_cell(key))cells.erase(key.y*63+key.x);}
    Dictionary pick(Vector3 from,Vector3 to) const{
        return pick_filtered(from,to,511);
    }
    Dictionary pick_filtered(Vector3 from,Vector3 to,int64_t species_mask) const{
        Dictionary out;out["hit"]=false;out["tested"]=0;out["cells"]=0;
        if(species_mask<0||species_mask>511||!from.is_finite()||!to.is_finite()||from.distance_squared_to(to)>64.01||from==to||std::abs(from.x)>100000||std::abs(from.z)>100000)return out;
        int x0=std::max(0,int(std::floor((std::min(from.x,to.x)-8)/32))),x1=std::min(62,int(std::floor((std::max(from.x,to.x)+8)/32)));
        int z0=std::max(0,int(std::floor((std::min(from.z,to.z)-8)/32))),z1=std::min(62,int(std::floor((std::max(from.z,to.z)+8)/32)));
        double closest=2;int64_t selected=0;int selected_species=0,selected_owner=0,tested=0,visited=0;bool large=false;
        for(int z=z0;z<=z1;++z)for(int x=x0;x<=x1;++x){
            ++visited;auto found=cells.find(z*63+x);if(found==cells.end())continue;
            for(const auto &item:found->second){
                if(!(species_mask&(int64_t(1)<<item.species)))continue;
                ++tested;Vector3 start=item.inverse.xform(from),end=item.inverse.xform(to),direction=end-start;
                Vector3 low(-.4,item.species==0?-.2:0,-.4),high(.4,item.species==0?.2:(item.species==8?1.1:.75),.4);
                if(item.large){low=Vector3(-.32,-.18,-.27);high=Vector3(.32,.18,.27);}
                double enter=0,leave=1;bool hit=true;
                for(int axis=0;axis<3;++axis){
                    if(std::abs(direction[axis])<1e-9){if(start[axis]<low[axis]||start[axis]>high[axis]){hit=false;break;}}
                    else{double a=(low[axis]-start[axis])/direction[axis],b=(high[axis]-start[axis])/direction[axis];if(a>b)std::swap(a,b);enter=std::max(enter,a);leave=std::min(leave,b);if(enter>leave){hit=false;break;}}
                }
                if(hit&&(enter<closest||(enter==closest&&item.id<selected))){closest=enter;selected=item.id;selected_species=item.species;selected_owner=z*63+x;large=item.large;}
            }
        }
        out["tested"]=tested;out["cells"]=visited;
        if(selected){out["hit"]=true;out["id"]=selected;out["cell"]=Vector2i(selected_owner%63,selected_owner/63);out["species"]=selected_species;out["large"]=large;out["fraction"]=closest;out["position"]=from+(to-from)*closest;}
        return out;
    }
};
}
