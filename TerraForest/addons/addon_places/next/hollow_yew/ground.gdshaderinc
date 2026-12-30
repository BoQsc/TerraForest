// SPDX-License-Identifier: 0BSD
#define PLACE_GROUND
uniform vec3 plot_origin = vec3(-2048.0,0.0,-2048.0);
uniform vec2 plot_forward;
uniform bool plot_access = false;

vec4 place_ground(vec3 point, float up, float planar, vec2 dx, vec2 dy, float reserved) {
 vec3 rel = point - plot_origin;
 if(max(abs(rel.x),abs(rel.z))>(plot_access ? 49.5 : 35.0) || abs(rel.y)>3.6 || up<0.10 || reserved>=0.999) return vec4(0.0);
 vec2 q = vec2(dot(rel.xz,vec2(plot_forward.y,-plot_forward.x)), dot(rel.xz,plot_forward));
 float x = abs(q.x);
 float z = q.y;
 // Only the two above-ground fills in site.PROFILE. The narrow height
 // range within the walls protects the stairs and underground galleries.
 vec2 pad = vec2(x-15.0,abs(z+3.0)-22.0);
 vec2 drive = vec2(x-3.0,abs(z-22.0)-5.0);
 float edge = min(length(max(pad,vec2(0.0))),length(max(drive,vec2(0.0))))-6.0;
 // Carry the worn path across the meadow and down the graded lip.
 // Reserve the road's own material in both the world and the shader.
 bool trail = plot_access && x<3.6 && z>25.0 && z<49.5;
 // The road survey sets the near edge 19 m beyond the approach.
 // Only shade the landing when the road and route passed their masks.
 bool landing = plot_access && x<12.0 && z>34.0 && z<48.0;
 if(edge>2.0 && !trail && !landing) return vec4(0.0);
 float shoulder = smoothstep(-1.38,0.04,min(max(pad.x,pad.y),max(drive.x,drive.y)));
 float interior = smoothstep(0.58,0.86,up)*smoothstep(0.42,0.85,planar);
 float weight = (1.0-clamp(reserved,0.0,1.0))*mix(interior,smoothstep(0.1,0.36,up),shoulder);
 weight *= 1.0-smoothstep(0.38+shoulder*2.47,0.74+shoulder*2.86,abs(rel.y));
 float footprint = 1.0-smoothstep(-1.0,2.0,edge);
 if(!trail && !landing) weight *= footprint;
 if(weight<0.001) return vec4(0.0);
 vec2 uv = point.xz*0.2;
 vec3 turf = textureGrad(grass,uv*grass_surface_scale,dx*grass_surface_scale,dy*grass_surface_scale).rgb;
 vec3 aggregate = textureGrad(gravel,uv*1.75,dx*1.75,dy*1.75).rgb;
 // Weather the edges at two different scales, anchored to the site.
 float fleck = clamp((aggregate.g-0.18)*2.1,-0.46,0.46);
 float grain = textureGrad(gravel,uv*0.22,dx*0.22,dy*0.22).g;
 float mottling = clamp((grain-0.19)*4.0,-0.75,0.75)+sin(q.x*1.73+sin(z*1.2))*sin(z*1.63-q.x*0.81)*0.46;
 float weather = fleck+0.29*mottling+0.12*sin(q.x*4.3+z*3.1);
 if(landing) {
  footprint = max(footprint,place_verge(q,27.0+19.0,3.0,weather));
  if(!trail) weight *= footprint;
 }
 float wall = max(x-13.55,abs(z-1.5)-14.95);
 float yard = 1.0-smoothstep(-0.15,3.8,wall+weather);
 float aisle = max(x-2.0,3.4-z);
 float apron = max(x-6.0,abs(z-2.5)-1.5);
 float chapel = max(x-5.0,abs(z+3.5)-4.5);
 float stone = min(min(aisle,apron),chapel);
 float margin = 1.0-smoothstep(0.0,0.83,stone+weather*0.52);
 float footpath = 0.0;
 if(z>17.4 && x<3.6) {
  float reach = trail ? 1.0-smoothstep(47.8,49.5,z) : 1.0-smoothstep(25.5,32.45,z);
  float tread = smoothstep(17.4,18.15,z)*reach;
  float width = mix(1.93,1.06,smoothstep(17.8,23.0,z))+0.13*sin(z*1.55);
  float wander = 0.41*sin(z*0.68)*smoothstep(18.0,24.0,z);
  if(trail) {
   float meadow = smoothstep(25.0,33.0,z);
   // The old headland path narrows, wanders and wears thin on the grass.
   wander = mix(wander,0.79*sin((z-34.0)*0.27)+0.13*sin(z*0.91),meadow);
   width -= meadow*(0.30+0.07*sin(1.22*z));
   tread *= smoothstep(0.68,0.89,up)*(1.0-meadow*clamp(0.13-0.22*mottling,0.0,0.4));
  }
  footpath = (1.0-smoothstep(width-0.42,width+0.48,abs(q.x-wander)+weather*0.63))*tread;
  if(trail) {
   float coverage = mix(footprint,1.0,footpath);
   if(coverage<=0.001) return vec4(0.0);
   weight *= coverage;
   footpath /= coverage;
  }
 }
 // The ground can show through under the setts if a paving block is removed.
 vec3 loam = aggregate*vec3(0.34,0.225,0.136);
 vec3 moss = turf*vec3(0.47,0.63,0.65);
 // Scuffed turf beside the paths and at the ends of the grave rows.
 float crossings = min(abs(z-7.82),min(abs(z-11.42),abs(z-15.02)));
 float wear = (1.0-smoothstep(0.04,0.67,crossings+weather*0.58))*smoothstep(1.9,3.0,x)*(1.0-smoothstep(9.0,12.5,x));
 vec3 lawn = mix(moss,loam,clamp(0.18+0.41*mottling+fleck*0.58+margin*0.70+wear*0.42,0.0,1.0));
 lawn *= (0.95+0.34*mottling)*(0.65+0.35*smoothstep(0.0,1.7,min(abs(wall),abs(chapel))));
 vec3 surface = mix(turf,lawn,yard);
 // At the new grade most normals are nearly upright. Break up both
 // the toe and the crest with patches of dry grass on the exposed rise.
 float bank = shoulder*(1.0-smoothstep(0.84,1.015,up+weather*0.065));
 float drift = smoothstep(16.0,19.5,z)*(1.0-yard)*smoothstep(1.65,3.8,x);
 float dry = clamp(0.42+0.65*mottling+0.45*fleck,0.0,1.0);
 surface = mix(surface,mix(loam,moss,0.58+0.27*mottling),bank*0.52+drift*dry*0.28);
 surface *= 1.0+drift*mottling*0.17;
 surface = mix(surface,mix(loam,aggregate*vec3(0.91,0.74,0.56),0.38+weather*0.24),footpath);
 return vec4(surface,weight);
}
