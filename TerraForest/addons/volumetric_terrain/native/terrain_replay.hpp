// SPDX-License-Identifier: 0BSD
#pragma once
#include "terrain_field_patch.hpp"
#include "terrain_cube_patch.hpp"
#include <godot_cpp/variant/packed_byte_array.hpp>
namespace terraforest::replay {
constexpr int header=48,limit=4*1024*1024;
constexpr u32 magic=0x50544654; // TFTP
struct Product {int before=0,after=0,edits=0;u64 samples=0;godot::PackedByteArray field,cubes;};
inline bool decode(const godot::PackedByteArray &bytes,Product &out){
    if(bytes.size()<header+4||bytes.size()>limit||bytes.decode_u32(0)!=magic||bytes.decode_u32(4)!=1||bytes.decode_u32(36))return false;
    const u32 before=bytes.decode_u32(8),after=bytes.decode_u32(12),edits=bytes.decode_u32(16),field=bytes.decode_u32(28),cubes=bytes.decode_u32(32);
    if(before>INT_MAX||after>INT_MAX||edits>INT_MAX||after<=before||after-before>4||field>FIELD_PATCH_LIMIT||cubes>CUBE_PATCH_LIMIT||int64_t(field)+cubes+header+4!=bytes.size()||bytes.decode_u32(bytes.size()-4)!=field_patch_checksum(bytes.ptr(),bytes.size()-4))return false;
    out.before=before;out.after=after;out.edits=edits;out.samples=bytes.decode_u64(40);
    out.field=bytes.slice(header,header+field);out.cubes=bytes.slice(header+field,bytes.size()-4);
    FieldPatchBounds f;CubePatchBounds c;int fs=0,cs=0;u32 fg=0,cg=0;
    if(!validate_field_patch(out.field.ptr(),out.field.size(),f,fs,fg)||!validate_cube_patch(out.cubes.ptr(),out.cubes.size(),c,cs,cg)||fs!=cs||fg!=cg||u32(fs)!=bytes.decode_u32(20)||fg!=bytes.decode_u32(24))return false;
    return f.x==c.x&&f.y==c.y&&f.z==c.z&&f.width==c.width&&f.height==c.height&&f.depth==c.depth;
}
inline godot::PackedByteArray capture(World &world,const godot::Vector3i &origin,const godot::Vector3i &size,int before){
    if(before<0||world.revision<=before||world.revision-before>4)return {};
    Bytes field,cubes;const FieldPatchBounds f{origin.x,origin.y,origin.z,size.x,size.y,size.z};const CubePatchBounds c{origin.x,origin.y,origin.z,size.x,size.y,size.z};
    if(!capture_field_patch(world,f,field)||!capture_cube_patch(world,c,cubes)){field.release();cubes.release();return {};}
    godot::PackedByteArray bytes;
    const int count=header+field.n+cubes.n+4;
    if(count<=limit&&bytes.resize(count)==godot::OK){
        bytes.fill(0);bytes.encode_u32(0,magic);bytes.encode_u32(4,1);bytes.encode_u32(8,before);bytes.encode_u32(12,world.revision);bytes.encode_u32(16,world.edits);bytes.encode_u32(20,u32(world.seed));bytes.encode_u32(24,world.generator_id);bytes.encode_u32(28,field.n);bytes.encode_u32(32,cubes.n);bytes.encode_u64(40,world.changed_samples);
        copy_bytes(bytes.ptrw()+header,field.p,field.n);copy_bytes(bytes.ptrw()+header+field.n,cubes.p,cubes.n);bytes.encode_u32(count-4,field_patch_checksum(bytes.ptr(),count-4));
    }
    field.release();cubes.release();return bytes;
}
inline bool apply(World &world,const godot::PackedByteArray &bytes,FieldPatchResult &field,CubePatchResult &cubes){
    Product product;if(!decode(bytes,product)||world.revision!=product.before||world.revision>INT_MAX-4||world.edits>INT_MAX-4||u32(world.seed)!=bytes.decode_u32(20)||world.generator_id!=bytes.decode_u32(24))return false;
    CubePatchPrepared prepared;
    if(!prepare_cube_patch(world,product.cubes.ptr(),product.cubes.size(),world.revision,prepared))return false;
    if(!restore_field_patch(world,product.field.ptr(),product.field.size(),world.revision,field))return false;
    commit_cube_patch(world,product.cubes.ptr(),prepared,cubes);
    world.revision=product.after;world.edits=product.edits;world.changed_samples=product.samples;return true;
}
}
