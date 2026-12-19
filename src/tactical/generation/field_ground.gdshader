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
uniform int climate_surface = 0; // 1: snow, 2: sand
uniform bool climate_scans = false;
uniform bool arid = false;
uniform float wet = 0.;
uniform float snow = 0.;
uniform vec2 offset;
uniform vec2 row_axis = vec2(1.,0.);
uniform int detail_level = 1;
uniform int battle_crop = -1;
uniform bool crop_verge_blend = false;
uniform float crop_row_spacing = 1.45;
uniform vec3 region_grass_grade = vec3(1.0);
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

float grass_photo_detail(vec3 color, bool display_srgb) {
    float luma = dot(color,vec3(.2126,.7152,.0722));
    float mean = display_srgb ? .245 : .048;
    return clamp((luma/mean-1.)*.61,-.33,.37);
}

void vertex() {
    ground = VERTEX.xz;
    relief = vec2(VERTEX.y,length(NORMAL.xz));
    TANGENT=normalize(vec3(NORMAL.y,-NORMAL.x,0.));
    BINORMAL=normalize(cross(NORMAL,TANGENT));
}

void fragment() {
    vec2 world_dx = dFdx(ground);
    vec2 world_dy = dFdy(ground);
    float footprint = length(abs(world_dx)+abs(world_dy));
    // A grazing view is mostly stretched in one screen direction. Match the
    // detail fade to the area a pixel covers, with a bound for shallow views.
    float major = max(length(world_dx),length(world_dy));
    float pixel_area = abs(world_dx.x*world_dy.y-world_dx.y*world_dy.x);
    float ground_footprint = max(sqrt(pixel_area),major*.31);
    float view_distance = length(VERTEX);
    float camera_height = abs(CAMERA_POSITION_WORLD.y-relief.x);
    float closeup = 1.-smoothstep(.035,.24,footprint);
    vec2 warped = ground+offset+6.*vec2(patch(ground*.027+offset),patch(ground*.039-offset));
    float forest = patch(warped*.026);
    float field = patch(warped*.087) * .58 + patch(ground*.54) * .29 + patch(ground*2.5)*.13;
    float grain = (patch(ground*9.)-.5) * (1.-smoothstep(.02,.16,footprint));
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
    // Use equal metre-scale repeats when breaking up the base map. The
    // old alternate sample enlarged grass and soil features by ~65%.
    if (detail_level>0) {
        mat2 turn = mat2(vec2(.8,.6),vec2(-.6,.8));
        vec2 alt = turn*ground*.285+vec2(3.1,5.7)+offset;
        float blend = smoothstep(.27,.73,patch(warped*.045))*.58;
        loam = mix(loam,texture(base0,alt).rgb,blend);
        vec4 alt_data = texture(data0,alt);
        alt_data.rg = (transpose(turn)*(alt_data.rg*2.-1.))*.5+.5;
        a = mix(a,alt_data,blend);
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
    if (climate_surface!=0) {
        // Broad drift and sand/stone patches survive the high overhead view.
        // Near scans only refine the same surface, not its regional color.
        bool cold = climate_surface==1;
        float slope = smoothstep(.045,.20,relief.y);
        float open_ground = smoothstep(.35,.72,.50*forest+.50*field+.20*slope);
        float snow_cover = mix(.55,.92,open_ground)*(1.-.18*slope);
        vec3 earth = mix(vec3(.34,.32,.30),vec3(.52,.49,.44),field);
        vec3 frost = mix(vec3(.63,.70,.765),vec3(.84,.86,.87),.56*field+.44*forest);
        vec3 sand = mix(vec3(.545,.48,.399),vec3(.69,.62,.51),field);
        vec3 scree = mix(vec3(.385,.352,.318),vec3(.545,.485,.398),forest);
        vec3 climate_color = cold ? mix(earth,frost,snow_cover)
                                  : mix(sand,scree,smoothstep(.44,.83,open_ground+.16*slope)*.50);
        if (!OUTPUT_IS_SRGB) { climate_color *= climate_color; }
        ALBEDO = climate_color * (1.+grain*(cold ? .11 : .20));
        ROUGHNESS = cold ? mix(.81,.66,snow_cover) : .93-.12*slope;
        SPECULAR = cold ? .21 : .125;
        METALLIC = 0.;
        float distance_lod = (1.-smoothstep(31.,73.,view_distance))*(1.-smoothstep(14.,39.,camera_height));
        float surface_lod = distance_lod*(1.-smoothstep(.065,.34,ground_footprint));
        if (climate_scans && surface_lod>.015) {
            float texel_scale = cold ? .46 : .57;
            vec2 uv = ground*texel_scale + vec2(forest,field)*.12;
            vec3 scan = textureGrad(base0,uv,world_dx*texel_scale,world_dy*texel_scale).rgb;
            float lum = dot(scan,vec3(.27,.64,.09));
            vec3 scan_tint = cold ? vec3(.91,1.,1.07) : vec3(1.07,1.01,.94);
            if (!OUTPUT_IS_SRGB) { scan_tint *= scan_tint; }
            float scan_strength = cold ? .57 : .52;
            ALBEDO = mix(ALBEDO,mix(scan,lum*scan_tint,.72),surface_lod*scan_strength);
            float micro_lod = (1.-smoothstep(.065,.24,ground_footprint))*(1.-smoothstep(22.,42.,view_distance));
            if (micro_lod>.02) {
                vec2 normal = textureGrad(data0,uv,world_dx*texel_scale,world_dy*texel_scale).rg*2.-1.;
                normal *= vec2(1.,-1.) * (cold ? .43 : .47) * surface_lod * micro_lod;
                NORMAL_MAP = vec3(normal,sqrt(max(.001,1.-dot(normal,normal))))*.5+.5;
            }
        }
        // Compatibility lighting adds in a narrower display range than HDR.
        // Keep a sunlit patch below clipping so small surface texture survives.
        if (OUTPUT_IS_SRGB) { ALBEDO *= cold ? .67 : .61; }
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
        // Off-road B explicitly tags the authored access raster. On-road B
        // is center paint with much larger R, so those signals stay disjoint.
        // Bilinear filtering supplies the verge from the same atlas fetch.
        bool graded_access = !arid && climate_surface==0 && snow<.1;
        float access_signal = graded_access ? max(0.,zone.b-2.*zone.r) : 0.;
        float typed_verge = smoothstep(.012,.34,access_signal)*smoothstep(.48,.535,zone.a);
        float crop_verge = 0.;
        float meadow_verge = 0.;
        if (battle_crop>=0 && (crop || (crop_verge_blend && zone.a>.40 && zone.a<.54))) {
            // Keep discrete crop IDs. For rendering only, check the directly
            // adjacent source texels on the crop side of an actual meadow.
            ivec2 extent = textureSize(atlas,0);
            vec2 atlas_cell = (ground/span+.5)*vec2(extent);
            ivec2 cell = clamp(ivec2(atlas_cell),ivec2(0),extent-1);
            vec4 raw = texelFetch(atlas,cell,0);
            bool raw_crop = raw.a>.27 && raw.a<.45;
            bool raw_meadow = abs(raw.a-.55)<.012;
            if (crop) { crop = raw_crop; }
            float texel_metres = span/float(extent.x);
            float close_edge = 1.-smoothstep(.40,1.02,ground_footprint/texel_metres);
            bool toward_other = (raw_crop && zone.a>raw.a+.011) || (raw_meadow && zone.a<raw.a-.011);
            if (crop_verge_blend && toward_other && close_edge>.015 && !arid
                    && climate_surface==0 && snow<.1 && raw.r<.004 && raw.b<.004
                    && zone.r<.025 && zone.b<.025) {
                vec2 p = fract(atlas_cell)-.5;
                vec2 to_side = .5-abs(p);
                float width = .44+.06*grain;
                for (int axis=0; axis<2; axis++) {
                    if (to_side[axis]>=width) { continue; }
                    ivec2 step_dir = ivec2(0);
                    step_dir[axis] = p[axis]>=0. ? 1 : -1;
                    vec4 adjacent = texelFetch(atlas,clamp(cell+step_dir,ivec2(0),extent-1),0);
                    if (adjacent.r>=.004 || adjacent.b>=.004) { continue; }
                    float edge = 1.-smoothstep(0.,width,to_side[axis]);
                    if (raw_crop && abs(adjacent.a-.55)<.012) {
                        crop_verge = max(crop_verge,edge);
                    } else if (raw_meadow && adjacent.a>.27 && adjacent.a<.45) {
                        meadow_verge = max(meadow_verge,edge);
                    }
                }
                // At the sunflower edge filtered alpha can exceed .45
                // while the actual texel is still crop. Never paint beyond
                // that true crop texel, and keep the old rule at distance.
                if (crop_verge>.0 && close_edge>.50) { crop = true; }
                crop_verge *= close_edge;
                meadow_verge *= close_edge;
            }
        }
        vec3 verge_base = ALBEDO*mix(vec3(1.),region_grass_grade,land_blend);
        // Keep the map-scale material for distant pixels. The near scan
        // restores soil clods and roots at roughly its original 2 m scale.
        float scan_weight = 0.;
        float soil_grade = 0.;
        if (near_surfaces && crop && snow<.1) {
            // Keep soil underneath the crops earthy at a walking angle even
            // after the fine scan fades; high RTS views keep their map colors.
            float low_view = 1.-smoothstep(19.,53.,camera_height);
            soil_grade = low_view*(1.-smoothstep(45.,150.,view_distance))*networks;
            float luma = dot(ALBEDO,vec3(.28,.57,.15));
            ALBEDO = mix(ALBEDO,luma*vec3(1.07,.83,.61),soil_grade*.73);
        }
        float road_edge = zone.r*6.-1.4 + (field-.52)*.53;
        float ground_lod = (1.-smoothstep(.065,.33,ground_footprint))
            *(1.-smoothstep(30.,67.,view_distance))*(1.-smoothstep(14.,38.,camera_height));
        if (near_surfaces && snow<.1 && ground_lod>.01 && zone.a<.96 && zone.r<.20 && (zone.a<.63 || zone.a>.70 || access_signal>.015)) {
            scan_weight = ground_lod*(1.-smoothstep(-1.32,-.69,road_edge))*networks;
            if (scan_weight>.01) {
                // Isotropic world-metre tiles. The rotation follows crop direction
                // without altering crop rows or stretching along them.
                vec2 u = crop ? row_axis : vec2(1.,0.);
                vec2 v = vec2(u.y,-u.x);
                bool tilled_corn = crop && battle_crop==1;
                if (tilled_corn) {
                    // The photo's furrows run along U; align them with crop rows.
                    vec2 across = u;
                    u = -v;
                    v = across;
                }
                const float scans_per_metre = .57;
                // Slow phase variation prevents repeated clumps lining up, without
                // adding a second albedo fetch to cover the same surface.
                vec2 uv = vec2(dot(ground,u),dot(ground,v))*scans_per_metre+vec2(forest,field)*.09;
                vec2 dx = vec2(dot(world_dx,u),dot(world_dx,v))*scans_per_metre;
                vec2 dy = vec2(dot(world_dy,u),dot(world_dy,v))*scans_per_metre;
                vec3 scan = crop ? textureGrad(farm_albedo,uv,dx,dy).rgb : textureGrad(grass_albedo,uv,dx,dy).rgb;
                if (tilled_corn) {
                    vec3 loam_tone = vec3(.38,.30,.215);
                    if (!OUTPUT_IS_SRGB) { loam_tone *= loam_tone; }
                    // Keep the dirt grains; quiet the source photo's strong double
                    // furrows so the procedural, correctly spaced rows dominate.
                    scan = mix(loam_tone,scan,.39);
                }
                vec3 scan_color = scan*(.80+.23*field+.073*forest);
                if (!crop && !arid && climate_surface==0) {
                    // The ordinary meadow / regional yard atlas mark is .55.
                    // Preserve the pre-photo base in both procedural and mapped
                    // regions, including the original soil-to-straw variation;
                    // the existing grass photo contributes only clump contrast.
                    // Reference mean of the bundled sparse-grass scan in each
                    // renderer's color space, with no second texture lookup.
                    float meadow = smoothstep(.49,.535,zone.a)*(1.-smoothstep(.567,.62,zone.a));
                    meadow = max(max(meadow,typed_verge),meadow_verge);
                    float photo_luma = dot(scan,vec3(.2126,.7152,.0722));
                    float photo_mean = OUTPUT_IS_SRGB ? .245 : .048;
                    float clumps = clamp((photo_luma/photo_mean-1.)*.61,-.33,.37);
                    scan_color = mix(scan_color,ALBEDO*(1.+clumps),meadow);
                }
                if (crop_verge>.015) {
                    // Use the same native metre-scale photo coordinates and
                    // gradient footprint as the meadow across the boundary.
                    // This tap is limited to the cropped half-texel fringe;
                    // use luminance, never the scan's gold/brown chroma.
                    vec2 grass_uv = vec2(ground.x,-ground.y)*scans_per_metre+vec2(forest,field)*.09;
                    vec2 grass_dx = vec2(world_dx.x,-world_dx.y)*scans_per_metre;
                    vec2 grass_dy = vec2(world_dy.x,-world_dy.y)*scans_per_metre;
                    vec3 grass_scan = textureGrad(grass_albedo,grass_uv,grass_dx,grass_dy).rgb;
                    float meadow_gain = grass_photo_detail(grass_scan,OUTPUT_IS_SRGB)*scan_weight*.93;
                    verge_base *= 1.+meadow_gain;
                }
                ALBEDO = mix(ALBEDO,scan_color,scan_weight*.93);
                ROUGHNESS = mix(ROUGHNESS,crop ? .88 : .94,scan_weight);
                float bump = (1.-smoothstep(.06,.21,ground_footprint))*(1.-smoothstep(24.,42.,view_distance));
                if (detail_level>0 && bump>.02) {
                    vec2 xy = (crop ? textureGrad(farm_normal,uv,dx,dy).rg : textureGrad(grass_normal,uv,dx,dy).rg)*2.-1.;
                    // Convert the rotated UV normal back to terrain tangent space.
                    vec2 normal_world = u*xy.x+v*xy.y;
                    xy = vec2(normal_world.x,-normal_world.y)*(tilled_corn ? .24 : (crop ? .56 : .50));
                    vec3 combined = vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5;
                    NORMAL_MAP = mix(NORMAL_MAP,combined,scan_weight*bump*.85*(1.-crop_verge));
                }
            }
        }
        float cross_row = dot(ground,row_axis);
        float row_pixel = max(footprint*.53,abs(dot(world_dx,row_axis))+abs(dot(world_dy,row_axis)));
        float pitch = crop_row_spacing;
        float rows = cos(cross_row*(6.283185/pitch)+(field-.5)*.29)*(1.-smoothstep(pitch*.083,pitch*.47,row_pixel));
        float tramline = smoothstep(.94,.99,cos(cross_row*.270827))*(1.-smoothstep(.45,2.6,row_pixel));
        if(snow<.1 && !arid && crop){
            int species = battle_crop>=0 ? battle_crop : (zone.a<.325 ? 0 : (zone.a<.385 ? 1 : 2));
            vec3 harvest = species==0 ? wheat_tint : (species==1 ? corn_tint : sunflower_tint);
            float row_depth = (.48+.40*field+.12*forest)*mix(1.,.75,smoothstep(22.,65.,camera_height));
            float row_color = mix(.98,1.,scan_weight)+mix(.084,.028,scan_weight)*rows*row_depth
                -mix(.108,.076,scan_weight)*tramline*row_depth;
            ALBEDO *= mix(vec3(1.),mix(harvest,vec3(1.),max(scan_weight*.74,soil_grade*.56))*row_color,land_blend);
            // Keep a little finished soil color and contrast instead of
            // laying a clean bright-green strip along the cultivated edge.
            float verge_mix = crop_verge*land_blend*.87;
            float field_luma = dot(verge_base,vec3(.2126,.7152,.0722));
            vec3 worn_verge = mix(verge_base,vec3(field_luma),.07);
            ALBEDO = mix(ALBEDO,worn_verge,verge_mix);
        }else if(snow<.1 && !arid && ((zone.a>.48 && zone.a<.95) || meadow_verge>.0)){
            vec3 meadow = battle_crop>=0 ? region_grass_grade : vec3(.82,.99,.72);
            ALBEDO *= mix(vec3(1.),zone.a>.7 ? vec3(.59,.72,.53) : meadow,land_blend);
        }
        if(battle_crop<0 && !arid && snow<.1 && zone.a>.09 && zone.a<.19){
            vec3 lawn = vec3(.127,.154,.064)*(.71+.49*field);
            if(OUTPUT_IS_SRGB) lawn = sqrt(lawn);
            ALBEDO = mix(ALBEDO,lawn,.49*land_blend);
        }
        if (access_signal>.015) {
            float edge_breakup = (field-.50)*.11+grain*.13;
            float worn = smoothstep(.14,.90,access_signal+edge_breakup)*land_blend;
            vec3 tread = vec3(.32,.285,.213);
            if (!OUTPUT_IS_SRGB) { tread *= tread; }
            tread *= .80+.36*field+grain*.12;
            ALBEDO = mix(ALBEDO,tread,worn*.74);
        } else if (!graded_access && zone.a>.635 && zone.a<.698) {
            ALBEDO = mix(ALBEDO,vec3(.22,.195,.151)*(.78+.32*field)+grain*.044,.53*land_blend);
        }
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
