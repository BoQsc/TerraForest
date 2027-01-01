// SPDX-License-Identifier: 0BSD
// Forest floor and worn footpath. The surveyed junction owns the road edge.
#define PLACE_GROUND
uniform vec3 plot_origin = vec3(-2048.0,0.0,-2048.0);
uniform vec2 plot_forward;
uniform bool plot_access = false;
uniform vec3 plot_road;
uniform vec2 plot_drive;

vec4 place_ground(vec3 point, float up, float planar, vec2 dx, vec2 dy, float reserved) {
 vec3 rel = point - plot_origin;
 if (abs(rel.y)>3.6 || max(abs(rel.x),abs(rel.z))>46.0 || reserved>=.999 || up<.28) return vec4(0.);
 vec2 p = vec2(dot(rel.xz,vec2(plot_forward.y,-plot_forward.x)), dot(rel.xz,plot_forward));
 // A broken edge well beyond the graded pad. Leave steep banks, paving,
 // exposed stone and deeper excavations to the original terrain material.
 float radius = length(vec2((p.x-.5)*1.12,p.y+2.));
 bool approach = plot_access && abs(p.x)<4. && p.y>5.;
 if (radius>42. && !approach) return vec4(0.);
 float weight = smoothstep(.28,.76,up)*smoothstep(.1,.75,planar)*(1.-clamp(reserved,0.,1.));
 weight *= 1.-smoothstep(1.7,3.55,abs(rel.y));
 vec2 uv = point.xz*.2;
 vec3 stone = textureGrad(gravel,uv*1.35,dx*1.35,dy*1.35).rgb;
 float mottling = textureGrad(gravel,uv*.19,dx*.19,dy*.19).g;
 vec3 turf = textureGrad(grass,uv*grass_surface_scale,dx*grass_surface_scale,dy*grass_surface_scale).rgb;
 float drift = clamp(4.2*(mottling-.19)+.24*sin(p.y*.82+p.x*.47),-.8,.8);
 float margin = 1.-smoothstep(22.,38.,radius+drift*4.);
 float needles = smoothstep(-.55,.65,drift+(stone.g-.21)*1.75);
 vec3 duff = mix(turf*vec3(.44,.62,.49),stone*vec3(.38,.255,.145),.18+.65*needles);
 float path = 0.;
 if (approach) {
  float tread = place_driveway(p,plot_road,plot_drive,mottling-.35).x;
  float offset = .35*sin((p.y-6.)*.29);
  float wear = 1.-smoothstep(.38,1.15,abs(p.x-offset)+.48*(mottling-.35));
  path = tread*wear;
 }
 // A worn landing connects the full stair width to the narrow footpath.
 float landing = 1.-smoothstep(.7,1.9,length(vec2((p.x-.5)*.81,p.y-6.1))+.29*drift);
 float scuff = max(path,landing);
 return vec4(mix(duff,stone*vec3(.62,.46,.32),scuff),weight*max(margin,scuff));
}
