shader_type spatial;
render_mode cull_disabled;
uniform vec4 soil : source_color;
uniform sampler2D atlas : repeat_disable, filter_linear_mipmap;
uniform sampler2D pavement : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shoulder : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paving_data : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float span = 0.0;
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
    uv += vec2(patch(ground*.045),patch(ground*.059))*.54;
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
    if(span>0.){
        vec4 zone = texture(atlas,ground/span+.5);
        vec2 crop = mat2(vec2(.95,.31),vec2(-.31,.95))*ground;
        float rows = sin(crop.x*4.)*(1.-smoothstep(.12,.8,length(fwidth(crop))));
        if(zone.a>.27 && zone.a<.45){
            ALBEDO *= vec3(1.09,.86,.51)*(.86+.14*rows);
        }else if(zone.a>.48 && zone.a<.95){
            ALBEDO *= zone.a>.7 ? vec3(.52,.67,.53) : vec3(.71,1.,.64);
        }
        if(zone.a>.635 && zone.a<.698){ ALBEDO = mix(ALBEDO,vec3(.29,.245,.18)+grain*.044,.72); }
        if(zone.a>.96){
            ALBEDO = vec3(.035,.099,.108)+grain*.02;
            ROUGHNESS = .27;
        }
        float edge = zone.r*6.-1.4;
        float mask = smoothstep(-1.33,-.5,edge+grain*.46);
        if(mask>.001){
            float paved = smoothstep(-.52,.3,edge+grain*.24)*smoothstep(.3,.7,zone.g);
            vec3 stones = mapped ? texture(shoulder,ground*.42).rgb : vec3(.36,.31,.21);
            vec3 tar = mapped ? texture(pavement,ground*.17+vec2(.19,.14)*field).rgb : vec3(.125,.13,.131);
            vec3 road = mix(stones*.79,tar*(.9+.1*field),paved);
            road += vec3(.31,.295,.24)*zone.b*paved;
            ALBEDO = mix(ALBEDO,road,mask);
            ROUGHNESS = mix(ROUGHNESS,.83,mask);
            if(mapped){
                vec2 xy = (texture(paving_data,ground*.24).rg*2.-1.)*.52;
                NORMAL_MAP = mix(NORMAL_MAP,vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5,mask);
            }
        }
    }
}
