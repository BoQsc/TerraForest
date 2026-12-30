#include "block_world.hpp"
#include "block_horizon.hpp"
#include "block_occlusion.hpp"
#include "block_shapes.hpp"
#include "modular_mesher.hpp"
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/collision_shape3d.hpp>
#include <godot_cpp/classes/concave_polygon_shape3d.hpp>
#include <godot_cpp/classes/hashing_context.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/resource_loader.hpp>
#include <godot_cpp/classes/texture2d.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/texture2d_array.hpp>
#include <godot_cpp/classes/shader.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <algorithm>
#include <cmath>
#include <chrono>
#include <cstring>

namespace terraforest {
// The cross-extension commit hook is callable only inside the validated native
// block gate. An admission callback cannot consume staged damage prematurely.
static thread_local Object *active_destruction_commit=nullptr;
static bool destruction_commit_active(Object *transaction){return transaction&&active_destruction_commit==transaction;}
static constexpr int MAX_CHUNKS=2048, LIMIT=1048575;
static bool valid_word(int w) { return valid_block_word(w); }
static PackedByteArray sha(const PackedByteArray &data) {
    Ref<HashingContext> h; h.instantiate(); h->start(HashingContext::HASH_SHA256); h->update(data); return h->finish();
}
void NativeBlockWorld::_bind_methods() {
    ClassDB::bind_method(D_METHOD("configure_collision_only"),&NativeBlockWorld::configure_collision_only);
    ClassDB::bind_method(D_METHOD("is_collision_only"),&NativeBlockWorld::is_collision_only);
    ClassDB::bind_static_method("NativeBlockWorld",D_METHOD("destruction_commit_active","transaction"),&destruction_commit_active);
    ClassDB::bind_method(D_METHOD("set_texture_set","name"),&NativeBlockWorld::set_texture_set);
    ClassDB::bind_method(D_METHOD("set_texture_layers","identity","images"),&NativeBlockWorld::set_texture_layers);
    ClassDB::bind_method(D_METHOD("get_texture_set"),&NativeBlockWorld::get_texture_set);
    ClassDB::bind_method(D_METHOD("preview_mesh","shape","rotation"),&NativeBlockWorld::preview_mesh);
    ClassDB::bind_method(D_METHOD("encode_block","shape","rotation","material","appearance"),&NativeBlockWorld::encode_block,DEFVAL(-1));
    ClassDB::bind_method(D_METHOD("decode_block","word"),&NativeBlockWorld::decode_block);
    ClassDB::bind_method(D_METHOD("shape_orientation","rotation"),&NativeBlockWorld::shape_orientation);
    ClassDB::bind_method(D_METHOD("solid_hulls","world_bounds"),&NativeBlockWorld::solid_hulls);
    ClassDB::bind_method(D_METHOD("sample_solid","world_points"),&NativeBlockWorld::sample_solid);
    ClassDB::bind_method(D_METHOD("capture_region","region"),&NativeBlockWorld::capture_region);
    ClassDB::bind_method(D_METHOD("validate_region_snapshot","bytes"),&NativeBlockWorld::validate_region_snapshot);
    ClassDB::bind_method(D_METHOD("unload_region","expected_snapshot"),&NativeBlockWorld::unload_region);
    ClassDB::bind_method(D_METHOD("restore_region","bytes","expected_current"),&NativeBlockWorld::restore_region);
    ClassDB::bind_method(D_METHOD("initialize_region_index","keys","checksums"),&NativeBlockWorld::initialize_region_index);
    ClassDB::bind_method(D_METHOD("is_region_loaded","region"),&NativeBlockWorld::is_region_loaded);
    ClassDB::bind_method(D_METHOD("region_stats"),&NativeBlockWorld::region_stats);
    ClassDB::bind_method(D_METHOD("survey_cache_identity"),&NativeBlockWorld::survey_cache_identity);
    ClassDB::bind_method(D_METHOD("survey_index"),&NativeBlockWorld::survey_index);
    ClassDB::bind_method(D_METHOD("survey_revision_id"),&NativeBlockWorld::survey_revision_id);
    ClassDB::bind_method(D_METHOD("survey_content_revision_id"),&NativeBlockWorld::survey_content_revision_id);
    ClassDB::bind_method(D_METHOD("survey_columns","region","offset","expected_revision"),&NativeBlockWorld::survey_columns);
    ClassDB::bind_method(D_METHOD("capture_storage_state"),&NativeBlockWorld::capture_storage_state);
    ClassDB::bind_method(D_METHOD("restore_storage_state","resident","keys","checksums"),&NativeBlockWorld::restore_storage_state);
    ClassDB::bind_method(D_METHOD("raycast_cells","from","to"),&NativeBlockWorld::raycast_cells);
    ClassDB::bind_method(D_METHOD("raycast_scene","from","to","collision_mask","exclude","hit_from_inside"),&NativeBlockWorld::raycast_scene,DEFVAL(3),DEFVAL(TypedArray<RID>()),DEFVAL(false));
    ClassDB::bind_method(D_METHOD("placement_support","world_bounds","surface","lattice","terrain_only","exclude","prefer_burial"),&NativeBlockWorld::placement_support,DEFVAL(false));
    ClassDB::bind_method(D_METHOD("set_edit_admission","callback"),&NativeBlockWorld::set_edit_admission);
    ClassDB::bind_method(D_METHOD("set_cells","records"),&NativeBlockWorld::set_cells);
    ClassDB::bind_method(D_METHOD("erase_cells","expected","expected_revision"),&NativeBlockWorld::erase_cells);
    ClassDB::bind_method(D_METHOD("erase_cells_transaction","expected","expected_revision","damage_transaction"),&NativeBlockWorld::erase_cells_transaction);
    ClassDB::bind_method(D_METHOD("configure_history","byte_limit","step_limit"),&NativeBlockWorld::configure_history);
    ClassDB::bind_method(D_METHOD("clear_history"),&NativeBlockWorld::clear_history);
    ClassDB::bind_method(D_METHOD("history_stats"),&NativeBlockWorld::history_stats);
    ClassDB::bind_method(D_METHOD("can_undo"),&NativeBlockWorld::can_undo);
    ClassDB::bind_method(D_METHOD("can_redo"),&NativeBlockWorld::can_redo);
    ClassDB::bind_method(D_METHOD("undo","protected_bounds"),&NativeBlockWorld::undo,DEFVAL(AABB()));
    ClassDB::bind_method(D_METHOD("redo","protected_bounds"),&NativeBlockWorld::redo,DEFVAL(AABB()));
    ClassDB::bind_method(D_METHOD("can_place_prefab","prefab","origin","quarter_turns","replace"),&NativeBlockWorld::can_place_prefab,DEFVAL(false));
    ClassDB::bind_method(D_METHOD("place_prefab","prefab","origin","quarter_turns","replace"),&NativeBlockWorld::place_prefab,DEFVAL(false));
    ClassDB::bind_method(D_METHOD("capture_prefab","origin","size"),&NativeBlockWorld::capture_prefab);
    ClassDB::bind_method(D_METHOD("cell_patch_state"),&NativeBlockWorld::cell_patch_state);
    ClassDB::bind_method(D_METHOD("capture_cell_patch","origin","size","expected_revision","expected_epoch"),&NativeBlockWorld::capture_cell_patch);
    ClassDB::bind_method(D_METHOD("validate_cell_patch","bytes"),&NativeBlockWorld::validate_cell_patch);
    ClassDB::bind_method(D_METHOD("restore_cell_patch","bytes","expected_revision","expected_epoch"),&NativeBlockWorld::restore_cell_patch);
    ClassDB::bind_method(D_METHOD("get_cell","position"),&NativeBlockWorld::get_cell);
    ClassDB::bind_method(D_METHOD("overlap_mask","transforms","prototype_bounds"),&NativeBlockWorld::overlap_mask);
    ClassDB::bind_method(D_METHOD("stats"),&NativeBlockWorld::stats);
    ClassDB::bind_method(D_METHOD("collision_stats"),&NativeBlockWorld::collision_stats);
    ClassDB::bind_method(D_METHOD("is_collision_region_ready","world_bounds"),&NativeBlockWorld::is_collision_region_ready);
    ClassDB::bind_method(D_METHOD("is_publication_region_ready","world_bounds"),&NativeBlockWorld::is_publication_region_ready);
    ClassDB::bind_method(D_METHOD("set_focus","position"),&NativeBlockWorld::set_focus);
    ClassDB::bind_method(D_METHOD("set_navigation_interest","points"),&NativeBlockWorld::set_navigation_interest);
    ClassDB::bind_method(D_METHOD("set_occupancy_interest","points"),&NativeBlockWorld::set_occupancy_interest);
    ClassDB::bind_method(D_METHOD("set_blast_region_interest","origin","damage_job","active"),&NativeBlockWorld::set_blast_region_interest);
    ClassDB::bind_method(D_METHOD("configure_streaming","enabled","radius","chunk_limit","mesh_byte_limit","cache_byte_limit"),&NativeBlockWorld::configure_streaming);
    ClassDB::bind_method(D_METHOD("streaming_stats"),&NativeBlockWorld::streaming_stats);
    ClassDB::bind_method(D_METHOD("set_process_profiling_enabled","enabled"),&NativeBlockWorld::set_process_profiling_enabled);
    ClassDB::bind_method(D_METHOD("is_process_profiling_enabled"),&NativeBlockWorld::is_process_profiling_enabled);
    ClassDB::bind_method(D_METHOD("process_frame_profile"),&NativeBlockWorld::process_frame_profile);
    ClassDB::bind_method(D_METHOD("configure_occlusion","enabled","radius","chunk_limit","geometry_byte_limit"),&NativeBlockWorld::configure_occlusion);
    ClassDB::bind_method(D_METHOD("occlusion_stats"),&NativeBlockWorld::occlusion_stats);
    ClassDB::bind_method(D_METHOD("set_geometry_lod_enabled","enabled"),&NativeBlockWorld::set_geometry_lod_enabled);
    ClassDB::bind_method(D_METHOD("is_geometry_lod_enabled"),&NativeBlockWorld::is_geometry_lod_enabled);
    ClassDB::bind_method(D_METHOD("geometry_lod_stats"),&NativeBlockWorld::geometry_lod_stats);
    ClassDB::bind_method(D_METHOD("set_distant_rendering_enabled","enabled"),&NativeBlockWorld::set_distant_rendering_enabled);
    ClassDB::bind_method(D_METHOD("distant_rendering_stats"),&NativeBlockWorld::distant_rendering_stats);
    ClassDB::bind_method(D_METHOD("configure_mesh_uploads","chunk_limit","byte_limit","time_limit_us"),&NativeBlockWorld::configure_mesh_uploads);
    ClassDB::bind_method(D_METHOD("set_collision_radius","radius"),&NativeBlockWorld::set_collision_radius);
    ClassDB::bind_method(D_METHOD("is_idle"),&NativeBlockWorld::is_idle);
    ClassDB::bind_method(D_METHOD("flush_bakes"),&NativeBlockWorld::flush_bakes);
    ClassDB::bind_method(D_METHOD("capture_snapshot"),&NativeBlockWorld::capture_snapshot);
    ClassDB::bind_method(D_METHOD("validate_snapshot","bytes"),&NativeBlockWorld::validate_snapshot);
    ClassDB::bind_method(D_METHOD("restore_snapshot","bytes"),&NativeBlockWorld::restore_snapshot);
    ClassDB::bind_method(D_METHOD("create_showcase"),&NativeBlockWorld::create_showcase);
    ADD_SIGNAL(MethodInfo("changed"));
    ADD_SIGNAL(MethodInfo("cells_changed",PropertyInfo(Variant::AABB,"bounds")));
}
uint16_t NativeBlockWorld::cell(int x,int y,int z) const {
    auto it=chunks.find(key_for(x,y,z)); return it==chunks.end()?0:it->second.cells[index(x,y,z)];
}
void NativeBlockWorld::invalidate(BlockKey key,bool authored) {
    if(occlusion)occlusion->invalidate(key);
    if(horizon&&authored)horizon->invalidate(key);
    residency_dirty=true;settled.erase(key);budget_blocked.erase(key);erase_cached(key);
    bool active=worker_active&&!(key<worker_key)&&!(worker_key<key);
    if(!chunks.count(key)&&!visuals.count(key)&&!active) {
        dirty.erase(key);tickets.erase(key);return;
    }
    dirty.insert(key); tickets[key]=++revision;
}
Ref<Mesh> NativeBlockWorld::preview_mesh(int64_t shape,int64_t rotation) {
    if(shape<1||shape>BLOCK_SHAPE_COUNT||rotation<0||rotation>=(shape>8?24:4))return {};
    auto &cached=preview_meshes[(shape-1)*24+rotation];
    if(cached.is_valid())return cached;
    std::array<uint16_t,5832> halo{};
    halo[1+18*(1+18)]=uint16_t(block_word(int(shape),int(rotation)));
    auto geometry=bake({},0,halo);
    PackedVector3Array vertices,normals;PackedInt32Array indices;
    vertices.resize(geometry.vertices.size());normals.resize(geometry.vertices.size());
    for(int i=0;i<int(geometry.vertices.size());++i){
        const auto &v=geometry.vertices[i];vertices.set(i,Vector3(v.x,v.y,v.z));normals.set(i,Vector3(v.nx,v.ny,v.nz));
    }
    indices.resize(geometry.indices.size());
    std::memcpy(indices.ptrw(),geometry.indices.data(),geometry.indices.size()*sizeof(int32_t));
    Array arrays;arrays.resize(Mesh::ARRAY_MAX);arrays[Mesh::ARRAY_VERTEX]=vertices;arrays[Mesh::ARRAY_NORMAL]=normals;arrays[Mesh::ARRAY_INDEX]=indices;
    Ref<ArrayMesh> mesh;mesh.instantiate();mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES,arrays);
    cached=mesh;return cached;
}
int NativeBlockWorld::encode_block(int64_t shape,int64_t rotation,int64_t material,int64_t appearance) const {
    if(shape<1||shape>BLOCK_SHAPE_COUNT||rotation<0||rotation>23||material<0||material>3||appearance< -1||appearance>=BLOCK_APPEARANCE_COUNT)return -1;
    return block_word(int(shape),int(rotation),int(material),int(appearance));
}
Dictionary NativeBlockWorld::decode_block(int64_t word) const {
    Dictionary result;if(word<=0||word>65535||!valid_block_word(int(word)))return result;
    result["shape"]=block_shape(int(word));result["rotation"]=block_rotation(int(word));result["material"]=block_material(int(word));result["appearance"]=block_appearance(int(word));result["format"]=block_format(int(word));return result;
}
Basis NativeBlockWorld::shape_orientation(int rotation) const {return rotation>=0&&rotation<24?block_basis(rotation):Basis();}
bool NativeBlockWorld::set_cells(const PackedInt32Array &records) {
    bool changed=false;
    if(!apply_cells(records,true,changed))return false;
    if(changed)emit_signal("changed");
    return true;
}
bool NativeBlockWorld::erase_cells(const PackedInt32Array &expected,int64_t expected_revision) {
    return erase_cells_transaction(expected,expected_revision,nullptr);
}
bool NativeBlockWorld::erase_cells_transaction(const PackedInt32Array &expected,int64_t expected_revision,Object *damage_transaction) {
    // Only the native, callback-free damage commit participates in this boundary.
    // An arbitrary script callback could mutate stores between validation/swap.
    if(damage_transaction&&(damage_transaction->get_class()!=StringName("NativeDestructionCoordinator")||damage_transaction->get_script().get_type()!=Variant::NIL))return false;
    if(expected_revision<0||uint64_t(expected_revision)!=mutation_revision||expected.size()%4||expected.size()>4*64)return false;
    PackedInt32Array records;records.resize(expected.size());
    std::set<BlockKey> unique;
    for(int64_t i=0;i<expected.size();i+=4){
        const int x=expected[i],y=expected[i+1],z=expected[i+2],word=expected[i+3];
        if(x<-LIMIT||x>LIMIT||y<-LIMIT||y>LIMIT||z<-LIMIT||z>LIMIT||word==0||!valid_word(word)||
           !unique.insert({x,y,z}).second||cell(x,y,z)!=word)return false;
        records.set(i,x);records.set(i+1,y);records.set(i+2,z);records.set(i+3,0);
    }
    bool changed=false;AABB bounds;
    // Admission still covers the entire transaction and rejects reentrant edits.
    // Do not publish until history is a barrier, so callbacks cannot resurrect it.
    if(!apply_cells(records,false,changed,&bounds,damage_transaction))return false;
    if(changed){clear_history();emit_signal("cells_changed",bounds);emit_signal("changed");}
    return true;
}
bool NativeBlockWorld::admits_edit(const AABB &bounds) const {
    if(edit_admission.is_null())return true;
    if(!edit_admission.is_valid())return false;
    Variant result=edit_admission.call(bounds);
    return result.get_type()==Variant::BOOL&&bool(result);
}
bool NativeBlockWorld::apply_cells(const PackedInt32Array &records,bool record_history,bool &changed,AABB *deferred_bounds,Object *damage_transaction) {
    changed=false;
    if(records.size()%4 || records.size()>4*262144) return false;
    const bool capture=record_history&&history_budget&&history_steps;
    std::vector<BlockChange> changes;
    if(capture)changes.reserve(records.size()/4);
    // Stage touched chunks: bad records or a capacity overflow cannot partially edit a building.
    std::map<BlockKey,BlockChunk> staged;
    // Every word is still validated in request order. Keep the previous
    // staged chunk across consecutive cells, including repeated writes at
    // the same coordinate. Insertion into std::map preserves references.
    const int64_t count=records.size();
    const int32_t *data=records.ptr();
    BlockKey previous;
    BlockChunk *active=nullptr;
    int x0=LIMIT+1,y0=LIMIT+1,z0=LIMIT+1,x1=-LIMIT-1,y1=-LIMIT-1,z1=-LIMIT-1;
    for(int64_t i=0;i<count;i+=4) {
        const int x=data[i],y=data[i+1],z=data[i+2],w=data[i+3];
        if(x<-LIMIT||x>LIMIT||y<-LIMIT||y>LIMIT||z<-LIMIT||z>LIMIT||!valid_word(w)) return false;
        const BlockKey k=key_for(x,y,z);
        if(!active||k.x!=previous.x||k.y!=previous.y||k.z!=previous.z) {
            if(!unloaded_regions.empty()&&unloaded_regions.count(region_for(k)))return false;
            auto it=staged.find(k);
            if(it==staged.end()) {
                if(staged.size()>=MAX_CHUNKS) return false;
                const auto old=chunks.find(k);
                it=old==chunks.end()?staged.try_emplace(k).first:staged.emplace(k,old->second).first;
            }
            previous=k;
            active=&it->second;
        }
        auto &c=*active; auto &v=c.cells[index(x,y,z)];
        if(v!=w){
            x0=std::min(x0,x);y0=std::min(y0,y);z0=std::min(z0,z);
            x1=std::max(x1,x);y1=std::max(y1,y);z1=std::max(z1,z);
        }
        if(capture)changes.push_back({x,y,z,v,uint16_t(w)});
        c.count+=(w!=0)-(v!=0); v=uint16_t(w);
        auto &column=c.columns[(x&15)+16*(z&15)];
        const uint16_t bit=uint16_t(1u<<(y&15));
        column=w?uint16_t(column|bit):uint16_t(column&~bit);
    }
    const bool has_bounds=x0<=x1;
    // At the public coordinate limit each inclusive span is exact in
    // real_t. Preserve bounds even for edits later undone in this batch.
    const AABB changed_bounds=has_bounds ? AABB(Vector3(x0,y0,z0),Vector3(x1-x0+1,y1-y0+1,z1-z0+1)) : AABB();
    const uint64_t admission_revision=mutation_revision,admission_epoch=storage_epoch;
    if(has_bounds&&(!admits_edit(changed_bounds)||mutation_revision!=admission_revision||storage_epoch!=admission_epoch))return false;
    int final_count=int(chunks.size());
    for(auto &entry:staged) final_count+=(entry.second.count>0)-(chunks.count(entry.first)>0);
    if(final_count>MAX_CHUNKS) return false;
    // Erasure cannot add chunks. All admission/revision failures precede damage
    // consumption, and observers run only after both authoritative stores change.
    if(damage_transaction){
        Object *previous=active_destruction_commit;active_destruction_commit=damage_transaction;
        const bool accepted=damage_transaction->call("commit_damage");
        active_destruction_commit=previous;
        if(!accepted)return false;
    }
    for(auto &entry:staged) {
        auto old=chunks.find(entry.first);
        if(old!=chunks.end()&&old->second.cells==entry.second.cells) continue;
        if(old==chunks.end()&&entry.second.count==0) continue;
        auto k=entry.first; changed=true;
        // Chunk bake dependencies remain separate from exact edited-cell bounds.
        if(entry.second.count) chunks[k]=std::move(entry.second); else chunks.erase(k);
        invalidate(k);
        // Halo dependencies are face neighbours. Conservatively invalidate all six.
        invalidate({k.x-1,k.y,k.z}); invalidate({k.x+1,k.y,k.z});
        invalidate({k.x,k.y-1,k.z}); invalidate({k.x,k.y+1,k.z});
        invalidate({k.x,k.y,k.z-1}); invalidate({k.x,k.y,k.z+1});
    }
    if(changed) {
        ++mutation_revision;++content_revision;survey_saved_identity=String();
        if(record_history)remember_edit(std::move(changes));
        set_process(true);
        if(deferred_bounds)*deferred_bounds=changed_bounds;
        else emit_signal("cells_changed",changed_bounds);
    }
    return true;
}

