// SPDX-License-Identifier: 0BSD
// Native generation job. Scene scripts provide owners and poll completion only.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/resource_loader.hpp>
#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/classes/marshalls.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/core/gdextension_interface_loader.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <algorithm>
#include <array>
#include <cmath>
#include <map>
#include <vector>

using namespace godot;
namespace terraforest {
class NativeOutdoorGeneration : public RefCounted {
    GDCLASS(NativeOutdoorGeneration,RefCounted)
    static constexpr int ATTEMPTS=48,TARGET=16,LIMIT=4096;
    static constexpr std::array<int,13> ITEMS={828,827,822,823,824,825,821,826,829,798,799,736,735};
    struct Road {Vector3 a,b; double half_width;};
    struct Model {String key;Ref<Mesh> mesh;AABB bounds;uint64_t owner=0;};
    struct Lot {AABB bounds;Vector3i origin;int rotation;String label;};
    struct Candidate {int model,coast_cell=-1;Transform3D pose;AABB bounds;Vector3 ground,seed_point;bool valid=false,supported=false,published=false;};
    struct Trees {PackedVector3Array points;PackedInt64Array ids;};
    std::vector<Road> roads;
    std::array<std::vector<int>,1024> road_bins;
    std::vector<int> broad_roads;
    struct Placement {int model;int64_t id;Transform3D pose;int lot;};
    std::vector<Placement> placements;
    std::array<int,6> beach_reject{};
    std::vector<Lot> lots;
    std::vector<Model> assets;
    std::vector<uint64_t> collections;
    std::vector<AABB> protected_bounds,support_bounds;
    std::vector<Candidate> candidates_;
    std::vector<int> support_indices;
    std::vector<Vector2i> spans;
    std::map<int,Trees> trees;
    Ref<RefCounted> scatter,harvest,water,fleet,offline_core;
    Ref<RefCounted> exclusion_queries;
    Array exclusion_models;
    TypedArray<Transform3D> exclusion_poses;
    std::vector<int> exclusion_indices;
    uint64_t exclusion_wait_us=0;
    uint64_t game_id=0,terrain_id=0,blocks_id=0;
    int64_t seed=0,tree_seed=0,token=0,epoch=0,density_revision=0,surface_revision=0;
    double tree_density=0;
    double coast_band=140;
    int beach_projection=0;
    int surface_cursor=0;
    int biome=0,lot_index=0,support_cursor=0,skipped=0,requests=0,samples=0;
    enum Phase {IDLE,LOT,SURFACE,SUPPORT,DENSITY,NORMALS,EXCLUSION,INSERT,DONE};
    Phase phase=IDLE;
    bool sent=false,received=false,failed=false,support_only=false,attempted=false,beach=false;
    uint64_t deadline=0,started=0,wait_started=0;
    std::array<uint64_t,6> timing{}; // candidates, surface wait, filters, support, density wait, insertion
    PackedVector3Array points,positions,normals;
    PackedFloat32Array densities;
    Dictionary result;
    static uint64_t now(){return Time::get_singleton()->get_ticks_usec();}
    Object *terrain() const{return ObjectDB::get_instance(terrain_id);}
    static Object *member(Object *owner,const char *name){return owner?static_cast<Object*>(owner->get(name)):nullptr;}
    static bool positive_box(const AABB &box){return box.position.is_finite()&&box.size.is_finite()&&box.size.x>0&&box.size.y>0&&box.size.z>0;}
    void disconnect(){
        if(auto *owner=terrain()){
            const Callable surface=callable_mp(this,&NativeOutdoorGeneration::on_surface),density=callable_mp(this,&NativeOutdoorGeneration::on_density);
            if(owner->has_signal("surface_batch_ready")&&owner->is_connected("surface_batch_ready",surface))owner->disconnect("surface_batch_ready",surface);
            if(owner->is_connected("density_batch_ready",density))owner->disconnect("density_batch_ready",density);
        }
    }
    void fail(const String &reason){disconnect();phase=DONE;result.clear();result["ok"]=false;result["reason"]=reason;}
    bool stable() const {
        auto *owner=terrain();
        return owner&&!bool(owner->get("stopping"))&&int64_t(owner->get("epoch"))==epoch&&int64_t(owner->get("density_revision"))==density_revision;
    }
    bool offline_current() const {
        if(offline_core.is_null())return false;
        auto *owner=terrain();if(!stable()||!bool(owner->get("world_ready"))||!bool(owner->get("diagnostics_pause_streaming"))||bool(owner->get("pending_edit")))return false;
        PackedByteArray p;p.resize(4);p.encode_u32(0,0);const PackedByteArray r=offline_core->call("execute",p);
        return r.size()>=16&&r.decode_u32(0)==0x32505254&&r.decode_u32(8)==0&&r.decode_u32(12)==uint64_t(density_revision);
    }
    bool offline_query(bool surface){
        if(!offline_current())return false;
        if(surface){
            positions.clear();normals.clear();
            for(int offset=0;offset<points.size();offset+=64){
                const int count=std::min<int>(64,points.size()-offset);
                PackedByteArray p;p.resize(8);p.encode_u32(0,17);p.encode_u32(4,count);p.append_array(points.slice(offset,offset+count).to_byte_array());
                const PackedByteArray r=offline_core->call("execute",p);
                if(r.size()!=16+count*24||r.decode_u32(0)!=0x32505254||r.decode_u32(8)!=0||r.decode_u32(12)!=count)return false;
                for(int i=0;i<count;++i){Vector3 point,normal;for(int a=0;a<3;++a){point[a]=r.decode_float(16+i*12+a*4);normal[a]=r.decode_float(16+count*12+i*12+a*4);}positions.push_back(point);normals.push_back(normal);}
            }
        }else{
            densities.clear();
            for(int offset=0;offset<points.size();offset+=512){
                const int count=std::min<int>(512,points.size()-offset);PackedByteArray p;p.resize(12);p.encode_u32(0,31);p.encode_u32(4,density_revision);p.encode_u32(8,count);p.append_array(points.slice(offset,offset+count).to_byte_array());
                const PackedByteArray r=offline_core->call("execute",p);
                if(r.size()!=20+count*4||r.decode_u32(0)!=0x32505254||r.decode_u32(8)!=0||r.decode_u32(12)!=uint64_t(density_revision)||r.decode_u32(16)!=count)return false;
                densities.append_array(r.slice(20).to_float32_array());
            }
        }
        return offline_current();
    }
    static bool road_contact(const Road &road,Vector3 point,double margin){
        const Vector2 delta(road.b.x-road.a.x,road.b.z-road.a.z),offset(point.x-road.a.x,point.z-road.a.z);
        const double t=std::clamp(double(offset.dot(delta))/std::max(.0001,double(delta.length_squared())),0.0,1.0);
        return (offset-delta*real_t(t)).length()<road.half_width+margin;
    }
    bool near_road(Vector3 point,double margin) const {
        const int x=int(std::floor(point.x/64)),z=int(std::floor(point.z/64));
        if(margin>16||x<0||x>=32||z<0||z>=32){for(const auto &road:roads)if(road_contact(road,point,margin))return true;return false;}
        for(int index:road_bins[z*32+x])if(road_contact(roads[index],point,margin))return true;
        for(int index:broad_roads)if(road_contact(roads[index],point,margin))return true;
        return false;
    }
    bool load_roads(const Array &input){
        if(input.size()>16384)return false;
        roads.clear();roads.reserve(input.size());broad_roads.clear();for(auto &bin:road_bins)bin.clear();
        for(int i=0;i<input.size();i++){
            if(input[i].get_type()!=Variant::DICTIONARY)return false;
            const Dictionary row=input[i];const Vector3 missing(INFINITY,INFINITY,INFINITY);
            const Vector3 a=row.get("a",row.get("start",missing)),b=row.get("b",row.get("finish",missing));
            if(!a.is_finite()||!b.is_finite())continue;
            const double width=row.get("width",double(row.get("half_width",4.0))*2.0);
            if(!std::isfinite(width))return false;
            const int index=roads.size();roads.push_back({a,b,width*.5});
            const double radius=std::max(0.0,width*.5+16.0);
            const int x0=int(std::clamp(std::floor((std::min(a.x,b.x)-radius)/64),0.0,31.0)),x1=int(std::clamp(std::floor((std::max(a.x,b.x)+radius)/64),0.0,31.0));
            const int z0=int(std::clamp(std::floor((std::min(a.z,b.z)-radius)/64),0.0,31.0)),z1=int(std::clamp(std::floor((std::max(a.z,b.z)+radius)/64),0.0,31.0));
            // Long/wide corridors stay once in the broad list, bounding duplication.
            if((x1-x0+1)*(z1-z0+1)>256)broad_roads.push_back(index);
            else for(int z=z0;z<=z1;z++)for(int x=x0;x<=x1;x++)road_bins[z*32+x].push_back(index);
        }
        return true;
    }
    bool load_assets(const Dictionary &catalog,const Dictionary &models){
        assets.clear();assets.resize(ITEMS.size());
        for(int i=0;i<int(ITEMS.size());i++){
            if(!catalog.has(ITEMS[i]))return false;
            const Dictionary row=catalog[ITEMS[i]];
            auto &asset=assets[i];asset.key=row.get("key",String());
            asset.mesh=ResourceLoader::get_singleton()->load(String(row.get("directory",String()))+"/models/"+String(row.get("id",String()))+".tres");
            if(asset.mesh.is_null())return false;
            asset.bounds=asset.mesh->get_aabb();const Array parts=asset.mesh->get_meta("collision_boxes",Array());
            if(parts.is_empty()||parts.size()>64)return false;
            for(int j=0;j<parts.size();j++){
                if(parts[j].get_type()!=Variant::AABB||!positive_box(parts[j]))return false;
                asset.bounds=asset.bounds.merge(parts[j]);
            }
            if(!positive_box(asset.bounds))return false;
            Object *owner=models.get(asset.key,Variant());asset.owner=owner?owner->get_instance_id():0;
        }
        return true;
    }
    // Authoring data is compiled once. Stable string keys replace no legacy IDs.
    bool load_named_assets(const Dictionary &catalog,const Dictionary &models){
        if(catalog.is_empty()||catalog.size()>64)return false;
        Array names=catalog.keys();
        for(int i=0;i<names.size();++i)if(names[i].get_type()!=Variant::STRING)return false;
        names.sort();assets.clear();assets.resize(names.size());
        for(int i=0;i<names.size();++i){
            const String key=names[i];if(key.is_empty()||key.length()>96)return false;
            Ref<Mesh> mesh=catalog[key];if(mesh.is_null())return false;
            auto &asset=assets[i];asset.key=key;asset.mesh=mesh;asset.bounds=mesh->get_aabb();
            const Array parts=mesh->get_meta("collision_boxes",Array());
            if(parts.is_empty()||parts.size()>64)return false;
            for(int j=0;j<parts.size();++j){
                if(parts[j].get_type()!=Variant::AABB||!positive_box(parts[j]))return false;
                asset.bounds=asset.bounds.merge(parts[j]);
            }
            if(!positive_box(asset.bounds))return false;
            Object *owner=models.get(key,Variant());asset.owner=owner?owner->get_instance_id():0;
        }
        return true;
    }
    static bool load_lot(const Dictionary &input,Lot &lot){
        Object *asset=input.get("asset",Variant());
        if(!asset||!input.has("origin")||!input.has("rotation"))return false;
        lot.bounds=asset->call("placement_bounds",Vector3i(),0);lot.origin=input["origin"];lot.rotation=input["rotation"];
        lot.label=input.get("label",String("Building"));
        return positive_box(lot.bounds)&&lot.rotation>=0&&lot.rotation<4;
    }
    static Basis yaw_basis(double angle){
        // Use the engine's native constructor (pinned Basis constructor 3 ABI).
        // Independently compiled libm sin/cos can differ by one float ULP, which
        // would change saved placement bytes despite visually identical poses.
        static const auto construct=gdextension_interface::variant_get_ptr_constructor(GDEXTENSION_VARIANT_TYPE_BASIS,3);
        const Vector3 axis(0,1,0);const GDExtensionConstTypePtr arguments[]={&axis,&angle};
        Basis out;construct(&out,arguments);return out;
    }
    void make_candidates(const Lot &lot){
        candidates_.clear();points.clear();beach_projection=0;
        if(beach){
            // Spend the same 64 candidates per tile along the coast, not on
            // inland grid cells. Two-member groups cover 32 m shoreline strata.
            // Corners share their allocation between both adjoining shores.
            Ref<RandomNumberGenerator> rng;rng.instantiate();
            rng->set_seed(uint64_t(seed)^uint64_t(lot.origin.x)*73856093ULL^uint64_t(lot.origin.z)*19349663ULL);
            std::array<int,4> choices={-1,-1,-1,-1};
            const char *roles[]={".deadwood",".weathered_rock",".weathered_rock",".dry_shrub"};
            for(int m=0;m<4;++m)for(int j=0;j<int(assets.size());++j)if(assets[j].key.ends_with(roles[m]))choices[m]=j;
            const Vector3 offsets[]={Vector3(-3,0,-1),Vector3(1,0,-3),Vector3(4,0,1),Vector3(0,0,5)};
            std::vector<int> shores;
            const double lo[]={double(lot.origin.z),2000.0-lot.origin.x-256,2000.0-lot.origin.z-256,double(lot.origin.x)};
            for(int side=0;side<4;++side)if(lo[side]<coast_band-1&&lo[side]+256>26)shores.push_back(side);
            if(shores.empty())return;
            const int rows=4/int(shores.size());
            // Spread early admissions across the tile if its 16-prop cap fills.
            const int strata[]={0,4,2,6,1,5,3,7};
            for(int radial=0;radial<rows;++radial)for(int along:strata)for(int side:shores){
                const double low=std::max(26.0,lo[side]),high=std::min(coast_band-1,lo[side]+256);
                const double depth=low+(radial+rng->randf_range(.35,.65))*(high-low)/rows;
                const double tangent=(side%2?lot.origin.z:lot.origin.x)+(along+rng->randf_range(.3,.7))*32;
                const Vector3 center=side==0?Vector3(tangent,40,depth):side==1?Vector3(2000-depth,40,tangent):side==2?Vector3(tangent,40,2000-depth):Vector3(depth,40,tangent);
                const Basis group=yaw_basis(rng->randf()*6.283185307179586);
                const int first=(along+radial+side)%2?2:0;
                for(int member=first;member<first+2;++member){
                    const Vector3 p=center+group.xform(offsets[member]);
                    if(choices[member]<0||p.x<26||p.z<26||p.x>=1974||p.z>=1974||std::min({double(p.x),double(p.z),2000.0-p.x,2000.0-p.z})>coast_band||near_road(p,3))continue;
                    Candidate c;c.model=choices[member];c.seed_point=p;c.pose=Transform3D(yaw_basis(rng->randf()*6.283185307179586),p);
                    c.coast_cell=side*8+along;
                    candidates_.push_back(c);points.push_back(p);
                    for(Vector3 offset:{Vector3(24,0,0),Vector3(-24,0,0),Vector3(0,0,24),Vector3(0,0,-24)})points.push_back(p+offset);
                }
            }
            return;
        }
        const Basis rotation=yaw_basis(-lot.rotation*3.14159265358979323846*.5);const Vector3 half(.5,0,.5);
        const Transform3D frame(rotation,Vector3(lot.origin)+half-rotation.xform(half));
        Ref<RandomNumberGenerator> random;random.instantiate();
        random->set_seed(uint64_t(seed^(int64_t(lot.origin.x)*73856093)^(int64_t(lot.origin.z)*19349663)));
        for(int i=0;i<ATTEMPTS;i++){
            Vector3 point=lot.bounds.get_center();const int side=i%3;
            const double amount=random->randf_range(.1,.85),distance=random->randf_range(1.2,3.8);
            const Vector3 end=lot.bounds.get_end();
            if(side==0){point.x=double(lot.bounds.position.x)-distance;point.z=double(lot.bounds.position.z)+(double(end.z)-lot.bounds.position.z)*amount;}
            else if(side==1){point.x=double(end.x)+distance;point.z=double(lot.bounds.position.z)+(double(end.z)-lot.bounds.position.z)*amount;}
            else {point.z=double(lot.bounds.position.z)-distance;point.x=double(lot.bounds.position.x)+(double(end.x)-lot.bounds.position.x)*amount;}
            point=frame.xform(point);
            if(point.x<5||point.z<5||point.x>1995||point.z>1995||near_road(point,2))continue;
            Candidate candidate;candidate.model=i%assets.size();candidate.pose=Transform3D(yaw_basis(double(random->randf())*6.28318530717958647692),point);
            candidates_.push_back(candidate);points.push_back(point);
        }
    }
    static PackedVector3Array probes(const AABB &box){
        PackedVector3Array out;
        if(!positive_box(box))return out;
        const double columns_value=std::max(1.0,std::ceil(double(box.size.x)/.35)),rows_value=std::max(1.0,std::ceil(double(box.size.z)/.35));
        if(columns_value>LIMIT||rows_value>LIMIT||(columns_value+1)*(rows_value+1)*2>LIMIT)return out;
        const int columns=int(columns_value),rows=int(rows_value);out.resize((columns+1)*(rows+1)*2);
        const Vector3 end=box.get_end();int at=0;
        for(int x=0;x<=columns;x++)for(int z=0;z<=rows;z++){
            const double ax=double(box.position.x)+.002,bx=double(end.x)-.002,az=double(box.position.z)+.002,bz=double(end.z)-.002;
            const Vector3 point(ax+(bx-ax)*(double(x)/columns),box.position.y,az+(bz-az)*(double(z)/rows));
            out.set(at++,point-Vector3(0,1,0)*real_t(.04));out.set(at++,point+Vector3(0,1,0)*real_t(.04));
        }
        return out;
    }
    bool tree_blocked(const AABB &bounds){
        const auto center=bounds.get_center();const int cell_x=int(std::floor(center.x/64)),cell_z=int(std::floor(center.z/64));
        const Rect2 footprint=Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z)).grow(.8);
        for(int z=std::max(0,cell_z-1);z<=std::min(31,cell_z+1);z++)for(int x=std::max(0,cell_x-1);x<=std::min(31,cell_x+1);x++){
            const int key=z*32+x;
            auto found=trees.find(key);
            if(found==trees.end()){
                const Dictionary data=scatter->call("candidates",Vector2i(x,z),tree_seed,tree_density,true,biome);
                Trees row;row.points=data.get("points",PackedVector3Array());row.ids=data.get("ids",PackedInt64Array());
                if(row.points.size()!=row.ids.size()||row.points.size()>4096){failed=true;return true;}
                found=trees.emplace(key,std::move(row)).first;
            }
            const auto &row=found->second;
            for(int i=0;i<row.points.size();i++){
                const Vector3 root=row.points[i];
                // Contains is read-only; avoid the native boundary for distant roots.
                if(footprint.has_point(Vector2(root.x,root.z))&&!bool(harvest->call("contains",row.ids[i])))return true;
            }
        }
        return false;
    }
    bool project_coast(){
        PackedVector3Array revised;bool changed=false;
        for(int i=0;i<int(candidates_.size());++i){
            auto &c=candidates_[i];const Vector3 ground=positions[i*5],normal=normals[i*5];Vector3 point=c.pose.origin;
            const bool shrub=assets[c.model].key.ends_with(".dry_shrub"),rock=assets[c.model].key.ends_with(".weathered_rock");
            const double target=shrub?41.2:(rock?40.9:40.7);
            Vector3 bracket=ground;bool found=false;
            if(ground.is_finite())for(int n=1;n<=4;++n){
                const Vector3 q=positions[i*5+n];
                if(q.is_finite()&&((ground.y>target&&q.y<target)||(ground.y<target&&q.y>target))){
                    if(!found||std::abs(q.y-target)<std::abs(bracket.y-target)){bracket=q;found=true;}
                }
            }
            if(found){
                const double amount=std::clamp((target-ground.y)/double(bracket.y-ground.y),0.0,1.0);
                Vector3 moved=point+(Vector3(bracket.x,point.y,bracket.z)-point)*real_t(amount);
                const Vector3 displacement=moved-c.seed_point;
                if(displacement.length()>20)moved=c.seed_point+displacement.normalized()*20;
                if(point.distance_to(moved)>.1&&moved.x>=26&&moved.x<1974&&moved.z>=26&&moved.z<1974){point=moved;c.pose.origin=point;changed=true;}
            }
            revised.push_back(point);
            for(Vector3 offset:{Vector3(24,0,0),Vector3(-24,0,0),Vector3(0,0,24),Vector3(0,0,-24)})revised.push_back(point+offset);
        }
        if(changed)points=revised;
        return changed;
    }
    void prepare_candidates(){
        support_bounds.clear();support_indices.clear();support_cursor=0;
        for(int i=0;i<int(candidates_.size());i++){
            auto &entry=candidates_[i];const int sample=beach?i*5:i;const Vector3 point=positions[sample];
            if(!point.is_finite()||normals[sample].y<.96||double(water->call("depth_at",point))>.02){if(beach)++beach_reject[0];continue;}
            const AABB prototype=assets[entry.model].bounds;
            if(beach){
                if(point.y<40.3||point.y>42.0||std::min({double(point.x),double(point.z),2000.0-point.x,2000.0-point.z})>coast_band-1.0){++beach_reject[1];continue;}
                const bool shrub=assets[entry.model].key.ends_with(".dry_shrub");
                if(shrub&&point.y<40.8){++beach_reject[2];continue;}
                bool coastal=false;
                // Ocean horizon water is implicit until local activation. Derive
                // proximity from authoritative terrain, never water residency.
                for(int n=1;n<=4;++n)if(positions[sample+n].is_finite()&&positions[sample+n].y<39.8){coastal=true;break;}
                if(!coastal){++beach_reject[3];continue;}
                const Vector3 up=normals[sample].normalized();
                if(!shrub){
                    Vector3 x=entry.pose.basis.get_column(0);x=(x-up*x.dot(up)).normalized();
                    entry.pose.basis.set_column(0,x);entry.pose.basis.set_column(1,up);entry.pose.basis.set_column(2,x.cross(up));
                }
                const real_t burial=assets[entry.model].key.ends_with(".weathered_rock")?.06f:.025f;
                entry.pose.origin=point-entry.pose.basis.xform(Vector3(0,prototype.position.y+burial,0));
            }else entry.pose.origin=point-Vector3(0,1,0)*prototype.position.y;
            entry.bounds=entry.pose.xform(prototype);entry.ground=point;
            bool blocked=false;for(const auto &box:protected_bounds)if(box.intersects(entry.bounds.grow(.3))){blocked=true;break;}
            if(blocked||near_road(point,std::max(double(entry.bounds.size.x),double(entry.bounds.size.z))*.5+1.2)||tree_blocked(entry.bounds)){if(beach)++beach_reject[4];continue;}
            if(beach)++beach_reject[5];entry.valid=true;support_bounds.push_back(entry.bounds);support_indices.push_back(i);
        }
    }
    bool clear(const AABB &bounds){
        TypedArray<Transform3D> query;query.push_back(Transform3D());
        auto *blocks=ObjectDB::get_instance(blocks_id);if(!blocks)return false;
        if(beach){
            const PackedByteArray mask=exclusion_queries->call("overlap_mask",blocks,exclusion_models,query,bounds);
            if(mask.size()!=1){failed=true;return false;}
            return mask[0]==0;
        }
        PackedByteArray mask=blocks->call("overlap_mask",query,bounds);
        if(mask.size()!=1||mask[0])return false;
        for(auto id:collections){
            auto *owner=ObjectDB::get_instance(id);if(!owner){failed=true;return false;}
            mask=owner->call("overlap_mask",query,bounds);if(mask.size()!=1||mask[0])return false;
        }
        return true;
    }
    void insert(){
        int inserted=0;
        // Reserve capacity for later shores instead of exhausting the world
        // budget in the first tiles of wider-coast recipes.
        const int target=beach?std::min(TARGET,512/int(lots.size())+(lot_index<512%int(lots.size())?1:0)):TARGET;
        std::array<int,32> cell_counts{};
        // Give every supported shoreline stratum a prop before adding a second
        // or third. Multiple radial retries must not crowd out the next stretch.
        for(int round=0;round<(beach?3:1)&&inserted<target;++round)for(auto &entry:candidates_){
            if(inserted>=target||(beach&&placements.size()>=512))break;
            if(beach&&(entry.published||cell_counts[entry.coast_cell]!=round))continue;
            if(!entry.valid){++skipped;continue;}
            if(beach&&!entry.supported){++skipped;continue;}
            if(!clear(entry.bounds.grow(.15))){if(failed)return;++skipped;continue;}
            const Dictionary car=fleet->call("query_near",entry.ground,6,32,128);
            if(!bool(car.get("ok",false))||!bool(car.get("complete",false))||!PackedInt64Array(car.get("ids",PackedInt64Array())).is_empty()){++skipped;continue;}
            if(!entry.supported){++skipped;continue;}
            PackedFloat32Array packed;packed.resize(12);
            for(int row=0;row<3;row++){for(int column=0;column<3;column++)packed.set(row*4+column,entry.pose.basis[row][column]);packed.set(row*4+3,entry.pose.origin[row]);}
            auto *owner=ObjectDB::get_instance(assets[entry.model].owner);if(!owner){fail("Outdoor model owner disappeared");return;}
            const int64_t identity=owner->call("insert_instance",packed,AABB());
            if(identity<=0){fail("Outdoor object publication failed");return;}
            placements.push_back({entry.model,identity,entry.pose,lot_index});++inserted;
            if(beach){++cell_counts[entry.coast_cell];entry.published=true;}
        }
    }
    void begin_wait(Phase next){if(next==SURFACE){surface_cursor=0;positions.clear();normals.clear();}phase=next;sent=false;received=false;failed=false;wait_started=now();deadline=wait_started+10000000;}
    void on_surface(int64_t id,const PackedVector3Array &p,const PackedVector3Array &n,int64_t e,int64_t r){
        if(phase!=SURFACE||id!=token)return;
        received=true;failed=e!=epoch||r!=surface_revision||p.size()!=std::min<int>(64,points.size()-surface_cursor)||n.size()!=p.size();
        if(failed)UtilityFunctions::print("OUTDOOR SURFACE MISMATCH epoch=",e,"/",epoch," revision=",r,"/",surface_revision," count=",p.size()," normal=",n.size()," cursor=",surface_cursor," total=",points.size());
        if(!failed){positions.append_array(p);normals.append_array(n);surface_cursor+=p.size();
            if(surface_cursor<points.size()){received=false;sent=false;deadline=now()+10000000;}}
    }
    void on_density(const Dictionary &data){
        if((phase!=DENSITY&&phase!=NORMALS)||int64_t(data.get("token",-1))!=token)return;
        received=true;densities=data.get("values",PackedFloat32Array());
        failed=String(data.get("status",String()))!="ok"||int64_t(data.get("epoch",-1))!=epoch||int64_t(data.get("revision",-1))!=density_revision||densities.size()!=points.size();
    }
    bool connect_owner(Object *owner,int64_t identity,bool only_support){
        if(phase!=IDLE||!owner||identity<1||!owner->has_signal("density_batch_ready")||(!only_support&&!owner->has_signal("surface_batch_ready")))return false;
        terrain_id=owner->get_instance_id();token=identity;epoch=owner->get("epoch");density_revision=owner->get("density_revision");
        if(!only_support)surface_revision=owner->get("published_revision");
        if(!only_support&&owner->connect("surface_batch_ready",callable_mp(this,&NativeOutdoorGeneration::on_surface))!=OK)return false;
        if(owner->connect("density_batch_ready",callable_mp(this,&NativeOutdoorGeneration::on_density))!=OK){disconnect();return false;}
        started=now();support_only=only_support;return true;
    }
    void finish(){
        disconnect();phase=DONE;if(beach){Array counts;for(auto n:beach_reject)counts.push_back(n);result["coastal_filter_counts"]=counts;result["exclusion_wait_us"]=int64_t(exclusion_wait_us);}result["ok"]=true;result["requests"]=requests;result["samples"]=samples;
        if(support_only){Array mask;for(const auto &entry:candidates_)mask.push_back(entry.supported);result["supported"]=mask;}
        else {
            Array diagnostic;
            for(const auto &entry:placements){
                PackedFloat32Array packed;packed.resize(12);
                for(int row=0;row<3;row++){for(int column=0;column<3;column++)packed.set(row*4+column,entry.pose.basis[row][column]);packed.set(row*4+3,entry.pose.origin[row]);}
                Dictionary row;row["model"]=assets[entry.model].key;row["id"]=entry.id;row["position"]=entry.pose.origin;
                row["transform"]=Marshalls::get_singleton()->raw_to_base64(packed.to_byte_array());row["lot"]=lots[entry.lot].label;diagnostic.push_back(row);
            }
            result["placements"]=diagnostic;result["skipped"]=skipped;result["target_per_lot"]=TARGET;result["density_requests"]=requests;result["density_samples"]=samples;if(!placements.empty()&&terrain())terrain()->set("changed_since_save",true);}
        Dictionary profile;const char *names[]={"candidates_us","surface_wait_us","filter_us","support_pack_us","density_wait_us","insertion_us"};
        for(int i=0;i<6;i++)profile[names[i]]=int64_t(timing[i]);profile["total_us"]=int64_t(now()-started);profile["implementation"]=offline_core.is_valid()?"native-frozen-v2":"native-v1";result["profile"]=profile;
    }
