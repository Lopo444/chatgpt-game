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
uniform bool regional = false;
uniform bool arid = false;
uniform float wet = 0.;
uniform float snow = 0.;
uniform vec2 offset;
varying vec2 ground;
varying vec2 relief;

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
    relief = vec2(VERTEX.y,length(NORMAL.xz));
    TANGENT=normalize(vec3(NORMAL.y,-NORMAL.x,0.));
    BINORMAL=normalize(cross(NORMAL,TANGENT));
}

void fragment() {
    vec2 warped = ground+offset+6.*vec2(patch(ground*.027+offset),patch(ground*.039-offset));
    float forest = patch(warped*.026);
    float field = patch(warped*.087) * .58 + patch(ground*.54) * .29 + patch(ground*2.5)*.13;
    float grain = (patch(ground*9.)-.5) * (1.-smoothstep(.02,.16,length(fwidth(ground))));
    vec3 straw = vec3(.43,.36,.23);
    float wear = .55*smoothstep(.34,.84,field);
    ALBEDO = mix(soil.rgb*vec3(.92,.83,.78),straw,wear) * (.55 + .53*field + .23*grain);
    ROUGHNESS = .97;
    SPECULAR = .14;
    if (mapped) {
    vec2 uv = ground*.285 + .38*vec2(forest,patch(warped*.069));
    vec2 extra = mat2(vec2(.8,.6),vec2(-.6,.8))*ground*.20;
    vec4 a = texture(data0,uv);
    vec4 b = texture(data1,extra);
    vec4 r = texture(data2,ground*.236);
    float slope = smoothstep(.047,.175,relief.y);
    float micro = regional ? (b.a-a.a)*.24 : 0.;
    float dirt = smoothstep(.39,.73,field*.68+forest*.32+micro-.006*relief.x);
    if (arid) dirt*=.42;
    float crust = smoothstep(.66,.9,forest+.16*grain+.38*slope);
    float frost = snow*smoothstep(.06,.58,.55+field*.38+.016*relief.x-.58*slope-.28*forest);
    dirt *= 1.-frost;
    crust = max(crust*.55,slope*.84)*(1.-.95*frost);
    vec3 loam = texture(base0,uv).rgb;
    vec3 c = mix(loam,texture(base1,extra).rgb,dirt);
    c = mix(c,texture(base2,ground*.236).rgb,crust);
    vec4 d = mix(mix(a,b,dirt),r,crust);
    ALBEDO = c*(.81+.34*field)*mix(vec3(.84,.93,.71),vec3(1.08,1.02,.89),forest);
    ALBEDO = mix(ALBEDO,vec3(.79,.86,.93)*(.8+.27*field),frost*.56);
    vec2 xy = (d.rg*2.-1.)*.76;
    NORMAL_MAP = vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5;
    ROUGHNESS = clamp(d.b,.55,1.);
    METALLIC = regional ? 0. : 1.-d.a;
    }
    if(span>0.){
        vec4 zone = texture(atlas,ground/span+.5);
        vec2 crop = mat2(vec2(.95,.31),vec2(-.31,.95))*ground;
        float rows = sin(crop.x*4.)*(1.-smoothstep(.12,.8,length(fwidth(crop))));
        if(snow<.1 && !arid && zone.a>.27 && zone.a<.45){
            ALBEDO *= vec3(1.04,.88,.56)*(.91+.09*rows);
        }else if(snow<.1 && !arid && zone.a>.48 && zone.a<.95){
            ALBEDO *= zone.a>.7 ? vec3(.59,.72,.53) : vec3(.82,.99,.72);
        }
        if(zone.a>.635 && zone.a<.698){ ALBEDO = mix(ALBEDO,vec3(.22,.195,.151)*(.78+.32*field)+grain*.044,.53); }
        if(zone.a>.96){
            ALBEDO = vec3(.035,.099,.108)+grain*.02;
            ROUGHNESS = .27;
        }
        float edge = zone.r*6.-1.4 + (field-.52)*.53;
        float mask = smoothstep(-1.33,-.5,edge+grain*.46);
        if(mask>.001){
            float paved = smoothstep(-.52,.3,edge+grain*.24)*smoothstep(.3,.7,zone.g);
            vec3 stones = mapped ? texture(shoulder,ground*.42).rgb : vec3(.36,.31,.21);
            vec3 tar = mapped ? texture(pavement,ground*.17+vec2(.19,.14)*field).rgb : vec3(.125,.13,.131);
            vec3 road = mix(stones*.58,tar*(.49+.1*field),paved);
            road += vec3(.31,.295,.24)*zone.b*paved;
            road = mix(road,ALBEDO,snow*smoothstep(.46,.79,field+.24*(1.-paved)));
            ALBEDO = mix(ALBEDO,road,mask);
            ROUGHNESS = mix(ROUGHNESS,.83,mask);
            if(mapped){
                vec2 xy = (texture(paving_data,ground*.24).rg*2.-1.)*.52;
                NORMAL_MAP = mix(NORMAL_MAP,vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5,mask);
            }
        }
    }
    if(COLOR.a<.995) {
        float weight = 1.-COLOR.a;
        vec3 cut = COLOR.rgb/weight;
        float granules = patch(ground*7.)*.4+patch(ground*23.)*.33+.27*field;
        float scar = smoothstep(.07,.85,weight+grain*.33);
        vec3 grit = mapped ? texture(shoulder,ground*.73).rgb : vec3(.32);
        cut *= .62+.54*granules+.28*grain+.58*grit;
        if(!OUTPUT_IS_SRGB) cut = pow(max(cut,vec3(.001)),vec3(2.));
        ALBEDO = mix(ALBEDO,cut,scar);
        ROUGHNESS = mix(ROUGHNESS,.94,scar);
    }
    if (wet>0. && ROUGHNESS>.3) {
        float damp = wet*smoothstep(.13,.7,forest*.45+field*.55-relief.y*1.75);
        ALBEDO *= 1.-.34*damp;
        ROUGHNESS = mix(ROUGHNESS,.42,.68*damp);
    }
}
