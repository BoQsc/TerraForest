// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/multi_mesh_instance3d.hpp>
#include <godot_cpp/classes/multi_mesh.hpp>
#include <godot_cpp/classes/rendering_server.hpp>
#include <godot_cpp/classes/standard_material3d.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/classes/shader.hpp>
#include <algorithm>
#include <cstring>
#include <map>
#include <set>
#include <vector>

namespace terraforest {
// One optional caster per visible page, sharing the same immutable shape
// across all its placements. The visible mesh, original shadow policy, page
// AABB and authoritative transform buffer remain owned by the horizon.
class ModelShadowBatches {
    using Cull=BaseMaterial3D::CullMode;
    struct Surface {
        std::map<float,PackedInt32Array> levels;
    };
    struct Shape {
        Ref<ArrayMesh> source,mesh;
        std::vector<Ref<Material>> materials;
        std::vector<Cull> policies;
    };
    struct Page {uint64_t child,charge;};
    std::map<uint64_t,Shape> shapes;
    std::map<uint64_t,Page> pages;
    std::map<String,Cull> programs;
    Callable invalidation;
    std::vector<Ref<Resource>> watched;
    uint64_t bytes=0;
    static constexpr uint64_t MIB=1024*1024,MAX_BYTES=24*MIB;
    static MultiMeshInstance3D *node(uint64_t id){
        return Object::cast_to<MultiMeshInstance3D>(ObjectDB::get_instance(id));
    }
    void watch(const Ref<Resource> &resource){
        if(!resource->is_connected("changed",invalidation)){
            resource->connect("changed",invalidation);watched.push_back(resource);
        }
    }
    static bool opaque(const StandardMaterial3D &m){
        return m.get_transparency()==BaseMaterial3D::TRANSPARENCY_DISABLED&&
            m.get_depth_draw_mode()==BaseMaterial3D::DEPTH_DRAW_OPAQUE_ONLY&&
            m.get_billboard_mode()==BaseMaterial3D::BILLBOARD_DISABLED&&
            m.get_distance_fade()==BaseMaterial3D::DISTANCE_FADE_DISABLED&&
            m.get_stencil_mode()==BaseMaterial3D::STENCIL_MODE_DISABLED&&
            !m.is_grow_enabled()&&!m.is_proximity_fade_enabled()&&!m.get_feature(BaseMaterial3D::FEATURE_REFRACTION)&&
            !m.get_flag(BaseMaterial3D::FLAG_DISABLE_DEPTH_TEST)&&!m.get_flag(BaseMaterial3D::FLAG_FIXED_SIZE)&&
            !m.get_flag(BaseMaterial3D::FLAG_USE_POINT_SIZE)&&!m.get_flag(BaseMaterial3D::FLAG_USE_SHADOW_TO_OPACITY);
    }
    bool supported(Shape &shape,const Ref<Material> &material){
        if(material.is_null()||material->get_next_pass().is_valid())return false;
        Cull cull;
        if(auto *standard=Object::cast_to<StandardMaterial3D>(material.ptr())){
            if(!opaque(*standard))return false;
            cull=standard->get_cull_mode();
        }else if(auto *custom=Object::cast_to<ShaderMaterial>(material.ptr())){
            if(custom->get_shader().is_null())return false;
            const auto code=programs.find(custom->get_shader()->get_code());
            if(code==programs.end())return false;
            cull=code->second;
        }else return false;
        shape.policies.push_back(cull);shape.materials.push_back(material);return true;
    }
    static bool decode(Surface &surface,float edge,const PackedByteArray &data,int stride,int offset,int count){
        if(!std::isfinite(edge)||edge<0||data.is_empty()||data.size()%(3*stride)||data.size()>512*1024)return false;
        PackedInt32Array indices;indices.resize(data.size()/stride);
        const uint8_t *src=data.ptr();int32_t *dst=indices.ptrw();
        for(int i=0;i<indices.size();++i){
            uint32_t index=0;std::memcpy(&index,src+i*stride,stride);
            if(index>=uint32_t(count))return false;
            dst[i]=offset+int(index);
        }
        return surface.levels.emplace(edge,indices).second;
    }
    // A single MultiMesh uses one distance, scale and bias for all surfaces.
    // At every distinct edge length concatenate the original active indices,
    // keeping faces and winding in source order. No resimplification.
    static uint64_t combine(Shape &shape,Cull policy,const std::vector<int> &group,uint64_t room){
        const auto &source=shape.source;
        auto *server=RenderingServer::get_singleton();
        std::vector<Surface> surfaces(group.size());
        std::set<float> edges{0};
        PackedVector3Array positions;
        PackedByteArray normals;
        int total_indices=0;
        for(size_t part=0;part<group.size();++part){
            const int s=group[part];
            const int count=source->surface_get_array_len(s);
            const int offset=positions.size();
            if(count<=0||offset+int64_t(count)>32768||source->surface_get_array_index_len(s)>98304)return 0;
            const Dictionary data=server->mesh_get_surface(source->get_rid(),s);
            const int64_t format=data.get("format",0);
            if(format&(Mesh::ARRAY_FLAG_COMPRESS_ATTRIBUTES|Mesh::ARRAY_FLAG_USE_2D_VERTICES|Mesh::ARRAY_FORMAT_BONES|Mesh::ARRAY_FORMAT_WEIGHTS))return 0;
            const BitField<RenderingServer::ArrayFormat> flags(format);
            const int size=server->mesh_surface_get_format_normal_tangent_stride(flags,count);
            const int stride=server->mesh_surface_get_format_index_stride(flags,count);
            const PackedByteArray vertices=data.get("vertex_data",PackedByteArray());
            if((stride!=2&&stride!=4)||(size!=4&&size!=8)||vertices.size()!=(12+size)*count)return 0;
            // Keep the exact float positions and packed normal words for
            // shadow bias. UVs, colors and texture samples do no caster work.
            positions.resize(offset+count);normals.resize((offset+count)*4);
            std::memcpy(positions.ptrw()+offset,vertices.ptr(),count*12);
            const uint8_t *src=vertices.ptr()+12*count;uint8_t *dst=normals.ptrw()+offset*4;
            for(int i=0;i<count;++i)std::memcpy(dst+4*i,src+size*i,4);
            auto &surface=surfaces[part];
            if(!decode(surface,0,data.get("index_data",PackedByteArray()),stride,offset,count))return 0;
            total_indices+=surface.levels.begin()->second.size();
            const Array lods=data.get("lods",Array());
            if(lods.size()>32)return 0;
            float prior=0;
            for(int i=0;i<lods.size();++i){
                const Dictionary lod=lods[i];const float edge=lod.get("edge_length",0.0);
                if(edge<=prior||!decode(surface,edge,lod.get("index_data",PackedByteArray()),stride,offset,count))return 0;
                prior=edge;edges.insert(edge);
            }
            if(edges.size()>32||total_indices>98304)return 0;
        }
        const uint64_t charge=8192+uint64_t(positions.size())*48+uint64_t(total_indices)*4*edges.size();
        if(charge>room||charge>4*MIB)return 0;
        Dictionary lods;Array arrays;arrays.resize(Mesh::ARRAY_MAX);
        arrays[Mesh::ARRAY_VERTEX]=positions;
        PackedVector3Array placeholder;placeholder.resize(positions.size());placeholder.fill(Vector3(0,1,0));
        arrays[Mesh::ARRAY_NORMAL]=placeholder;
        int previous=total_indices+1;
        for(float edge:edges){
            PackedInt32Array merged;
            for(const auto &surface:surfaces)merged.append_array(std::prev(surface.levels.upper_bound(edge))->second);
            if(merged.size()>=previous)return 0;
            previous=merged.size();
            if(edge==0)arrays[Mesh::ARRAY_INDEX]=merged;else lods[edge]=merged;
        }
        const auto &mesh=shape.mesh;
        const int slot=mesh->get_surface_count();
        mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES,arrays,Array(),lods);
        if(mesh->get_surface_count()!=slot+1)return 0;
        const Dictionary result=server->mesh_get_surface(mesh->get_rid(),slot);
        const Array built=result.get("lods",Array());
        if(built.size()!=lods.size())return 0;
        int index=0;
        for(float edge:edges)if(edge>0){
            const Dictionary item=built[index++];
            if(float(item.get("edge_length",0.0))!=edge)return 0;
        }
        const int stride=server->mesh_surface_get_format_normal_tangent_stride(
            BitField<RenderingServer::ArrayFormat>(int64_t(result.get("format",0))),positions.size());
        if(stride==8){
            PackedByteArray raw=result["vertex_data"];raw=raw.slice(positions.size()*12);
            if(raw.size()!=positions.size()*8)return 0;
            auto *dst=raw.ptrw();const auto *src=normals.ptr();
            for(int i=0;i<positions.size();++i)std::memcpy(dst+i*8,src+i*4,4);
            normals=raw;
        }else if(stride!=4)return 0;
        mesh->surface_update_vertex_region(slot,positions.size()*12,normals);
        Ref<StandardMaterial3D> caster;caster.instantiate();caster->set_cull_mode(policy);
        mesh->surface_set_material(slot,caster);return charge;
    }
public:
    ModelShadowBatches(const Callable &callback,const Array &opaque_shaders):invalidation(callback){
        // Reuse the two known opaque pack programs, including baked resources.
        if(opaque_shaders.size()==2)for(int i=0;i<2;++i){
            const Ref<Shader> shader=opaque_shaders[i];
            if(shader.is_valid())programs[shader->get_code()]=i?BaseMaterial3D::CULL_DISABLED:BaseMaterial3D::CULL_BACK;
        }
    }
    void prepare(const Ref<Mesh> &mesh,uint64_t room){
        Ref<ArrayMesh> source=mesh;
        if(sizeof(Vector3)!=12||source.is_null()||source->get_surface_count()<2||source->get_surface_count()>8||
           source->get_blend_shape_count()||source->get_shadow_mesh().is_valid()||shapes.count(source->get_instance_id()))return;
        Shape shape;shape.source=source;
        for(int s=0;s<source->get_surface_count();++s)if(source->surface_get_primitive_type(s)!=Mesh::PRIMITIVE_TRIANGLES||
            !supported(shape,source->surface_get_material(s)))return;
        // Never turn a single-sided surface into a two-sided one. Combine
        // within each policy only when the page saves at least one draw.
        std::map<Cull,std::vector<int>> groups;
        for(int i=0;i<source->get_surface_count();++i)groups[shape.policies[i]].push_back(i);
        if(groups.size()>=shape.policies.size())return;
        const uint64_t limit=std::min(room,MAX_BYTES-bytes);
        uint64_t cost=0;shape.mesh.instantiate();
        for(const auto &group:groups){
            const auto used=combine(shape,group.first,group.second,limit-cost);
            if(!used)return;
            cost+=used;
        }
        shape.mesh->set_custom_aabb(source->get_aabb());
        watch(source);
        for(const auto &m:shape.materials){
            watch(m);
            if(auto *custom=Object::cast_to<ShaderMaterial>(m.ptr()))watch(custom->get_shader());
        }
        bytes+=cost;shapes.emplace(source->get_instance_id(),std::move(shape));
    }
    bool valid()const{
        // Some BaseMaterial3D setters do not emit Resource.changed. Verify
        // once per shared surface, independent of placement and page counts.
        for(const auto &entry:shapes){
            const auto &shape=entry.second;
            if(shape.source->get_surface_count()!=int(shape.materials.size())||shape.source->get_shadow_mesh().is_valid())return false;
            for(int i=0;i<int(shape.materials.size());++i){
                const auto &mat=shape.materials[i];
                if(shape.source->surface_get_material(i)!=mat||mat->get_next_pass().is_valid())return false;
                if(auto *m=Object::cast_to<StandardMaterial3D>(mat.ptr())){
                    if(!opaque(*m)||m->get_cull_mode()!=shape.policies[i])return false;
                }
            }
        }
        return true;
    }
    bool supports(const Ref<Mesh> &mesh)const{return shapes.count(mesh->get_instance_id())!=0;}
    void remove(uint64_t parent){
        auto it=pages.find(parent);if(it==pages.end())return;
        if(auto *owner=node(parent))owner->set_cast_shadows_setting(GeometryInstance3D::SHADOW_CASTING_SETTING_ON);
        if(auto *child=node(it->second.child))memdelete(child);
        bytes-=it->second.charge;pages.erase(it);
    }
    void publish(MultiMeshInstance3D *owner,const PackedFloat32Array &buffer,uint64_t room){
        const auto id=owner->get_instance_id();remove(id);
        const auto original=owner->get_multimesh();
        const auto shape=shapes.find(original->get_mesh()->get_instance_id());
        if(shape==shapes.end()||original->get_instance_count()<=0||original->get_instance_count()*12!=buffer.size()||
           owner->get_cast_shadows_setting()!=GeometryInstance3D::SHADOW_CASTING_SETTING_ON||
           owner->get_material_override().is_valid()||owner->get_material_overlay().is_valid())return;
        const uint64_t cost=4096+buffer.size()*8;
        if(cost>std::min(room,MAX_BYTES-bytes))return;
        Ref<MultiMesh> multi;multi.instantiate();multi->set_transform_format(MultiMesh::TRANSFORM_3D);
        multi->set_mesh(shape->second.mesh);multi->set_instance_count(original->get_instance_count());
        multi->set_buffer(buffer);multi->set_custom_aabb(original->get_custom_aabb());
        auto *child=memnew(MultiMeshInstance3D);
        child->set_name("ModelShadowBatch");child->set_multimesh(multi);child->set_layer_mask(owner->get_layer_mask());
        child->set_lod_bias(owner->get_lod_bias());
        child->set_cast_shadows_setting(GeometryInstance3D::SHADOW_CASTING_SETTING_SHADOWS_ONLY);
        owner->add_child(child);
        owner->set_cast_shadows_setting(GeometryInstance3D::SHADOW_CASTING_SETTING_OFF);
        bytes+=cost;pages.emplace(id,Page{child->get_instance_id(),cost});
    }
    uint64_t charged()const{return bytes;}
    int active_pages()const{return int(pages.size());}
    int meshes()const{return int(shapes.size());}
    ~ModelShadowBatches(){
        for(auto &resource:watched)if(resource->is_connected("changed",invalidation))resource->disconnect("changed",invalidation);
        while(!pages.empty())remove(pages.begin()->first);
    }
};
}
