// SPDX-License-Identifier: 0BSD
#include "model_horizon.hpp"
#include "model_shadow_batches.hpp"
#include <godot_cpp/variant/callable_method_pointer.hpp>
#include "pack_mesh.hpp"
#include <godot_cpp/classes/array_mesh.hpp>
#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/viewport.hpp>
#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/image_texture.hpp>
#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/classes/rendering_server.hpp>
#include <chrono>
#include <condition_variable>
#include <mutex>
#include <thread>
#include <tuple>
#include <limits>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/base_material3d.hpp>
#include <godot_cpp/classes/shader_material.hpp>
#include <godot_cpp/classes/standard_material3d.hpp>
#include <godot_cpp/classes/shader.hpp>
#include <algorithm>
#include <cmath>

namespace terraforest {
static bool full_individual_control() {
    static const bool enabled=OS::get_singleton()->get_cmdline_user_args().has("--model-all-individuals");
    return enabled;
}
// Original 0BSD spatial material batching. Canonical pages stay current and
// retain their original shadow passes. Edits restore those pages immediately;
// one bounded worker only builds immutable packed vertex/index arrays.
class ModelMaterialClusters {
    static constexpr uint64_t MIB=1024*1024,SOURCE_LIMIT=16*MIB,JOB_LIMIT=2*MIB,CACHE_LIMIT=96*MIB;
    using Cell=std::array<int,4>; // xyz plus a bounded geometry chunk within the cell.
    using MaterialKey=std::pair<uint64_t,bool>;
    struct Level {double error=0;Array arrays;uint64_t bytes=0;Ref<ArrayMesh> fixed;uint32_t stream_offset=0,stream_vertices=0;};
    struct Surface {Ref<Material> material;bool tangents=false;std::vector<Level> levels;};
    struct Source {std::vector<Surface> surfaces;bool usable=false;uint64_t stream_group=0;String reason;};
    mutable String material_reason;
    struct Parent {bool valid=false,visible=false;Transform3D transform;};
    struct Page {
        uint64_t node=0,parent=0,source=0,version=0;Cell cell{};
        PackedFloat32Array buffer;Transform3D transform,parent_transform;
        AABB bounds;double scale=1;bool shadow=false;
    };
    struct Selection {uint64_t page=0,version=0,signature=0;};
    struct Batch {
        uint64_t version=0,built=0,failed=0;std::set<uint64_t> pages;
        uint64_t node=0,charge=0;
        std::vector<Selection> selected;bool active=false,stale=false;
    };
    struct Part {Array surfaces;TypedArray<Transform3D> poses;};
    struct PreparedSurface {size_t group=0;Array arrays;};
    struct PreparedPage {PackedFloat32Array buffer;Transform3D transform;std::vector<PreparedSurface> surfaces;};
    struct Work {Vector3 origin;size_t groups=0;std::vector<PreparedPage> pages;};
    struct Result {std::vector<Array> surfaces;bool valid=true;uint64_t usec=0;};
    struct Pending {
        Cell cell{};uint64_t version=0,reserve=0,payload=0;
        std::vector<Selection> selected;std::vector<Ref<Material>> materials;
    };
    using ViewKey=std::tuple<uint64_t,int,int,int,int,int>;
    struct ViewBucket {uint64_t node=0,bytes=0,used=0;bool active=false;std::vector<std::pair<uint64_t,int>> planned,members;AABB bounds;};
    struct ViewSource {std::vector<uint64_t> planned,represented;bool rejected=false;};
    std::map<ViewKey,ViewBucket> view_buckets;
    std::map<uint64_t,ViewSource> view_sources;
    bool view_instancing=false;
    bool stream_instancing=false;
    Ref<ImageTexture> geometry_stream;
    bool complete_clusters=false;
    uint64_t cache_limit=CACHE_LIMIT;
    uint64_t fixed_bytes=0,view_bytes=0,view_allowance=0,view_usec=0,view_deferred=0;
    NativeModelHorizon *owner;
    uint64_t root=0;
    Callable draw_callback;
    Ref<NativePackMesh> compiler;
    Ref<StandardMaterial3D> standard_defaults;
    std::map<uint64_t,Source> sources;
    std::map<uint64_t,Parent> parents;
    std::map<uint64_t,uint64_t> node_pages;
    std::map<uint64_t,Page> pages;
    std::map<Cell,Batch> batches;
    std::deque<std::pair<uint64_t,uint64_t>> retired;
    uint64_t source_bytes=0,page_bytes=0,resident_bytes=0,retired_bytes=0,pending_reserve=0;
    uint64_t jobs=0,published=0,discarded=0,last_worker_us=0,next_scan=0,next_stats=0;
    uint64_t edit_invalidations=0,lod_invalidations=0,capacity_evictions=0;
    std::mutex mutex;std::condition_variable wake;std::thread worker;
    bool stopping=false,work_ready=false,result_ready=false,inflight=false,memory_pressure=false;
    Work work;Result result;Pending pending;

