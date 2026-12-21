// SPDX-License-Identifier: 0BSD
shader_type spatial;

varying vec3 globe;
varying vec3 socket;
uniform sampler2D portrait : source_color, filter_linear_mipmap;
instance uniform vec4 eye_pose = vec4(0.,0.,0.,1.);

void vertex() {
    globe = VERTEX;
    NORMAL = normalize(VERTEX);
    // In head space the lid shadow stays still when the globe turns.
    socket = VERTEX*1000.;
    vec2 tilt = vec2(cos(eye_pose.y),sin(eye_pose.y));
    vec2 turn = vec2(cos(eye_pose.x),sin(eye_pose.x));
    socket.yz = mat2(tilt,vec2(-tilt.y,tilt.x))*socket.yz;
    socket.xz = mat2(vec2(turn.x,-turn.y),turn.yx)*socket.xz;
}

void fragment() {
    // All markings live on the rotating sphere. Shade the limbus and
    // spring of the iris separately from the smooth outer tear film.
    vec3 n = normalize(globe);
    vec2 p = n.xy * (14. / 5.85);
    float r = length(p);
    float aa = max(fwidth(r),.035);
    // Reflect the lower portion of the original hazel iris up into the
    // portion hidden by the painted upper lashes. The glint is view dependent.
    vec2 centre = vec2(eye_pose.w>0. ? 386. : 885.,419.);
    vec3 iris = texture(portrait,(centre + vec2(-p.x*43.,abs(p.y)*37.))/1254.).rgb;
    iris *= vec3(1.09,1.21,1.18) * (1.-.72*smoothstep(.80,1.,r));
    iris = mix(vec3(.008,.006,.005),iris,smoothstep(.32-aa,.36+aa,r));
    vec3 sclera = mix(vec3(.35,.29,.26),vec3(.24,.126,.103),smoothstep(1.,2.,r));
    float edge = smoothstep(.96-aa,1.+aa,r);
    float q = socket.x/12.5;
    float span = pow(max(0.,1.-q*q),.76);
    float corner = -2.4+.88*q*eye_pose.w;
    float top = corner + span * mix(6.05+eye_pose.y*6.5,-.7,eye_pose.z);
    float bottom = corner + span * mix(-1.95+eye_pose.y*2.6,-.7,eye_pose.z);
    float shadow = (.26+.74*smoothstep(-.3,4.8,top-socket.y)) *
        (.61+.39*smoothstep(-.4,1.9,socket.y-bottom)) * (1.-.4*smoothstep(.54,1.,abs(q)));
    vec3 colour = n.z < 0. ? mix(iris,sclera,edge) : sclera;
    float shine = dot(normalize(NORMAL),normalize(vec3(-.088,.114,1.)));
    colour += vec3(.54,.62,.68) * (smoothstep(.99895,.99995,shine)+.058*smoothstep(.982,.999,shine));
    ALBEDO = colour * shadow;
    ROUGHNESS = .275 + .15*edge;
    SPECULAR = .42;
}
