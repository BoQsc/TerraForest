// SPDX-License-Identifier: 0BSD
#pragma once
#include "biome_field.hpp"
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
namespace terraforest {
// Compiled immutable field parameters. Existing built-in calls remain unchanged;
// a world/worker owns its own optional value, never a process-global override.
struct BiomeExtension {
    double broad_scale=230,edge_scale=65,threshold=.34,gain=4;
    bool enabled=false;
    static constexpr uint32_t MAGIC=0x31464254;
    static bool valid(double broad,double edge,double threshold,double gain){
        return std::isfinite(broad)&&std::isfinite(edge)&&std::isfinite(threshold)&&std::isfinite(gain)
            &&broad>=1&&broad<=8192&&edge>=1&&edge<=8192&&threshold>=0&&threshold<=1&&gain>=0&&gain<=32;
    }
    static godot::PackedByteArray compile(const godot::PackedFloat64Array &parameters){
        godot::PackedByteArray data;
        if(parameters.size()!=4||!valid(parameters[0],parameters[1],parameters[2],parameters[3]))return data;
        data.resize(40);data.encode_u32(0,MAGIC);data.encode_u32(4,1);
        for(int i=0;i<4;++i)data.encode_double(8+i*8,parameters[i]);return data;
    }
    bool configure(const godot::PackedByteArray &data){
        if(data.is_empty()){enabled=false;return true;}
        if(data.size()!=40||data.decode_u32(0)!=MAGIC||data.decode_u32(4)!=1)return false;
        const double broad=data.decode_double(8),edge=data.decode_double(16),cutoff=data.decode_double(24),power=data.decode_double(32);
        if(!valid(broad,edge,cutoff,power))return false;
        broad_scale=broad;edge_scale=edge;threshold=cutoff;gain=power;enabled=true;return true;
    }
    double woodland(double x,double z,uint32_t seed)const{
        const double broad=biome_noise(x/broad_scale,z/broad_scale,seed^0x76b3a921u);
        const double edge=biome_noise(x/edge_scale,z/edge_scale,seed^0x1b873593u);
        return std::clamp((broad*.8+edge*.2-threshold)*gain,0.0,1.0);
    }
};
}