// Full occupied cells are conservative exclusion volumes for every block shape.
// Query cost is bounded by resident chunks even for enormous caller bounds.
bool NativeBlockWorld::occupied(const AABB &bounds) const {
    if(unavailable_region(bounds))return true;
    return occupied_local(bounds);
}
bool NativeBlockWorld::occupied_local(const AABB &bounds) const {
    Vector3 lo=bounds.position, hi=bounds.get_end();
    for(int axis=0;axis<3;axis++) {
        if(hi[axis]<=-LIMIT || lo[axis]>=LIMIT+1) return false;
        lo[axis]=std::max(double(lo[axis]),double(-LIMIT));
        hi[axis]=std::min(double(hi[axis]),double(LIMIT+1));
    }
    int low[3],high[3];
    for(int a=0;a<3;a++) {low[a]=int(std::floor(lo[a]));high[a]=int(std::ceil(hi[a]))-1;}
    auto test=[&](BlockKey k,const BlockChunk &c) {
        int origin[3]={k.x*16,k.y*16,k.z*16},a[3],b[3];
        for(int axis=0;axis<3;axis++) {
            a[axis]=std::max(0,low[axis]-origin[axis]);b[axis]=std::min(15,high[axis]-origin[axis]);
            if(a[axis]>b[axis]) return false;
        }
        uint16_t mask=uint16_t(((1u<<(b[1]+1))-1)&~((1u<<a[1])-1));
        for(int z=a[2];z<=b[2];z++)for(int x=a[0];x<=b[0];x++)
            if(c.columns[x+16*z]&mask)return true;
        return false;
    };
    BlockKey first=key_for(low[0],low[1],low[2]),last=key_for(high[0],high[1],high[2]);
    int64_t volume=int64_t(last.x-first.x+1)*(last.y-first.y+1)*(last.z-first.z+1);
    if(volume<=int64_t(chunks.size())) {
        for(int z=first.z;z<=last.z;z++)for(int y=first.y;y<=last.y;y++)for(int x=first.x;x<=last.x;x++) {
            BlockKey k{x,y,z};auto it=chunks.find(k);if(it!=chunks.end()&&test(k,it->second))return true;
        }
    } else for(const auto &entry:chunks)if(test(entry.first,entry.second))return true;
    return false;
}
PackedByteArray NativeBlockWorld::overlap_mask(const TypedArray<Transform3D> &transforms,const AABB &bounds) const {
    return overlap_mask_impl(transforms,bounds,true);
}
PackedByteArray NativeBlockWorld::overlap_mask_impl(const TypedArray<Transform3D> &transforms,const AABB &bounds,bool include_unloaded) const {
    PackedByteArray result;
    if(transforms.size()>65536||!bounds.position.is_finite()||!bounds.size.is_finite()||
       bounds.size.x<=0||bounds.size.y<=0||bounds.size.z<=0)return result;
    Transform3D frame=is_inside_tree()?get_global_transform():get_transform();
    if(!frame.is_finite()||std::abs(frame.basis.determinant())<1e-12)return result;
    Transform3D inverse=frame.affine_inverse();
    result.resize(transforms.size());
    for(int64_t i=0;i<transforms.size();i++) {
        Transform3D t=transforms[i];if(!t.is_finite()||std::abs(t.basis.determinant())<1e-12)return PackedByteArray();
        AABB box=(inverse*t).xform(bounds);
        if(!box.position.is_finite()||!box.get_end().is_finite())return PackedByteArray();
        result.set(i,(include_unloaded?occupied(box):occupied_local(box))?1:0);
    }
    return result;
}

