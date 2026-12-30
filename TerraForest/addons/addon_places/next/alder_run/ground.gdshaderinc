// SPDX-License-Identifier: 0BSD
// A worked gravel entrance and the forest floor on the three quiet sides.
// All measurements are in the same local metres as the blocks and the roots.
#define PLACE_GROUND
uniform vec3 plot_origin = vec3(-2048.0,0.0,-2048.0);
uniform vec2 plot_forward;
uniform bool plot_access = false;

vec4 place_ground(vec3 point, float up, float planar, vec2 dx, vec2 dy, float reserved) {
 vec3 rel = point - plot_origin;
 if(max(abs(rel.x),abs(rel.z))>115.0 || abs(rel.y)>3.6 || up<0.24 || reserved>=0.999) return vec4(0.0);
 vec2 p = vec2(dot(rel.xz,vec2(plot_forward.y,-plot_forward.x)), dot(rel.xz,plot_forward));
 float x = abs(p.x);
 float z = p.y;
 float pad = length(max(vec2(x-22.0,abs(z+2.0)-14.0),vec2(0.0)));
 float neck = length(max(vec2(x-3.0,abs(z-15.0)-5.0),vec2(0.0)));
 float edge = min(pad,neck);
 // The old apron stops at the low planting. The larger footprint fades
 // through irregular islands of moss, fallen needles and surviving grass.
 float rim = length(vec2(p.x*.87,(z+22.)*1.12));
 if(rim>99. || z>41.) return vec4(0.0);
 // Leave masonry, ore, wood and road materials alone. Keep the fit tied
 // to the live surface so digging below the pad exposes the normal soil.
 float weight = smoothstep(0.24,0.68,up)*smoothstep(0.1,0.75,planar);
 weight *= (1.0-smoothstep(1.75,3.55,abs(rel.y)))*(1.0-clamp(reserved,0.0,1.0));
 if(weight<0.001) return vec4(0.0);
 vec2 uv = point.xz*0.2;
 vec3 turf = textureGrad(grass,uv*grass_surface_scale,dx*grass_surface_scale,dy*grass_surface_scale).rgb;
 vec3 grit = textureGrad(gravel,uv*1.52,dx*1.52,dy*1.52).rgb;
 float grain = textureGrad(gravel,uv*0.17,dx*0.17,dy*0.17).g;
 float patch = clamp((grain-.19)*4.3,-.74,.74)+.33*sin(p.x*1.24+sin(z)) * sin(z*.83-p.x*.37);
 float fleck = clamp((grit.g-.19)*2.65,-.48,.48);
 float wear = fleck+patch*.65;
 float verge = 1.0-smoothstep(6.6,11.0,edge+patch);
 float swell = sin(p.x*.187+sin(z*.203))+sin(z*.275+p.x*.123);
 float duff = clamp(.5+.18*swell+.37*patch+.29*fleck,0.,1.);
 float wood = (1.-smoothstep(65.,94.,rim+6.*swell+4.*patch))*
              (1.-smoothstep(26.,38.,z+2.*swell+2.*patch));
 // Hold the shade away from the work yard, road and two sunlit verges.
 float opening = min(pad,x-4.+(1.-smoothstep(5.,14.,z))*36.);
 wood *= smoothstep(-1.,8.5,opening+1.6*swell+1.9*patch);
 weight *= max(verge,wood);
 // The mill return and dispatch stoop retain a narrow strip of swept stone.
 float pad_body = max(abs(p.x-.5)-20.55,abs(z+3.)-7.16);
 float yard = max(abs(p.x-1.85)-17.08,abs(z-6.5)-2.54);
 float apron = min(min(pad_body,yard),max(abs(p.x+3.5)-11.62,abs(z-9.76)-1.21));
 float tower = max(abs(p.x-7.5)-7.6,abs(z+11.85)-2.3);
 float stoop = max(abs(p.x-12.5)-3.05,abs(z-10.0)-2.15);
 float saw = max(abs(p.x+17.45)-3.2,abs(z+2.8)-5.0);
 float skirting = min(min(stoop,saw),min(apron,tower));
 float drift = .72*sin(p.x*.68+z*.37)+.61*sin(z*.94-p.x*.27);
 float scuff = 1.0-smoothstep(-.43,1.03,skirting+.76*wear+.55*drift);
 float offset = abs(p.x-.28*sin((z-10.)*.29));
 float width = 3.08+1.32*(1.0-smoothstep(10.,15.,z));
 float drive = (1.0-smoothstep(width-.54,width+.89,offset+.68*wear))*smoothstep(7.,10.5,z);
 drive *= 1.-smoothstep(30.,36.,z);
 float track = (1.0-smoothstep(.22,.66,abs(offset-1.09)+.26*wear))*drive;
 float swept = max(scuff,drive*(.89+.11*track));
 vec3 loam = grit*vec3(.39,.26,.16);
 vec3 moss = turf*vec3(.53,.69,.62);
 float litter = clamp(.24+.55*wear+.15*patch,.0,.82);
 vec3 floor_tint = mix(moss,loam,litter);
 float clearing = min(skirting,neck+2.);
 floor_tint = mix(floor_tint,turf,smoothstep(1.3,9.3,clearing+drift*2.+patch*2.7));
 vec3 needles = grit*vec3(.39,.275,.165);
 vec3 understory = mix(turf*vec3(.37,.51,.36),needles,smoothstep(.22,.84,duff));
 understory = mix(understory,turf,.64*(1.-smoothstep(.0,.43,duff)));
 floor_tint = mix(floor_tint,understory,wood/max(.001,max(verge,wood)));
 vec3 ballast = grit*mix(vec3(.71,.61,.49),vec3(.48,.37,.26),track);
 return vec4(mix(floor_tint,ballast,clamp(swept,0.,1.)),weight);
}