    static MultiMeshInstance3D *page_node(const Page &p){return Object::cast_to<MultiMeshInstance3D>(ObjectDB::get_instance(p.node));}
    static uint64_t buffer_charge(const Page &p){return uint64_t(p.buffer.size())*4+512;}
    static bool supported(const Array &a){
        if(a.size()!=Mesh::ARRAY_MAX)return false;
        for(int channel=0;channel<Mesh::ARRAY_MAX;++channel)
            if(channel!=Mesh::ARRAY_VERTEX&&channel!=Mesh::ARRAY_NORMAL&&channel!=Mesh::ARRAY_TANGENT&&channel!=Mesh::ARRAY_TEX_UV&&channel!=Mesh::ARRAY_TEX_UV2&&channel!=Mesh::ARRAY_COLOR&&channel!=Mesh::ARRAY_INDEX&&a[channel].get_type()!=Variant::NIL)return false;
        if(a[Mesh::ARRAY_VERTEX].get_type()!=Variant::PACKED_VECTOR3_ARRAY||a[Mesh::ARRAY_NORMAL].get_type()!=Variant::PACKED_VECTOR3_ARRAY||a[Mesh::ARRAY_TEX_UV].get_type()!=Variant::PACKED_VECTOR2_ARRAY||a[Mesh::ARRAY_TEX_UV2].get_type()!=Variant::PACKED_VECTOR2_ARRAY||a[Mesh::ARRAY_COLOR].get_type()!=Variant::PACKED_COLOR_ARRAY)return false;
        const PackedVector3Array v=a[Mesh::ARRAY_VERTEX],n=a[Mesh::ARRAY_NORMAL];
        const PackedVector2Array uv=a[Mesh::ARRAY_TEX_UV],pbr=a[Mesh::ARRAY_TEX_UV2];const PackedColorArray colors=a[Mesh::ARRAY_COLOR];
        if(v.is_empty()||n.size()!=v.size()||uv.size()!=v.size()||pbr.size()!=v.size()||colors.size()!=v.size())return false;
        if(a[Mesh::ARRAY_TANGENT].get_type()!=Variant::NIL){if(a[Mesh::ARRAY_TANGENT].get_type()!=Variant::PACKED_FLOAT32_ARRAY)return false;PackedFloat32Array t=a[Mesh::ARRAY_TANGENT];if(t.size()!=v.size()*4)return false;}
        return true;
    }
    // Compact existing LOD indices during preparation, not during player frames.
    // A far batch must not duplicate every unused full-detail source vertex.
    static Array compact(const Array &a,const PackedInt32Array &indices){
        const PackedVector3Array sv=a[Mesh::ARRAY_VERTEX],sn=a[Mesh::ARRAY_NORMAL];
        const PackedVector2Array su=a[Mesh::ARRAY_TEX_UV],sp=a[Mesh::ARRAY_TEX_UV2];const PackedColorArray sc=a[Mesh::ARRAY_COLOR];
        PackedFloat32Array st;if(a[Mesh::ARRAY_TANGENT].get_type()!=Variant::NIL)st=a[Mesh::ARRAY_TANGENT];
        const int count=indices.is_empty()?sv.size():indices.size();if(count%3)return {};
        std::vector<int> mapping(size_t(sv.size()),-1);PackedVector3Array v,n;PackedVector2Array uv,pbr;PackedColorArray color;PackedFloat32Array tangent;PackedInt32Array ix;ix.resize(count);
        for(int i=0;i<count;++i){
            const int from=indices.is_empty()?i:indices[i];if(from<0||from>=sv.size())return {};
            int &to=mapping[size_t(from)];
            if(to<0){if(!sv[from].is_finite()||!sn[from].is_finite())return {};to=v.size();v.push_back(sv[from]);n.push_back(sn[from]);uv.push_back(su[from]);pbr.push_back(sp[from]);color.push_back(sc[from]);if(!st.is_empty())for(int c=0;c<4;++c)tangent.push_back(st[from*4+c]);}
            ix.set(i,to);
        }
        Array out;out.resize(Mesh::ARRAY_MAX);out[Mesh::ARRAY_VERTEX]=v;out[Mesh::ARRAY_NORMAL]=n;out[Mesh::ARRAY_TEX_UV]=uv;out[Mesh::ARRAY_TEX_UV2]=pbr;out[Mesh::ARRAY_COLOR]=color;out[Mesh::ARRAY_INDEX]=ix;if(!st.is_empty())out[Mesh::ARRAY_TANGENT]=tangent;return out;
    }
    static uint64_t array_charge(const Array &a){if(a.is_empty())return 0;PackedVector3Array v=a[Mesh::ARRAY_VERTEX];PackedInt32Array ix=a[Mesh::ARRAY_INDEX];return uint64_t(v.size())*72+uint64_t(ix.size())*4;}
    static PackedInt32Array decode_lod(const PackedByteArray &bytes,int stride){
        PackedInt32Array out;if((stride!=2&&stride!=4)||bytes.size()%stride)return out;out.resize(bytes.size()/stride);
        for(int i=0;i<out.size();++i)out.set(i,stride==2?int(bytes.decode_u16(i*stride)):int(bytes.decode_u32(i*stride)));
        return out;
    }
    bool fixed_material(const Ref<Material> &material)const{
        material_reason="Unsupported material or shader";
        if(material.is_null()||material->get_next_pass().is_valid())return false;
        if(auto *shader=Object::cast_to<ShaderMaterial>(material.ptr())){
            if(shader->get_shader().is_null())return false;const String code=shader->get_shader()->get_code();
            return code.contains("uniform sampler2DArray surfaces")&&code.contains("ALBEDO = tint * texture(surfaces")&&code.contains("ROUGHNESS = UV2.x;")&&code.contains("METALLIC = UV2.y;")&&!code.contains("void vertex")&&!code.contains("INSTANCE_")&&!code.contains("MODEL_MATRIX")&&!code.contains("ALPHA");
        }
        auto *standard=Object::cast_to<StandardMaterial3D>(material.ptr());if(!standard)return false;
        // Keep the original material resource, shader and texture bindings.
        // Only ordinary opaque UV materials are coordinate-independent after
        // baking poses. World/local triplanar, fades, deformation, transparency
        // and all other non-default features retain their canonical renderer.
        const auto properties=standard->get_property_list();
        for(int i=0;i<properties.size();++i){const Dictionary property=properties[i];if(!(int64_t(property["usage"])&PROPERTY_USAGE_STORAGE))continue;
            const String name=property["name"];
            if(stream_instancing){
                static const std::set<String> pbr{"metallic_texture","metallic_texture_channel","roughness_texture","roughness_texture_channel","normal_enabled","normal_texture","normal_scale","texture_filter","emission_enabled","emission","emission_texture","emission_operator","emission_energy_multiplier"};
                if(name.begins_with("metadata/")||pbr.count(name))continue;
            }
            if(name=="resource_name"||name=="resource_local_to_scene"||name=="resource_scene_unique_id"||name=="albedo_color"||name=="albedo_texture"||name=="metallic"||name=="roughness"||name=="metallic_specular"||name=="cull_mode")continue;
            if(standard->get(name)!=standard_defaults->get(name)){material_reason="Non-default "+name+String(": ")+standard->get(name).stringify();return false;}
        }return true;
    }
    Ref<ShaderMaterial> stream_material(const Ref<Material> &source,const String &vertex,std::map<String,Ref<Shader>> &shared){
        String code;std::map<String,Variant> values;
        if(auto *original=Object::cast_to<ShaderMaterial>(source.ptr())){
            code=original->get_shader()->get_code();const Array uniforms=original->get_shader()->get_shader_uniform_list();
            for(int i=0;i<uniforms.size();++i){const Dictionary uniform=uniforms[i];const String name=uniform["name"];values[name]=original->get_shader_parameter(name);}
        }else if(auto *standard=Object::cast_to<StandardMaterial3D>(source.ptr())){
            // Original 0BSD opaque PBR variant using documented spatial outputs.
            // Preserve each original map/filter/channel, not an albedo-only proxy.
            static const char *filters[]={"filter_nearest","filter_linear","filter_nearest_mipmap","filter_linear_mipmap","filter_nearest_mipmap_anisotropic","filter_linear_mipmap_anisotropic"};
            const int filter=int64_t(standard->get("texture_filter"));if(filter<0||filter>=6)return {};
            const int culling=int64_t(standard->get("cull_mode"));
            code="shader_type spatial;\nrender_mode diffuse_burley, specular_schlick_ggx, "+String(culling==0?"cull_back":culling==1?"cull_front":"cull_disabled")+";\n";
            code+="uniform vec4 tf_albedo : source_color;\nuniform float tf_roughness;\nuniform float tf_metallic;\nuniform float tf_specular;\n";
            values["tf_albedo"]=standard->get("albedo_color");values["tf_roughness"]=standard->get("roughness");values["tf_metallic"]=standard->get("metallic");values["tf_specular"]=standard->get("metallic_specular");
            String fragment="void fragment() {\nALBEDO=tf_albedo.rgb;ROUGHNESS=tf_roughness;METALLIC=tf_metallic;SPECULAR=tf_specular;\n";
            auto texture=[&](const String &property,const String &name,const String &hint){Ref<Texture2D> image=standard->get(property);if(image.is_null())return false;
                code+="uniform sampler2D "+name+" : "+hint+filters[filter]+", repeat_enable;\n";values[name]=image;return true;};
            if(texture("albedo_texture","tf_color_map","source_color, "))fragment+="ALBEDO*=texture(tf_color_map,UV).rgb;\n";
            for(const auto &pair:{std::make_pair(String("roughness"),String("ROUGHNESS")),std::make_pair(String("metallic"),String("METALLIC"))}){
                const String name="tf_"+pair.first+"_map";
                if(texture(pair.first+String("_texture"),name,"")){const int channel=int64_t(standard->get(pair.first+String("_texture_channel")));
                    if(channel<0||channel>4)return {};fragment+=pair.second+String("*=")+(channel==4?String("dot(texture(")+name+",UV).rgb,vec3(0.3333333333))":String("texture(")+name+",UV)."+String(channel==0?"r":channel==1?"g":channel==2?"b":"a"))+";\n";}
            }
            if(bool(standard->get("normal_enabled"))&&texture("normal_texture","tf_normal_map","hint_normal, ")){
                code+="uniform float tf_normal_scale;\n";values["tf_normal_scale"]=standard->get("normal_scale");fragment+="NORMAL_MAP=texture(tf_normal_map,UV).rgb;NORMAL_MAP_DEPTH=tf_normal_scale;\n";
            }
            if(bool(standard->get("emission_enabled"))){
                if(bool(ProjectSettings::get_singleton()->get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))return {};
                code+="uniform vec4 tf_emission : source_color;\nuniform float tf_emission_energy;\n";values["tf_emission"]=standard->get("emission");values["tf_emission_energy"]=standard->get("emission_energy_multiplier");
                fragment+="EMISSION=tf_emission.rgb;\n";
                if(texture("emission_texture","tf_emission_map","source_color, "))fragment+="EMISSION"+String(int64_t(standard->get("emission_operator"))==0?"+=":"*=")+"texture(tf_emission_map,UV).rgb;\n";
                fragment+="EMISSION*=tf_emission_energy;\n";
            }
            code+=fragment+"}\n";
        }else return {};
        code+=vertex;auto found=shared.find(code);if(found==shared.end()){Ref<Shader> shader;shader.instantiate();shader->set_code(code);found=shared.emplace(code,shader).first;}
        Ref<ShaderMaterial> material;material.instantiate();material->set_shader(found->second);for(const auto &value:values)material->set_shader_parameter(value.first,value.second);
        material->set_shader_parameter("tf_model_geometry",geometry_stream);return material;
    }
    static void complete_standard_channels(Array &arrays){
        const PackedVector3Array vertices=arrays[Mesh::ARRAY_VERTEX];
        for(int channel:{int(Mesh::ARRAY_TEX_UV),int(Mesh::ARRAY_TEX_UV2)})if(arrays[channel].get_type()==Variant::NIL){PackedVector2Array uv;uv.resize(vertices.size());arrays[channel]=uv;}
        if(arrays[Mesh::ARRAY_COLOR].get_type()==Variant::NIL){PackedColorArray colors;colors.resize(vertices.size());colors.fill(Color(1,1,1,1));arrays[Mesh::ARRAY_COLOR]=colors;}
    }
    bool source_room(uint64_t bytes,size_t rank){
        if(bytes>SOURCE_LIMIT)return false;
        while(source_bytes+bytes>SOURCE_LIMIT){
            Level *victim=nullptr;size_t worst_rank=rank;uint64_t worst_bytes=bytes;
            // All assets compete together. Filling each asset's near levels
            // first used to starve later assets' tiny far LODs entirely.
            for(auto &entry:sources)for(auto &surface:entry.second.surfaces)
                for(size_t i=0;i<surface.levels.size();++i){auto &level=surface.levels[i];const size_t candidate=surface.levels.size()-1-i;
                    if(level.bytes&&(candidate>worst_rank||(candidate==worst_rank&&level.bytes>worst_bytes))){victim=&level;worst_rank=candidate;worst_bytes=level.bytes;}}
            if(!victim)return false;source_bytes-=victim->bytes;victim->bytes=0;victim->arrays.clear();
        }return true;
    }
    void capture_source(const Ref<Mesh> &mesh){
        const uint64_t id=mesh->get_instance_id();if(sources.count(id))return;
        Source &staged=sources[id];staged.reason="Unsupported mesh or arrays";bool valid=mesh->get_surface_count()>0&&mesh->get_surface_count()<=16;
        // The canonical page still owns every shadow pass, including imported
        // shadow meshes. This color-only batch reads the main surface LODs.
        Ref<ArrayMesh> array_mesh=mesh;if(array_mesh.is_null()||array_mesh->get_blend_shape_count())valid=false;
        for(int s=0;valid&&s<mesh->get_surface_count();++s){
            valid=fixed_material(mesh->surface_get_material(s))&&array_mesh->surface_get_primitive_type(s)==Mesh::PRIMITIVE_TRIANGLES;
            if(!valid)staged.reason=material_reason;
            if(valid&&uint64_t(array_mesh->surface_get_array_len(s))*72>8*MIB){valid=false;staged.reason="Surface exceeds 8 MiB preparation bound";}
        }
        for(int s=0;valid&&s<mesh->get_surface_count();++s){
            Array original=array_mesh->surface_get_arrays(s);
            if(original.size()==Mesh::ARRAY_MAX&&Object::cast_to<StandardMaterial3D>(mesh->surface_get_material(s).ptr()))complete_standard_channels(original);
            if(!supported(original)){valid=false;break;}
            staged.surfaces.emplace_back();auto &surface=staged.surfaces.back();surface.material=mesh->surface_get_material(s);surface.tangents=original[Mesh::ARRAY_TANGENT].get_type()!=Variant::NIL;
            PackedInt32Array base;if(original[Mesh::ARRAY_INDEX].get_type()!=Variant::NIL)base=original[Mesh::ARRAY_INDEX];
            std::vector<std::pair<double,PackedInt32Array>> levels{{0,base}};
            const Dictionary data=RenderingServer::get_singleton()->mesh_get_surface(mesh->get_rid(),s);
            const Array lods=data.get("lods",Array());
            const int stride=RenderingServer::get_singleton()->mesh_surface_get_format_index_stride(BitField<RenderingServer::ArrayFormat>(int64_t(data.get("format",0))),int(PackedVector3Array(original[Mesh::ARRAY_VERTEX]).size()));
            for(int i=0;i<lods.size();++i){const Dictionary lod=lods[i];const double error=lod.get("edge_length",0.0);const PackedByteArray bytes=lod.get("index_data",PackedByteArray());auto ix=decode_lod(bytes,stride);if(error>0&&std::isfinite(error)&&!ix.is_empty())levels.emplace_back(error,std::move(ix));}
            std::sort(levels.begin(),levels.end(),[](const auto &a,const auto &b){return a.first<b.first;});
            surface.levels.resize(levels.size());
            // Reserve compact far levels first; missing near levels use originals.
            for(int i=int(levels.size())-1;i>=0;--i){
                auto &level=surface.levels[size_t(i)];level.error=levels[size_t(i)].first;
                Array packed=compact(original,levels[size_t(i)].second);const uint64_t bytes=array_charge(packed);
                if(bytes&&source_room(bytes,levels.size()-1-size_t(i))){level.arrays=packed;level.bytes=bytes;source_bytes+=bytes;}
            }
        }
        if(valid){staged.usable=true;staged.reason=String();}
        else {for(const auto &surface:staged.surfaces)for(const auto &level:surface.levels)source_bytes-=level.bytes;staged.surfaces.clear();}
    }
    std::vector<int> levels_for(const Page &page,const Vector3 &eye,double metric)const{
        std::vector<int> selected;auto found=sources.find(page.source);if(found==sources.end()||!found->second.usable)return selected;
        const Vector3 end=page.bounds.get_end();
        const Vector3 close(std::clamp(eye.x,page.bounds.position.x,end.x),std::clamp(eye.y,page.bounds.position.y,end.y),std::clamp(eye.z,page.bounds.position.z,end.z));
        const double distance=eye.distance_to(close),factor=metric*page.scale;
        for(const auto &surface:found->second.surfaces){
            int tier=0;for(size_t i=1;i<surface.levels.size();++i)if(metric>0&&distance>surface.levels[i].error*factor)tier=int(i);
            if(surface.levels[size_t(tier)].arrays.is_empty()){selected.clear();return selected;}selected.push_back(tier);
        }return selected;
    }
    static uint64_t signature(const std::vector<int> &levels){uint64_t hash=1469598103934665603ULL;for(int level:levels)hash=(hash^uint64_t(level+1))*1099511628211ULL;return hash;}
    static bool original_appearance(MultiMeshInstance3D *node){return node&&node->get_material_override().is_null()&&node->get_material_overlay().is_null()&&node->get_layer_mask()==1&&node->get_visibility_range_begin()==0&&node->get_visibility_range_end()==0&&node->get_lod_bias()==1;}
    void apply(Page &page,bool merged){
        auto *node=page_node(page);if(!node)return;const auto multi=node->get_multimesh();if(multi.is_null())return;
        const RID base=merged&&!page.shadow?RID():multi->get_rid();if(node->get_base()!=base)node->set_base(base);
        const auto shadow=page.shadow?(merged?GeometryInstance3D::SHADOW_CASTING_SETTING_SHADOWS_ONLY:GeometryInstance3D::SHADOW_CASTING_SETTING_ON):GeometryInstance3D::SHADOW_CASTING_SETTING_OFF;
        if(node->get_cast_shadows_setting()!=shadow)node->set_cast_shadows_setting(shadow);
    }
    Node3D *cluster_root(){
        auto *parent=Object::cast_to<Node3D>(ObjectDB::get_instance(root));
        if(!parent){parent=memnew(Node3D);parent->set_name("ModelMaterialClusters");owner->get_parent()->add_child(parent);root=parent->get_instance_id();}return parent;
    }
    void show_view(ViewBucket &bucket,bool enabled){
        if(bucket.active==enabled)return;bucket.active=enabled;
        if(auto *node=Object::cast_to<MultiMeshInstance3D>(ObjectDB::get_instance(bucket.node))){const auto multi=node->get_multimesh();if(multi.is_valid())node->set_base(enabled?multi->get_rid():RID());node->set_visible(enabled);}
    }
    auto view_begin(uint64_t source){return view_buckets.lower_bound(ViewKey{source,std::numeric_limits<int>::min(),std::numeric_limits<int>::min(),std::numeric_limits<int>::min(),0,0});}
    uint64_t view_group(const Page &page)const{return stream_instancing?sources.at(page.source).stream_group:page.source;}
    void invalidate_views(uint64_t source,bool geometry){
        for(auto it=view_begin(source);it!=view_buckets.end()&&std::get<0>(it->first)==source;++it){show_view(it->second,false);if(geometry)it->second.members.clear();}
        auto found=view_sources.find(source);if(found==view_sources.end())return;
        for(uint64_t id:found->second.represented){auto p=pages.find(id);if(p!=pages.end())apply(p->second,false);}found->second.represented.clear();
    }
    void prepare_geometry_stream(){
        // Original 0BSD vertex pulling: different fixed models share the same
        // 64-triangle primitive. Immutable source attributes live once in a
        // float texture; each instance supplies its existing pose and slice.
        // This removes geometry bindings across assets without CPU re-merging
        // vertices or changing any authored triangle or existing LOD decision.
        // Compatibility packs instance custom floats to half precision, which
        // cannot address this immutable stream exactly. Leave originals there.
        if(RenderingServer::get_singleton()->get_current_rendering_method()=="gl_compatibility")return;
        struct Slice {uint64_t source;size_t surface,level,rank;uint32_t vertices;};
        std::vector<Slice> slices;uint64_t vertices=0;
        for(auto &entry:sources){auto &source=entry.second;
            if(!source.usable)continue;
            for(size_t s=0;s<source.surfaces.size();++s){auto &surface=source.surfaces[s];
            for(size_t i=0;i<surface.levels.size();++i){auto &level=surface.levels[i];if(!level.bytes)continue;
                const PackedInt32Array indices=level.arrays[Mesh::ARRAY_INDEX];
                if(!indices.is_empty())slices.push_back({entry.first,s,i,surface.levels.size()-1-i,uint32_t(indices.size())});
            }}
        }
        std::sort(slices.begin(),slices.end(),[](const Slice &a,const Slice &b){return std::tie(a.rank,a.vertices,a.source,a.surface,a.level)<std::tie(b.rank,b.vertices,b.source,b.surface,b.level);});
        std::vector<Slice> admitted;
        for(const auto &slice:slices){const uint64_t bytes=(vertices+slice.vertices)*80;
            // Three copies cover preparation staging, retained image and GPU.
            // Leave a bounded working set for nodes and compact pose buffers.
            if(bytes>48*MIB||charged()+bytes*3+16*MIB>cache_limit)continue;
            admitted.push_back(slice);vertices+=slice.vertices;
        }
        if(!vertices)return;
        const uint64_t texels=vertices*5,height=(texels+1023)/1024;
        PackedFloat32Array packed;packed.resize(1024*height*4);packed.fill(0);float *out=packed.ptrw();uint32_t cursor=0;
        for(const auto &slice:admitted){auto &source=sources.at(slice.source);auto &level=source.surfaces[slice.surface].levels[slice.level];
            const auto &a=level.arrays;const PackedVector3Array positions=a[Mesh::ARRAY_VERTEX],normals=a[Mesh::ARRAY_NORMAL];
            const PackedVector2Array uv=a[Mesh::ARRAY_TEX_UV],pbr=a[Mesh::ARRAY_TEX_UV2];const PackedColorArray colors=a[Mesh::ARRAY_COLOR];const PackedInt32Array indices=a[Mesh::ARRAY_INDEX];
            PackedFloat32Array tangents;if(a[Mesh::ARRAY_TANGENT].get_type()!=Variant::NIL)tangents=a[Mesh::ARRAY_TANGENT];
            level.stream_offset=cursor;level.stream_vertices=slice.vertices;
            for(int i=0;i<indices.size();++i){const int index=indices[i];float *v=out+uint64_t(cursor)*4;const auto &p=positions[index];const auto &n=normals[index];const auto &c=colors[index];
                v[0]=p.x;v[1]=p.y;v[2]=p.z;v[3]=n.x;v[4]=n.y;v[5]=n.z;v[6]=uv[index].x;v[7]=uv[index].y;
                v[8]=pbr[index].x;v[9]=pbr[index].y;v[10]=c.r;v[11]=c.g;v[12]=c.b;v[13]=c.a;
                if(!tangents.is_empty())for(int t=0;t<4;++t)v[14+t]=tangents[index*4+t];else {v[14]=1;v[17]=1;}cursor+=5;
            }
        }
        Ref<Image> image=Image::create_from_data(1024,int(height),false,Image::FORMAT_RGBAF,packed.to_byte_array());
        geometry_stream=ImageTexture::create_from_image(image);fixed_bytes+=uint64_t(height)*1024*16*3;
        const String vertex=R"TF(
uniform sampler2D tf_model_geometry : filter_nearest, repeat_disable;
vec4 tf_model_vertex(int address) { return texelFetch(tf_model_geometry,ivec2(address%1024,address/1024),0); }
void vertex() {
    int index=VERTEX_ID<int(INSTANCE_CUSTOM.y)?VERTEX_ID:0;
    int address=int(INSTANCE_CUSTOM.x)+index*5;
    vec4 a=tf_model_vertex(address);vec4 b=tf_model_vertex(address+1);
    vec4 c=tf_model_vertex(address+2);vec4 d=tf_model_vertex(address+3);vec4 e=tf_model_vertex(address+4);
    VERTEX=a.xyz;NORMAL=vec3(a.w,b.xy);UV=b.zw;UV2=c.xy;COLOR=vec4(c.zw,d.xy);
    TANGENT=vec3(d.zw,e.x);BINORMAL=cross(NORMAL,TANGENT)*e.y;
}
)TF";
        std::map<uint64_t,Ref<ArrayMesh>> meshes;std::map<String,Ref<Shader>> shaders;std::map<std::vector<uint64_t>,uint64_t> groups;
        for(auto &entry:sources){auto &source=entry.second;if(!source.usable)continue;bool ready=true;
            std::vector<uint64_t> materials;
            for(auto &surface:source.surfaces){
            const uint64_t material_id=surface.material->get_instance_id();materials.push_back(material_id);auto found=meshes.find(material_id);
            if(found==meshes.end()){
                Ref<ShaderMaterial> material=stream_material(surface.material,vertex,shaders);if(material.is_null()){ready=false;break;}
                Array arrays;arrays.resize(Mesh::ARRAY_MAX);PackedVector3Array points,normals;PackedVector2Array uv;PackedColorArray color;
                points.resize(192);normals.resize(192);normals.fill(Vector3(0,1,0));uv.resize(192);color.resize(192);color.fill(Color(1,1,1,1));
                arrays[Mesh::ARRAY_VERTEX]=points;arrays[Mesh::ARRAY_NORMAL]=normals;arrays[Mesh::ARRAY_TEX_UV]=uv;arrays[Mesh::ARRAY_TEX_UV2]=uv;arrays[Mesh::ARRAY_COLOR]=color;
                Ref<ArrayMesh> mesh;mesh.instantiate();mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES,arrays);mesh->surface_set_material(0,material);
                found=meshes.emplace(material_id,mesh).first;fixed_bytes+=64*1024;
            }
            for(auto &level:surface.levels)if(level.stream_vertices)level.fixed=found->second;
            }
            if(!ready){for(auto &surface:source.surfaces)for(auto &level:surface.levels)level.fixed.unref();continue;}
            auto group=groups.emplace(materials,entry.first);source.stream_group=group.first->second;
            view_sources.emplace(source.stream_group,ViewSource());
        }
    }
    void prepare_view_meshes(){
        if(stream_instancing){prepare_geometry_stream();return;}
        // One GPU mesh per existing surface LOD, shared by every spatial bucket.
        // All geometry preparation happens during world loading. Runtime changes
        // only upload compact instance transforms; vertices are never duplicated
        // once per cell or per placed object.
        for(auto &entry:sources)if(entry.second.usable){view_sources.emplace(entry.first,ViewSource());
            for(auto &surface:entry.second.surfaces)for(auto &level:surface.levels)if(level.bytes){
                const uint64_t charge=level.bytes*3+4096;if(charged()+charge>cache_limit)continue;
                level.fixed.instantiate();level.fixed->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES,level.arrays);level.fixed->surface_set_material(0,surface.material);fixed_bytes+=charge;
            }
        }
    }
    void validate_views(){
        const uint64_t begin=Time::get_singleton()->get_ticks_usec(),deadline=begin+1500;
        Vector3 eye;double metric=0;auto *camera=view(eye,metric);
        if(!camera||!bool(owner->get_meta("model_material_clusters_enabled",true))){for(auto &source:view_sources)invalidate_views(source.first,false);view_usec=Time::get_singleton()->get_ticks_usec()-begin;return;}
        const auto planes=camera->get_frustum();const Vector3 interior=eye-camera->get_global_basis().get_column(2)*((camera->get_near()+camera->get_far())*.5);
        for(auto &entry:parents){auto *node=Object::cast_to<Node3D>(ObjectDB::get_instance(entry.first));entry.second.valid=node&&node->is_inside_tree();if(entry.second.valid){entry.second.visible=node->is_visible_in_tree();entry.second.transform=node->get_global_transform();}}
        for(auto &entry:view_buckets)entry.second.planned.clear();
        for(auto &entry:view_sources){entry.second.planned.clear();entry.second.rejected=false;}
        for(const auto &entry:pages){const auto &page=entry.second;const auto parent=parents.find(page.parent);
            if(parent==parents.end()||!parent->second.valid||!parent->second.visible||parent->second.transform!=page.parent_transform)continue;
            bool visible=true;const Vector3 end=page.bounds.get_end();
            // A conservative four-metre halo reduces membership churn while
            // the original per-page LOD decision remains exact. Entirely hidden
            // pages are excluded with six native plane tests, not scene calls.
            for(int i=0;i<planes.size();++i){const Plane plane=planes[i];const bool positive=plane.distance_to(interior)>0;
                Vector3 support;for(int axis=0;axis<3;++axis)support[axis]=(plane.normal[axis]>0)==positive?end[axis]:page.bounds.position[axis];
                const double distance=plane.distance_to(support);if(positive?distance< -4.0:distance>4.0){visible=false;break;}}
            if(!visible)continue;
            const auto levels=levels_for(page,eye,metric);if(levels.empty())continue;const auto &source=sources.at(page.source);bool complete=true;
            for(size_t s=0;s<levels.size();++s)if(source.surfaces[s].levels[size_t(levels[s])].fixed.is_null())complete=false;
            if(!complete)continue;
            const uint64_t group=view_group(page);if(!group)continue;
            auto &state=view_sources[group];state.planned.push_back(entry.first);
            const Vector3 origin=page.transform.origin;const int cx=int(std::floor(origin.x/512)),cy=int(std::floor(origin.y/512)),cz=int(std::floor(origin.z/512));
            for(size_t s=0;s<levels.size();++s){const ViewKey key{group,cx,cy,cz,int(s),stream_instancing?0:levels[s]};
                auto found=view_buckets.find(key);if(found==view_buckets.end()){
                    if(view_buckets.size()>=4096||charged()+256>view_allowance){state.rejected=true;break;}found=view_buckets.emplace(key,ViewBucket()).first;}
                auto &bucket=found->second;bucket.bounds=bucket.planned.empty()?page.bounds:bucket.bounds.merge(page.bounds);bucket.planned.emplace_back(entry.first,levels[s]);bucket.used=begin;
            }
        }
        for(auto &source:view_sources){auto &state=source.second;bool changed=state.planned!=state.represented;
            for(auto it=view_begin(source.first);it!=view_buckets.end()&&std::get<0>(it->first)==source.first;++it)if((!it->second.planned.empty()||it->second.active)&&it->second.planned!=it->second.members)changed=true;
            if(!changed&&!state.rejected)continue;
            invalidate_views(source.first,false);
            if(state.rejected||Time::get_singleton()->get_ticks_usec()>=deadline){++view_deferred;continue;}
            bool ready=true;
            for(auto it=view_begin(source.first);it!=view_buckets.end()&&std::get<0>(it->first)==source.first;++it){auto &entry=*it;auto &bucket=entry.second;
                if(bucket.planned.empty())continue;
                if(bucket.planned==bucket.members&&bucket.node)continue;
                int64_t count=0;for(const auto &member:bucket.planned){const auto &page=pages.at(member.first);const auto &level=sources.at(page.source).surfaces[size_t(std::get<4>(entry.first))].levels[size_t(member.second)];count+=page.buffer.size()/12*(stream_instancing?(level.stream_vertices+191)/192:1);}
                const int stride=stream_instancing?16:12;
                const uint64_t charge=uint64_t(count)*stride*4*3+(bucket.node?0:4096);
                if(count>(stream_instancing?16384:65536)||charged()-bucket.bytes+charge>view_allowance||Time::get_singleton()->get_ticks_usec()>=deadline){ready=false;break;}
                PackedFloat32Array buffer;buffer.resize(count*stride);float *out=buffer.ptrw();int64_t slot=0;
                const Vector3 origin(std::get<1>(entry.first)*512,std::get<2>(entry.first)*512,std::get<3>(entry.first)*512);
                for(const auto &member:bucket.planned){const auto &page=pages.at(member.first);const auto &level=sources.at(page.source).surfaces[size_t(std::get<4>(entry.first))].levels[size_t(member.second)];
                    for(int i=0;i<page.buffer.size()/12;++i){const float *p=page.buffer.ptr()+i*12;
                        Transform3D pose=page.transform*Transform3D(Basis(p[0],p[1],p[2],p[4],p[5],p[6],p[8],p[9],p[10]),Vector3(p[3],p[7],p[11]));pose.origin-=origin;
                        const uint32_t pieces=stream_instancing?(level.stream_vertices+191)/192:1;
                        for(uint32_t piece=0;piece<pieces;++piece){
                            for(int row=0;row<3;++row){for(int column=0;column<3;++column)out[slot*stride+row*4+column]=pose.basis[row][column];out[slot*stride+row*4+3]=pose.origin[row];}
                            if(stream_instancing){out[slot*stride+12]=level.stream_offset+piece*192*5;out[slot*stride+13]=std::min(uint32_t(192),level.stream_vertices-piece*192);out[slot*stride+14]=0;out[slot*stride+15]=0;}++slot;
                        }
                    }
                }
                auto *node=Object::cast_to<MultiMeshInstance3D>(ObjectDB::get_instance(bucket.node));
                if(!node){node=memnew(MultiMeshInstance3D);node->set_name("ModelViewBucket");node->hide();cluster_root()->add_child(node);node->set_as_top_level(true);node->set_global_transform(Transform3D(Basis(),origin));node->set_cast_shadows_setting(GeometryInstance3D::SHADOW_CASTING_SETTING_OFF);
                    // This callback follows the scene's ordinary transform
                    // flush. Publish a new bucket's frame before showing it.
                    node->force_update_transform();
                    node->set_meta("view_source_id",int64_t(source.first));
                    Ref<MultiMesh> multi;multi.instantiate();multi->set_transform_format(MultiMesh::TRANSFORM_3D);multi->set_use_custom_data(stream_instancing);
                    const auto &member=bucket.planned.front();multi->set_mesh(sources.at(pages.at(member.first).source).surfaces[size_t(std::get<4>(entry.first))].levels[size_t(member.second)].fixed);node->set_multimesh(multi);node->set_base(RID());bucket.node=node->get_instance_id();view_bytes+=4096;}
                const auto multi=node->get_multimesh();multi->set_instance_count(int(count));multi->set_buffer(buffer);AABB local=bucket.bounds;local.position-=origin;multi->set_custom_aabb(local);
                view_bytes-=bucket.bytes;bucket.bytes=uint64_t(count)*stride*4*3;view_bytes+=bucket.bytes;bucket.members=bucket.planned;++published;
                PackedInt64Array represented_nodes;for(const auto &member:bucket.members)represented_nodes.push_back(int64_t(pages.at(member.first).node));node->set_meta("source_page_nodes",represented_nodes);
            }
            if(!ready){++view_deferred;continue;}
            for(auto it=view_begin(source.first);it!=view_buckets.end()&&std::get<0>(it->first)==source.first;++it)if(!it->second.planned.empty())show_view(it->second,true);
            for(uint64_t id:state.planned)apply(pages.at(id),true);state.represented=state.planned;
        }
        view_usec=Time::get_singleton()->get_ticks_usec()-begin;
    }
    void activate(Batch &batch,bool enabled){
        if(batch.active==enabled)return;batch.active=enabled;if(auto *node=Object::cast_to<MeshInstance3D>(ObjectDB::get_instance(batch.node)))node->set_visible(enabled);
        for(const auto &entry:batch.selected){auto p=pages.find(entry.page);if(p!=pages.end())apply(p->second,enabled);}
    }
    void retire(Batch &batch){activate(batch,false);if(batch.node){retired.emplace_back(batch.node,batch.charge);retired_bytes+=batch.charge;resident_bytes-=batch.charge;batch.node=0;batch.charge=0;}batch.selected.clear();}
    void dirty(const Cell &cell){auto &batch=batches[cell];++batch.version;++edit_invalidations;activate(batch,false);batch.failed=0;batch.stale=true;next_scan=0;}
    void run_worker(){
        for(;;){
            Work input;{std::unique_lock<std::mutex> lock(mutex);wake.wait(lock,[&]{return stopping||work_ready;});if(stopping)return;input=std::move(work);work_ready=false;}
            const auto begin=std::chrono::steady_clock::now();Result output;
            std::vector<Part> parts(input.groups);
            for(const auto &page:input.pages)for(const auto &surface:page.surfaces){
                auto &part=parts[surface.group];
                for(int i=0;i<page.buffer.size()/12;++i){
                    const float *p=page.buffer.ptr()+i*12;
                    const Transform3D local(Basis(p[0],p[1],p[2],p[4],p[5],p[6],p[8],p[9],p[10]),Vector3(p[3],p[7],p[11]));
                    Transform3D pose=page.transform*local;const double det=pose.basis.determinant();
                    if(!pose.is_finite()||!std::isfinite(det)||std::abs(det)<1e-9)continue;
                    pose.origin-=input.origin;part.surfaces.push_back(surface.arrays);part.poses.push_back(pose);
                }
            }
            // Existing stateless geometry math; no node, material or GPU calls.
            for(const auto &part:parts){Array arrays=compiler->merge_transformed(part.surfaces,part.poses);if(arrays.is_empty()){output.valid=false;break;}output.surfaces.push_back(std::move(arrays));}
            output.usec=std::chrono::duration_cast<std::chrono::microseconds>(std::chrono::steady_clock::now()-begin).count();
            {std::lock_guard<std::mutex> lock(mutex);if(stopping)return;result=std::move(output);result_ready=true;}
        }
    }
    bool selections_current(const std::vector<Selection> &selected,const Vector3 &eye,double metric,bool visible)const{
        for(const auto &entry:selected){
            auto p=pages.find(entry.page);if(p==pages.end()||p->second.version!=entry.version)return false;
            auto parent=parents.find(p->second.parent);
            if(parent==parents.end()||!parent->second.valid||parent->second.transform!=p->second.parent_transform||(visible&&!parent->second.visible))return false;
            const auto tiers=levels_for(p->second,eye,metric);if(tiers.empty()||signature(tiers)!=entry.signature)return false;
        }return true;
    }
    bool selections_visible(const std::vector<Selection> &selected)const{
        // Geometry/LOD validation already ran in this main-thread callback.
        // Visibility uses the same immutable parent snapshot, without a second
        // pass allocating LOD vectors for every represented page.
        for(const auto &entry:selected){const auto &page=pages.at(entry.page);if(!parents.at(page.parent).visible)return false;}return true;
    }
    Camera3D *view(Vector3 &eye,double &metric)const{
        auto *viewport=owner->get_viewport();auto *camera=viewport?viewport->get_camera_3d():nullptr;
        if(!camera||camera->get_projection()!=Camera3D::PROJECTION_PERSPECTIVE)return nullptr;
        eye=camera->get_global_position();metric=0;
        if(viewport->get_mesh_lod_threshold()>0)metric=viewport->get_visible_rect().size.x*double(ProjectSettings::get_singleton()->get_setting("rendering/scaling_3d/scale",1.0))/(viewport->get_mesh_lod_threshold()*camera->get_camera_projection().get_lod_multiplier());
        return camera;
    }
    bool schedule(const Cell &cell,Batch &batch,const Vector3 &eye,double metric,uint64_t allowance,uint64_t deadline){
        struct Candidate {uint64_t id=0,bytes=0;std::vector<int> levels;};std::vector<Candidate> candidates;
        memory_pressure=false;
        if(charged()+512*1024>allowance){memory_pressure=true;return false;}
        for(uint64_t id:batch.pages){
            if(Time::get_singleton()->get_ticks_usec()>=deadline)return false;
            auto p=pages.find(id);if(p==pages.end())continue;const Page &page=p->second;auto *node=page_node(page);
            if(!original_appearance(node)||!node->is_visible_in_tree()||node->get_global_transform()!=page.transform)continue;
            auto levels=levels_for(page,eye,metric);if(levels.empty())continue;
            const Source &source=sources.at(page.source);uint64_t bytes=0;bool stable=true;
            const Vector3 end=page.bounds.get_end();const Vector3 close(std::clamp(eye.x,page.bounds.position.x,end.x),std::clamp(eye.y,page.bounds.position.y,end.y),std::clamp(eye.z,page.bounds.position.z,end.z));const double distance=eye.distance_to(close);
            for(size_t s=0;s<levels.size();++s){
                const auto &surface=source.surfaces[s];bytes+=surface.levels[size_t(levels[s])].bytes;
                if(metric>0)for(size_t level=1;level<surface.levels.size();++level)if(std::abs(distance-surface.levels[level].error*metric*page.scale)<8.0)stable=false;
            }
            if(!stable)continue;
            bytes*=uint64_t(page.buffer.size()/12);if(!bytes||bytes>JOB_LIMIT)continue;candidates.push_back({id,bytes,std::move(levels)});
        }
        std::sort(candidates.begin(),candidates.end(),[](const Candidate &a,const Candidate &b){return a.bytes==b.bytes?a.id<b.id:a.bytes<b.bytes;});
        Pending proposal;proposal.cell=cell;proposal.version=batch.version;
        std::map<MaterialKey,size_t> groups;Work input;uint64_t original_surfaces=0,parts=0;
        input.origin=Vector3(cell[0]*128,cell[1]*128,cell[2]*128);
        for(const auto &candidate:candidates){
            if(Time::get_singleton()->get_ticks_usec()>=deadline)return false;
            if(proposal.payload+candidate.bytes>JOB_LIMIT)continue;
            const Page &page=pages.at(candidate.id);const Source &source=sources.at(page.source);const size_t count=size_t(page.buffer.size()/12);
            if(parts+count*source.surfaces.size()>4096)continue;
            proposal.selected.push_back({candidate.id,page.version,signature(candidate.levels)});proposal.payload+=candidate.bytes;original_surfaces+=source.surfaces.size();
            PreparedPage prepared;prepared.buffer=page.buffer;prepared.transform=page.transform;
            for(size_t s=0;s<source.surfaces.size();++s){
                const auto &surface=source.surfaces[s];const MaterialKey key{surface.material->get_instance_id(),surface.tangents};
                auto found=groups.find(key);
                if(found==groups.end()){const size_t index=input.groups++;proposal.materials.push_back(surface.material);found=groups.emplace(key,index).first;}
                prepared.surfaces.push_back({found->second,surface.levels[size_t(candidate.levels[s])].arrays});parts+=count;
            }
            input.pages.push_back(std::move(prepared));
        }
        if(proposal.selected.size()<4||original_surfaces<input.groups+2||input.pages.empty())return false;
        proposal.reserve=proposal.payload*6+512*1024;
        if(charged()+proposal.reserve>allowance){memory_pressure=true;return false;}
        if(batch.node)retire(batch);
        pending=std::move(proposal);pending_reserve=pending.reserve;inflight=true;++jobs;
        if(!worker.joinable())worker=std::thread(&ModelMaterialClusters::run_worker,this);
        {std::lock_guard<std::mutex> lock(mutex);work=std::move(input);work_ready=true;}wake.notify_one();return true;
    }