static void quad(BlockBake &b,const std::array<Vector3,4>&p,Vector3 n,int material) {
    int base=int(b.vertices.size());
    int axis=std::abs(n.x)>.5?0:std::abs(n.y)>.5?1:2;
    for(auto v:p) {
        float u=axis==0?v.z:v.x, t=axis==1?v.z:v.y;
        building_uv(v,n,material,u,t);
        b.vertices.push_back({v.x,v.y,v.z,n.x,n.y,n.z,u,t,float(material)});
    }
    // Godot uses clockwise front faces.
    for(int i:{0,2,1,0,3,2}) b.indices.push_back(base+i);
}
static void triangle(BlockBake &b,Vector3 a,Vector3 c,Vector3 d,int material) {
    Vector3 n=(c-a).cross(d-a).normalized(); int base=int(b.vertices.size());
    for(auto v:{a,c,d}) b.vertices.push_back({v.x,v.y,v.z,n.x,n.y,n.z,v.x+v.z,v.y,float(material)});
    b.indices.insert(b.indices.end(),{base,base+2,base+1});
}
static Vector3 rotate_shape(Vector3 p,int r) {
    for(int i=0;i<r;i++) p=Vector3(1-p.z,p.y,p.x); return p;
}
template<class Geometry>
static void curved_shape(BlockBake &out,Vector3 origin,int rotation,int material,const Geometry &geometry) {
    int base=int(out.vertices.size());
    for(auto v:geometry.vertices) {
        Vector3 p=origin+rotate_shape(Vector3(v.x,v.y,v.z),rotation),n(v.nx,v.ny,v.nz);
        for(int r=0;r<rotation;r++)n=Vector3(-n.z,n.y,n.x);
        out.vertices.push_back({p.x,p.y,p.z,n.x,n.y,n.z,v.u,v.v,float(material)});
    }
    for(auto index:geometry.indices)out.indices.push_back(base+index);
}
template<int scale>
static void bake_lattice(BlockBake &out,const std::array<uint16_t,5832> &halo) {
    // Compile each exact grid separately so the inner loops retain constant
    // strides/divisors, including the unchanged quarter-cell case.
    constexpr int N=16*scale,H=N+2;
    constexpr float unit=1.f/scale;
    out.lattice_width=N;
    std::vector<uint8_t> voxels(H*H*H,0);
    auto at=[&](int x,int y,int z)->uint8_t& { return voxels[(x+1)+H*((y+1)+H*(z+1))]; };
    for(int z=-1;z<=N;z++) for(int y=-1;y<=N;y++) for(int x=-1;x<=N;x++) {
        int bx=x<0?-1:x/scale,by=y<0?-1:y/scale,bz=z<0?-1:z/scale;
        int w=halo[(bx+1)+18*((by+1)+18*(bz+1))],shape=block_shape(w);
        int sx=(x&(scale-1))*(4/scale),sy=(y&(scale-1))*(4/scale),sz=(z&(scale-1))*(4/scale);
        for(int r=0;r<block_rotation(w);r++) { int old=sx; sx=sz; sz=3-old; }
        bool full=shape==1 || (shape==2&&sy<2) || (shape==8&&sy==3) || (shape==3&&sy<=sz) || (shape==5&&sx>=1&&sx<=2&&sz>=1&&sz<=2);
        if(full) at(x,y,z)=1+block_render_material(w)+(shape==8?16:0);
    }
    // One material surface; signed mask separates opposite-facing coplanar faces.
    for(int axis=0;axis<3;axis++) {
        int u=(axis+1)%3,v=(axis+2)%3;
        std::array<int,4096> mask{};
        for(int plane=0;plane<=N;plane++) {
            for(int j=0;j<N;j++) for(int i=0;i<N;i++) {
                int a[3]={0,0,0},c[3]={0,0,0}; a[axis]=plane-1;c[axis]=plane;a[u]=c[u]=i;a[v]=c[v]=j;
                int left=at(a[0],a[1],a[2]),right=at(c[0],c[1],c[2]);
                // Only emit surfaces owned by this chunk, never halo geometry.
                mask[i+N*j]=(left&&!right&&plane>0)?left:((right&&!left&&plane<N)?-right:0);
            }
            for(int j=0;j<N;j++) for(int i=0;i<N;) {
                int m=mask[i+N*j]; if(!m) { i++;continue; }
                int width=1,height=1;
                while(i+width<N&&mask[i+width+N*j]==m) width++;
                bool extend=true;
                while(j+height<N&&extend) {
                    for(int k=0;k<width;k++) if(mask[i+k+N*(j+height)]!=m) {extend=false;break;}
                    if(extend) height++;
                }
                Vector3 p,du,dv,n; p[axis]=plane*unit;p[u]=i*unit;p[v]=j*unit;
                du[u]=width*unit;dv[v]=height*unit;n[axis]=m>0?1:-1;
                if(m>0) quad(out,{p,p+du,p+du+dv,p+dv},n,std::abs(m)-1);
                else quad(out,{p,p+dv,p+du+dv,p+du},n,std::abs(m)-1);
                for(int h=0;h<height;h++) for(int k=0;k<width;k++) mask[i+k+N*(j+h)]=0;
                i+=width;
            }
        }
    }
}
BlockBake NativeBlockWorld::bake(BlockKey key,uint64_t ticket,std::array<uint16_t,5832> halo) {
    BlockBake out; out.key=key; out.revision=ticket;
    // Include the halo: a neighboring stair/post can expose quarter-cell
    // fragments on an otherwise ordinary cube wall. Wedges/spheres are separate.
    int scale=1;bool modular=false;
    for(uint16_t word:halo) {
        const int shape=block_shape(word);
        if(shape>8)modular=true;
        if(shape==3||shape==5||shape==8)scale=4;
        if(shape==2)scale=std::max(scale,2);
    }
    if(scale==1)bake_lattice<1>(out,halo);
    else if(scale==2)bake_lattice<2>(out,halo);
    else bake_lattice<4>(out,halo);
    // True planar wedges, rather than staircase approximations of slopes.
    // Wedge boundary faces are currently conservative; see addon limitations.
    for(int z=0;z<16;z++) for(int y=0;y<16;y++) for(int x=0;x<16;x++) {
        int at=(x+1)+18*((y+1)+18*(z+1)),w=halo[at];
        if(block_shape(w)==6||block_shape(w)==7) {
            bool enclosed=true;for(int step:{-1,1,-18,18,-324,324})if(block_shape(halo[at+step])!=1){enclosed=false;break;}
            if(!enclosed) {
                if(block_shape(w)==6)curved_shape(out,Vector3(x,y,z),block_rotation(w),block_render_material(w),sphere_template());
                else curved_shape(out,Vector3(x,y,z),block_rotation(w),block_render_material(w),cylinder_template());
            }
            continue;
        }
        if(block_shape(w)!=4) continue;
        Vector3 origin(x,y,z); int r=block_rotation(w),m=block_render_material(w);
        auto p=[&](float a,float b,float c){return origin+rotate_shape(Vector3(a,b,c),r);};
        auto q=[&](Vector3 a,Vector3 b,Vector3 c,Vector3 d){quad(out,{a,b,c,d},(b-a).cross(c-a).normalized(),m);};
        q(p(0,0,0),p(1,0,0),p(1,0,1),p(0,0,1));
        q(p(0,0,1),p(1,0,1),p(1,1,1),p(0,1,1));
        q(p(0,0,0),p(0,1,1),p(1,1,1),p(1,0,0));
        triangle(out,p(0,0,0),p(0,0,1),p(0,1,1),m);
        triangle(out,p(1,0,0),p(1,1,1),p(1,0,1),m);
    }
    if(modular) {
        size_t legacy_indices=out.indices.size();
        for(int height=0;height<16;++height)for(int row=0;row<16;++row)for(int column=0;column<16;++column) {
            int word=halo[column+1+18*(height+1+18*(row+1))];
            if(extended_block(word))append_modular_shape(out,Vector3(column,height,row),word);
        }
        clip_modular_boundaries(out,halo,legacy_indices);
    }
    return out;
}
void NativeBlockWorld::launch(bool allow_cached_upload,uint64_t cached_byte_allowance,bool allow_oversize) {
    while(!worker_active&&!dirty.empty()) {
        // Nearest dirty chunk first; pending work is deduplicated and bounded by resident cells.
        auto best=dirty.begin(); double distance=1e300;
        for(auto it=dirty.begin();it!=dirty.end();++it) {
            Vector3 c(it->x*16+8,it->y*16+8,it->z*16+8); double d=c.distance_squared_to(focus);
            if(d<distance) { distance=d;best=it; }
        }
        BlockKey k=*best;
        auto cached=bake_cache.find(k);
        if(cached!=bake_cache.end()&&!allow_cached_upload)return;
        if(cached!=bake_cache.end()&&!allow_oversize&&
           cached->second.bake.payload_bytes()>cached_byte_allowance)return;
        dirty.erase(best); uint64_t ticket=tickets[k];
        if(!chunks.count(k)) { BlockBake empty;empty.key=k;empty.revision=ticket;publish(std::move(empty));continue; }
        if(cached!=bake_cache.end()) {
            cache_bytes-=cached->second.bake.payload_bytes(true);
            BlockBake restored=std::move(cached->second.bake);bake_cache.erase(cached);
            restored.revision=ticket;cache_hits++;publish(std::move(restored));return;
        }
        cache_misses++;
        std::array<uint16_t,5832> halo{};
        for(int z=-1;z<=16;z++) for(int y=-1;y<=16;y++) for(int x=-1;x<=16;x++)
            halo[(x+1)+18*((y+1)+18*(z+1))]=cell(k.x*16+x,k.y*16+y,k.z*16+z);
        submit_bake(k,ticket,halo);
    }
}
bool NativeBlockWorld::configure_collision_only() {
    if(is_inside_tree()||!chunks.empty()||!visuals.empty()||worker_active)return false;
    collision_only=true;geometry_lod=false;
    return true;
}
bool NativeBlockWorld::publish(BlockBake &&b) {
    auto t=tickets.find(b.key);
    if(t==tickets.end()||t->second!=b.revision) {
        rejected++;
        if(!wanted.count(b.key))tickets.erase(b.key);
        else if(chunks.count(b.key)&&!dirty.count(b.key)) {tickets[b.key]=++revision;dirty.insert(b.key);}
        return false;
    }
    tickets.erase(b.key);
    release_visual(b.key);
    if(!wanted.count(b.key)) {cache_bake(std::move(b));return false;}
    if(b.indices.empty()) {settled.insert(b.key);cache_bake(std::move(b));return false;}
    uint64_t payload=b.payload_bytes();
    if(!admit_mesh(b.key,payload)) {budget_blocked.insert(b.key);cache_bake(std::move(b));return false;}
    if(measure_uploads){++upload_last_chunks;upload_last_bytes+=payload;}
    if(!collision_only)ensure_material();
    uint64_t codes=0;
    PackedVector3Array vertices,normals; PackedVector2Array uv,uv2; PackedInt32Array indices;
    int count=int(b.vertices.size()); vertices.resize(count);normals.resize(count);uv.resize(count);uv2.resize(count);
    for(int i=0;i<count;i++) {
        auto &v=b.vertices[i];
        vertices.set(i,Vector3(v.x,v.y,v.z));normals.set(i,Vector3(v.nx,v.ny,v.nz));
        uv.set(i,Vector2(v.u,v.v));uv2.set(i,Vector2(v.material,0));
        codes|=uint64_t(1)<<(int(v.material)&~16);
    }
    if(!collision_only&&!ensure_surface_layers(codes))return false;
    indices.resize(b.indices.size());std::memcpy(indices.ptrw(),b.indices.data(),b.indices.size()*sizeof(int32_t));
    Array arrays; arrays.resize(Mesh::ARRAY_MAX);arrays[Mesh::ARRAY_VERTEX]=vertices;arrays[Mesh::ARRAY_NORMAL]=normals;arrays[Mesh::ARRAY_TEX_UV]=uv;arrays[Mesh::ARRAY_TEX_UV2]=uv2;arrays[Mesh::ARRAY_INDEX]=indices;
    Dictionary lods;
    for(const auto &lod:b.lods) {
        PackedInt32Array reduced;reduced.resize(lod.indices.size());std::memcpy(reduced.ptrw(),lod.indices.data(),lod.indices.size()*sizeof(int32_t));lods[lod.error]=reduced;
    }
    Ref<ArrayMesh> mesh;
    if(!collision_only) {mesh.instantiate();mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES,arrays,Array(),lods);mesh->surface_set_material(0,material);}
    auto *instance=memnew(MeshInstance3D);instance->set_mesh(mesh);instance->set_position(Vector3(b.key.x*16,b.key.y*16,b.key.z*16));add_child(instance);
    instance->set_lod_bias(geometry_lod?4.f:1e8f);
    visuals[b.key]={instance,nullptr,int(b.indices.size()/3),payload,b.lattice_width,vertices,indices};mesh_bytes+=payload;
    if(occlusion)occlusion->changed();
    if(horizon)horizon->near_changed(b.key);
    auto &visual=visuals[b.key];visual.lod_levels=int(b.lods.size());visual.lod_min_triangles=visual.triangles;
    for(const auto &lod:b.lods){visual.lod_index_bytes+=lod.indices.size()*sizeof(int32_t);visual.lod_min_triangles=int(lod.indices.size()/3);}
    collision_work_pending=true;
    settled.insert(b.key);budget_blocked.erase(b.key);published++;cache_bake(std::move(b));return true;
}
void NativeBlockWorld::set_collision_radius(double radius) {
    if(!std::isfinite(radius)||radius<0||radius>256) return;
    if(radius!=collision_radius)collision_work_pending=true;
    collision_radius=radius;collisions=radius>0;
}
void NativeBlockWorld::_process(double) {
    const bool profiling=process_profiling_enabled;
    const uint64_t started=profiling?Time::get_singleton()->get_ticks_usec():0;
    uint64_t checkpoint=started;
    auto phase=[&](size_t index){if(profiling){const uint64_t now=Time::get_singleton()->get_ticks_usec();process_profile_phases[index]=now-checkpoint;checkpoint=now;}};
    if(horizon)horizon->step();
    phase(0);
    refresh_residency();
    phase(1);
    const auto begin=std::chrono::steady_clock::now();
    auto elapsed=[&](){return std::chrono::duration<double,std::micro>(std::chrono::steady_clock::now()-begin).count();};
    upload_last_chunks=0;upload_last_bytes=0;measure_uploads=true;
    BlockBake completed;
    if(take_bake(completed,false))publish(std::move(completed));
    // Never wait for a worker here. Reuse several ready cached meshes within
    // count, payload and soft elapsed-time budgets. One oversized first mesh
    // is allowed to make progress; engine upload calls are not preemptible.
    for(int attempt=0;attempt<upload_chunk_limit&&upload_last_chunks<upload_chunk_limit&&
        upload_last_bytes<upload_byte_limit&&elapsed()<upload_time_limit_us;++attempt) {
        const auto previous_hits=cache_hits;
        launch(true,upload_byte_limit-upload_last_bytes,upload_last_chunks==0);
        if(cache_hits==previous_hits)break;
    }
    // Keep the single bake worker fed even after this tick's upload budget.
    launch(false);
    measure_uploads=false;upload_last_us=elapsed();upload_max_us=std::max(upload_max_us,upload_last_us);
    upload_high_chunks=std::max(upload_high_chunks,upload_last_chunks);upload_high_bytes=std::max(upload_high_bytes,upload_last_bytes);
    if(upload_last_bytes>upload_byte_limit)++upload_oversize_ticks;
    phase(2);
    update_collisions();
    phase(3);
    if(occlusion)occlusion->step();
    phase(4);
    if(profiling){process_profile_started=started;process_profile_ended=checkpoint;}
}
void NativeBlockWorld::set_process_profiling_enabled(bool enabled) {
    if(process_profiling_enabled==enabled)return;
    process_profiling_enabled=enabled;process_profile_started=process_profile_ended=0;process_profile_phases.fill(0);
}
Dictionary NativeBlockWorld::process_frame_profile() const {
    Dictionary out;out["available"]=process_profiling_enabled&&process_profile_ended!=0;
    out["started_us"]=int64_t(process_profile_started);out["ended_us"]=int64_t(process_profile_ended);
    out["process_us"]=int64_t(process_profile_ended-process_profile_started);
    out["horizon_us"]=int64_t(process_profile_phases[0]);out["residency_us"]=int64_t(process_profile_phases[1]);
    out["upload_us"]=int64_t(process_profile_phases[2]);out["collision_us"]=int64_t(process_profile_phases[3]);out["occlusion_us"]=int64_t(process_profile_phases[4]);return out;
}
void NativeBlockWorld::flush_bakes() {
    refresh_residency();
    while(!is_idle()) {
        refresh_residency();launch();
        BlockBake completed;
        if(take_bake(completed,true))publish(std::move(completed));
    }
    while(update_collisions()) {}
    if(occlusion)occlusion->flush();
}
Dictionary NativeBlockWorld::stats() const {
    int cells=0,triangles=0,bodies=0;
    int lattice16=0,lattice32=0,lattice64=0;
    for(auto &e:chunks) cells+=e.second.count;
    for(auto &e:visuals) {
        triangles+=e.second.triangles;bodies+=e.second.collision_ready;
        lattice16+=e.second.lattice_width==16;lattice32+=e.second.lattice_width==32;lattice64+=e.second.lattice_width==64;
    }
    Dictionary d;d["appearance_texture_bytes"]=appearances_ready?8388600:0;d["appearance_layers"]=appearances_ready?8:0;d["cells"]=cells;d["chunks"]=int(chunks.size());d["cell_bytes"]=int(chunks.size())*8192;d["mesh_chunks"]=int(visuals.size());d["triangles"]=triangles;d["collision_chunks"]=bodies;d["dirty_chunks"]=int(dirty.size());d["worker_jobs"]=worker_active?1:0;d["stale_bakes_rejected"]=int64_t(rejected);d["published_bakes"]=int64_t(published);d["max_chunks"]=MAX_CHUNKS;
    d["town_yard_layers"]=town_yard_ready?7:0;
    d["town_yard_texture_bytes"]=town_yard_ready?7340025:0;
    d["bake_lattice_16_chunks"]=lattice16;d["bake_lattice_32_chunks"]=lattice32;d["bake_lattice_64_chunks"]=lattice64;
    d["worker_threads_started"]=int64_t(worker_starts);d["worker_jobs_submitted"]=int64_t(worker_submissions);d["worker_results_consumed"]=int64_t(worker_consumed);return d;
}
bool NativeBlockWorld::load_texture_set(const String &name) {
    if(name!="original"&&name!="terraforest")return false;
    if(builtin_tiles.is_valid()&&builtin_tiles_name==name){material->set_shader_parameter("tiles",builtin_tiles);texture_set=name;return true;}
    const String baked_path=String("res://addons/structures/textures/arrays/")+name+".res";
    if(ResourceLoader::get_singleton()->exists(baked_path)){
        Ref<Resource> bundle=ResourceLoader::get_singleton()->load(baked_path);
        TypedArray<Image> images=bundle.is_valid()?TypedArray<Image>(bundle->get_meta("images",Array())):TypedArray<Image>();
        Ref<Texture2DArray> baked;baked.instantiate();
        if(images.size()==4&&baked->create_from_images(images)==OK){builtin_tiles=baked;builtin_tiles_name=name;material->set_shader_parameter("tiles",baked);texture_set=name;return true;}
        return false;
    }
    const char *names[]={"brick","wood","concrete","metal"};
    TypedArray<Image> images;
    int size=0;
    for(int layer=0;layer<4;++layer) {
        String path=String("res://addons/structures/textures/")+name+"/"+names[layer]+"_albedo.png";
        Ref<Image> img;
        if(FileAccess::file_exists(path)) {
            img.instantiate();
            if(img->load_png_from_buffer(FileAccess::get_file_as_bytes(path))!=OK)return false;
        } else {
            // Exports remap PNGs to lossless imported textures; source bytes are
            // available in the checkout but are not retained in ordinary PCKs.
            if(!ResourceLoader::get_singleton()->exists(path))return false;
            Ref<Texture2D> imported=ResourceLoader::get_singleton()->load(path);
            if(imported.is_null())return false;
            img=imported->get_image();
            if(img.is_null()||img->is_empty())return false;
            if(img->is_compressed()&&img->decompress()!=OK)return false;
        }
        const int width=img->get_width();
        if(width<128||width>2048||(width&(width-1))||img->get_height()!=width||(size&&width!=size))return false;
        size=width;
        img->convert(Image::FORMAT_RGB8);
        if(img->generate_mipmaps()!=OK)return false;
        images.append(img);
    }
    Ref<Texture2DArray> textures;textures.instantiate();
    if(textures->create_from_images(images)!=OK)return false;
    // One shared material also updates already-published chunks. Meshes, collision,
    // worker tickets, history and authored material IDs remain untouched.
    builtin_tiles=textures;builtin_tiles_name=name;
    material->set_shader_parameter("tiles",textures);
    texture_set=name;
    return true;
}
// SPDX-License-Identifier: 0BSD
bool NativeBlockWorld::set_texture_layers(const String &identity,const TypedArray<Image> &source) {
    if(identity.is_empty()||identity.length()>96||source.size()!=4)return false;
    TypedArray<Image> prepared;int width=0;
    for(int i=0;i<4;++i){
        Ref<Image> input=source[i];
        if(input.is_null()||input->is_empty())return false;
        const int size=input->get_width();
        if(size<128||size>2048||(size&(size-1))||input->get_height()!=size||(width&&width!=size))return false;
        width=size;Ref<Image> image=input->duplicate();
        if(image->is_compressed()&&image->decompress()!=OK)return false;
        image->convert(Image::FORMAT_RGB8);
        if(image->generate_mipmaps()!=OK)return false;
        prepared.append(image);
    }
    Ref<Texture2DArray> textures;textures.instantiate();
    if(textures->create_from_images(prepared)!=OK)return false;
    ensure_material();
    material->set_shader_parameter("tiles",textures);texture_set=identity;
    return true;
}

