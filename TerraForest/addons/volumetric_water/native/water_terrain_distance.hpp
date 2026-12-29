// SPDX-License-Identifier: 0BSD
#pragma once
#include <godot_cpp/variant/vector3.hpp>
#include <algorithm>

namespace terraforest {
// Closest point by plane projection plus the three bounded edge projections.
// Used only in the narrow band of the authoritative terrain mesh.
struct WaterContactTriangle {
    using Vec=godot::Vector3;
    Vec a,ab,ac,n,point[3],direction[3];
    double squared,length[3];
    WaterContactTriangle(Vec a,Vec b,Vec c):
            a(a),ab(b-a),ac(c-a),n(ab.cross(ac)),point{a,b,c},
            direction{ab,c-b,a-c},squared(n.length_squared()),
            length{direction[0].length_squared(),direction[1].length_squared(),direction[2].length_squared()}{}
    Vec closest(Vec p) const {
        if(squared>1e-16){
            auto q=p-n*(n.dot(p-a)/squared);
            double u=(q-a).cross(ac).dot(n)/squared,v=ab.cross(q-a).dot(n)/squared;
            if(u>=0&&v>=0&&u+v<=1)return q;
        }
        Vec result=a;double distance=(p-a).length_squared();
        for(int edge=0;edge<3;++edge){
            const auto &start=point[edge],&d=direction[edge];
            if(length[edge]<1e-16)continue;
            auto q=start+d*std::clamp(double((p-start).dot(d))/length[edge],0.0,1.0);
            double candidate=(p-q).length_squared();
            if(candidate<distance){distance=candidate;result=q;}
        }
        return result;
    }
    // Each X sample owns a different lattice entry. Keep the sequence of
    // triangles at each entry unchanged, including shared-edge contributions.
    template<class Emit>
    void row(int left,int right,int y,int z, Emit emit) const {
#if defined(__clang__) && (defined(__SSE2__) || defined(__aarch64__))
        // Four independent projections. Dot products stay in float, ratios
        // stay in double, and a projected scalar narrows at the same point
        // as Vector3::operator*. The final group can be a partial row.
        using F = float __attribute__((vector_size(16)));
        using D = double __attribute__((vector_size(32)));
        using Mask = int __attribute__((vector_size(16)));
        struct Points {
            F x,y,z;
            Points subtract(Vec v) const {return {x-v.x,y-v.y,z-v.z};}
            Points subtract(Points v) const {return {x-v.x,y-v.y,z-v.z};}
            F dot(Vec v) const {return (x*v.x+y*v.y)+z*v.z;}
            F distance2() const {return (x*x+y*y)+z*z;}
            Points cross(Vec v) const {return {y*v.z-z*v.y,z*v.x-x*v.z,x*v.y-y*v.x};}
            Points crossed_by(Vec v) const {return {v.y*z-v.z*y,v.z*x-v.x*z,v.x*y-v.y*x};}
            Points choose(Mask m,Points other) const {
                return {m ? x : other.x,m ? y : other.y,m ? z : other.z};
            }
        };
        auto repeat=[](Vec v)->Points {
            return {F{}+v.x,F{}+v.y,F{}+v.z};
        };
        for(int x=left;x<=right;x+=4) {
            Points p={F{0,.5f,1,1.5f}+.5f*x,F{}+.5f*y,F{}+.5f*z};
            Points q{};
            Mask inside{};
            if(squared>1e-16) {
                const D numerator=__builtin_convertvector(p.subtract(a).dot(n),D);
                const F t=__builtin_convertvector(numerator/squared,F);
                q={p.x-n.x*t,p.y-n.y*t,p.z-n.z*t};
                const auto relative=q.subtract(a);
                const D u=__builtin_convertvector(relative.cross(ac).dot(n),D)/squared;
                const D v=__builtin_convertvector(relative.crossed_by(ab).dot(n),D)/squared;
                inside=__builtin_convertvector((u>=0.) & (v>=0.) & (u+v<=1.),Mask);
            }
            Points best=repeat(a);
            F distance=p.subtract(a).distance2();
            for(int i=0;i<3;++i) {
                if(length[i]<1e-16)continue;
                const Vec d=direction[i],s=point[i];
                const D ratio=__builtin_convertvector(p.subtract(s).dot(d),D)/length[i];
                const F t=__builtin_convertvector(ratio<0. ? D{} : (ratio>1. ? D{}+1. : ratio),F);
                const Points candidate={s.x+d.x*t,s.y+d.y*t,s.z+d.z*t};
                const F d2=p.subtract(candidate).distance2();
                const Mask better=d2<distance;
                best=candidate.choose(better,best);
                distance=better ? d2 : distance;
            }
            const auto result=q.choose(inside,best);
            for(int j=0;j<4 && x+j<=right;++j)
                emit(x+j,Vec(result.x[j],result.y[j],result.z[j]));
        }
#else
        for(int x=left;x<=right;++x)emit(x,closest(Vec(x,y,z)*.5f));
#endif
    }
};
}