public:
    Dictionary describe(uint64_t identity,uint64_t source_id)const{
        Dictionary out;auto source=sources.find(source_id);out["source_found"]=source!=sources.end();if(source==sources.end())return out;
        const auto &data=source->second;out["usable"]=data.usable;out["reason"]=data.reason;out["group"]=int64_t(data.stream_group);
        auto page=pages.find(identity);out["page_admitted"]=page!=pages.end();Vector3 eye;double metric=0;view(eye,metric);Array surfaces;
        for(const auto &surface:data.surfaces){Dictionary info;Array levels;int selected=0;
            if(page!=pages.end()){const auto &p=page->second;const auto end=p.bounds.get_end();const Vector3 close(std::clamp(eye.x,p.bounds.position.x,end.x),std::clamp(eye.y,p.bounds.position.y,end.y),std::clamp(eye.z,p.bounds.position.z,end.z));const double distance=eye.distance_to(close);
                info["distance"]=distance;info["lod_metric"]=metric;info["scale"]=p.scale;for(size_t i=1;i<surface.levels.size();++i)if(metric>0&&distance>surface.levels[i].error*metric*p.scale)selected=int(i);}
            for(const auto &level:surface.levels){Dictionary row;row["error"]=level.error;row["cpu_bytes"]=int64_t(level.bytes);row["gpu_ready"]=level.fixed.is_valid();row["stream_vertices"]=int64_t(level.stream_vertices);levels.push_back(row);}
            info["selected"]=selected;info["levels"]=levels;surfaces.push_back(info);
        }out["surfaces"]=surfaces;return out;
    }
    explicit ModelMaterialClusters(NativeModelHorizon *node,const Array &models):owner(node){
        stream_instancing=OS::get_singleton()->get_cmdline_user_args().has("--gpu-model-batches");
        view_instancing=stream_instancing||OS::get_singleton()->get_cmdline_user_args().has("--model-view-buckets");
        complete_clusters=!view_instancing&&OS::get_singleton()->get_cmdline_user_args().has("--complete-material-clusters");
        if(complete_clusters||stream_instancing)cache_limit=192*MIB;
        compiler.instantiate();standard_defaults.instantiate();for(int i=0;i<models.size();++i){Ref<Mesh> mesh=models[i];if(mesh.is_valid())capture_source(mesh);}
        for(auto &entry:sources){auto &source=entry.second;if(!source.usable)continue;for(const auto &surface:source.surfaces)
            if(std::none_of(surface.levels.begin(),surface.levels.end(),[](const Level &level){return level.bytes>0;}))source.usable=false;}
        if(view_instancing)prepare_view_meshes();
        draw_callback=Callable(owner,"advance").bind(0,0,1);
        RenderingServer::get_singleton()->connect("frame_pre_draw",draw_callback);
    }
    ~ModelMaterialClusters(){
        auto *server=RenderingServer::get_singleton();if(server&&server->is_connected("frame_pre_draw",draw_callback))server->disconnect("frame_pre_draw",draw_callback);
        {std::lock_guard<std::mutex> lock(mutex);stopping=true;}wake.notify_one();if(worker.joinable())worker.join();
        for(auto &entry:batches)activate(entry.second,false);
        for(auto &entry:view_sources)invalidate_views(entry.first,false);
        if(auto *node=Object::cast_to<Node3D>(ObjectDB::get_instance(root)))memdelete(node);
    }
    uint64_t charged()const{return source_bytes+page_bytes+resident_bytes+retired_bytes+pending_reserve+batches.size()*512+parents.size()*256+fixed_bytes+view_bytes+view_buckets.size()*256;}
    void remove(uint64_t identity){
        auto found=pages.find(identity);if(found==pages.end())return;
        if(view_instancing)invalidate_views(view_group(found->second),true);
        dirty(found->second.cell);apply(found->second,false);batches[found->second.cell].pages.erase(identity);page_bytes-=buffer_charge(found->second);node_pages.erase(found->second.node);pages.erase(found);
    }
    void update(uint64_t identity,MultiMeshInstance3D *node,const Ref<Mesh> &mesh,const PackedFloat32Array &buffer,bool shadow,uint64_t allowance){
        remove(identity);auto source=sources.find(mesh->get_instance_id());if(source==sources.end()||!source->second.usable||(stream_instancing&&!source->second.stream_group))return;
        if(charged()+uint64_t(buffer.size())*4+1024>std::min<uint64_t>(allowance,cache_limit))return;
        // Mirrored MultiMesh winding is renderer-specific. Preserve that exact
        // path instead of silently changing its face culling when batching.
        for(int i=0;i<buffer.size()/12;++i){const float *p=buffer.ptr()+i*12;const Basis basis(p[0],p[1],p[2],p[4],p[5],p[6],p[8],p[9],p[10]);if(basis.determinant()<0)return;}
        auto *parent=Object::cast_to<Node3D>(node->get_parent());if(!parent)return;
        Page page;page.node=node->get_instance_id();page.parent=parent->get_instance_id();page.parent_transform=parent->get_global_transform();page.source=mesh->get_instance_id();page.version=1;page.buffer=buffer;page.transform=node->get_global_transform();page.bounds=page.transform.xform(node->get_aabb());page.shadow=shadow;
        const auto scale=page.transform.basis.get_scale().abs();page.scale=std::max({scale.x,scale.y,scale.z})*node->get_lod_bias();
        parents[page.parent]={true,parent->is_visible_in_tree(),page.parent_transform};
        const Vector3 origin=page.transform.origin;page.cell={int(std::floor(origin.x/128)),int(std::floor(origin.y/128)),int(std::floor(origin.z/128))};
        const Cell cell=page.cell;page_bytes+=buffer_charge(page);node_pages[node->get_instance_id()]=identity;pages.emplace(identity,std::move(page));batches[cell].pages.insert(identity);dirty(cell);
        if(view_instancing)invalidate_views(view_group(pages.at(identity)),true);
    }
    void shadow_node(uint64_t identity,bool enabled){auto found=node_pages.find(identity);if(found!=node_pages.end())shadow(found->second,enabled);}
    void shadow(uint64_t identity,bool enabled){auto found=pages.find(identity);if(found==pages.end())return;found->second.shadow=enabled;
        if(view_instancing){const auto &represented=view_sources[view_group(found->second)].represented;apply(found->second,std::binary_search(represented.begin(),represented.end(),identity));return;}
        auto &batch=batches[found->second.cell];apply(found->second,batch.active&&std::any_of(batch.selected.begin(),batch.selected.end(),[identity](const Selection &s){return s.page==identity;}));}
    // A single pre-draw guard covers paused scenes, owner visibility and LOD
    // boundaries. It does no geometry allocation, upload, readback or worker wait.
    void validate(){
        if(view_instancing){validate_views();return;}
        Vector3 eye;double metric=0;auto *camera=view(eye,metric);
        const bool enabled=camera&&bool(owner->get_meta("model_material_clusters_enabled",true));
        for(auto &entry:parents){auto *node=Object::cast_to<Node3D>(ObjectDB::get_instance(entry.first));entry.second.valid=node!=nullptr;if(node){entry.second.visible=node->is_visible_in_tree();entry.second.transform=node->get_global_transform();}}
        for(auto &entry:batches){auto &batch=entry.second;if(!batch.node)continue;
            const bool current=camera&&batch.built==batch.version&&selections_current(batch.selected,eye,metric,false);
            if(!current){if(!batch.stale)++lod_invalidations;activate(batch,false);batch.stale=true;next_scan=0;}
            else activate(batch,enabled&&selections_visible(batch.selected));
        }
    }
    void step(bool inputs_ready,uint64_t allowance,uint64_t usec){
        if(view_instancing){
            view_allowance=std::min<uint64_t>(allowance,cache_limit);const uint64_t now=Time::get_singleton()->get_ticks_usec();
            // Release one unused buffer/node after two seconds, outside pre-draw.
            for(auto it=view_buckets.begin();it!=view_buckets.end();++it)if(!it->second.active&&now>it->second.used+2000000){
                if(auto *node=Object::cast_to<MultiMeshInstance3D>(ObjectDB::get_instance(it->second.node)))memdelete(node);
                view_bytes-=it->second.bytes+(it->second.node?4096:0);view_buckets.erase(it);break;}
            if(now>=next_stats){next_stats=now+1000000;int active=0,represented=0;for(const auto &entry:view_buckets)active+=entry.second.active;for(const auto &entry:view_sources)represented+=entry.second.represented.size();
                Dictionary stats;stats["enabled"]=true;stats["method"]=stream_instancing?"shared_gpu_geometry":"shared_surface_lod_instances";stats["active_clusters"]=active;stats["represented_pages"]=represented;stats["tracked_pages"]=int(pages.size());stats["sources"]=int(sources.size());stats["source_bytes"]=int64_t(source_bytes);stats["fixed_geometry_bytes"]=int64_t(fixed_bytes);stats["charged_bytes"]=int64_t(charged());stats["cache_limit_bytes"]=int64_t(cache_limit);stats["published"]=int64_t(published);stats["view_last_us"]=int64_t(view_usec);stats["deferred_sources"]=int64_t(view_deferred);stats["bucket_limit"]=4096;owner->set_meta("model_material_cluster_stats",stats);}
            return;
        }
        const uint64_t deadline=Time::get_singleton()->get_ticks_usec()+usec;
        allowance=std::min<uint64_t>(allowance,cache_limit);
        Vector3 eye;double metric=0;auto *camera=view(eye,metric);
        const bool enabled=camera&&bool(owner->get_meta("model_material_clusters_enabled",true));
        for(auto &entry:batches){auto &batch=entry.second;if(batch.node&&(batch.stale||batch.built!=batch.version)){retire(batch);next_scan=0;}}
        // One bounded GPU mesh retirement per process interval.
        if(usec>=200&&!retired.empty()){auto old=retired.front();retired.pop_front();retired_bytes-=old.second;if(auto *node=Object::cast_to<MeshInstance3D>(ObjectDB::get_instance(old.first)))memdelete(node);}
        Result completed;bool received=false;
        {std::lock_guard<std::mutex> lock(mutex);if(result_ready&&Time::get_singleton()->get_ticks_usec()+500<=deadline){completed=std::move(result);result_ready=false;received=true;}}
        if(received){
            auto &batch=batches[pending.cell];last_worker_us=completed.usec;
            const bool current=camera&&completed.valid&&batch.version==pending.version&&selections_current(pending.selected,eye,metric,false);
            if(current){
                auto *parent=Object::cast_to<Node3D>(ObjectDB::get_instance(root));
                if(!parent){parent=memnew(Node3D);parent->set_name("ModelMaterialClusters");owner->get_parent()->add_child(parent);root=parent->get_instance_id();}
                Ref<ArrayMesh> mesh;mesh.instantiate();
                for(size_t s=0;s<completed.surfaces.size();++s){mesh->add_surface_from_arrays(Mesh::PRIMITIVE_TRIANGLES,completed.surfaces[s]);mesh->surface_set_material(int(s),pending.materials[s]);}
                auto *node=memnew(MeshInstance3D);node->set_name("MaterialCluster");node->set_mesh(mesh);node->set_cast_shadows_setting(GeometryInstance3D::SHADOW_CASTING_SETTING_OFF);node->hide();parent->add_child(node);node->set_as_top_level(true);node->set_global_transform(Transform3D(Basis(),Vector3(pending.cell[0]*128,pending.cell[1]*128,pending.cell[2]*128)));
                batch.node=node->get_instance_id();batch.built=pending.version;batch.stale=false;batch.charge=pending.payload*3+4096;pending_reserve-=std::min(pending_reserve,batch.charge);resident_bytes+=batch.charge;batch.selected=std::move(pending.selected);++published;
                PackedInt64Array represented_nodes;for(const auto &selection:batch.selected)represented_nodes.push_back(int64_t(pages.at(selection.page).node));node->set_meta("source_page_nodes",represented_nodes);
                if(complete_clusters&&batch.pages.size()>batch.selected.size()){
                    // JOB_LIMIT bounds one upload, not the coverage of an entire
                    // 128 m cell. Keep a ready chunk and admit its remaining
                    // pages as another independently invalidated chunk.
                    Cell remainder=pending.cell;bool available=false;
                    for(int part=0;part<64;++part){remainder[3]=part;auto slot=batches.find(remainder);
                        if(slot==batches.end()||(slot->second.pages.empty()&&!slot->second.node)){available=true;break;}}
                    if(available){auto &rest=batches[remainder];rest=Batch();rest.version=batch.version+1;rest.stale=true;
                        std::set<uint64_t> selected;for(const auto &selection:batch.selected)selected.insert(selection.page);
                        for(auto it=batch.pages.begin();it!=batch.pages.end();)if(!selected.count(*it)){pages.at(*it).cell=remainder;rest.pages.insert(*it);it=batch.pages.erase(it);}else ++it;
                    }
                }
                activate(batch,enabled&&selections_current(batch.selected,eye,metric,true));
            }else {++discarded;if(!completed.valid)batch.failed=batch.version;}
            pending=Pending();pending_reserve=0;inflight=false;next_scan=0;
        }
        const uint64_t now=Time::get_singleton()->get_ticks_usec();
        if(enabled&&inputs_ready&&!inflight&&now>=next_scan&&now+200<deadline){
            next_scan=now+250000;
            std::vector<std::pair<double,Cell>> candidates;
            // Residency follows distance, independently of camera rotation.
            // Frustum-weighted eviction oscillated as recoil/head turns moved
            // cell centres across a plane, rebuilding the same working set.
            auto priority=[&](const Cell &cell){const Vector3 center(cell[0]*128+64,cell[1]*128+64,cell[2]*128+64);return eye.distance_squared_to(center);};
            for(const auto &entry:batches){const auto &batch=entry.second;if(batch.node||batch.pages.size()<4||batch.failed==batch.version)continue;candidates.emplace_back(priority(entry.first),entry.first);}
            std::sort(candidates.begin(),candidates.end());
            for(const auto &candidate:candidates){
                if(schedule(candidate.second,batches[candidate.second],eye,metric,allowance,deadline))break;
                if(memory_pressure){
                    auto victim=batches.end();double worst=candidate.first*1.25;
                    for(auto it=batches.begin();it!=batches.end();++it)if(it->second.node){const double score=priority(it->first);if(score>worst){worst=score;victim=it;}}
                    if(victim!=batches.end()){retire(victim->second);++capacity_evictions;next_scan=0;}
                    // Reserve the gap for this higher-priority candidate. A
                    // smaller far batch must not fill job workspace, only to
                    // be evicted again on the very next admission attempt.
                    break;
                }
                if(Time::get_singleton()->get_ticks_usec()>=deadline)break;
            }
        }
        if(now>=next_stats){
            next_stats=now+1000000;int active=0,represented=0;for(const auto &entry:batches)if(entry.second.active){++active;represented+=int(entry.second.selected.size());}
            Dictionary stats;stats["enabled"]=enabled;stats["sources"]=int(sources.size());stats["source_bytes"]=int64_t(source_bytes);stats["tracked_pages"]=int(pages.size());stats["active_clusters"]=active;stats["represented_pages"]=represented;stats["charged_bytes"]=int64_t(charged());stats["jobs"]=int64_t(jobs);stats["published"]=int64_t(published);stats["discarded"]=int64_t(discarded);stats["pending"]=inflight;stats["worker_last_us"]=int64_t(last_worker_us);owner->set_meta("model_material_cluster_stats",stats);
            stats["edit_invalidations"]=int64_t(edit_invalidations);stats["lod_invalidations"]=int64_t(lod_invalidations);stats["capacity_evictions"]=int64_t(capacity_evictions);
            int usable=0,levels=0;for(const auto &entry:sources){usable+=entry.second.usable;for(const auto &surface:entry.second.surfaces)for(const auto &level:surface.levels)levels+=level.bytes>0;}
            stats["usable_sources"]=usable;stats["cached_source_levels"]=levels;stats["cells"]=int(batches.size());
            stats["cache_limit_bytes"]=int64_t(cache_limit);stats["complete_cell_chunks"]=complete_clusters;stats["cell_chunk_limit"]=64;
        }
    }
};
static std::map<NativeModelHorizon*,std::unique_ptr<ModelMaterialClusters>> material_clusters;
static ModelMaterialClusters *clusters(NativeModelHorizon *owner){auto it=material_clusters.find(owner);return it==material_clusters.end()?nullptr:it->second.get();}
static uint64_t cluster_charge(const NativeModelHorizon *owner){auto it=material_clusters.find(const_cast<NativeModelHorizon*>(owner));return it==material_clusters.end()?0:it->second->charged();}

