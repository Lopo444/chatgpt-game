shader_type spatial;
render_mode cull_disabled;
uniform vec4 soil : source_color;
varying vec2 ground;

float hash_grid(vec2 p) {
    vec3 a = fract(p.xyx * vec3(.1031, .1030, .0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.x + a.y) * a.z);
}

float patch(vec2 p) {
    vec2 i = floor(p);
    vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
    return mix(mix(hash_grid(i), hash_grid(i+vec2(1,0)), f.x),
               mix(hash_grid(i+vec2(0,1)), hash_grid(i+vec2(1)), f.x), f.y);
}

void vertex() {
    ground = VERTEX.xz;
}

void fragment() {
    float field = patch(ground*.087) * .58 + patch(ground*.54) * .29 + patch(ground*2.5)*.13;
    float grain = (patch(ground*9.)-.5) * (1.-smoothstep(.02,.16,length(fwidth(ground))));
    vec3 straw = vec3(.43,.36,.23);
    float wear = .55*smoothstep(.34,.84,field);
    ALBEDO = mix(soil.rgb*vec3(.92,.83,.78),straw,wear) * (.55 + .53*field + .23*grain);
    ROUGHNESS = .97;
}
