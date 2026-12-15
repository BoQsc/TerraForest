// SPDX-License-Identifier: 0BSD
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <algorithm>
#include <cmath>
#include <map>
#include <tuple>

using namespace godot;
namespace terraforest {
// The original survey remains the owner of the mouth, upper line and station.
// Every additional opening stays inside that footprint. Away from the two
// junctions the lower return runs below the station and its ten sleepers.
class NativeBlackridge : public RefCounted {
    GDCLASS(NativeBlackridge,RefCounted)
    struct Drive {Vector3 start,end;float radius,clearance;};
    static Vector3 turn(Vector3 p,int rotation) {
        for(int i=0;i<rotation;++i)p=Vector3(1-p.z,p.y,p.x);
        return p;
    }
    static int64_t anchor(Vector3i origin,int rotation,int slot) {
        return (1LL<<40)|(1LL<<42)|(origin.x+1)|((origin.z+1)<<11)|(rotation<<22)|
               (int64_t(slot+1)<<24)|(int64_t(origin.y)<<29);
    }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("layout","origin","rotation"),&NativeBlackridge::layout);
        ClassDB::bind_method(D_METHOD("chime"),&NativeBlackridge::chime);
        ClassDB::bind_method(D_METHOD("buried","field"),&NativeBlackridge::buried);
        ClassDB::bind_method(D_METHOD("timbers","blocks"),&NativeBlackridge::timbers);
        ClassDB::bind_method(D_METHOD("extend_journal","journal","key","bounds","residents"),&NativeBlackridge::extend_journal);
    }
