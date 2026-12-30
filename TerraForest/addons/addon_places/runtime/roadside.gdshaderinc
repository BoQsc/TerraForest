// SPDX-License-Identifier: 0BSD
// The native roadside bed widens for stability. Return turf coverage for
// that footprint, independently of the much narrower path worn into it.
// site_xy.x is transverse. site_xy.y is distance towards the road, in metres.
// The road and other protected materials keep their own surface weights.
float place_verge(vec2 site_xy, float end_z, float half_width, float variation) {
 float along = site_xy.y - end_z;
 vec2 corner = max(vec2(abs(site_xy.x) - min(2.0,half_width), -along - 1.65),vec2(0.0));
 float outer = 1.0 - smoothstep(6.6,9.3,length(corner) + 0.26*variation);
 // A thin scuffed strip follows the road. Fade before the asphalt itself.
 return outer * (1.0-smoothstep(-1.3,0.65,along + 0.48*variation));
}
