// SPDX-License-Identifier: 0BSD
// Metres along local +Z, sampled at the left shoulder, centre and right.
// Return gravel coverage and tyre wear. The caller owns material and slope.
vec2 place_driveway(vec2 p, vec3 road, vec2 drive, float wear) {
 float across = clamp(p.x / drive.y, -1.0, 1.0);
 float edge = mix(road.y, across < 0.0 ? road.x : road.z, abs(across));
 float distance_left = edge - p.y;
 // Continue beneath the first asphalt samples. The native pavement mask
 // cuts the final edge, including the angled sides of the junction.
 float gate = p.y - drive.x;
 float mouth = 1.0 - smoothstep(0.0, 6.5, distance_left);
 float width = drive.y * (1.0 + .44*(1.0-smoothstep(0.0,5.0,gate)) + .61*mouth);
 float offset = abs(p.x - .28*sin(gate*.29));
 float coverage = 1.0-smoothstep(width-.54, width+.89, offset+.68*wear);
 coverage *= smoothstep(-3.0,.5,gate)*smoothstep(-2.0,-.8,distance_left);
 float rut = min(1.09,drive.y*.43)+.24*mouth;
 float tracks = 1.0-smoothstep(.22,.66,abs(offset-rut)+.26*wear);
 return vec2(coverage,tracks*coverage);
}
