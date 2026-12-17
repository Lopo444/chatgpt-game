uniform vec3 corner;
uniform float breach = 0.0;
float edge_distance(vec3 pos) {
    vec3 cell = floor(pos*5.);
    float chip = fract(sin(dot(cell,vec3(47.2,17.5,33.8)))*812.53);
    return length((pos-corner)*vec3(1.,.82,1.)) - breach + chip*.32;
}
