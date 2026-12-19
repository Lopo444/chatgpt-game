uniform mat4 local_cut;
uniform vec3 cut_limit;
uniform float breach = 0.0;
float edge_distance(vec3 pos) {
    if(breach<=0.) return 5.;
    vec3 q = (local_cut*vec4(pos,1.)).xyz;
    vec3 cell = floor(pos*5.);
    float chip = fract(sin(dot(cell,vec3(47.2,17.5,33.8)))*812.53);
    return max(max(cut_limit.x-q.x,cut_limit.z-q.z),q.y-cut_limit.y)+.13*(chip-.5);
}
