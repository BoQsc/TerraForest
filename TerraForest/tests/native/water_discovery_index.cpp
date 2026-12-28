// SPDX-License-Identifier: 0BSD
#include "../../addons/volumetric_water/native/water_discovery_index.hpp"
#include <cassert>
#include <cstdint>
#include <map>
#include <vector>

struct Point { int x,y,z; };
static uint64_t owner(const Point &p) {
    return (uint64_t(p.x / 8) << 24) | (uint64_t(p.y / 8) << 12) | uint64_t(p.z / 8);
}
static int local(const Point &p) { return (p.x & 7) + 8*(p.y & 7) + 64*(p.z & 7); }
struct Region { int tag; };
using Directory = terraforest::WaterDiscoveryIndex<Region,Point,owner,local>;
static constexpr Point steps[] = {{0,-1,0},{1,0,0},{-1,0,0},{0,0,1},{0,0,-1},{0,1,0}};

static void verify() {
    std::map<uint64_t,Region> regions;
    std::vector<Point> points;
    Directory index;
    // Touch every local slot, including faces across multiple blocks and a
    // missing horizontal neighbor. Keep the physical owners in stable storage.
    for (int z=3968; z<3992; ++z) for (int y=488; y<504; ++y) for (int x=8; x<32; ++x) {
        if (x/8==2 && z/8==497) continue;
        Point p{x,y,z};
        regions.emplace(owner(p),Region{int(regions.size())});
        points.push_back(p);
    }
    for (const auto &row:regions) index.bind(row.first,row.second);
    // Previous components are closed, while an open component reuses local
    // graph ids. A discarded component must be available to another seed.
    std::map<uint64_t,std::map<int,int>> reference;
    for (int phase=0; phase<4; ++phase) {
        int next=0;
        for (auto p:points) {
            auto slot=index.cell(p);
            auto &state=reference[owner(p)][local(p)];
            assert(slot.region()==&regions.at(owner(p)));
            assert(slot.index_in_region()==local(p));
            if (state==-1) { assert(slot.settled() && slot.id()==-1); continue; }
            assert(slot.id()==-1 && !slot.settled());
            if ((local(p)+phase)%3==0) {
                slot.visit(next);
                state=++next;
            }
        }
        for (auto p:points) {
            auto *block=index.find(p);
            for (auto d:steps) {
                Point q{p.x+d.x,p.y+d.y,p.z+d.z};
                auto v=index.neighbor(block,p,q);
                auto r=regions.find(owner(q));
                assert(v.region()==(r==regions.end() ? nullptr : &r->second));
                int state=reference[owner(q)][local(q)];
                assert(v.settled()==(state==-1));
                assert(v.id()==(state>0 ? state-1 : -1));
            }
        }
        for (auto p:points) {
            auto &state=reference[owner(p)][local(p)];
            if (state<=0) continue;
            if (phase==0) { index.cell(p).discard(); state=0; }
            else { index.cell(p).settle(); state=-1; }
        }
    }
    for (auto p:points) assert(index.cell(p).settled());
    // Ocean interfaces become fixed boundaries before component discovery.
    Directory coast;
    auto p=points.front();
    coast.bind(owner(p),regions.at(owner(p)));
    coast.cell(p).settle();
    assert(coast.cell(p).settled() && coast.cell(p).id()==-1);
}

int main() { verify(); }
