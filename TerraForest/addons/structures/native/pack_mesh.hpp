// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/classes/mesh.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <cmath>
namespace terraforest {
class NativePackMesh : public godot::RefCounted {
    GDCLASS(NativePackMesh,godot::RefCounted)
protected:
    static void _bind_methods(){
        godot::ClassDB::bind_method(godot::D_METHOD("merge","surfaces","tints","properties"),&NativePackMesh::merge);
        godot::ClassDB::bind_method(godot::D_METHOD("merge_transformed","surfaces","poses"),&NativePackMesh::merge_transformed);
    }
public:
    // Frozen render-cost control. Keep the existing per-vertex PBR channels;
    // only positions/normals/index offsets change. Production pages never call
    // this synchronous diagnostic compiler. Admit output before allocating it.
    godot::Array merge_transformed(const godot::Array &surfaces,const godot::TypedArray<godot::Transform3D> &poses)const {
        using namespace godot;
        if(surfaces.is_empty()||surfaces.size()>4096||surfaces.size()!=poses.size())return {};
        int64_t vertices=0,indices=0;bool tangents=false;
        for(int s=0;s<surfaces.size();++s){
            Array a=surfaces[s];if(a.size()!=Mesh::ARRAY_MAX)return {};
            const Transform3D pose=poses[s];const double determinant=pose.basis.determinant();
            if(!pose.is_finite()||!std::isfinite(determinant)||std::abs(determinant)<1e-9)return {};
            // These are the converter's exact five fixed channels. Everything
            // else must stay on the original renderer instead of being dropped.
            for(int channel=0;channel<Mesh::ARRAY_MAX;++channel)
                if(channel!=Mesh::ARRAY_VERTEX&&channel!=Mesh::ARRAY_NORMAL&&channel!=Mesh::ARRAY_TANGENT&&channel!=Mesh::ARRAY_TEX_UV&&channel!=Mesh::ARRAY_TEX_UV2&&channel!=Mesh::ARRAY_COLOR&&channel!=Mesh::ARRAY_INDEX&&a[channel].get_type()!=Variant::NIL)return {};
            if(a[Mesh::ARRAY_VERTEX].get_type()!=Variant::PACKED_VECTOR3_ARRAY||a[Mesh::ARRAY_NORMAL].get_type()!=Variant::PACKED_VECTOR3_ARRAY||a[Mesh::ARRAY_TEX_UV].get_type()!=Variant::PACKED_VECTOR2_ARRAY||a[Mesh::ARRAY_TEX_UV2].get_type()!=Variant::PACKED_VECTOR2_ARRAY||a[Mesh::ARRAY_COLOR].get_type()!=Variant::PACKED_COLOR_ARRAY)return {};
            PackedVector3Array v=a[Mesh::ARRAY_VERTEX],n=a[Mesh::ARRAY_NORMAL];PackedVector2Array uv=a[Mesh::ARRAY_TEX_UV],pbr=a[Mesh::ARRAY_TEX_UV2];PackedColorArray color=a[Mesh::ARRAY_COLOR];
            PackedInt32Array ix;if(a[Mesh::ARRAY_INDEX].get_type()!=Variant::NIL)ix=a[Mesh::ARRAY_INDEX];
            const bool has_tangents=a[Mesh::ARRAY_TANGENT].get_type()!=Variant::NIL;
            if(!s)tangents=has_tangents;
            if(has_tangents!=tangents)return {};
            if(has_tangents){
                if(a[Mesh::ARRAY_TANGENT].get_type()!=Variant::PACKED_FLOAT32_ARRAY)return {};
                PackedFloat32Array tangent=a[Mesh::ARRAY_TANGENT];if(tangent.size()!=v.size()*4)return {};
            }
            if(v.is_empty()||n.size()!=v.size()||uv.size()!=v.size()||pbr.size()!=v.size()||color.size()!=v.size()||(ix.is_empty()?v.size():ix.size())%3)return {};
            for(int i=0;i<ix.size();++i)if(ix[i]<0||ix[i]>=v.size())return {};
            vertices+=v.size();indices+=ix.is_empty()?v.size():ix.size();
            if(vertices*72+indices*4>32*1024*1024)return {};
        }
        PackedVector3Array v,n;PackedVector2Array uv,pbr;PackedColorArray color;PackedInt32Array ix;PackedFloat32Array tangent;
        v.resize(vertices);n.resize(vertices);uv.resize(vertices);pbr.resize(vertices);color.resize(vertices);ix.resize(indices);if(tangents)tangent.resize(vertices*4);
        auto *vp=v.ptrw(),*np=n.ptrw();auto *up=uv.ptrw(),*pp=pbr.ptrw();auto *cp=color.ptrw();auto *ip=ix.ptrw();float *tp=tangents?tangent.ptrw():nullptr;
        int offset=0,index=0;
        for(int s=0;s<surfaces.size();++s){
            Array a=surfaces[s];const Transform3D pose=poses[s];const Basis normals=pose.basis.inverse().transposed();
            PackedVector3Array sv=a[Mesh::ARRAY_VERTEX],sn=a[Mesh::ARRAY_NORMAL];PackedVector2Array su=a[Mesh::ARRAY_TEX_UV],sp=a[Mesh::ARRAY_TEX_UV2];PackedColorArray sc=a[Mesh::ARRAY_COLOR];
            PackedInt32Array si;if(a[Mesh::ARRAY_INDEX].get_type()!=Variant::NIL)si=a[Mesh::ARRAY_INDEX];
            for(int i=0;i<sv.size();++i){vp[offset+i]=pose.xform(sv[i]);np[offset+i]=normals.xform(sn[i]).normalized();up[offset+i]=su[i];pp[offset+i]=sp[i];cp[offset+i]=sc[i];}
            const int count=si.is_empty()?sv.size():si.size();const bool reflected=pose.basis.determinant()<0;
            if(tangents){
                PackedFloat32Array st=a[Mesh::ARRAY_TANGENT];
                for(int i=0;i<sv.size();++i){
                    const Vector3 direction=pose.basis.xform(Vector3(st[i*4],st[i*4+1],st[i*4+2])).normalized();
                    tp[(offset+i)*4]=direction.x;tp[(offset+i)*4+1]=direction.y;tp[(offset+i)*4+2]=direction.z;tp[(offset+i)*4+3]=st[i*4+3]*(reflected?-1:1);
                }
            }
            for(int i=0;i<count;i+=3){
                ip[index++]=offset+(si.is_empty()?i:si[i]);
                ip[index++]=offset+(si.is_empty()?i+(reflected?2:1):si[i+(reflected?2:1)]);
                ip[index++]=offset+(si.is_empty()?i+(reflected?1:2):si[i+(reflected?1:2)]);
            }
            offset+=sv.size();
        }
        Array result;result.resize(Mesh::ARRAY_MAX);result[Mesh::ARRAY_VERTEX]=v;result[Mesh::ARRAY_NORMAL]=n;result[Mesh::ARRAY_TEX_UV]=uv;result[Mesh::ARRAY_TEX_UV2]=pbr;result[Mesh::ARRAY_COLOR]=color;result[Mesh::ARRAY_INDEX]=ix;if(tangents)result[Mesh::ARRAY_TANGENT]=tangent;return result;
    }
    godot::Array merge(const godot::Array &surfaces,const godot::PackedColorArray &tints,const godot::PackedVector2Array &properties) const {
        using namespace godot;
        if(surfaces.is_empty()||surfaces.size()>512||tints.size()!=surfaces.size()||properties.size()!=surfaces.size())return {};
        int64_t vertices=0,indices=0;
        for(int s=0;s<surfaces.size();++s){
            Array a=surfaces[s];if(a.size()!=Mesh::ARRAY_MAX)return {};
            if(a[Mesh::ARRAY_VERTEX].get_type()!=Variant::PACKED_VECTOR3_ARRAY||a[Mesh::ARRAY_NORMAL].get_type()!=Variant::PACKED_VECTOR3_ARRAY||a[Mesh::ARRAY_TEX_UV].get_type()!=Variant::PACKED_VECTOR2_ARRAY)return {};
            PackedVector3Array v=a[Mesh::ARRAY_VERTEX],n=a[Mesh::ARRAY_NORMAL];PackedVector2Array uv=a[Mesh::ARRAY_TEX_UV];
            PackedInt32Array ix;if(a[Mesh::ARRAY_INDEX].get_type()!=Variant::NIL)ix=a[Mesh::ARRAY_INDEX];
            if(n.size()!=v.size()||uv.size()!=v.size())return {};
            for(int i=0;i<ix.size();++i)if(ix[i]<0||ix[i]>=v.size())return {};
            vertices+=v.size();indices+=ix.is_empty()?v.size():ix.size();
            if(vertices>2000000||indices>12000000)return {};
        }
        PackedVector3Array v,n;PackedVector2Array uv,pbr;PackedColorArray color;PackedInt32Array ix;
        v.resize(vertices);n.resize(vertices);uv.resize(vertices);pbr.resize(vertices);color.resize(vertices);ix.resize(indices);
        auto *vp=v.ptrw(),*np=n.ptrw();auto *up=uv.ptrw(),*pp=pbr.ptrw();auto *cp=color.ptrw();auto *ip=ix.ptrw();
        int offset=0,index=0;
        for(int s=0;s<surfaces.size();++s){
            Array a=surfaces[s];PackedVector3Array sv=a[Mesh::ARRAY_VERTEX],sn=a[Mesh::ARRAY_NORMAL];PackedVector2Array su=a[Mesh::ARRAY_TEX_UV];
            PackedInt32Array si;if(a[Mesh::ARRAY_INDEX].get_type()!=Variant::NIL)si=a[Mesh::ARRAY_INDEX];
            const auto tint=tints[s];const auto material=properties[s];
            for(int i=0;i<sv.size();++i){vp[offset+i]=sv[i];np[offset+i]=sn[i];up[offset+i]=su[i];pp[offset+i]=material;cp[offset+i]=tint;}
            const int count=si.is_empty()?sv.size():si.size();
            for(int i=0;i<count;++i)ip[index++]=offset+(si.is_empty()?i:si[i]);
            offset+=sv.size();
        }
        Array result;result.resize(Mesh::ARRAY_MAX);result[Mesh::ARRAY_VERTEX]=v;result[Mesh::ARRAY_NORMAL]=n;result[Mesh::ARRAY_TEX_UV]=uv;
        result[Mesh::ARRAY_TEX_UV2]=pbr;result[Mesh::ARRAY_COLOR]=color;result[Mesh::ARRAY_INDEX]=ix;return result;
    }
};
}