protected:
    static void _bind_methods(){
        ClassDB::bind_method(D_METHOD("start_beach","game","roads","seed","catalog","token"),&NativeOutdoorGeneration::start_beach);
        ClassDB::bind_method(D_METHOD("start_models","game","lots","roads","seed","catalog","token"),&NativeOutdoorGeneration::start_models);
        ClassDB::bind_method(D_METHOD("propose_models","lot","seed","roads","catalog"),&NativeOutdoorGeneration::propose_models);
        ClassDB::bind_method(D_METHOD("start","game","lots","roads","seed","catalog","token"),&NativeOutdoorGeneration::start);
        ClassDB::bind_method(D_METHOD("start_support","terrain","bounds","token"),&NativeOutdoorGeneration::start_support);
        ClassDB::bind_method(D_METHOD("advance"),&NativeOutdoorGeneration::advance);
        ClassDB::bind_method(D_METHOD("get_result"),&NativeOutdoorGeneration::get_result);
        ClassDB::bind_method(D_METHOD("cancel"),&NativeOutdoorGeneration::cancel);
        ClassDB::bind_method(D_METHOD("propose","lot","seed","roads","catalog"),&NativeOutdoorGeneration::propose);
        ClassDB::bind_method(D_METHOD("support_probes","bounds"),&NativeOutdoorGeneration::support_probes);
    }
