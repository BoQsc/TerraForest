// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <cstring>
#include <cmath>
#include <cstdint>
namespace terraforest::replication {
// Owner payloads are opaque to the session. Identity, spatial membership and
// revision live in this one native envelope, shared by every source family.
constexpr int HEADER=32,MAX_BODY=512,MAX_RECORDS=8192,MAX_PACKET=1168;
constexpr uint32_t ALIVE=1,HIDDEN=2;
inline void u32(uint8_t *p,uint32_t v){for(int i=0;i<4;i++)p[i]=uint8_t(v>>(i*8));}
inline uint32_t u32(const uint8_t *p){uint32_t v=0;for(int i=0;i<4;i++)v|=uint32_t(p[i])<<(i*8);return v;}
inline void u64(uint8_t *p,uint64_t v){u32(p,uint32_t(v));u32(p+4,uint32_t(v>>32));}
inline uint64_t u64(const uint8_t *p){return u32(p)|(uint64_t(u32(p+4))<<32);}
inline void f32(uint8_t *p,float value){uint32_t v;std::memcpy(&v,&value,4);u32(p,v);}
inline float f32(const uint8_t *p){uint32_t v=u32(p);float value;std::memcpy(&value,&v,4);return value;}
inline void vector(uint8_t *p,godot::Vector3 v){f32(p,v.x);f32(p+4,v.y);f32(p+8,v.z);}
inline godot::Vector3 vector(const uint8_t *p){return {f32(p),f32(p+4),f32(p+8)};}
inline bool newer(uint32_t a,uint32_t b){return a!=b&&uint32_t(a-b)<0x80000000u;}
inline bool header_valid(const uint8_t *p){return u64(p)>0&&u64(p)<=INT64_MAX&&u32(p+8)>0&&(u32(p+28)&~3u)==0&&vector(p+16).is_finite()&&vector(p+16).length_squared()<1e14;}
inline void header(uint8_t *p,uint64_t entity,uint32_t generation,uint32_t revision,godot::Vector3 position,uint32_t flags){u64(p,entity);u32(p+8,generation);u32(p+12,revision);vector(p+16,position);u32(p+28,flags);}
}
