shader_type spatial;
render_mode cull_disabled;
uniform vec4 soil : source_color;
uniform bool mapped = false;
uniform sampler2D base0 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D base1 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D data0 : repeat_enable, filter_linear_mipmap;
uniform sampler2D data1 : repeat_enable, filter_linear_mipmap;
uniform sampler2D base2 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D data2 : repeat_enable, filter_linear_mipmap;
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
    TANGENT=vec3(1.,0.,0.);
    BINORMAL=vec3(0.,0.,-1.);
}

void fragment() {
    float field = patch(ground*.087) * .58 + patch(ground*.54) * .29 + patch(ground*2.5)*.13;
    float grain = (patch(ground*9.)-.5) * (1.-smoothstep(.02,.16,length(fwidth(ground))));
    vec3 straw = vec3(.43,.36,.23);
    float wear = .55*smoothstep(.34,.84,field);
    ALBEDO = mix(soil.rgb*vec3(.92,.83,.78),straw,wear) * (.55 + .53*field + .23*grain);
    ROUGHNESS = .97;
    if (mapped) {
    vec2 uv = ground*.20;
    vec2 extra = ground*.143;
    float dirt = smoothstep(.47,.70,field);
    float dry = smoothstep(.55,.83,patch(ground*.038+vec2(18.,42.))+.1*grain);
    vec3 c = mix(texture(base0,uv).rgb, texture(base1,extra).rgb,dirt);
    c = mix(c,texture(base2,ground*.247).rgb,dry);
    vec4 d = mix(texture(data0,uv),texture(data1,extra),dirt);
    d = mix(d,texture(data2,ground*.247),dry);
    float broad = patch(ground*.019+vec2(13.,-2.));
    ALBEDO = c*(.75+.34*field)*mix(vec3(.88,.94,.83),vec3(1.08,1.03,.98),broad);
    vec2 xy = (d.rg*2.-1.)*.76;
    NORMAL_MAP = vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5;
    ROUGHNESS = clamp(d.b,.22,1.);
    METALLIC = 1.-d.a;
    }
}