public:
    ~NativeOutdoorGeneration(){disconnect();}
    Dictionary get_result() const{return result;}
    void cancel(){if(phase!=DONE)fail("Outdoor generation cancelled");}
    PackedVector3Array support_probes(AABB bounds) const{return probes(bounds);}
    Array propose(const Dictionary &input,int64_t world_seed,const Array &input_roads,const Dictionary &catalog){
        Array output;Lot lot;if(phase!=IDLE||!load_lot(input,lot)||!load_roads(input_roads)||!load_assets(catalog,Dictionary()))return output;
        seed=world_seed;make_candidates(lot);
        for(const auto &entry:candidates_){Dictionary row;row["item"]=ITEMS[entry.model];row["model"]=assets[entry.model].key;row["pose"]=entry.pose;row["mesh"]=assets[entry.model].mesh;output.push_back(row);}
        return output;
    }
    Array propose_models(const Dictionary &input,int64_t world_seed,const Array &input_roads,const Dictionary &catalog){
        Array output;Lot lot;if(phase!=IDLE||world_seed<0||world_seed>0x7fffffff||!load_lot(input,lot)||!load_roads(input_roads)||!load_named_assets(catalog,Dictionary()))return output;
        seed=world_seed;make_candidates(lot);
        for(const auto &entry:candidates_){Dictionary row;row["model"]=assets[entry.model].key;row["pose"]=entry.pose;row["mesh"]=assets[entry.model].mesh;output.push_back(row);}
        return output;
    }
    bool start_beach(Object *game,const Array &input_roads,int64_t world_seed,const Dictionary &catalog,int64_t identity){
        if(!start_impl(game,Array(),input_roads,world_seed,catalog,identity,true))return false;
        beach=true;
        // Reuse the host's bounded native archive exclusion cache. Treating an
        // unloaded block region as occupied would leave artificial coastal gaps.
        auto *structure=member(game,"structures");
        exclusion_queries=Ref<RefCounted>(Object::cast_to<RefCounted>(member(structure,"_queries")));
        if(exclusion_queries.is_null()){fail("Coastal generation requires native exact exclusion queries");return false;}
        exclusion_queries->call("configure_archive",structure->get("_exclusion_archive"),structure->get("_storage_checkpoint"));
        for(auto id:collections)exclusion_models.push_back(ObjectDB::get_instance(id));
        if(auto *backend=member(member(game,"terrain"),"backend"))if(int(backend->get("world_generator"))>=37)coast_band=300;
        for(int z=0;z<8;++z)for(int x=0;x<8;++x){
            if(std::min({double(x*256),double(z*256),2000.0-(x+1)*256,2000.0-(z+1)*256})>=coast_band-1)continue;
            Lot l;l.origin=Vector3i(x*256,0,z*256);l.rotation=0;l.bounds=AABB(Vector3(l.origin),Vector3(256,80,256));l.label="Beach";lots.push_back(l);
        }
        return true;
    }
    PackedVector3Array beach_probes(int index) const {
        PackedVector3Array out;const auto &entry=candidates_[index];const auto b=assets[entry.model].bounds;
        for(int x=0;x<3;++x)for(int z=0;z<3;++z){
            const Vector3 local(b.position.x+b.size.x*x*.5,b.position.y,b.position.z+b.size.z*z*.5);
            const Vector3 base=entry.pose.xform(local);
            out.push_back(base-Vector3(0,.15,0));out.push_back(base+Vector3(0,.2,0));
        }
        return out;
    }
    bool start_models(Object *game,const Array &input_lots,const Array &input_roads,int64_t world_seed,const Dictionary &catalog,int64_t identity){return start_impl(game,input_lots,input_roads,world_seed,catalog,identity,true);}
    bool start(Object *game,const Array &input_lots,const Array &input_roads,int64_t world_seed,const Dictionary &catalog,int64_t identity){return start_impl(game,input_lots,input_roads,world_seed,catalog,identity,false);}
    bool start_impl(Object *game,const Array &input_lots,const Array &input_roads,int64_t world_seed,const Dictionary &catalog,int64_t identity,bool named){
        if(phase!=IDLE||attempted||!game||input_lots.size()>256||world_seed<0||world_seed>0x7fffffff||!load_roads(input_roads))return false;
        attempted=true;
        auto *structure=member(game,"structures"),*eco=member(game,"ecosystem"),*lake=member(game,"lakes"),*vehicle=member(game,"world_vehicle"),*quests=member(game,"quests");
        if(!structure||!eco||!lake||!vehicle||!quests)return false;
        Object *blocks=member(structure,"blocks"),*quest_store=member(quests,"store");
        if(!blocks||!quest_store)return false;
        const Dictionary models=structure->call(named?"all_model_collections":"model_collections");
        if(models.size()>(named?320:256)||!(named?load_named_assets(catalog,models):load_assets(catalog,models)))return false;
        for(const auto &asset:assets)if(!asset.owner)return false;
        const Array values=models.values();for(int i=0;i<values.size();i++){Object *owner=values[i];if(!owner)return false;collections.push_back(owner->get_instance_id());}
        scatter=Ref<RefCounted>(Object::cast_to<RefCounted>(static_cast<Object*>(eco->call("_scatter"))));harvest=Ref<RefCounted>(Object::cast_to<RefCounted>(member(eco,"harvest_state")));
        water=Ref<RefCounted>(Object::cast_to<RefCounted>(member(lake,"water")));fleet=Ref<RefCounted>(Object::cast_to<RefCounted>(member(vehicle,"fleet")));
        if(scatter.is_null()||harvest.is_null()||water.is_null()||fleet.is_null())return false;
        auto *backend=member(member(game,"terrain"),"backend");if(!backend)return false;tree_seed=backend->get("world_seed");
        tree_density=eco->get("density");biome=eco->get("biome_profile");seed=world_seed;
        protected_bounds.push_back(AABB(Vector3(game->get("_initial_generation_spawn"))-Vector3(2,0,2),Vector3(4,3,4)));
        const Array locations=quest_store->call("get_locations");if(locations.size()>4096)return false;
        for(int i=0;i<locations.size();i++){const Dictionary row=locations[i];protected_bounds.push_back(row["bounds"]);}
        for(int i=0;i<input_lots.size();i++){if(input_lots[i].get_type()!=Variant::DICTIONARY)return false;Lot lot;if(!load_lot(input_lots[i],lot))return false;lots.push_back(lot);}
        if(!connect_owner(member(game,"terrain"),identity,false))return false;
        if(bool(lake->get("offline_preparation"))&&bool(terrain()->get("diagnostics_pause_streaming"))){
            offline_core=Ref<RefCounted>(Object::cast_to<RefCounted>(member(backend,"native")));
            if(!offline_current()){disconnect();return false;}
        }
        game_id=game->get_instance_id();blocks_id=blocks->get_instance_id();phase=LOT;return true;
    }
    bool start_support(Object *owner,const TypedArray<AABB> &input,int64_t identity){
        if(attempted||input.size()>4096)return false;attempted=true;
        if(!connect_owner(owner,identity,true))return false;
        for(int i=0;i<input.size();i++){support_bounds.push_back(input[i]);support_indices.push_back(i);candidates_.push_back(Candidate());}
        phase=SUPPORT;return true;
    }
    bool advance(){
        const uint64_t began=now();
        // Continue dependent native work immediately; yield only for an actual
        // asynchronous reply or the owner-thread quantum, never once per object.
        for(int step=0;step<512;step++){
            if(advance_one())return true;
            if(phase==EXCLUSION||((phase==SURFACE||phase==DENSITY||phase==NORMALS)&&offline_core.is_null())||now()-began>=8000)return false;
        }
        return false;
    }
    bool advance_one(){
        if(phase==DONE)return true;
        if(phase==IDLE){fail("Outdoor generation not started");return true;}
        if(!stable()){fail("Outdoor terrain survey changed or stopped");return true;}
        if(!support_only){auto *game=ObjectDB::get_instance(game_id);if(!game||bool(game->get("shutdown_requested"))){cancel();return true;}}
        const uint64_t began=now();
        if(phase==LOT){
            if(lot_index==int(lots.size())){finish();return true;}
            if(placements.size()+TARGET>LIMIT){fail("Outdoor generation exceeds its 4096-object authoring budget");return true;}
            make_candidates(lots[lot_index]);timing[0]+=now()-began;
            if(candidates_.empty()){++lot_index;return false;}
            begin_wait(SURFACE);
        }
        if(phase==SURFACE||phase==DENSITY||phase==NORMALS){
            const bool surface=phase==SURFACE;
            if(!sent&&offline_core.is_valid()){sent=received=true;failed=!offline_query(surface);}
            if(!sent)sent=surface?bool(terrain()->call("request_surface_batch",points.slice(surface_cursor,surface_cursor+64),token)):bool(terrain()->call("request_density_scan",points,token,0,true));
            if(!received){if(now()>=deadline){fail("Outdoor terrain survey timed out");return true;}return false;}
            timing[surface?1:4]+=now()-wait_started;
            if(failed||!stable()){fail(UtilityFunctions::str("Outdoor terrain survey unavailable: surface=",surface," cursor=",surface_cursor," points=",points.size()," positions=",positions.size()," densities=",densities.size()," stable=",stable()));return true;}
            const uint64_t work=now();
            if(surface&&beach&&beach_projection<3){
                ++beach_projection;const uint64_t projection=now();const bool moved=project_coast();timing[2]+=now()-projection;
                if(moved){begin_wait(SURFACE);return false;}
            }
            if(surface&&beach){
                // Natural-root normals include an ecological grass-coverage mask.
                // Derive physical normals from six native density probes instead.
                points.clear();
                const Vector3 axes[]={Vector3(.05,0,0),Vector3(-.05,0,0),Vector3(0,.05,0),Vector3(0,-.05,0),Vector3(0,0,.05),Vector3(0,0,-.05)};
                for(int i=0;i<int(candidates_.size());++i)for(auto axis:axes)points.push_back(positions[i*5]+axis);
                begin_wait(NORMALS);return false;
            }
            if(phase==NORMALS){
                for(int i=0;i<int(candidates_.size());++i){
                    const int at=i*6;const Vector3 gradient(densities[at]-densities[at+1],densities[at+2]-densities[at+3],densities[at+4]-densities[at+5]);
                    normals.set(i*5,gradient.is_finite()?gradient.normalized():Vector3());
                }
                prepare_candidates();timing[2]+=now()-work;
                if(failed){fail("Coastal physical support unavailable");return true;}phase=SUPPORT;
            }else if(surface){prepare_candidates();timing[2]+=now()-work;if(failed){fail("Outdoor tree survey unavailable");return true;}phase=SUPPORT;}
            else {
                for(const auto &span:spans){bool valid=true;for(int i=0;i<span.y;i++){const float value=densities[span.x+i];if(!std::isfinite(value)||((value<0)!=(i%2==0))){valid=false;break;}}
                    const int index=support_indices[support_cursor-int(spans.size())+(&span-spans.data())];candidates_[index].supported=valid;
                }
                timing[3]+=now()-work;phase=SUPPORT;
            }
        }
        if(phase==SUPPORT){
            if(support_cursor<int(support_bounds.size())){
                const uint64_t work=now();points.clear();spans.clear();
                while(support_cursor<int(support_bounds.size())){
                    const auto part=beach?beach_probes(support_indices[support_cursor]):probes(support_bounds[support_cursor]);if(part.is_empty()){fail("Outdoor support footprint exceeds sample budget");return true;}
                    if(points.size()+part.size()>LIMIT)break;
                    spans.push_back(Vector2i(points.size(),part.size()));points.append_array(part);++support_cursor;
                }
                ++requests;samples+=points.size();timing[3]+=now()-work;begin_wait(DENSITY);if(offline_core.is_null())sent=bool(terrain()->call("request_density_scan",points,token,0,true));return false;
            }
            if(support_only){finish();return true;}
            phase=INSERT;
            if(beach){
                exclusion_poses.clear();exclusion_indices.clear();
                for(int i=0;i<int(candidates_.size());++i){
                    const auto &entry=candidates_[i];if(!entry.valid||!entry.supported)continue;
                    const AABB box=entry.bounds.grow(.15);
                    exclusion_poses.push_back(Transform3D(Basis(Vector3(box.size.x,0,0),Vector3(0,box.size.y,0),Vector3(0,0,box.size.z)),box.position));exclusion_indices.push_back(i);
                }
                if(!exclusion_indices.empty())begin_wait(EXCLUSION);
            }
        }
        if(phase==EXCLUSION){
            auto *blocks=ObjectDB::get_instance(blocks_id);if(!blocks){fail("Coastal block owner disappeared");return true;}
            const PackedByteArray mask=exclusion_queries->call("overlap_mask",blocks,exclusion_models,exclusion_poses,AABB(Vector3(),Vector3(1,1,1)));
            if(mask.size()!=int(exclusion_indices.size())){
                const Dictionary state=exclusion_queries->call("exclusion_stats");
                if(String(state.get("state",String()))!="pending"||now()>=deadline){fail("Coastal exact structure exclusion unavailable");return true;}
                return false;
            }
            exclusion_wait_us+=now()-wait_started;
            for(int i=0;i<mask.size();++i)if(mask[i])candidates_[exclusion_indices[i]].valid=false;
            phase=INSERT;
        }
        if(phase==INSERT){const uint64_t work=now();insert();timing[5]+=now()-work;if(phase==DONE)return true;if(failed){fail("Outdoor owner disappeared");return true;}++lot_index;phase=LOT;}
        return false;
    }
};
void register_outdoor_generation(){GDREGISTER_CLASS(NativeOutdoorGeneration);}
}
