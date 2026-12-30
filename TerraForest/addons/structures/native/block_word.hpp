#pragma once
namespace terraforest {
constexpr int CLASSIC_SHAPES=36;
constexpr int BLOCK_SHAPE_COUNT=39;
constexpr int BLOCK_APPEARANCE_COUNT=15;
constexpr int BLOCK_POSES=32+(CLASSIC_SHAPES-8)*24;
static_assert(BLOCK_POSES==704,"Review the v4 word ranges before adding poses");
// V3 (E2) keeps its original bit-14 marker and 15-bit payload. V4 (Town
// & Yard) uses only previously invalid words. Both share the low five
// bits: layer within pack (0..2) and physical material (3..4).
// V4 poses 0..447 use 0800..3fff, poses 448..703 use e000..ffff.
// The eighth layer in each v4 group is reserved, including ffff.
inline bool town_yard_word(int w) {return (unsigned(w)-0x800u<0x3800u)||w>=0xe000;}
// 0xa000..0xb1ff was invalid in every shipped format (bit 13 set
// without bit 14 in the high half). Keep the 16-bit cells, chunk strides
// and all previous IDs. Format 5 belongs to the separate wide-word lab.
constexpr int TRIM_BEGIN=0xa000,TRIM_END=TRIM_BEGIN+(BLOCK_SHAPE_COUNT-CLASSIC_SHAPES)*24*64;
static_assert(TRIM_END<=0xc000);
inline bool trim_block(int w){return unsigned(w)-TRIM_BEGIN<TRIM_END-TRIM_BEGIN;}
inline bool styled_block(int w) {return (w&0x4000)!=0||unsigned(w)-0x800u<0x3800u||(trim_block(w)&&(w&15)!=15);}
inline int block_pose(int w) {
    if(w<0x4000)return (w-0x800)>>5;
    if(w>=0xe000)return (w-0xa800)>>5;
    return ((w&16383)|((w>>1)&16384))>>5;
}
inline bool valid_block_word(int word) {
    if(unsigned(word)>65535)return false;
    if(town_yard_word(word))return (word&7)<7;
    if(word&16384)return block_pose(word)<BLOCK_POSES;
    if(word&32768)return trim_block(word)||(!(word&24704) && ((word>>8)&31)<CLASSIC_SHAPES-8 && (word&31)<24);
    return word==0 || (word<128 && (word&7)!=0) || (word>=128 && word<256 && (word&7)==0);
}
inline int block_shape(int word) {
    if(word<256)return (word&128)?8:word&7;
    if(trim_block(word))return CLASSIC_SHAPES+1+(word-TRIM_BEGIN)/(24*64);
    if(!styled_block(word))return 9+((word>>8)&31);
    int pose=block_pose(word);
    return pose<32?1+pose/4:9+(pose-32)/24;
}
inline bool extended_block(int word) {return block_shape(word)>8;}
inline int block_rotation(int word) {
    if(word<256)return (word>>3)&3;
    if(trim_block(word))return ((word-TRIM_BEGIN)>>6)%24;
    if(!styled_block(word))return word&31;
    int pose=block_pose(word);
    return pose<32?pose%4:(pose-32)%24;
}
inline int block_material(int word) {return trim_block(word)?(word>>4)&3:styled_block(word)?(word>>3)&3:(word>>5)&3;}
inline int block_appearance(int word) {
    if(trim_block(word))return (word&15)==15?-1:word&15;
    return styled_block(word)?(town_yard_word(word)?8:0)+(word&7):-1;
}
inline int block_format(int word) {
    if(word<256)return 1;
    if(trim_block(word))return 6;
    return town_yard_word(word)?4:(word&16384)?3:2;
}
// UV2.x bit 4 is reserved for the existing top-plate joint. Bit 5 selects
// the independent Town & Yard array without moving any older render code.
constexpr int TOWN_YARD_LAYER=32;
inline int block_render_material(int word) {
    if(trim_block(word)){
        int finish=word&15;
        return finish==15?(word>>4)&3:finish<8?4+finish:TOWN_YARD_LAYER+finish-8;
    }
    if(!styled_block(word))return (word>>5)&3;
    return (town_yard_word(word)?TOWN_YARD_LAYER:4)+(word&7);
}
inline int block_word(int shape,int rotation,int material=0,int appearance=-1) {
    if(shape<1||shape>BLOCK_SHAPE_COUNT||rotation<0||rotation>=(shape>8?24:4)||material<0||material>3||appearance< -1||appearance>=BLOCK_APPEARANCE_COUNT)return -1;
    if(shape>CLASSIC_SHAPES)return TRIM_BEGIN+((shape-CLASSIC_SHAPES-1)*24+rotation)*64+material*16+(appearance<0?15:appearance);
    if(appearance>=0){
        int pose=shape<=8?(shape-1)*4+rotation:32+(shape-9)*24+rotation;
        int payload=(pose<<5)|(material<<3)|(appearance&7);
        if(appearance>=8)return payload+(pose<448?0x800:0xa800);
        return 16384|(payload&16383)|((payload&16384)<<1);
    }
    return shape>8?32768|((shape-9)<<8)|rotation|(material<<5):(shape==8?128:shape)+(rotation<<3)+(material<<5);
}
inline int yaw_block(int word,int turns) {
    int rotation=block_rotation(word);
    return block_word(block_shape(word),(rotation&~3)|((rotation+turns)&3),block_material(word),block_appearance(word));
}
}
