// SPDX-License-Identifier: 0BSD
#pragma once
#include <array>
#include <cstdint>
#include <memory>
#include <algorithm>
namespace terraforest {
// Only extended chunks allocate a second plane. Immutable captures, staged
// edits and worker snapshots never share mutable storage.
struct CapacityCells {
    using Plane=std::array<uint16_t,4096>;
    Plane low{};
    std::unique_ptr<Plane> high;
    unsigned expanded=0;
    CapacityCells()=default;
    CapacityCells(const CapacityCells &b):low(b.low),high(b.high?std::make_unique<Plane>(*b.high):nullptr),expanded(b.expanded) {}
    CapacityCells &operator=(const CapacityCells &b) {if(this!=&b)*this=CapacityCells(b);return *this;}
    CapacityCells(CapacityCells &&)=default;
    CapacityCells &operator=(CapacityCells &&)=default;
    int operator[](int i) const {return low[i]|(high?int((*high)[i])<<16:0);}
    void set(int i,int w) {
        low[i]=uint16_t(w);
        if(w>65535) {
            if(!high)high=std::make_unique<Plane>();
            auto &top=(*high)[i];
            expanded+=(top==0);
            top=uint16_t(w>>16);
        } else if(high&&(*high)[i]) {
            (*high)[i]=0;
            if(!--expanded)high.reset();
        }
    }
    void fill(int i,int n,int w) {
        // Decoder appends disjoint RLE runs to a blank chunk.
        std::fill_n(low.begin()+i,n,uint16_t(w));
        if(w>65535) {
            if(!high)high=std::make_unique<Plane>();
            std::fill_n(high->begin()+i,n,uint16_t(w>>16));
            expanded+=n;
        }
    }
    bool operator==(const CapacityCells &b) const {
        return expanded==b.expanded && low==b.low && (!high || *high==*b.high);
    }
    size_t extra_bytes() const {return high?sizeof(Plane):0;}
};
}