public:
    Dictionary layout(Vector3i origin,int rotation) const {
        if(rotation<0||rotation>3||origin.x<10||origin.z<10||origin.y<13||origin.y>230)return {};
        const auto point=[&](Vector3 local){return Vector3(origin)+turn(local,rotation);};
        const Drive drives[]={
            // A short broken trestle. The dry west footway descends gently
            // from the same landing, passes the catch shelf, then rejoins.
            {{-9.5,0,16.5},{-9.5,0,36.5},2.6,4.2},
            {{-9.5,0,23.5},{-9.5,0,27.5},5,6},
            {{-13.75,0,18.5},{-13.75,-2,26.75},1.95,3.3},
            {{-13.75,-2,26.75},{-13.5,0,35},1.95,3.3},
            {{-12,-2,26.5},{-9,-2,22.5},2.45,4.15},
            {{-6.5,-3.5,23},{-6.5,-3.5,25},2.3,3.8},
            // A descending hook around the loading station. Level bays break
            // the grade and keep sleeping bodies off the transitions.
            {{-12.5,0,36.5},{-12.5,0,40},2.6,4.2},
            {{-12.5,0,40},{-12.5,-2.5,51},2.3,3.8},
            {{-12.5,-2.5,51},{-11,-3.6,56},2.3,3.8},
            {{-11,-3.6,56},{-7,-4.7,60},2.3,3.8},
            {{-7,-4.7,60},{-1,-6,61.45},1.55,2.7},
            {{-1,-6,61.45},{7.5,-6,61.45},1.55,2.7},
            {{7.5,-6,61.45},{10.5,-6,55},1.55,2.7},
            {{10.5,-6,55},{10.5,-6,51},2.6,4},
            {{10.5,-6,51},{10.5,-6,48},2,3.4},
            {{10.5,-6,48},{7.5,0,23.5},2.1,3.5}
        };
        Array segments;
        for(const auto &d:drives){
            const auto a=point(d.start),b=point(d.end);
            const auto low=a.min(b)-Vector3(d.radius,1,d.radius);
            const auto high=a.max(b)+Vector3(d.radius,d.clearance,d.radius);
            Dictionary part;part["start"]=a;part["finish"]=b;part["half_width"]=d.radius;
            part["clearance"]=d.clearance;part["depth"]=1.;part["material"]=1;part["shoulder"]=0.;
            part["arched"]=true;part["cut_only"]=true;part["phase"]="excavation";part["bounds"]=AABB(low,high-low);
            segments.push_back(part);
        }
        Array sleepers;PackedInt64Array keys;
        const Vector3 positions[]={{-8.5,0,31},{-13.5,0,39},{9.5,-6,54}};
        for(int i=0;i<3;++i){
            const auto id=anchor(origin,rotation,13+i);
            Dictionary entry;entry["key"]=id;entry["position"]=point(positions[i])+Vector3(0,.002,0);
            entry["yaw"]=(i==2?1.57:3.14)-rotation*1.57079632679;
            entry["pose"]=i==1?2:1;
            sleepers.push_back(entry);keys.append(id);
        }
        Dictionary out;out["segments"]=segments;out["sleepers"]=sleepers;out["keys"]=keys;
        out["pool"]=AABB(point({-10,-5,19}).min(point({-2,-5,29})),rotation%2?Vector3(10,4,8):Vector3(8,4,10));
        out["level"]=origin.y-2.25;out["seed"]=point({-6.5,-3,24});
        return out;
    }
    // Two struck bronze tones. Generated on first approach, shared by
    // subsequent swings. Signed mono PCM at 22.05 kHz.
    PackedByteArray chime() const {
        constexpr int rate=22050,count=rate*2;
        PackedByteArray pcm;pcm.resize(count*2);
        for(int i=0;i<count;++i){
            const double t=double(i)/rate;
            auto strike=[](double s){
                if(s<=0)return 0.;
                const double angle=2*3.141592653589793*622*s;
                return std::min(1.,s*300.)*(std::exp(-3*s)*(.48*std::sin(angle)+.23*std::sin(angle*2.013))+
                       std::exp(-9*s)*(.18*std::sin(angle*2.63)+.11*std::sin(angle*4.32)));
            };
            pcm.encode_s16(i*2,int16_t((strike(t)+strike(t-.31)*.72)*23000));
        }
        return pcm;
    }
    // Only accept validated TFP1 patches from the band below the old site.
    // Unknown hollow space could be a player's cellar or another cave.
    bool buried(const PackedByteArray &field) const {
        if(field.size()<51||field.decode_u32(0)!=0x31504654||field.decode_u32(4)!=1||
           field.size()!=48+int64_t(field.decode_u32(40))*3)return false;
        for(int i=44;i<field.size()-4;i+=3)if(field.decode_s16(i)>=0)return false;
        return true;
    }
    PackedInt32Array timbers(Object *blocks) const {
        if(!blocks||!blocks->has_method("encode_block"))return {};
        const auto encode=[&](int shape){return int(blocks->call("encode_block",shape,0,1,3));};
        const int beam=encode(1),slab=encode(2),post=encode(5),plank=encode(8);
        std::map<std::tuple<int,int,int>,int> cells;
        auto put=[&](int x,int y,int z,int word){cells[{x,y,z}]=word;};
        // One missing metre of deck, three clear lanes through the scale house.
        for(int z=20;z<=28;++z)if(z!=22)
            for(int x=-12;x<=-8;++x)put(x,-1,z,plank);
        for(int x:{-12,-8}){
            for(int z:{20,21,24,25,26})put(x,0,z,slab);
            for(int z:{23,27})for(int y=0;y<5;++y)put(x,y,z,post);
            for(int z:{21,23,27}){put(x,-2,z,post);put(x,-1,z,beam);}
        }
        for(int x=-12;x<=-8;++x){
            for(int z=23;z<=27;++z)put(x,3,z,plank);
        }
        // Suspended cross heads with a light well over the deck.
        for(int z:{23,27})for(int x=-13;x<=-7;++x)put(x,5,z,beam);
        for(int z:{24,25,26})cells.erase({-10,3,z});
        // Pit props on the two grades. Keep headroom through the lintels.
        auto frame=[&](int center,int low,int z){
            for(int x:{center-2,center+2})for(int y=low;y<low+3;++y)put(x,y,z,post);
            for(int x=center-2;x<=center+2;++x)put(x,low+3,z,beam);
        };
        frame(-13,-2,45);
        frame(-13,-3,50);
        frame(9,-5,42);
        frame(8,-3,33);
        // Bell door and framed return. No bars across the pedestrian route.
        for(int x=8;x<=12;++x)for(int y=-6;y<=-3;++y)
            if(x!=10||y>=-4)put(x,y,50,beam);
        PackedInt32Array records;
        for(const auto &[pos,word]:cells){
            const auto &[x,y,z]=pos;records.append(x);records.append(y);records.append(z);records.append(word);
        }
        return records;
    }
    // TFQ1 is owned and revalidated by NativeQuestLog. Preserve the journal
    // header, all counters, the 13 original bits and every other record.
    PackedByteArray extend_journal(const PackedByteArray &data,int64_t key,AABB bounds,const PackedInt64Array &ids) const {
        if(data.size()<48||data.size()>1024*1024||data.decode_u32(0)!=0x31514654||
           data.decode_u32(4)>3||ids.size()!=16||ids[0]!=key)return {};
        int at=48;
        for(uint32_t i=0;i<data.decode_u32(12);++i){
            if(at+84>data.size())return {};
            const int n=data.decode_u16(at+68),c=data.decode_u16(at+70),l=data.decode_u16(at+72),t=data.decode_u16(at+74);
            const int text=at+84,first=text+l+t,end=first+n*8;
            if(end+c*8>data.size())return {};
            if(int64_t(data.decode_u64(at))==key){
                if(n!=13||c!=5||data.slice(text,text+l).get_string_from_utf8()!="coal_mine")return {};
                for(int j=0;j<n;++j)if(int64_t(data.decode_u64(first+j*8))!=ids[j])return {};
                PackedByteArray out=data.slice(0,end);
                out.encode_u16(at+68,16);
                for(int a=0;a<3;++a){
                    out.encode_float(at+36+a*4,bounds.position[a]);
                    out.encode_float(at+48+a*4,bounds.size[a]);
                }
                out.resize(end+24);
                for(int j=0;j<3;++j)out.encode_u64(end+j*8,ids[13+j]);
                out.append_array(data.slice(end));
                // A disconnected guest already owed a reward keeps it.
                if(int64_t(data.decode_u64(16))==key&&data.decode_u32(28)==4)
                    out.encode_u32(32,0xffff);
                return out;
            }
            at=end+c*8;
        }
        return {};
    }
};
void register_blackridge(){GDREGISTER_CLASS(NativeBlackridge);}
}
