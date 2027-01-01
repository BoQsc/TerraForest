// SPDX-License-Identifier: 0BSD
// Single worn footpath. Use the same three measured verge contacts as a drive.
#define PLACE_GROUND
uniform vec3 plot_origin = vec3(-2048.0,0.0,-2048.0);
uniform vec2 plot_forward;
uniform bool plot_access = false;
uniform vec3 plot_road;
uniform vec2 plot_drive;

vec4 place_ground(vec3 point, float up, float planar, vec2 dx, vec2 dy, float reserved) {
 vec3 rel = point - plot_origin;
 if (!plot_access || abs(rel.y)>3.6 || max(abs(rel.x),abs(rel.z))>46.0 || reserved>=.999) return vec4(0.);
 vec2 p = vec2(dot(rel.xz,vec2(plot_forward.y,-plot_forward.x)), dot(rel.xz,plot_forward));
 if (abs(p.x)>4. || p.y<5.) return vec4(0.);
 vec2 uv = point.xz*.2;
 vec3 stone = textureGrad(gravel,uv*1.35,dx*1.35,dy*1.35).rgb;
 float mottling = textureGrad(gravel,uv*.19,dx*.19,dy*.19).g;
 float path = place_driveway(p,plot_road,plot_drive,mottling-.35).x;
 float offset = .35*sin((p.y-6.)*.29);
 float wear = 1.-smoothstep(.38,1.15,abs(p.x-offset)+.48*(mottling-.35));
 float weight = path*wear*smoothstep(.35,.8,up)*smoothstep(.1,.75,planar)*(1.-reserved);
 return vec4(stone*vec3(.62,.46,.32),weight);
}