bool NativeBlockWorld::set_texture_set(const String &name) {
    if(name!="original"&&name!="terraforest")return false;
    ensure_material();
    if(texture_set==name)return true;
    return load_texture_set(name);
}
// A single shared material can address all three independent arrays in
// one surface. Collect the used codes during the existing vertex copy.
bool NativeBlockWorld::ensure_surface_layers(uint64_t codes) {
    if((codes&0xff0u)&&!appearances_ready&&!ensure_appearances())return false;
    return !(codes>>TOWN_YARD_LAYER)||town_yard_ready||ensure_town_yard();
}
bool NativeBlockWorld::ensure_town_yard() {
    const String path="res://addons/structures/textures/town_and_yard/surfaces.res";
    Ref<Resource> bundle=ResourceLoader::get_singleton()->load(path);
    if(bundle.is_null())return false;
    TypedArray<Image> images=bundle->get_meta("images",Array());
    if(images.size()!=7)return false;
    for(int i=0;i<images.size();++i) {
        Ref<Image> image=images[i];
        if(image.is_null()||image->get_width()!=512||image->get_height()!=512||
           image->get_format()!=Image::FORMAT_RGB8||!image->has_mipmaps())return false;
    }
    Ref<Texture2DArray> textures;textures.instantiate();
    if(textures->create_from_images(images)!=OK)return false;
    material->set_shader_parameter("town_yard",textures);
    town_yard_ready=true;
    return true;
}
bool NativeBlockWorld::ensure_appearances() {
    if(appearances_ready)return true;
    const String baked_path="res://addons/structures/textures/arrays/expansion_v2.res";
    if(ResourceLoader::get_singleton()->exists(baked_path)){
        Ref<Resource> bundle=ResourceLoader::get_singleton()->load(baked_path);
        TypedArray<Image> images=bundle.is_valid()?TypedArray<Image>(bundle->get_meta("images",Array())):TypedArray<Image>();
        Ref<Texture2DArray> baked;baked.instantiate();
        if(images.size()==8&&baked->create_from_images(images)==OK){material->set_shader_parameter("appearances",baked);appearances_ready=true;return true;}
        return false;
    }
    const char *names[]={"aged_brick","weathered_plaster","coursed_limestone","weathered_timber","slate","patinated_zinc","aged_terracotta","soot_stone_trim"};
    TypedArray<Image> images;
    for(const char *name:names) {
        String path=String("res://addons/structures/textures/expansion_v2/")+name+".trtex";
        Ref<Image> img;img.instantiate();
        if(img->load_png_from_buffer(FileAccess::get_file_as_bytes(path))!=OK||img->get_width()!=512||img->get_height()!=512){UtilityFunctions::push_error(String("Invalid building appearance: ")+path);return false;}
        img->convert(Image::FORMAT_RGB8);if(img->generate_mipmaps()!=OK)return false;images.append(img);
    }
    Ref<Texture2DArray> textures;textures.instantiate();if(textures->create_from_images(images)!=OK)return false;
    material->set_shader_parameter("appearances",textures);appearances_ready=true;return true;
}
void NativeBlockWorld::ensure_material() {
    if(material.is_valid()) return;
    // Original deterministic tile textures generated once. Texture arrays retain
    // independent mip chains and repeat without atlas bleeding or material splits.
    TypedArray<Image> images;
    for(int layer=0;layer<4;layer++) {
        PackedByteArray pixels;pixels.resize(128*128*3);uint8_t *rgb=pixels.ptrw();
        for(int y=0;y<128;y++) for(int x=0;x<128;x++) {
            uint32_t hash=uint32_t(x*1973+y*9277+layer*26699);hash=(hash^(hash>>13))*1274126177u;
            float noise=float(hash&255)/255.f-.5f;Color c;
            if(layer==0) {
                int row=y/32,xx=(x+(row&1)*32)%64;bool mortar=(y%32<3||xx<3);
                c=mortar?Color(.49,.46,.40):Color(.51+noise*.07,.235+noise*.04,.13+noise*.03);
            } else if(layer==1) {
                bool seam=x%32<2;float grain=std::sin(y*.16f+std::sin(x*.7f)*2)*.035f+noise*.025f;
                c=seam?Color(.15,.095,.04):Color(.48+grain,.32+grain,.15+grain);
            } else if(layer==2) c=Color(.58+noise*.07,.60+noise*.07,.59+noise*.07);
            else {bool seam=x<2||y<2; c=seam?Color(.08,.11,.13):Color(.19+noise*.015,.26+noise*.015,.29+noise*.015);}
            const int at=(y*128+x)*3;
            rgb[at]=uint8_t(std::clamp(c.r*255.f,0.f,255.f));
            rgb[at+1]=uint8_t(std::clamp(c.g*255.f,0.f,255.f));
            rgb[at+2]=uint8_t(std::clamp(c.b*255.f,0.f,255.f));
        }
        Ref<Image> img=Image::create_from_data(128,128,false,Image::FORMAT_RGB8,pixels);
        img->generate_mipmaps();images.append(img);
    }
    Ref<Texture2DArray> textures;textures.instantiate();textures->create_from_images(images);
    Ref<Shader> shader;shader.instantiate();shader->set_code(R"(
shader_type spatial;
uniform sampler2DArray tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray appearances : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray town_yard : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Material codes are categorical. Perspective interpolation must not change
// metal/roughness selection or the joint flag while the camera moves.
varying flat float material_code;
void vertex() {
    material_code = floor(UV2.x + 0.5);
}
void fragment() {
    float layer = mod(material_code,16.0);
    bool yard = material_code >= 32.0;
    if (yard) {
        ALBEDO = texture(town_yard,vec3(UV,layer)).rgb;
    } else {
        ALBEDO = layer < 3.5 ? texture(tiles,vec3(UV,layer)).rgb : texture(appearances,vec3(UV,layer-4.0)).rgb;
    }
    if (mod(material_code,32.0) > 15.5) {
        vec2 edge = min(fract(UV),1.0-fract(UV));
        float joint = smoothstep(.006,.012+max(fwidth(UV.x),fwidth(UV.y)),min(edge.x,edge.y));
        ALBEDO *= mix(.55,1.0,joint);
    }
    bool metal = layer == 3.0 || (yard ? layer == 6.0 : layer == 9.0);
    ROUGHNESS = metal ? 0.48 : 0.92;
    METALLIC = metal ? 0.5 : 0.0;
}
)");
    material.instantiate();material->set_shader(shader);material->set_shader_parameter("tiles",textures);
    texture_set="original";
    String selected=ProjectSettings::get_singleton()->get_setting("structures/material_set",String("original"));
    for(const String &arg:OS::get_singleton()->get_cmdline_user_args())
        if(arg.begins_with("--block-textures="))selected=arg.get_slice("=",1);
    if(!load_texture_set(selected)) {
        UtilityFunctions::push_warning(String("Block texture set unavailable or invalid: ")+selected+". Using preserved original materials.");
        if(selected!="original")load_texture_set("original");
    }
}

