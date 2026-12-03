// SPDX-License-Identifier: 0BSD
#pragma once
// Original GLSL implementation of this project's density_surface.hpp contract.
// Embedded in the native build: ordinary native/export freshness fingerprints
// include the shader, with no external source-file dependency in installed games.
inline constexpr const char *density_compute_shader=R"GLSL(
#version 450
layout(local_size_x=64) in;
struct Cell {float d[8];uint signs;uint refine;uint decisions;int x;int y;int z;float material;uint pad;};
struct Vertex {vec3 position;uint mask;vec3 normal;uint pad;};
struct Result {uvec4 header;Vertex vertices[4];};
layout(set=0,binding=0,std430) readonly restrict buffer Inputs {Cell cells[];};
layout(set=0,binding=1,std430) writeonly restrict buffer Outputs {Result results[];};
layout(push_constant,std430) uniform Push {uint count;} args;
const ivec2 edges[12]=ivec2[12](ivec2(0,1),ivec2(2,3),ivec2(4,5),ivec2(6,7),ivec2(0,2),ivec2(1,3),ivec2(4,6),ivec2(5,7),ivec2(0,4),ivec2(1,5),ivec2(2,6),ivec2(3,7));
const ivec4 faces[6]=ivec4[6](ivec4(0,2,6,4),ivec4(1,3,7,5),ivec4(0,1,5,4),ivec4(2,3,7,6),ivec4(0,1,3,2),ivec4(4,5,7,6));
int edge_index(int c,int axis){return axis==0?((c>>1)&1)+2*((c>>2)&1):axis==1?4+(c&1)+2*((c>>2)&1):8+(c&1)+2*((c>>1)&1);}
vec3 corner(int c){return vec3(c&1,(c>>1)&1,(c>>2)&1);}
// Correct device reciprocal/square-root approximations before branch-sensitive
// refinement. Explicit FMA computes the rounding residual; all other arithmetic
// remains precise and uses the scalar CPU operation order.
float quotient(float a,float b){precise float q=a/b;precise float r=fma(-q,b,a);precise float corrected=q+r/b;return corrected;}
float square_root(float a){precise float q=sqrt(max(a,0));if(q==0)return 0;precise float r=fma(-q,q,a);precise float corrected=q+quotient(r,2*q);return corrected;}
void main(){
 uint at=gl_GlobalInvocationID.x;if(at>=args.count)return;
 Cell c=cells[at];uint crossing=0,links[12];for(int e=0;e<12;e++){
  links[e]=0;if(((c.signs>>edges[e].x)&1u)!=((c.signs>>edges[e].y)&1u))crossing|=1u<<e;
 }
 for(int f=0;f<6;f++){
  int fe[4],edge_list[4],n=0;
  for(int j=0;j<4;j++){
   int a=faces[f][j],b=faces[f][(j+1)&3],axis=(a^b)==1?0:(a^b)==2?1:2;
   fe[j]=edge_index(a&b,axis);if((crossing&(1u<<fe[j]))!=0)edge_list[n++]=fe[j];
  }
  if(n==2){links[edge_list[0]]|=1u<<edge_list[1];links[edge_list[1]]|=1u<<edge_list[0];}
  else if(n==4){
   for(int pair=0;pair<2;pair++){
    int a=((c.decisions&(1u<<f))!=0)?fe[2*pair]:fe[(3+2*pair)&3];
    int b=((c.decisions&(1u<<f))!=0)?fe[2*pair+1]:fe[(2*pair)&3];
    links[a]|=1u<<b;links[b]|=1u<<a;
   }
  }
 }
 uint unseen=crossing,count=0;
 while(unseen!=0&&count<4){
  uint component=unseen&(~unseen+1u),frontier=component;unseen^=component;
  while(frontier!=0){uint next=0;for(int e=0;e<12;e++)if((frontier&(1u<<e))!=0)next|=links[e];next&=unseen;unseen^=next;component|=next;frontier=next;}
  precise vec3 p=vec3(0);int samples=0;
  for(int e=0;e<12;e++)if((component&(1u<<e))!=0){
   int a=edges[e].x,b=edges[e].y;precise float t=quotient(c.d[a],c.d[a]-c.d[b]);
   precise vec3 va=corner(a),vb=corner(b);p=(p+va)+(vb-va)*t;samples++;
  }
  p=p*(quotient(1.0,float(samples)));
  if(c.refine!=0)for(int iteration=0;iteration<4;iteration++){
   precise float value=0;precise vec3 grad=vec3(0);
   for(int k=0;k<8;k++){
    precise float xx=(k&1)!=0?p.x:1-p.x,yy=(k&2)!=0?p.y:1-p.y,zz=(k&4)!=0?p.z:1-p.z;
    value+=((c.d[k]*xx)*yy)*zz;
    grad.x+=((c.d[k]*((k&1)!=0?1.0:-1.0))*yy)*zz;
    grad.y+=((c.d[k]*((k&2)!=0?1.0:-1.0))*xx)*zz;
    grad.z+=((c.d[k]*((k&4)!=0?1.0:-1.0))*xx)*yy;
   }
   precise float g2=(grad.x*grad.x+grad.y*grad.y)+grad.z*grad.z;
   if(g2<1e-8||abs(value)<.0005)break;
   precise vec3 delta=grad*(quotient(value,g2));precise float dl=square_root((delta.x*delta.x+delta.y*delta.y)+delta.z*delta.z);
   if(dl>.2)delta=delta*(quotient(.2,dl));p=clamp(p-delta,vec3(.001),vec3(.999));
  }
  precise vec3 g=vec3(0);
  for(int k=0;k<8;k++){
   precise float wx=(k&1)!=0?p.x:1-p.x,wy=(k&2)!=0?p.y:1-p.y,wz=(k&4)!=0?p.z:1-p.z;
   g.x+=((c.d[k]*((k&1)!=0?1.0:-1.0))*wy)*wz;
   g.y+=((c.d[k]*((k&2)!=0?1.0:-1.0))*wx)*wz;
   g.z+=((c.d[k]*((k&4)!=0?1.0:-1.0))*wx)*wy;
  }
  precise float len=square_root(max((g.x*g.x+g.y*g.y)+g.z*g.z,0));
  precise vec3 normal=len>1e-12?g*(quotient(1.0,len)):vec3(0,1,0);
  results[at].vertices[count].position=p;results[at].vertices[count].mask=c.signs|(component<<8);
  results[at].vertices[count].normal=normal;results[at].vertices[count].pad=0;count++;
 }
 results[at].header=uvec4(unseen==0?count:0,0,0,0);
}
)GLSL";