NativeModelHorizon::NativeModelHorizon()=default;
void NativeModelHorizon::_bind_methods() {
    ClassDB::bind_method(D_METHOD("set_shadow_batching_enabled","enabled","opaque_shaders"),&NativeModelHorizon::set_shadow_batching_enabled,DEFVAL(Array()));
    ClassDB::bind_method(D_METHOD("configure","archive","models","checkpoints","byte_limit"),&NativeModelHorizon::configure,DEFVAL(int64_t(128*1024*1024)));
    ClassDB::bind_method(D_METHOD("clear"),&NativeModelHorizon::clear);
    ClassDB::bind_method(D_METHOD("set_preparing","value"),&NativeModelHorizon::set_preparing);
    ClassDB::bind_method(D_METHOD("prioritize_region","world_bounds"),&NativeModelHorizon::prioritize_region);
    ClassDB::bind_method(D_METHOD("advance","max_records","max_uploads","max_usec"),&NativeModelHorizon::advance,DEFVAL(1024),DEFVAL(2),DEFVAL(1500));
    ClassDB::bind_method(D_METHOD("statistics"),&NativeModelHorizon::statistics);
    ClassDB::bind_method(D_METHOD("is_region_ready","world_bounds"),&NativeModelHorizon::is_region_ready);
    ClassDB::bind_method(D_METHOD("process_frame_profile"),&NativeModelHorizon::process_frame_profile);
    ClassDB::bind_method(D_METHOD("represented_ids","collection"),&NativeModelHorizon::represented_ids);
    ClassDB::bind_method(D_METHOD("visual_record","collection","identity"),&NativeModelHorizon::visual_record);
    ClassDB::bind_method(D_METHOD("set_individual_draw_control","enabled"),&NativeModelHorizon::set_individual_draw_control);
}
NativeStaticBatch *NativeModelHorizon::source(uint64_t identity)const{return Object::cast_to<NativeStaticBatch>(ObjectDB::get_instance(identity));}
MultiMeshInstance3D *NativeModelHorizon::node(uint64_t identity)const{return Object::cast_to<MultiMeshInstance3D>(ObjectDB::get_instance(identity));}
uint64_t NativeModelHorizon::charged_bytes()const{
    uint64_t regions=0;for(const auto &entry:collections)regions+=entry.second.pending_origins.size();
    return (shadow_batches?shadow_batches->charged():0)+cluster_charge(this)+records*RECORD_CHARGE+pages.size()*PAGE_CHARGE+individual_reserved_pages*(full_individual_control()?4096:8*2048)+(seeds.size()+arrival_seeds.size()+waiting.size())*SEED_CHARGE+regions*REGION_CHARGE+2*READ_CHARGE;
}
void NativeModelHorizon::invalidate_shadow_batches(){shadow_batches.reset();}
bool NativeModelHorizon::set_shadow_batching_enabled(bool enabled,const Array &opaque_shaders){
    if(advancing)return false;
    if(!enabled){invalidate_shadow_batches();return true;}
    if(shadow_batches)return true;
    if(archive.is_null()||individual_control||clusters(this)||byte_limit<64*1024*1024)return false;
    const uint64_t base=charged_bytes();
    if(base>=byte_limit)return false;
    auto staged=std::make_unique<ModelShadowBatches>(callable_mp(this,&NativeModelHorizon::invalidate_shadow_batches),opaque_shaders);
    for(const auto &entry:collections)if(auto *batch=source(entry.first))
        staged->prepare(batch->source_mesh,byte_limit-base-staged->charged());
    shadow_batches=std::move(staged);
    for(auto &entry:pages)if(entry.second.shadow==1)
        if(auto *owner=node(entry.second.node))publish_shadow(entry.second,owner,nullptr);
    return true;
}
bool NativeModelHorizon::set_individual_draw_control(bool enabled){
    if(advancing)return false;
    if(enabled)invalidate_shadow_batches();
    individual_control=enabled;for(const auto &page:pages)dirty.insert(page.first);return true;
}
bool NativeModelHorizon::configure(const Ref<NativeRegionWorldArchive> &reader,const Array &models,const Dictionary &checkpoints,int64_t bytes) {
    // Explicit experimental allocation within the unchanged 6 GiB process cap.
    // Canonical records retain their original reservation; geometry chunks use
    // at most 192 MiB, and the total horizon still has a hard 256 MiB limit.
    if((OS::get_singleton()->get_cmdline_user_args().has("--complete-material-clusters")&&OS::get_singleton()->get_cmdline_user_args().has("--model-material-clusters"))||OS::get_singleton()->get_cmdline_user_args().has("--gpu-model-batches"))bytes=std::max<int64_t>(bytes,256*1024*1024);
    if(advancing||!collections.empty()||reader.is_null()||models.size()>256||bytes<16*1024*1024||bytes>256*1024*1024)return false;
    individual_control=OS::get_singleton()->get_cmdline_user_args().has("--model-individual-draws");
    std::map<uint64_t,Collection> staged;size_t regions=0;
    for(int index=0;index<models.size();++index) {
        if(models[index].get_type()!=Variant::OBJECT)return false;
        Object *object=models[index];auto *batch=Object::cast_to<NativeStaticBatch>(object);
        if(!batch||batch->world_render_owner||batch->collision_only||batch->appearance_fade||!batch->render_streaming||batch->source_mesh.is_null()||batch->admission||batch->collection_retirement||staged.count(batch->get_instance_id()))return false;
        Collection entry;entry.id=batch->get_instance_id();entry.epoch=batch->world_render_epoch;
        Variant pin=checkpoints.get(batch->asset_id,PackedByteArray());if(pin.get_type()!=Variant::PACKED_BYTE_ARRAY)return false;
        entry.checkpoint=pin;
        if((!entry.checkpoint.is_empty()&&entry.checkpoint.size()!=32)||(!batch->unloaded_regions.empty()&&entry.checkpoint.size()!=32))return false;
        regions+=batch->groups.size()+batch->unloaded_regions.size();if(regions>65536)return false;
        staged.emplace(entry.id,std::move(entry));
    }
    if(regions*(SEED_CHARGE+REGION_CHARGE)+2*READ_CHARGE>uint64_t(bytes))return false;
    archive=reader;byte_limit=uint64_t(bytes);collections=std::move(staged);error=String();capacity_error=false;
    for(auto &entry:collections) {
        auto *batch=source(entry.first);batch->world_render_owner=get_instance_id();batch->world_render_changes.clear();batch->world_render_seeded.clear();
        while(!batch->batches.empty())batch->release_batch(batch->batches.begin()->first);
        batch->drain_render_retirement(0);for(auto *item:batch->render_pool)memdelete(item);batch->render_pool.clear();
        batch->render_pending.clear();batch->set_process(false);
        if(!seed_collection(entry.second,batch)){clear();return false;}
    }
    if(!individual_control&&(OS::get_singleton()->get_cmdline_user_args().has("--model-material-clusters")||OS::get_singleton()->get_cmdline_user_args().has("--model-view-buckets")||OS::get_singleton()->get_cmdline_user_args().has("--gpu-model-batches"))&&byte_limit>=64*1024*1024){
        Array meshes;for(const auto &entry:collections)if(auto *batch=source(entry.first))meshes.push_back(batch->source_mesh);
        material_clusters[this]=std::make_unique<ModelMaterialClusters>(this,meshes);
    }
    set_process(true);return true;
}
// A visual origin covers at most 4 x 4 x 4 aligned storage regions. A bit
// per seed distinguishes a newly created live region from an unfinished
// archive seed on the same page, with no second index or queue scan.
static uint64_t seed_bit(BlockKey key) {
    return uint64_t(1)<<((uint32_t(key.x)&3u)|((uint32_t(key.y)&3u)<<2)|((uint32_t(key.z)&3u)<<4));
}
bool NativeModelHorizon::seed_collection(Collection &collection,NativeStaticBatch *batch) {
    const size_t count=batch->groups.size()+batch->unloaded_regions.size();
    if(shadow_batches&&charged_bytes()+count*(SEED_CHARGE+REGION_CHARGE)>byte_limit)invalidate_shadow_batches();
    if(seeds.size()+arrival_seeds.size()+waiting.size()+count>65536||charged_bytes()+count*(SEED_CHARGE+REGION_CHARGE)>byte_limit){capacity_error=false;error="Model visual seed budget exceeded";return false;}
    if(!batch->unloaded_regions.empty()) {
        collection.lease=archive->retain_read_checkpoint(batch->asset_id,collection.checkpoint);
        if(!collection.lease){capacity_error=false;error="Model visual checkpoint is unavailable";return false;}
    }
    collection.epoch=batch->world_render_epoch;
    auto enqueue=[&](BlockKey key,const PackedByteArray &checksum){
        Seed seed;seed.collection=collection.id;seed.epoch=collection.epoch;seed.region=key;seed.checksum=checksum;
        seeds.push_back(std::move(seed));collection.pending_origins[visual_origin(batch,key)]|=seed_bit(key);
    };
    for(const auto &group:batch->groups)enqueue(group.first,{});
    for(const auto &group:batch->unloaded_regions)enqueue(group.first,group.second.checksum);
    collection.seeds=count;return true;
}
void NativeModelHorizon::cancel_seeds(uint64_t identity) {
    for(auto *queue:{&seeds,&arrival_seeds,&waiting})for(auto it=queue->begin();it!=queue->end();) {
        if(it->collection!=identity){++it;continue;}
        if(it->ticket&&archive.is_valid())archive->discard_survey_region_read(it->ticket);
        if(it->ticket||it->data)--read_slots;
        it=queue->erase(it);
    }
}
void NativeModelHorizon::remove_page(uint64_t identity) {
    if(auto *manager=clusters(this))manager->remove(identity);
    auto found=pages.find(identity);if(found==pages.end())return;
    auto &page=found->second;
    if(shadow_batches)shadow_batches->remove(page.node);
    if(page.individual_reserved)individual_reserved_pages-=full_individual_control()?page.individual.size():1;
    gpu_bytes-=page.gpu_count*48;
    if(auto *instance=node(page.node))memdelete(instance);
    dirty.erase(identity);pages.erase(found);
}
void NativeModelHorizon::discard_collection(Collection &collection) {
    cancel_seeds(collection.id);
    if(collection.lease&&archive.is_valid())archive->release_read_checkpoint(collection.lease);
    collection.lease=0;collection.seeds=0;
    std::vector<uint64_t> remove;for(const auto &page:pages)if(page.second.collection==collection.id)remove.push_back(page.first);
    for(auto identity:remove)remove_page(identity);
    records-=collection.instances.size();rendered-=collection.drawn.size();
    collection.instances.clear();collection.drawn.clear();collection.available.clear();collection.pending_origins.clear();collection.changed_during_seed.clear();
}
void NativeModelHorizon::clear() {
    if(advancing)return;
    invalidate_shadow_batches();
    material_clusters.erase(this);
    for(auto &entry:collections) {
        discard_collection(entry.second);
        if(auto *batch=source(entry.first)) {
            if(batch->world_render_owner==get_instance_id()){batch->world_render_owner=0;batch->world_render_changes.clear();batch->world_render_seeded.clear();batch->render_dirty=true;batch->set_process(batch->render_streaming);}
        }
    }
    collections.clear();archive.unref();set_process(false);gpu_bytes=0;error=String();capacity_error=false;
}
NativeModelHorizon::~NativeModelHorizon(){clear();}
void NativeModelHorizon::refresh_instance_visual(NativeStaticBatch *batch,int64_t identity) {
    auto found=collections.find(batch->get_instance_id());if(found==collections.end())return;
    auto visible=found->second.drawn.find(identity);if(visible==found->second.drawn.end())return;
    auto &page=pages.at(visible->second.page);auto *instance=node(page.node);if(!instance)return;
    if(shadow_batches)shadow_batches->remove(page.node);
    if(auto *manager=clusters(this))manager->remove(visible->second.page);
    // A moving rig may be retired after gameplay records unload. The horizon
    // still owns its last pose and must reveal that leaf without rehydration.
    auto record=found->second.instances.find(identity);if(record==found->second.instances.end())return;
    auto current=batch->placements.find(identity);
    auto values=current!=batch->placements.end()?current->second:pages.at(record->second.page).records.at(record->second.slot).transform;
    batch->mask_visual(identity,values.data());
    auto pose=NativeStaticBatch::placement_transform(values);pose.origin-=Vector3(page.origin.x,page.origin.y,page.origin.z)*32;
    instance->get_multimesh()->set_instance_transform(int(visible->second.slot),pose);
    auto individual=page.individual.find(identity);
    if(individual!=page.individual.end())individual->second->set_transform(pose);
    dirty.insert(visible->second.page);
}
BlockKey NativeModelHorizon::visual_origin(NativeStaticBatch *batch,BlockKey origin) {
    // Small furnishing packs can share a wider visual page than their 32 m
    // canonical storage/collision region. Keep exact poses and the 256-record
    // page cap; this only reduces repeated material submissions in dense rooms.
    // This is authored render policy, never a value taken from saved records.
    if(batch) {
        const Variant policy=batch->source_mesh->get_meta("world_render_region_span",1);
        int span=policy.get_type()==Variant::INT?int(policy):1;
        // Diagnostic comparison of spatial batch size; exact placements and
        // source meshes remain authoritative. No saved data controls this.
        static const int span_control=[](){
            for(const auto &argument:OS::get_singleton()->get_cmdline_user_args()){
                const String value=argument;
                if(value=="--model-render-page-span=1")return 1;
                if(value=="--model-render-page-span=2")return 2;
                if(value=="--model-render-page-span=4")return 4;
            }
            return 0;
        }();
        if(span_control)span=span_control;
        if(span==2||span==4) {
            auto align=[span](int value){const int remainder=value%span;return value-(remainder<0?remainder+span:remainder);};
            origin={align(origin.x),align(origin.y),align(origin.z)};
        }
    }
    return origin;
}
bool NativeModelHorizon::assign(Collection &collection,int64_t identity,const NativeStaticBatch::Placement &transform) {
    auto *batch=source(collection.id);if(!batch||batch->source_mesh.is_null())return false;
    const AABB bounds=NativeStaticBatch::placement_transform(transform).xform(batch->source_mesh->get_aabb());
    auto existing=collection.instances.find(identity);
    if(existing!=collection.instances.end()) {
        auto &page=pages.at(existing->second.page);auto &record=page.records[existing->second.slot];
        if(record.transform!=transform){record.transform=transform;page.bounds=page.bounds.merge(bounds);dirty.insert(existing->second.page);}return true;
    }
    const BlockKey origin=visual_origin(batch,NativeStaticBatch::group_for(transform));
    auto candidates=collection.available.find(origin);
    const bool create=candidates==collection.available.end()||candidates->second.empty();
    if(shadow_batches&&charged_bytes()+RECORD_CHARGE+(create?PAGE_CHARGE:0)>byte_limit)invalidate_shadow_batches();
    if(charged_bytes()+RECORD_CHARGE+(create?PAGE_CHARGE:0)>byte_limit&&clusters(this)){
        material_clusters.erase(this);Dictionary fallback;fallback["enabled"]=false;fallback["reason"]="Canonical visual admission takes priority";set_meta("model_material_cluster_stats",fallback);
    }
    if(charged_bytes()+RECORD_CHARGE+(create?PAGE_CHARGE:0)>byte_limit||pages.size()+(create?1:0)>16384) {error="Model visual residency budget exceeded";capacity_error=true;return false;}
    uint64_t identity_page;
    if(create) {identity_page=next_page++;DrawPage page;page.collection=collection.id;page.origin=origin;pages.emplace(identity_page,std::move(page));collection.available[origin].insert(identity_page);}
    else identity_page=*candidates->second.begin();
    auto &page=pages.at(identity_page);page.bounds=page.records.empty()?bounds:page.bounds.merge(bounds);
    collection.instances[identity]={identity_page,page.records.size()};page.records.push_back({identity,transform});
    if(page.records.size()==PAGE_CAPACITY)collection.available[origin].erase(identity_page);
    dirty.insert(identity_page);++records;return true;
}
void NativeModelHorizon::erase_drawn(Collection &collection,int64_t identity) {
    auto found=collection.drawn.find(identity);if(found==collection.drawn.end())return;
    auto &page=pages.at(found->second.page);const size_t slot=found->second.slot;
    if(auto *manager=clusters(this))manager->remove(found->second.page);
    if(shadow_batches)shadow_batches->remove(page.node);
    auto *instance=node(page.node);const auto last=page.drawn.back();
    if(slot+1!=page.drawn.size()) {
        page.drawn[slot]=last;collection.drawn[last.id]={found->second.page,slot};
        if(instance) {auto visible=last.transform;source(collection.id)->mask_visual(last.id,visible.data());Transform3D pose=NativeStaticBatch::placement_transform(visible);pose.origin-=Vector3(page.origin.x,page.origin.y,page.origin.z)*32;instance->get_multimesh()->set_instance_transform(int(slot),pose);}
    }
    page.drawn.pop_back();if(instance)instance->get_multimesh()->set_visible_instance_count(page.individual.empty()?int(page.drawn.size()):0);
    auto individual=page.individual.find(identity);
    if(individual!=page.individual.end()){memdelete(individual->second);page.individual.erase(individual);if(full_individual_control())--individual_reserved_pages;}
    collection.drawn.erase(identity);--rendered;
}
void NativeModelHorizon::erase(Collection &collection,int64_t identity) {
    erase_drawn(collection,identity);
    auto found=collection.instances.find(identity);if(found==collection.instances.end())return;
    const uint64_t key=found->second.page;auto &page=pages.at(key);const size_t slot=found->second.slot;
    const auto last=page.records.back();page.records[slot]=last;collection.instances[last.id]={key,slot};page.records.pop_back();
    collection.instances.erase(identity);--records;
    if(page.records.empty()){collection.available[page.origin].erase(key);remove_page(key);}
    else {collection.available[page.origin].insert(key);dirty.insert(key);}
}
bool NativeModelHorizon::advance_seed(Seed &seed,Collection &collection,NativeStaticBatch *batch) {
    if(seed.data) {
        if(seed.offset==seed.data->records().size())return true;
        const auto &record=seed.data->records()[seed.offset];
        if(!collection.changed_during_seed.count(record.id)&&!assign(collection,record.id,record.transform))return false;
        ++seed.offset;
        ++last_records;return seed.offset==seed.data->records().size();
    }
    if(seed.ticket) {
        ++read_polls;
        std::shared_ptr<ModelRenderPageData> data;
        Dictionary result=archive->take_model_render_read(seed.ticket,data);
        if(result.is_empty())return false;
        seed.ticket=0;
        if(!bool(result.get("ok",false))||!data){--read_slots;error="Model visual checkpoint read failed";return false;}
        // A ready read can publish its first record in this same budgeted step.
        // Returning no progress here rotates every seed and can end the frame
        // with both read slots occupied by already-completed pages.
        seed.data=std::move(data);return advance_seed(seed,collection,batch);
    }
    if(batch->admission&&!(batch->admission->key<seed.region)&&!(seed.region<batch->admission->key))return false;
    auto missing=batch->unloaded_regions.find(seed.region);
    if(missing!=batch->unloaded_regions.end()) {
        if(read_slots>=2)return false;
        if(seed.checksum.is_empty())seed.checksum=missing->second.checksum;
        if(seed.checksum!=missing->second.checksum){error="Model visual source changed before bootstrap";return false;}
        seed.ticket=archive->request_model_render_read(batch->asset_id,Vector3i(seed.region.x,seed.region.y,seed.region.z),seed.checksum,collection.checkpoint,int64_t(collection.epoch));
        if(seed.ticket){++reads;++read_slots;}
        else if(!bool(archive->region_read_stats().get("running",false)))error="Model visual archive worker is stopped";
        return false;
    }
    auto group=batch->groups.find(seed.region);if(group==batch->groups.end())return true;
    auto identity=group->second.upper_bound(seed.after);if(identity==group->second.end())return true;
    if(!collection.changed_during_seed.count(*identity)&&!assign(collection,*identity,batch->placements.at(*identity)))return false;
    seed.after=*identity;
    ++last_records;return ++identity==group->second.end();
}
void NativeModelHorizon::publish_shadow(DrawPage &page,MultiMeshInstance3D *instance,const PackedFloat32Array *upload){
    auto *batch=source(page.collection);
    if(!batch||!shadow_batches->supports(batch->source_mesh)||page.drawn.empty()||page.drawn.size()!=page.gpu_count)return;
    const uint64_t used=charged_bytes();if(used>=byte_limit)return;
    if(upload){shadow_batches->publish(instance,*upload,byte_limit-used);return;}
    // A shadow-range crossing needs no GPU readback or gameplay hydration.
    // Reconstruct from the exact published rows, including masked door leaves.
    const Vector3 origin=Vector3(page.origin.x,page.origin.y,page.origin.z)*32;
    PackedFloat32Array buffer;buffer.resize(page.drawn.size()*12);float *dst=buffer.ptrw();
    for(const auto &record:page.drawn){
        std::copy(record.transform.begin(),record.transform.end(),dst);batch->mask_visual(record.id,dst);
        dst[3]-=origin.x;dst[7]-=origin.y;dst[11]-=origin.z;dst+=12;
    }
    shadow_batches->publish(instance,buffer,byte_limit-used);
}
void NativeModelHorizon::refresh_shadow(DrawPage &page,const PackedFloat32Array *upload) {
    auto *batch=source(page.collection);auto *instance=node(page.node);if(!batch||!instance)return;
    const double radius=batch->shadow_distance>0?batch->shadow_distance:384;
    const auto end=page.bounds.get_end();const Vector3 closest(std::clamp(batch->render_focus.x,page.bounds.position.x,end.x),std::clamp(batch->render_focus.y,page.bounds.position.y,end.y),std::clamp(batch->render_focus.z,page.bounds.position.z,end.z));
    const bool enabled=batch->casts_shadows&&closest.distance_squared_to(batch->render_focus)<=(radius+4)*(radius+4);
    const bool changed=page.shadow!=int(enabled);
    if(shadow_batches&&!enabled&&changed)shadow_batches->remove(page.node);
    if(changed){
        page.shadow=int(enabled);const auto setting=enabled?GeometryInstance3D::SHADOW_CASTING_SETTING_ON:GeometryInstance3D::SHADOW_CASTING_SETTING_OFF;
        instance->set_cast_shadows_setting(setting);
        for(const auto &item:page.individual)item.second->set_cast_shadows_setting(setting);
        if(auto *manager=clusters(this))manager->shadow_node(page.node,enabled);
    }
    if(shadow_batches&&enabled&&(changed||upload))publish_shadow(page,instance,upload);
}
static bool individual_mesh_safe(const Ref<Mesh> &mesh){
    // The control only admits ordinary fixed geometry. Instance-index/custom
    // shaders and arbitrary user shaders retain their original MultiMesh path.
    for(int index=0;index<mesh->get_surface_count();++index){
        Ref<Material> material=mesh->surface_get_material(index);
        if(material.is_null())continue;
        if(auto *base=Object::cast_to<BaseMaterial3D>(material.ptr())) {
            if(full_individual_control()&&base->get_transparency()!=BaseMaterial3D::TRANSPARENCY_DISABLED&&base->get_transparency()!=BaseMaterial3D::TRANSPARENCY_ALPHA_SCISSOR&&base->get_transparency()!=BaseMaterial3D::TRANSPARENCY_ALPHA_HASH)return false;
            continue;
        }
        auto *shader_material=Object::cast_to<ShaderMaterial>(material.ptr());
        if(!shader_material||shader_material->get_shader().is_null())return false;
        const String code=shader_material->get_shader()->get_code();
        if(!code.contains("uniform sampler2DArray surfaces")||code.contains("INSTANCE_")||code.contains("void vertex"))return false;
    }
    return true;
}
bool NativeModelHorizon::upload(uint64_t identity) {
    auto &page=pages.at(identity);auto *batch=source(page.collection);if(!batch)return false;
    auto &collection=collections.at(page.collection);
    PackedFloat32Array buffer;buffer.resize(page.records.size()*12);float *values=buffer.ptrw();AABB bounds;
    const Vector3 origin=Vector3(page.origin.x,page.origin.y,page.origin.z)*32;
    const AABB prototype=batch->source_mesh->get_aabb();
    for(size_t slot=0;slot<page.records.size();++slot) {
        const auto &record=page.records[slot];auto pose=NativeStaticBatch::placement_transform(record.transform);
        const auto box=pose.xform(prototype);bounds=slot?bounds.merge(box):box;
        std::copy(record.transform.begin(),record.transform.end(),values+slot*12);batch->mask_visual(record.id,values+slot*12);
        values[slot*12+3]-=origin.x;values[slot*12+7]-=origin.y;values[slot*12+11]-=origin.z;
    }
    auto *instance=node(page.node);
    if(!instance){instance=memnew(MultiMeshInstance3D);instance->set_name("WorldModelPage"+String::num_uint64(identity));batch->add_child(instance);page.node=instance->get_instance_id();instance->set_position(origin);}
    if(shadow_batches)shadow_batches->remove(page.node);
    Ref<MultiMesh> multi=instance->get_multimesh();
    if(multi.is_null()){multi.instantiate();multi->set_transform_format(MultiMesh::TRANSFORM_3D);instance->set_multimesh(multi);}
    gpu_bytes-=page.gpu_count*48;
    if(multi->get_mesh()!=batch->source_mesh)multi->set_mesh(batch->source_mesh);
    if(multi->get_instance_count()!=int(page.records.size())){
        multi->set_instance_count(int(page.records.size()));
        // Hiding a door leaf or compacting a deleted prop writes one transform.
        // Prime the CPU transform cache before the authoritative full upload;
        // otherwise the first such edit reads the live GPU buffer back.
        if(!page.records.empty())multi->set_instance_transform(0,Transform3D());
    }
    multi->set_buffer(buffer);
    const bool full=full_individual_control();
    bool individual=individual_control&&(full||page.records.size()<=8)&&individual_mesh_safe(batch->source_mesh);
    // Reserve all eight possible child nodes before allocating. Dense pages
    // carry no sparse-node charge; tight budgets retain the exact MultiMesh.
    if(individual&&full){
        // Full-scene counterfactual: reserve each leaf before allocating it.
        // The private reservation counter counts leaves in this process mode;
        // the original sparse control continues counting eight-leaf pages.
        const uint64_t old=page.individual.size(),next=page.records.size();
        if(next>old&&charged_bytes()+(next-old)*4096>byte_limit)individual=false;
        else {individual_reserved_pages=individual_reserved_pages-old+next;page.individual_reserved=true;}
    }else if(individual&&!page.individual_reserved){
        if(charged_bytes()+8*2048<=byte_limit){page.individual_reserved=true;++individual_reserved_pages;}
        else individual=false;
    }
    if(individual){
        std::set<int64_t> retained;
        for(size_t slot=0;slot<page.records.size();++slot){
            const auto &record=page.records[slot];retained.insert(record.id);
            auto &item=page.individual[record.id];
            if(!item){
                item=memnew(MeshInstance3D);instance->add_child(item);item->set_mesh(batch->source_mesh);
                item->set_cast_shadows_setting(page.shadow==0?GeometryInstance3D::SHADOW_CASTING_SETTING_OFF:GeometryInstance3D::SHADOW_CASTING_SETTING_ON);
            }
            NativeStaticBatch::Placement local;std::copy_n(values+slot*12,12,local.begin());
            item->set_transform(NativeStaticBatch::placement_transform(local));
        }
        for(auto it=page.individual.begin();it!=page.individual.end();)if(!retained.count(it->first)){memdelete(it->second);it=page.individual.erase(it);}else ++it;
        multi->set_visible_instance_count(0);
    }else{
        if(full&&page.individual_reserved)individual_reserved_pages-=page.individual.size();
        for(auto &item:page.individual)memdelete(item.second);page.individual.clear();
        if(page.individual_reserved){page.individual_reserved=false;if(!full)--individual_reserved_pages;}
        if(multi->get_visible_instance_count()!=-1)multi->set_visible_instance_count(-1);
    }
    // A zero visible count only skips the final draw. Do not retain the empty
    // MultiMesh in scene culling and surface sorting while exact leaves render.
    // The node remains their transform/visibility parent; edits retain its buffer.
    const RID draw_base=individual?RID():multi->get_rid();
    if(instance->get_base()!=draw_base)instance->set_base(draw_base);
    AABB local=bounds;local.position-=origin;multi->set_custom_aabb(local);page.bounds=bounds;
    page.gpu_count=uint32_t(page.records.size());gpu_bytes+=page.gpu_count*48;uploaded_bytes+=page.gpu_count*48;++uploads;++last_uploads;
    for(const auto &record:page.drawn)collection.drawn.erase(record.id);rendered-=page.drawn.size();page.drawn=page.records;
    for(size_t slot=0;slot<page.drawn.size();++slot)collection.drawn[page.drawn[slot].id]={identity,slot};rendered+=page.drawn.size();
    refresh_shadow(page,&buffer);
    if(auto *manager=clusters(this)){
        const uint64_t base=charged_bytes()-manager->charged();
        manager->update(identity,instance,batch->source_mesh,buffer,page.shadow==1,byte_limit>base?byte_limit-base:0);
    }
    return true;
}
void NativeModelHorizon::prioritize_region(const AABB &world_bounds) {
    if(advancing||(seeds.empty()&&arrival_seeds.empty())||!world_bounds.position.is_finite()||!world_bounds.get_end().is_finite()||
       world_bounds.size.x<=0||world_bounds.size.y<=0||world_bounds.size.z<=0)return;
    // Order once at bind, using the same actual pose bounds as readiness.
    // Adjacent storage regions may share a draw page. Move the entire group
    // together so a near page never waits on the last distant seed.
    std::map<uint64_t,std::set<BlockKey>> arrival;
    for(const auto &entry:collections) {
        auto *batch=source(entry.first);
        if(!batch||!batch->is_inside_tree())continue;
        const Transform3D transform=batch->get_global_transform();
        if(!transform.is_finite()||std::abs(transform.basis.determinant())<1e-9)continue;
        const AABB local=transform.affine_inverse().xform(world_bounds);
        auto &origins=arrival[entry.first];
        for(const auto &group:batch->render_bounds)
            if(group.second.intersects(local))origins.insert(visual_origin(batch,group.first));
        for(const auto &group:batch->unloaded_regions)
            if(group.second.bounds.intersects(local))origins.insert(visual_origin(batch,group.first));
    }
    // Only reorder work yet to start. Existing reads, record cursors, page
    // membership, upload limits and the final world-wide drain stay intact.
    while(!arrival_seeds.empty()){
        seeds.push_front(std::move(arrival_seeds.back()));arrival_seeds.pop_back();
    }
    const auto ordinary=std::stable_partition(seeds.begin(),seeds.end(),[&](const Seed &seed){
        const auto group=arrival.find(seed.collection);
        return group!=arrival.end()&&!group->second.empty()&&
               group->second.count(visual_origin(source(seed.collection),seed.region));
    });
    const auto count=std::distance(seeds.begin(),ordinary);
    for(auto i=count;i>0;--i){
        arrival_seeds.push_back(std::move(seeds.front()));seeds.pop_front();
    }
}
void NativeModelHorizon::advance(int64_t max_records,int64_t max_uploads,int64_t max_usec) {
    if(max_records==0&&max_uploads==0&&max_usec==1){if(auto *manager=clusters(this))manager->validate();return;}
    if(advancing||archive.is_null()||max_records<1||max_records>8192||max_uploads<1||max_uploads>32||max_usec<1||max_usec>10000)return;
    advancing=true;last_records=last_uploads=0;const uint64_t began=Time::get_singleton()->get_ticks_usec();
    if(shadow_batches&&!shadow_batches->valid())invalidate_shadow_batches();
    if(capacity_error){capacity_error=false;error=String();}
    auto within=[&]{return Time::get_singleton()->get_ticks_usec()-began<uint64_t(max_usec);};
    auto within_records=[&]{return Time::get_singleton()->get_ticks_usec()-began<uint64_t(max_usec)*2/3;};
    for(auto it=collections.begin();it!=collections.end();) {
        auto *batch=source(it->first);auto &collection=it->second;
        if(!batch){discard_collection(collection);it=collections.erase(it);continue;}
        if(collection.epoch!=batch->world_render_epoch){discard_collection(collection);seed_collection(collection,batch);}
        size_t attempts=batch->world_render_changes.size();
        while(attempts--&&!batch->world_render_changes.empty()&&last_records<uint64_t(max_records)&&within_records()&&(error.is_empty()||capacity_error)) {
            auto change=batch->world_render_changes.upper_bound(collection.change_cursor);
            if(change==batch->world_render_changes.end())change=batch->world_render_changes.begin();
            const int64_t identity=*change;collection.change_cursor=identity;++last_records;
            if(collection.seeds)collection.changed_during_seed.insert(identity);
            auto found=batch->placements.find(identity);
            if(found==batch->placements.end())erase(collection,identity);
            else if(!batch->unloaded_regions.count(NativeStaticBatch::group_for(found->second))) {
                if(!assign(collection,identity,found->second))continue;
                const BlockKey key=NativeStaticBatch::group_for(found->second);
                const auto pending=collection.pending_origins.find(visual_origin(batch,key));
                if(pending==collection.pending_origins.end()||!(pending->second&seed_bit(key)))
                    batch->world_render_seeded.insert(key);
            }
            batch->world_render_changes.erase(identity);
        }
        ++it;
    }
    auto work_left=[&]{return last_records<uint64_t(max_records)&&within_records()&&error.is_empty();};
    auto finish_seed=[&](std::deque<Seed> &queue,Collection &collection,NativeStaticBatch *batch) {
        auto &seed=queue.front();if(seed.data)--read_slots;
        auto origin=collection.pending_origins.find(visual_origin(batch,seed.region));
        if(origin!=collection.pending_origins.end()){
            origin->second&=~seed_bit(seed.region);
            if(!origin->second)collection.pending_origins.erase(origin);
        }
        batch->world_render_seeded.insert(seed.region);--collection.seeds;queue.pop_front();
        if(!collection.seeds){for(const auto &group:batch->groups)batch->world_render_seeded.insert(group.first);collection.changed_during_seed.clear();if(collection.lease)archive->release_read_checkpoint(collection.lease);collection.lease=0;}
    };
    // Poll only admitted reads, not every unstarted region behind them. Refill
    // freed slots in the same quantum; stop once all outstanding reads wait.
    while(work_left()) {
        bool progressed=false;size_t stalled=0;
        while(!waiting.empty()&&work_left()&&stalled<waiting.size()) {
            auto &seed=waiting.front();auto &collection=collections.at(seed.collection);auto *batch=source(seed.collection);
            const auto previous=last_records;++seed_attempts;
            if(advance_seed(seed,collection,batch)){finish_seed(waiting,collection,batch);progressed=true;stalled=0;}
            else if(last_records!=previous){progressed=true;stalled=0;}
            else {waiting.push_back(std::move(waiting.front()));waiting.pop_front();++stalled;}
        }
        // A missing public product or a busy archive is a temporary wait.
        // Rotate it among its peers, preserving arrival priority on retry.
        // Both queues share the existing stall, read, time and record limits.
        stalled=0;
        for(auto *queue:{&arrival_seeds,&seeds}){
            size_t remaining=queue->size();
            while(remaining&&work_left()&&stalled<32){
                auto &seed=queue->front();auto &collection=collections.at(seed.collection);auto *batch=source(seed.collection);
                if(batch->unloaded_regions.count(seed.region)&&read_slots>=2)break;
                const auto previous=last_records;++seed_attempts;
                if(advance_seed(seed,collection,batch))finish_seed(*queue,collection,batch);
                else if(seed.ticket){waiting.push_back(std::move(seed));queue->pop_front();}
                else if(last_records==previous){
                    queue->push_back(std::move(seed));queue->pop_front();++stalled;--remaining;continue;
                }
                progressed=true;stalled=0;remaining=queue->size();
            }
        }
        if(!progressed)break;
    }
    for(auto it=dirty.begin();it!=dirty.end()&&last_uploads<uint64_t(max_uploads)&&within()&&(error.is_empty()||capacity_error);) {
        const auto identity=*it;const auto &page=pages.at(identity);
        // During bootstrap a partial, not-yet-visible page is still growing.
        // Publish full pages immediately, then each final partial page once.
        // Already-visible pages keep immediate mutation/removal semantics.
        if(collections.at(page.collection).pending_origins.count(page.origin)&&page.drawn.empty()&&page.records.size()<PAGE_CAPACITY){++it;continue;}
        it=dirty.erase(it);upload(identity);
    }
    auto shadow=pages.upper_bound(shadow_cursor);
    for(int count=0;count<128&&shadow!=pages.end()&&within();++count,++shadow){refresh_shadow(shadow->second);shadow_cursor=shadow->first;}
    if(shadow==pages.end())shadow_cursor=0;
    if(auto *manager=clusters(this)){
        const uint64_t base=charged_bytes()-manager->charged();
        const uint64_t used=Time::get_singleton()->get_ticks_usec()-began;
        manager->step(seeds.empty()&&arrival_seeds.empty()&&waiting.empty()&&dirty.empty(),byte_limit>base?byte_limit-base:0,used<uint64_t(max_usec)?uint64_t(max_usec)-used:0);
    }
    last_usec=Time::get_singleton()->get_ticks_usec()-began;advancing=false;
}
void NativeModelHorizon::_process(double){
    last_started_us=Time::get_singleton()->get_ticks_usec();
    if(preparing)advance(8192,8,3000);else advance();
    last_ended_us=Time::get_singleton()->get_ticks_usec();
}
Dictionary NativeModelHorizon::process_frame_profile()const {
    Dictionary out;out["available"]=archive.is_valid()&&last_ended_us!=0;
    out["started_us"]=int64_t(last_started_us);out["ended_us"]=int64_t(last_ended_us);out["process_us"]=int64_t(last_ended_us-last_started_us);return out;
}
bool NativeModelHorizon::is_collection_region_ready(NativeStaticBatch *batch,const AABB &world_bounds)const {
    if(!batch||!archive.is_valid()||!error.is_empty()||!batch->is_inside_tree()||
       !world_bounds.position.is_finite()||!world_bounds.size.is_finite()||!world_bounds.get_end().is_finite()||
       world_bounds.size.x<=0||world_bounds.size.y<=0||world_bounds.size.z<=0)return false;
    auto found=collections.find(batch->get_instance_id());
    if(found==collections.end()||batch->world_render_owner!=get_instance_id()||found->second.epoch!=batch->world_render_epoch||!batch->world_render_changes.empty())return false;
    const Transform3D transform=batch->get_global_transform();
    const double determinant=transform.basis.determinant();
    if(!transform.is_finite()||!std::isfinite(determinant)||std::abs(determinant)<1e-9)return false;
    const AABB local=transform.affine_inverse().xform(world_bounds);
    if(!local.position.is_finite()||!local.get_end().is_finite())return false;
    const auto &collection=found->second;
    const auto pending=[&](BlockKey key){return !batch->world_render_seeded.count(key)||collection.pending_origins.count(visual_origin(batch,key));};
    // Both indexes carry actual prototype/pose bounds, including geometry
    // extending across origin cells. A missing intersecting seed is never ready.
    if(batch->unloaded_bounds.any_intersection(local,pending))return false;
    for(const auto &group:batch->render_bounds)if(group.second.intersects(local)&&pending(group.first))return false;
    for(auto identity:dirty){const auto &page=pages.at(identity);if(page.collection==collection.id&&page.bounds.intersects(local))return false;}
    return true;
}
bool NativeModelHorizon::is_region_ready(const AABB &world_bounds)const {
    if(!archive.is_valid()||!error.is_empty()||!world_bounds.position.is_finite()||!world_bounds.size.is_finite()||!world_bounds.get_end().is_finite()||world_bounds.size.x<=0||world_bounds.size.y<=0||world_bounds.size.z<=0)return false;
    for(const auto &entry:collections)if(!is_collection_region_ready(source(entry.first),world_bounds))return false;
    return true;
}
Dictionary NativeModelHorizon::statistics()const {
    uint64_t changes=0;bool current=true;
    for(const auto &entry:collections)if(auto *batch=source(entry.first)){changes+=batch->world_render_changes.size();current=current&&batch->world_render_epoch==entry.second.epoch;}else current=false;
    Dictionary out;out["active"]=archive.is_valid();out["ready"]=archive.is_valid()&&current&&seeds.empty()&&arrival_seeds.empty()&&waiting.empty()&&dirty.empty()&&!changes&&error.is_empty();out["error"]=error;
    out["preparing"]=preparing;out["read_slots"]=read_slots;out["seed_attempts"]=int64_t(seed_attempts);out["read_polls"]=int64_t(read_polls);
    out["shadow_batches_enabled"]=bool(shadow_batches);
    out["shadow_batch_pages"]=shadow_batches?shadow_batches->active_pages():0;
    out["shadow_batch_meshes"]=shadow_batches?shadow_batches->meshes():0;
    out["shadow_batch_bytes"]=int64_t(shadow_batches?shadow_batches->charged():0);
    out["collections"]=int(collections.size());out["records"]=int64_t(records);out["rendered"]=int64_t(rendered);out["pages"]=int64_t(pages.size());out["pending_regions"]=int64_t(seeds.size()+arrival_seeds.size()+waiting.size());out["pending_changes"]=int64_t(changes);out["pending_uploads"]=int64_t(dirty.size());
    out["charged_bytes"]=int64_t(charged_bytes());out["byte_limit"]=int64_t(byte_limit);out["gpu_transform_bytes"]=int64_t(gpu_bytes);out["reads"]=int64_t(reads);out["uploads"]=int64_t(uploads);out["uploaded_bytes"]=int64_t(uploaded_bytes);out["last_records"]=int64_t(last_records);out["last_uploads"]=int64_t(last_uploads);out["last_usec"]=int64_t(last_usec);return out;
}
PackedInt64Array NativeModelHorizon::represented_ids(NativeStaticBatch *batch)const {
    PackedInt64Array ids;if(!batch)return ids;auto found=collections.find(batch->get_instance_id());if(found==collections.end())return ids;
    ids.resize(found->second.drawn.size());int index=0;for(const auto &entry:found->second.drawn)ids.set(index++,entry.first);ids.sort();return ids;
}
Dictionary NativeModelHorizon::visual_record(NativeStaticBatch *batch,int64_t identity)const {
    Dictionary out;if(!batch)return out;auto found=collections.find(batch->get_instance_id());if(found==collections.end())return out;
    auto location=found->second.drawn.find(identity);if(location==found->second.drawn.end())return out;
    const auto &page=pages.at(location->second.page);auto *instance=node(page.node);if(!instance)return out;
    out["node"]=instance;out["slot"]=int64_t(location->second.slot);out["transform"]=NativeStaticBatch::placement_transform(page.drawn[location->second.slot].transform);
    if(bool(get_meta("material_cluster_debug",false)))if(auto *manager=clusters(const_cast<NativeModelHorizon*>(this)))out["material_debug"]=manager->describe(location->second.page,batch->source_mesh->get_instance_id());
    return out;
}
}
