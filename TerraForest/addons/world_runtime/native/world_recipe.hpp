#pragma once
#include "biome_field.hpp"
#include "biome_extension.hpp"
#include "inhabited_region.hpp"
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <map>
#include <tuple>
namespace terraforest {
class NativeWorldRecipe : public godot::RefCounted {
    GDCLASS(NativeWorldRecipe,godot::RefCounted)
    godot::PackedByteArray state;
protected:
    static void _bind_methods() {
        godot::ClassDB::bind_method(godot::D_METHOD("compile_biome_field","parameters"),&NativeWorldRecipe::compile_biome_field);
        godot::ClassDB::bind_method(godot::D_METHOD("render_biomes_field","pixels","seed","field","origin","width","size"),&NativeWorldRecipe::render_biomes_field,DEFVAL(godot::Vector2i()),DEFVAL(256),DEFVAL(256));
        godot::ClassDB::bind_method(godot::D_METHOD("encode","options"),&NativeWorldRecipe::encode);
        godot::ClassDB::bind_method(godot::D_METHOD("island_layout","seed"),&NativeWorldRecipe::island_layout);
        godot::ClassDB::bind_method(godot::D_METHOD("island_assets","district","market","city"),&NativeWorldRecipe::island_assets);
        godot::ClassDB::bind_method(godot::D_METHOD("asset_recipe","assets"),&NativeWorldRecipe::asset_recipe);
        godot::ClassDB::bind_method(godot::D_METHOD("audit_island","sites","bridges"),&NativeWorldRecipe::audit_island);
        godot::ClassDB::bind_method(godot::D_METHOD("decode","data"),&NativeWorldRecipe::decode);
        godot::ClassDB::bind_method(godot::D_METHOD("coalesce_paving","regions"),&NativeWorldRecipe::coalesce_paving);
        godot::ClassDB::bind_method(godot::D_METHOD("validate_snapshot","data"),&NativeWorldRecipe::validate_snapshot);
        godot::ClassDB::bind_method(godot::D_METHOD("capture_snapshot"),&NativeWorldRecipe::capture_snapshot);
        godot::ClassDB::bind_method(godot::D_METHOD("restore_snapshot","data"),&NativeWorldRecipe::restore_snapshot);
        godot::ClassDB::bind_method(godot::D_METHOD("render_biomes","pixels","seed","profile","origin","width","size"),&NativeWorldRecipe::render_biomes,DEFVAL(godot::Vector2i()),DEFVAL(256),DEFVAL(256));
    }
public:
    static bool valid_biome_id(const godot::String &identity){
        if(identity.is_empty()||identity.length()>96)return false;
        for(int i=0;i<identity.length();++i){const char32_t c=identity[i];
            if(!(c>='a'&&c<='z')&&!(c>='0'&&c<='9')&&c!='.'&&c!='_'&&c!='-')return false;
        }return true;
    }
    godot::PackedByteArray compile_biome_field(const godot::PackedFloat64Array &parameters)const{return BiomeExtension::compile(parameters);}
    bool validate_biome_record(const godot::PackedByteArray &bytes)const{
        if(bytes.size()<85||bytes.size()>196||bytes.decode_u32(0)!=0x31504352||bytes.decode_u32(4)!=10)return false;
        const uint32_t base=bytes.decode_u32(8),name=bytes.decode_u32(12);
        if(base<28||base>44||base%4||name<1||name>96||bytes.size()!=16+int64_t(base)+name+40)return false;
        if(!validate_snapshot(bytes.slice(16,16+base)))return false;
        const godot::PackedByteArray id=bytes.slice(16+base,16+base+name);
        const godot::String identity=id.get_string_from_utf8();
        if(identity.to_utf8_buffer()!=id||!valid_biome_id(identity))return false;
        BiomeExtension field;return field.configure(bytes.slice(16+base+name))&&field.enabled;
    }

