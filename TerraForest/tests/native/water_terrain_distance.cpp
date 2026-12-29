// SPDX-License-Identifier: 0BSD
// Differential check against the original exhaustive contact calculation.
#include "water_terrain_distance.hpp"
#include <cassert>
#include <cmath>
#include <cstdint>
#include <cstring>

namespace {
using Triangle = terraforest::WaterContactTriangle;
using Vec = godot::Vector3;

struct FullScan {
    Vec a, ab, ac, n, start[3], direction[3];
    double squared, length[3];

    FullScan(Vec a, Vec b, Vec c) :
        a(a), ab(b-a), ac(c-a), n(ab.cross(ac)), start{a,b,c},
        direction{ab,c-b,a-c}, squared(n.length_squared()),
        length{direction[0].length_squared(),direction[1].length_squared(),direction[2].length_squared()} {}

    Vec closest(Vec p) const {
        if (squared > 1e-16) {
            Vec q = p - n * (n.dot(p-a) / squared);
            double u = (q-a).cross(ac).dot(n) / squared;
            double v = ab.cross(q-a).dot(n) / squared;
            if (u >= 0 && v >= 0 && u+v <= 1) return q;
        }
        Vec result = a;
        double distance = (p-a).length_squared();
        for (int i=0; i<3; ++i) {
            if (length[i] < 1e-16) continue;
            const auto &d = direction[i];
            Vec q = start[i] + d * std::clamp(double((p-start[i]).dot(d)) / length[i], 0., 1.);
            double candidate = (p-q).length_squared();
            if (candidate < distance) {
                result = q;
                distance = candidate;
            }
        }
        return result;
    }
};

bool same(Vec a, Vec b) {
    return std::memcmp(&a.x,&b.x,sizeof(float)) == 0 &&
           std::memcmp(&a.y,&b.y,sizeof(float)) == 0 &&
           std::memcmp(&a.z,&b.z,sizeof(float)) == 0;
}

void check(Vec a, Vec b, Vec c, int left, int right, int y, int z) {
    const FullScan reference(a,b,c);
    const Triangle test(a,b,c);
    int seen = left;
    test.row(left,right,y,z,[&](int x,Vec hit) {
        assert(x == seen && x <= right);
        ++seen;
        const Vec point = Vec(x,y,z) * .5f;
        assert(same(reference.closest(point),hit));
    });
    assert(seen == right+1);
}

void verify() {
    // All row lengths, including the 1-3 unpaired samples at the end.
    // Shared vertices, projections on a diagonal and opposing normals.
    for (int y=0; y<=8; ++y) for (int z=0; z<=8; ++z) {
        for (int first=0; first<=8; ++first) for (int last=first; last<=8; ++last) {
            check({0,0,0},{4,0,0},{4,0,4},first,last,y,z);
            check({0,0,0},{0,0,4},{4,0,4},first,last,y,z);
            check({0,0,0},{4,0,4},{4,0,4},first,last,y,z);
            check({1,1,1},{1,1,1},{1,1,1},first,last,y,z);
        }
    }
    uint32_t state = 140735;
    auto random = [&]() {
        state = state * 1664525u + 1013904223u;
        return float(state >> 8) * (1.f / 16777216.f);
    };
    auto vertex = [&]() {return Vec(random()*8-2,random()*8-2,random()*8-2);};
    for (int i=0; i<65536; ++i) {
        Vec a=vertex(), b=vertex(), c=vertex();
        const int y = int(random()*9), z = int(random()*9);
        if ((i & 3)==0) c = a + (b-a)*.5f;
        if ((i & 7)==1) b = Vec(i%9,y,z)*.5f;
        if ((i & 7)==2) a = Vec(i%9,y,z)-b;
        if ((i & 7)==3) b = c;
        check(a,b,c,0,8,y,z);
    }
}
}
#ifndef TERRAIN_WATER_REPLAY
int main() {verify();}
#endif
