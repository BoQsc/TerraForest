// SPDX-License-Identifier: 0BSD
#pragma once
#include "platform.h"
// Transient reconstruction inputs. Authored density/material pages remain the
// authority; neither device buffers nor floating point results are saved worlds.
struct DensityComputeCell {
 float d[8];u32 signs=0,refine=0,decisions=0;int x=0,y=0,z=0;float material=0;u32 pad=0;
};
struct DensityComputeVertex {V3 position;u32 mask=0;V3 normal;u32 pad=0;};
struct DensityComputeResult {u32 count=0,pad[3]{};DensityComputeVertex vertices[4];};
static_assert(sizeof(DensityComputeCell)==64&&sizeof(DensityComputeResult)==144);
struct DensityCompute {
 virtual bool reconstruct(const DensityComputeCell*,int,DensityComputeResult*)=0;
 virtual ~DensityCompute()=default;
};
// Keep the asymptotic face decision in double precision on the CPU. The GPU
// receives its exact branch, including ties, rather than changing connectivity
// with device-dependent fused arithmetic or optional float64 support.
inline u32 density_compute_decisions(const float *d){
 static constexpr int faces[6][4]={{0,2,6,4},{1,3,7,5},{0,1,5,4},{2,3,7,6},{0,1,3,2},{4,5,7,6}};
 u32 result=0;for(int f=0;f<6;f++)if(double(d[faces[f][0]])*d[faces[f][2]]-double(d[faces[f][1]])*d[faces[f][3]]>=0)result|=1u<<f;
 return result;
}
