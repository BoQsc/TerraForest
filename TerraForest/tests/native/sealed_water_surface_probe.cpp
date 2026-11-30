// SPDX-License-Identifier: 0BSD
#include "resident_surface_columns.hpp"
#include "sealed_water_contact.hpp"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cmath>

static bool same_mesh(const Mesh &a,const Mesh &b){
    if(a.v.n!=b.v.n||a.i.n!=b.i.n)return false;
    for(int i=0;i<a.v.n;++i){
        if(!std::isfinite(a.v[i].p.y)||std::memcmp(&a.v[i].p,&b.v[i].p,sizeof(V3))||
           std::memcmp(&a.v[i].n,&b.v[i].n,sizeof(V3))||a.v[i].mask!=b.v[i].mask)return false;
    }
    return !a.i.n||!std::memcmp(a.i.p,b.i.p,sizeof(u32)*a.i.n);
}
int main(){
    tr_alloc=std::malloc;tr_realloc=std::realloc;tr_free=std::free;
    int failures=0,checks=0;
    for(u32 generator:{1u,31u,36u,37u,38u}){
        World world;world.init(1703,generator);
        V3 center{1207,world.height(1207,1432),1432},lo,hi;int changes=0;
        world.edit(center,center,3.5f,0,false,0,lo,hi,changes);
        world.contact_snapshot=true;world.contact_revision=world.revision;
        {
            SealedSurfaceColumns atlas(1184,1408,48,48);world.surface_columns=&atlas;
            // Force the contended water-worker path to publish the first columns.
            // Scheduling must never choose a different immutable terrain field.
            SealedWaterContact lane(world);
            for(int z=1408;z<1456;z+=4)for(int x=1184;x<1232;x+=4){
                int y=imx(0,imn(252,fl(world.height(float(x),float(z)))&~3));
                Bytes request,reply;request.u(49);request.u(world.revision);request.u(0);
                request.u(x);request.u(y);request.u(z);lane.read(request.p,request.n,reply);
                if(reply.n<12||reply.p[8])++failures;
                request.release();reply.release();
            }
            for(int z=1408;z<1456;z+=16)for(int x=1184;x<1232;x+=16){
                Mesh actual,expected;
                bool ok=build_patch(world,x,z,16,1,actual,0,false,false,true);
                world.surface_columns=nullptr;release_geometry_cache(world);
                world.contact_snapshot=false;
                ok=build_patch(world,x,z,16,1,expected,0,false,false,true)&&ok;
                world.contact_snapshot=true;world.surface_columns=&atlas;
                ok=ok&&same_mesh(actual,expected);++checks;failures+=!ok;
                if(!ok)std::printf("MISMATCH generator=%u tile=%d,%d vertices=%d expected=%d\n",generator,x,z,actual.v.n,expected.v.n);
                actual.release();expected.release();
            }
            world.surface_columns=nullptr;
        }
        world.release();
    }
    std::printf("SEALED_WATER_SURFACE checks=%d failures=%d\n",checks,failures);
    return failures?1:0;
}