    godot::Dictionary island_layout(int64_t seed) const {return inhabited_layout(seed);}
    godot::Array island_assets(int district,const godot::Array &market,const godot::Array &city) const {return inhabited_assets(district,market,city);}
    godot::Array asset_recipe(const godot::Array &assets) const {return inhabited_asset_recipe(assets);}
    godot::Dictionary audit_island(const godot::Array &sites,const godot::Array &bridges) const {return inhabited_audit(sites,bridges);}
    // Original 0BSD: adjacent districts share one destructible sidewalk cell.
    // Keep first ownership, reject different blocks, and expose no partial result.
    godot::Dictionary coalesce_paving(const godot::Array &regions) const {
        using namespace godot;
        Dictionary result;result["ok"]=false;
        if(regions.size()>256)return result;
        std::map<std::tuple<int,int,int>,int> seen;Array output;int input=0,duplicates=0;
        for(int region=0;region<regions.size();region++){
            if(regions[region].get_type()!=Variant::PACKED_INT32_ARRAY)return result;
            PackedInt32Array records=regions[region],unique;
            if(records.size()%4||records.size()/4>262144-input)return result;
            input+=records.size()/4;
            for(int at=0;at<records.size();at+=4){
                int x=records[at],y=records[at+1],z=records[at+2],word=records[at+3];
                if(x<0||x>=2000||z<0||z>=2000||y<0||y>=255||word<=0)return result;
                auto [entry,added]=seen.emplace(std::make_tuple(x,y,z),word);
                if(!added){
                    if(entry->second!=word){result["reason"]="Conflicting sidewalk cells";result["position"]=Vector3i(x,y,z);return result;}
                    ++duplicates;continue;
                }
                for(int offset=0;offset<4;offset++)unique.push_back(records[at+offset]);
            }
            output.append(unique);
        }
        result["ok"]=true;result["regions"]=output;result["unique_cells"]=input-duplicates;result["shared_cells"]=duplicates;return result;
    }
    godot::PackedByteArray encode(const godot::Dictionary &options) const {
        if(options.has("biome_field")||options.has("biome_id")){
            if(options.get("biome_field",godot::Variant()).get_type()!=godot::Variant::PACKED_BYTE_ARRAY||options.get("biome_id",godot::Variant()).get_type()!=godot::Variant::STRING)return {};
            const godot::String identity=options["biome_id"];const godot::PackedByteArray field=options["biome_field"];
            BiomeExtension compiled;if(!valid_biome_id(identity)||!compiled.configure(field)||!compiled.enabled)return {};
            godot::Dictionary original=options.duplicate();original.erase("biome_field");original.erase("biome_id");
            const godot::PackedByteArray base=encode(original),name=identity.to_utf8_buffer();if(base.is_empty())return {};
            godot::PackedByteArray result;result.resize(16);result.encode_u32(0,0x31504352);result.encode_u32(4,10);result.encode_u32(8,base.size());result.encode_u32(12,name.size());
            result.append_array(base);result.append_array(name);result.append_array(field);
            return validate_biome_record(result)?result:godot::PackedByteArray();
        }

        godot::PackedByteArray bytes;
        const char *names[]={"biome","settlements","districts","network","trails","road_grid","material_veins","introduction","profile"};
        if(options.size()<5||options.size()>9)return bytes;
        const int count=options.size();
        bytes.resize(8+count*4);bytes.fill(0);bytes.encode_u32(0,0x31504352);bytes.encode_u32(4,count==5?1:2);
        for(int index=0;index<count;++index){
            if(!options.has(names[index])||options[names[index]].get_type()!=godot::Variant::INT)return {};
            const int64_t value=options[names[index]];
            if(value<0||value>8)return {};
            bytes.encode_u32(8+index*4,uint32_t(value));
        }
        if(count==6&&bytes.decode_u32(28)>=2)bytes.encode_u32(4,bytes.decode_u32(28)+1);
        if(count==7)bytes.encode_u32(4,5);
        if(count==7&&(bytes.decode_u32(16)>2||bytes.decode_u32(20)>1))bytes.encode_u32(4,6);
        if(count==8)bytes.encode_u32(4,7);
        if(count==9)bytes.encode_u32(4,bytes.decode_u32(40)==2?(bytes.decode_u32(36)==1?11:9):8);
        return validate_snapshot(bytes)?bytes:godot::PackedByteArray();
    }
    bool validate_snapshot(const godot::PackedByteArray &bytes) const {
        if(bytes.is_empty())return true;
        if(bytes.size()>=8&&bytes.decode_u32(4)==10)return validate_biome_record(bytes);
        if((bytes.size()!=28&&bytes.size()!=32&&bytes.size()!=36&&bytes.size()!=40&&bytes.size()!=44)||bytes.decode_u32(0)!=0x31504352)return false;
        if(bytes.size()==28&&bytes.decode_u32(4)!=1)return false;
        if(bytes.size()==32&&(bytes.decode_u32(28)>3||bytes.decode_u32(4)!=(bytes.decode_u32(28)>=2?bytes.decode_u32(28)+1:2)))return false;
        if(bytes.size()==36&&((bytes.decode_u32(4)!=5&&bytes.decode_u32(4)!=6)||bytes.decode_u32(28)>3||bytes.decode_u32(32)>1))return false;
        if(bytes.size()==40&&(bytes.decode_u32(4)!=7||bytes.decode_u32(28)>3||bytes.decode_u32(32)>1||bytes.decode_u32(36)>1))return false;
        if(bytes.size()==44&&(bytes.decode_u32(4)!=(bytes.decode_u32(40)==2?(bytes.decode_u32(36)==1?11u:9u):8u)||bytes.decode_u32(28)>3||bytes.decode_u32(32)>1||bytes.decode_u32(36)>1||bytes.decode_u32(40)>2))return false;
        const auto settlements=bytes.decode_u32(12),districts=bytes.decode_u32(16);
        if(bytes.size()==44&&bytes.decode_u32(40)>=1)
            return bytes.decode_u32(8)<=2&&settlements==7&&districts==1&&bytes.decode_u32(20)<=2&&bytes.decode_u32(24)<=2;
        const bool expanded=bytes.decode_u32(4)>=6;
        return bytes.decode_u32(8)<=2&&settlements>=1&&settlements<=3&&districts>=1&&districts<=(expanded?3u:2u)
            &&settlements*districts<=(expanded?9u:6u)&&bytes.decode_u32(20)<=(expanded?2u:1u)&&bytes.decode_u32(24)<=2;
    }
    godot::Dictionary decode(const godot::PackedByteArray &bytes) const {
        godot::Dictionary result;
        if(bytes.size()>=8&&bytes.decode_u32(4)==10){
            if(!validate_biome_record(bytes))return result;
            const uint32_t base=bytes.decode_u32(8),name=bytes.decode_u32(12);
            result=decode(bytes.slice(16,16+base));result["biome_id"]=bytes.slice(16+base,16+base+name).get_string_from_utf8();result["biome_field"]=bytes.slice(16+base+name);return result;
        }
        if(bytes.is_empty()||!validate_snapshot(bytes))return result;
        const char *names[]={"biome","settlements","districts","network","trails"};
        for(int index=0;index<5;++index)result[names[index]]=int(bytes.decode_u32(8+index*4));
        if(bytes.size()>=32)result["road_grid"]=int(bytes.decode_u32(28));
        if(bytes.size()>=36)result["material_veins"]=int(bytes.decode_u32(32));
        if(bytes.size()>=40)result["introduction"]=int(bytes.decode_u32(36));
        if(bytes.size()==44)result["profile"]=int(bytes.decode_u32(40));
        return result;
    }
    godot::PackedByteArray capture_snapshot() const {return state;}
    bool restore_snapshot(const godot::PackedByteArray &bytes) {
        if(!validate_snapshot(bytes))return false;
        state=bytes;return true;
    }
    godot::PackedByteArray render_biomes(const godot::PackedByteArray &pixels,int64_t seed,int profile,godot::Vector2i origin=godot::Vector2i(),int width=256,int size=256) const {return render_biomes_impl(pixels,seed,profile,godot::PackedByteArray(),origin,width,size); }
    godot::PackedByteArray render_biomes_field(const godot::PackedByteArray &pixels,int64_t seed,const godot::PackedByteArray &field,godot::Vector2i origin=godot::Vector2i(),int width=256,int size=256) const {
        if(field.is_empty())return {};return render_biomes_impl(pixels,seed,0,field,origin,width,size);
    }
    godot::PackedByteArray render_biomes_impl(const godot::PackedByteArray &pixels,int64_t seed,int profile,const godot::PackedByteArray &field,godot::Vector2i origin,int width,int size) const {
        BiomeExtension custom;if(!custom.configure(field))return {};
        if(size<64||size>1024||width<1||width>size||pixels.is_empty()||pixels.size()%(width*4)||pixels.size()>size*size*4||origin.x<0||origin.y<0||origin.x+width>size||origin.y+pixels.size()/(width*4)>size||seed<0||seed>0x7fffffff||profile<0||profile>2)return {};
        auto result=pixels.duplicate();auto *data=result.ptrw();
        for(int row=0;row<pixels.size()/(width*4);++row)for(int column=0;column<width;++column){
            const int offset=(row*width+column)*4;
            if(data[offset+1]<=data[offset]*1.09||data[offset+1]<=data[offset+2]*1.18)continue;
            const double x=(origin.x+column+.5)*2000.0/size,z=(origin.y+row+.5)*2000.0/size;
            const double woodland=custom.enabled?custom.woodland(x,z,uint32_t(seed)):biome_woodland(x,z,uint32_t(seed),profile);
            const double factors[3]={1.04-.53*woodland,1.02-.39*woodland,.94-.35*woodland};
            for(int channel=0;channel<3;++channel)data[offset+channel]=uint8_t(std::clamp(data[offset+channel]*factors[channel],0.0,255.0));
        }
        return result;
    }
};
}
