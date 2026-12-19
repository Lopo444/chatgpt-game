shader_type spatial;
render_mode cull_disabled;
uniform vec4 soil : source_color;
uniform sampler2D atlas : repeat_disable, filter_linear_mipmap;
#include "res://src/tactical/generation/field_water.gdshaderinc"
uniform sampler2D water_atlas : repeat_disable, filter_linear_mipmap;
uniform bool has_water_atlas = false;
uniform bool road_surfaces = false;
uniform bool road_normals = false;
uniform sampler2D upper_bank : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lower_bank : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pavement : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shoulder : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paving_data : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float span = 0.0;
uniform bool mapped = false;
uniform bool near_surfaces = false;
uniform sampler2D farm_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D farm_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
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
uniform vec2 row_axis = vec2(1.,0.);
uniform int detail_level = 1;
uniform vec3 wheat_tint = vec3(1.19,1.00,.59);
uniform vec3 corn_tint = vec3(.66,.94,.54);
uniform vec3 sunflower_tint = vec3(.92,.93,.55);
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
    float footprint = length(fwidth(ground));
    float closeup = 1.-smoothstep(.035,.24,footprint);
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
    // Change the scale and phase over broad patches, preserving texel density
    // up close. The second normal sample is expressed in ground coordinates.
    if(detail_level>0){
        vec2 alt = ground*.173+offset;
        float blend = smoothstep(.28,.76,patch(warped*.045))*.63;
        loam = mix(loam,texture(base0,alt).rgb,blend);
        a = mix(a,texture(data0,alt),blend);
    }
    vec3 c = mix(loam,texture(base1,extra).rgb,dirt);
    c = mix(c,texture(base2,ground*.236).rgb,crust);
    vec4 d = mix(mix(a,b,dirt),r,crust);
    ALBEDO = c*(.81+.34*field)*mix(vec3(.84,.93,.71),vec3(1.08,1.02,.89),forest);
    if(arid){
        ALBEDO = c*mix(vec3(.84,.72,.60),vec3(1.,.92,.84),forest)*(.78+.29*field);
    }
    ALBEDO = mix(ALBEDO,vec3(.79,.86,.93)*(.8+.27*field),frost*.56);
    vec2 dirt_xy = mat2(vec2(.8,.6),vec2(-.6,.8))*(b.rg*2.-1.);
    vec2 xy = mix(mix(a.rg*2.-1.,dirt_xy,dirt),r.rg*2.-1.,crust);
    if(detail_level==2){
        vec2 fine = texture(data0,ground*1.19).rg*2.-1.;
        xy += fine*.29*closeup*(1.-crust);
    }
    xy *= mix(.32,.81,closeup);
    AO = regional ? mix(.83,1.,d.a) : 1.;
    AO_LIGHT_AFFECT = .12;
    SPECULAR = .28;
    NORMAL_MAP = vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5;
    ROUGHNESS = clamp(d.b,.55,1.);
    METALLIC = regional ? 0. : 1.-d.a;
    }
    float boundary = span*.5-max(abs(ground.x),abs(ground.y));
    float network_fade = clamp(span*.12,18.,60.);
    float land_blend = 1.;
    if(span>0.){
        // Fade atlas land use into broad meadow colors, with no crop rows
        // beyond the last playable field. Existing noise breaks up the verge.
        float feather = clamp(span*.21,26.,110.);
        float contour = (forest-.5)*min(feather*.76,32.)+(field-.5)*min(feather*.42,19.);
        land_blend = smoothstep(0.,feather,boundary+contour)*smoothstep(0.,feather*.3,boundary);
        if(!arid && snow<.1 && land_blend<.999){
            float meadow = smoothstep(.25,.76,forest*.72+field*.28);
            vec3 verge = mix(vec3(.96,.95,.90),vec3(.72,.88,.59),meadow);
            ALBEDO *= mix(verge,vec3(1.),land_blend);
        }
    }
    if(span>0. && boundary > -network_fade){
        // Roads and streams keep their center color inside the playable field.
        float networks = smoothstep(-network_fade,0.,boundary);
        vec4 zone = texture(atlas,ground/span+.5);
        bool crop = zone.a>.27 && zone.a<.45;
        // Keep the map-scale material for distant pixels. The near scan
        // restores soil clods and roots at roughly its original 2 m scale.
        float scan_weight = 0.;
        float soil_grade = 0.;
        if (near_surfaces && crop && snow<.1) {
            // Keep soil underneath the crops earthy at a walking angle even
            // after the fine scan fades; high RTS views keep their map colors.
            float low_view = 1.-smoothstep(19.,53.,abs(CAMERA_POSITION_WORLD.y-relief.x));
            soil_grade = low_view*(1.-smoothstep(45.,150.,length(VERTEX)))*networks;
            float luma = dot(ALBEDO,vec3(.28,.57,.15));
            ALBEDO = mix(ALBEDO,luma*vec3(1.07,.83,.61),soil_grade*.73);
        }
        float road_edge = zone.r*6.-1.4 + (field-.52)*.53;
        if (near_surfaces && snow<.1 && footprint<.23 && zone.a<.96 && zone.r<.20 && (zone.a<.63 || zone.a>.70)) {
            scan_weight = (1.-smoothstep(.046,.23,footprint))*(1.-smoothstep(-1.32,-.69,road_edge))*networks;
            if (scan_weight>.01) {
                vec2 turn = vec2(dot(ground,row_axis),dot(ground,vec2(-row_axis.y,row_axis.x)));
                vec2 detail_uv = (crop ? turn : ground)*.50+vec2(forest,field)*.12;
                vec3 scan = crop ? texture(farm_albedo,detail_uv).rgb : texture(grass_albedo,detail_uv).rgb;
                // Color comes from the scan, with enough macro variation to
                // keep repeating patches from lining up across a whole field.
                ALBEDO = mix(ALBEDO,scan*(.82+.26*field),scan_weight*.93);
                ROUGHNESS = mix(ROUGHNESS,crop ? .88 : .94,scan_weight);
                if (detail_level>0) {
                    vec2 xy = (crop ? texture(farm_normal,detail_uv).rg : texture(grass_normal,detail_uv).rg)*2.-1.;
                    xy *= crop ? .57 : .51;
                    vec3 combined = vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5;
                    NORMAL_MAP = mix(NORMAL_MAP,combined,scan_weight*.86);
                }
            }
        }
        float cross_row = dot(ground,row_axis);
        float rows = cos(cross_row*4.33323)*(1.-smoothstep(.12,.8,footprint));
        float tramline = smoothstep(.94,.99,cos(cross_row*.270827))*(1.-smoothstep(.5,3.,footprint));
        if(snow<.1 && !arid && zone.a>.27 && zone.a<.45){
            vec3 harvest = zone.a < .325 ? wheat_tint : (zone.a < .385 ? corn_tint : sunflower_tint);
            float row_color = mix(.96,.98,scan_weight)+mix(.10,.033,scan_weight)*rows-mix(.13,.095,scan_weight)*tramline;
            ALBEDO *= mix(vec3(1.),mix(harvest,vec3(1.),max(scan_weight*.74,soil_grade*.56))*row_color,land_blend);
        }else if(snow<.1 && !arid && zone.a>.48 && zone.a<.95){
            ALBEDO *= mix(vec3(1.),zone.a>.7 ? vec3(.59,.72,.53) : vec3(.82,.99,.72),land_blend);
        }
        if(!arid && snow<.1 && zone.a>.09 && zone.a<.19){
            vec3 lawn = vec3(.127,.154,.064)*(.71+.49*field);
            if(OUTPUT_IS_SRGB) lawn = sqrt(lawn);
            ALBEDO = mix(ALBEDO,lawn,.49*land_blend);
        }
        if(zone.a>.635 && zone.a<.698){ ALBEDO = mix(ALBEDO,vec3(.22,.195,.151)*(.78+.32*field)+grain*.044,.53*land_blend); }
        float camera_height = abs(CAMERA_POSITION_WORLD.y-relief.x);
        float near_water_detail = 1.-smoothstep(19.,47.,camera_height);
        if (has_water_atlas && (zone.a>.56 || near_water_detail>.07)) {
            // This R8 band is rasterized from signed distance to the actual
            // path, independently of the legacy routing / land-use atlas.
            float bank_mask = texture(water_atlas,ground/span+.5).r;
            float body = smoothstep(.435,.577,bank_mask);
            float shore_mask = smoothstep(.06,.34,bank_mask)*(1.-smoothstep(.35,.57,bank_mask))*networks;
            float water_mask = body*networks;
            if (shore_mask > .01 && detail_level > 0 && footprint < .30 && near_water_detail>.07) {
                vec3 mud = texture(upper_bank,ground*.48).rgb;
                vec3 grit = texture(lower_bank,ground*.58).rgb;
                vec3 bank = mix(mud,grit,smoothstep(.22,.49,bank_mask)*.62) * mix(.69,.52,wet);
                ALBEDO = mix(ALBEDO,bank,shore_mask*(1.-smoothstep(.085,.30,footprint))*near_water_detail*.82);
            }
            if (water_mask > .001) {
                FieldWaterLook stream = field_water_look(ground,vec2(.91,.41),TIME,max(footprint,(1.-near_water_detail)*.24),
                    (1.-body)*.27,wet,detail_level > 0 && near_water_detail>.07);
                vec3 water_color = OUTPUT_IS_SRGB ? stream.color : stream.color*stream.color;
                ALBEDO = mix(ALBEDO,water_color,water_mask);
                ROUGHNESS = mix(ROUGHNESS,stream.roughness,water_mask);
                NORMAL_MAP = mix(NORMAL_MAP,stream.tangent_normal,water_mask);
                SPECULAR = mix(SPECULAR,stream.specular,water_mask);
                METALLIC *= 1.-water_mask;
                AO = mix(AO,1.,water_mask);
            }
        }
        float edge = zone.r*6.-1.4 + (field-.52)*.53;
        float verge_breakup = (field-.47)*.58 + grain*.45;
        float mask = networks*smoothstep(-1.36,-.47,edge+verge_breakup);
        if(mask>.001){
            float paved = smoothstep(-.52,.3,edge+grain*.24)*smoothstep(.3,.7,zone.g);
            float road_detail = (1.-smoothstep(.10,.36,footprint))*(1.-smoothstep(23.,48.,camera_height));
            vec3 map_road = vec3(.15,.158,.162);
            vec3 stones = vec3(.30,.26,.205);
            if (!OUTPUT_IS_SRGB) { map_road *= map_road; stones *= stones; }
            vec3 paved_color = map_road;
            vec2 asphalt_uv = ground*.22+vec2(.08,.05)*forest;
            if (road_detail>.025 && road_surfaces) {
                stones = mix(stones,texture(shoulder,ground*.50).rgb,road_detail);
                vec3 tar = texture(pavement,asphalt_uv).rgb;
                paved_color = mix(map_road,tar*(.56+.125*field),road_detail);
            }
            vec3 road = mix(mix(stones*.69,ALBEDO,.37),paved_color,paved);
            float wear_band = smoothstep(.64,1.01,edge)*(1.-smoothstep(1.41,1.92,edge));
            road *= 1.-.16*wear_band*paved;
            road += vec3(.12,.115,.10)*smoothstep(.42,.93,zone.b)*paved;
            road = mix(road,ALBEDO,snow*smoothstep(.46,.79,field+.24*(1.-paved)));
            ALBEDO = mix(ALBEDO,road,mask);
            ROUGHNESS = mix(ROUGHNESS,.83,mask);
            if(road_normals && road_detail>.025){
                vec4 paving = texture(paving_data,asphalt_uv);
                vec2 xy = (paving.rg*2.-1.)*(.18+.27*closeup)*road_detail;
                ROUGHNESS = mix(ROUGHNESS,clamp(paving.b,.57,.92)-.06*wear_band,paved*mask);
                AO = mix(AO,1.,mask);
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