PackedByteArray NativeBlockWorld::capture_snapshot() const {
    // A legacy whole-world save must never silently omit evicted authored data.
    if(!unloaded_regions.empty())return {};
    return encode_chunks(chunks);
}
PackedByteArray NativeBlockWorld::encode_chunks(const std::map<BlockKey,BlockChunk> &source) {
    // Derive the minimum compatible format from exactly the runs written.
    // Avoid a second scan of every padded air cell. A per-chunk temporary
    // keeps the final vector proportional to compressed size, even for
    // a large sparse save. The archive fields remain little endian.
    std::vector<uint8_t> bytes={'T','F','B','L',1,0,0,0};
    uint8_t version=1;
    auto u32=[&](uint32_t v){for(int i=0;i<4;i++)bytes.push_back(uint8_t(v>>(8*i)));};
    u32(uint32_t(source.size()));
    std::array<uint8_t,4096*4> runs;
    for(const auto &e:source) {
        u32(uint32_t(e.first.x));u32(uint32_t(e.first.y));u32(uint32_t(e.first.z));
        const auto &cells=e.second.cells;
        size_t used=0;
        for(int i=0;i<4096;) {
            const uint16_t word=cells[i];
            int end=i+1;
            while(end<4096&&cells[end]==word)++end;
            const int length=end-i;
            runs[used++]=uint8_t(length);runs[used++]=uint8_t(length>>8);
            runs[used++]=uint8_t(word);runs[used++]=uint8_t(word>>8);
            version=std::max(version,uint8_t(block_format(word)));
            i=end;
        }
        bytes.insert(bytes.end(),runs.data(),runs.data()+used);
    }
    bytes[4]=version;
    PackedByteArray result;result.resize(bytes.size());std::memcpy(result.ptrw(),bytes.data(),bytes.size());result.append_array(sha(result));return result;
}
bool NativeBlockWorld::parse(const PackedByteArray &bytes,std::map<BlockKey,BlockChunk> *out) {
    if(bytes.size()<44||bytes.size()>34*1024*1024||std::memcmp(bytes.ptr(),"TFBL",4)) return false;
    const uint32_t version=bytes.decode_u32(4);
    if(version<1||(version>4&&version!=6))return false;
    auto payload=bytes.slice(0,bytes.size()-32); if(sha(payload)!=bytes.slice(bytes.size()-32)) return false;
    size_t p=8,n=payload.size();const uint8_t *d=payload.ptr();
    auto u32=[&](){uint32_t v=uint32_t(d[p])|uint32_t(d[p+1])<<8|uint32_t(d[p+2])<<16|uint32_t(d[p+3])<<24;p+=4;return v;};
    uint32_t count=u32();if(count>MAX_CHUNKS) return false;
    std::set<BlockKey> seen;
    for(uint32_t c=0;c<count;c++) {
        if(p+12>n)return false;
        BlockKey k{int32_t(u32()),int32_t(u32()),int32_t(u32())};
        for(int v:{k.x,k.y,k.z}) if(v<-65536||v>65535) return false;
        // Restores always decode into a fresh staging map. Let that map
        // reject duplicates and construct the destination only once. The
        // validation-only path needs keys, but no cell storage at all.
        BlockChunk *chunk=nullptr;
        if(out) {
            auto entry=out->try_emplace(k);
            if(!entry.second)return false;
            chunk=&entry.first->second;
        } else if(!seen.insert(k).second)return false;
        int pos=0,occupied=0;
        const bool boundary=k.x==-65536||k.y==-65536||k.z==-65536;
        while(pos<4096) {
            if(p+4>n)return false;
            const int run=d[p]|int(d[p+1])<<8;
            const uint16_t w=uint16_t(d[p+2]|int(d[p+3])<<8);
            p+=4;
            if(!run||run>4096-pos)return false;
            const int end=pos+run;
            if(w) {
                if(!valid_word(w)||block_format(w)>int(version))return false;
                // The outermost negative chunk contains a plane outside
                // the public coordinates. Validation must reject it too.
                if(boundary)for(int i=pos;i<end;++i)
                    if(k.x*16+(i&15)<-LIMIT||k.y*16+((i>>4)&15)<-LIMIT||k.z*16+(i>>8)<-LIMIT)return false;
                if(chunk) {
                    if(run==1)chunk->cells[pos]=w;
                    else std::fill_n(chunk->cells.data()+pos,run,w);
                    // Storage advances x, then y, then z. Skip the air in
                    // each zero-initialized chunk, including its columns.
                    for(int i=pos;i<end;++i) {
                        const int column=(i&15)|((i>>4)&240);
                        chunk->columns[column]|=uint16_t(1u<<((i>>4)&15));
                    }
                }
                occupied+=run;
            }
            pos=end;
        }
        if(!occupied)return false;
        if(chunk)chunk->count=occupied;
    }
    return p==n;
}
bool NativeBlockWorld::restore_snapshot(const PackedByteArray &bytes) {
    std::map<BlockKey,BlockChunk> restored;if(!parse(bytes,&restored))return false;
    replace_storage(std::move(restored),{},"snapshot-v1|"+bytes.slice(bytes.size()-32).hex_encode());return true;
}
void NativeBlockWorld::replace_storage(std::map<BlockKey,BlockChunk> &&restored,std::map<BlockKey,PackedByteArray> &&unavailable,const String &identity) {
    survey_saved_identity=identity;
    ++mutation_revision;++content_revision;++storage_epoch;unloaded_regions=std::move(unavailable);
    std::set<BlockKey> affected;for(auto &e:chunks)affected.insert(e.first);for(auto &e:restored)affected.insert(e.first);
    for(auto &e:visuals)affected.insert(e.first);
    // Preserve pending keys so any in-flight publication receives a new ticket.
    for(auto &e:tickets)affected.insert(e.first);
    bake_cache.clear();cache_bytes=0;settled.clear();budget_blocked.clear();residency_dirty=true;
    chunks=std::move(restored);dirty.clear();tickets.clear();for(auto k:affected)invalidate(k);
    clear_history();
    set_process(true);emit_signal("changed");
}
}
