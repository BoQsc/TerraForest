// SPDX-License-Identifier: 0BSD
#pragma once
// Included after the unmodified v1-v4 codec, scoped to "legacy" by the lab.
// Bits 0..8: shape - 1, 9..13: orientation, 14..15: physical material,
// 16..23: finish + 1, 24: extension marker. Higher bits must be zero.
namespace terraforest {
constexpr int BLOCK_SHAPE_COUNT=512, BLOCK_APPEARANCE_COUNT=255;
constexpr int TOWN_YARD_LAYER=legacy::TOWN_YARD_LAYER, WIDE_MARK=1<<24;
inline bool known_shape(int shape) {
    // IDs without mesh and collision definitions stay inadmissible.
    return (shape>=1 && shape<=38) || shape==512;
}
inline bool wide_word(int w) {return w>=WIDE_MARK;}
inline int block_shape(int w) {return wide_word(w)?1+(w&511):legacy::block_shape(w);}
inline int block_rotation(int w) {return wide_word(w)?(w>>9)&31:legacy::block_rotation(w);}
inline int block_material(int w) {return wide_word(w)?(w>>14)&3:legacy::block_material(w);}
inline int block_appearance(int w) {return wide_word(w)?((w>>16)&255)-1:legacy::block_appearance(w);}
inline bool extended_block(int w) {return block_shape(w)>8;}
inline bool styled_block(int w) {return wide_word(w)?block_appearance(w)>=0:legacy::styled_block(w);}
inline int block_format(int w) {return wide_word(w)?5:legacy::block_format(w);}
inline int block_word(int s,int r,int m=0,int f=-1) {
    if(s<=legacy::BLOCK_SHAPE_COUNT && f<legacy::BLOCK_APPEARANCE_COUNT)
        return legacy::block_word(s,r,m,f);
    if(!known_shape(s)||unsigned(r)>=(s>8?24u:4u)||unsigned(m)>=4||f< -1||f>=BLOCK_APPEARANCE_COUNT)return -1;
    return WIDE_MARK|(s-1)|(r<<9)|(m<<14)|((f+1)<<16);
}
inline bool valid_block_word(int w) {
    if(unsigned(w)<=65535)return legacy::valid_block_word(w);
    if((unsigned(w)>>24)!=1)return false;
    // Canonical round trip excludes aliases of both old words and air.
    return block_word(block_shape(w),block_rotation(w),block_material(w),block_appearance(w))==w;
}
inline int yaw_block(int w,int turns) {
    int r=block_rotation(w);
    return block_word(block_shape(w),(r&~3)|((r+turns)&3),block_material(w),block_appearance(w));
}
// Leave the existing 0x10 joint bit free, even on high-numbered finishes.
inline int capacity_code(int index) {return 64+(index/16)*32+(index%16);}
inline int capacity_index(int code) {return ((code-64)/32)*16+(code&15);}
inline int block_render_material(int w) {
    if(!wide_word(w))return legacy::block_render_material(w);
    int f=block_appearance(w);
    if(f<0)return block_material(w);
    if(f<8)return 4+f;
    if(f<15)return TOWN_YARD_LAYER+f-8;
    return capacity_code(f-15);
}
}
