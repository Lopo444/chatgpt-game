shader_type sky;

uniform vec4 zenith : source_color = vec4(.24,.43,.64,1.);
uniform vec4 horizon : source_color = vec4(.73,.81,.86,1.);
uniform vec4 cloud_tint : source_color = vec4(.91,.93,.95,1.);
uniform vec4 sunlight : source_color = vec4(1.,.9,.72,1.);
uniform vec3 sun_direction = vec3(0.,1.,0.);
uniform vec2 cloud_phase;
uniform float cloud_amount = .24;
uniform float sun_power = 1.;
uniform bool layered_weather = false;
uniform sampler2D cloud_layers : repeat_enable, filter_linear_mipmap;
uniform vec2 cloud_wind = vec2(1.,0.);
uniform vec4 layer_profile = vec4(.56,.22,.26,.55);

float field_sky_hash(vec2 cell) {
    vec3 p = fract(vec3(cell.xyx)*vec3(.1031,.1030,.0973));
    p += dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}

float field_sky_noise(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.-2.*f);
    return mix(mix(field_sky_hash(cell),field_sky_hash(cell+vec2(1.,0.)),f.x),
               mix(field_sky_hash(cell+vec2(0.,1.)),field_sky_hash(cell+vec2(1.)),f.x),f.y);
}

void sky() {
    float elevation = max(EYEDIR.y,0.);
    vec3 gradient = mix(horizon.rgb,zenith.rgb,smoothstep(0.,.58,elevation));
    float facing = max(dot(EYEDIR,sun_direction),0.);
    float halo = smoothstep(.943,.9996,facing);
    vec3 color = gradient + sunlight.rgb*halo*sun_power*.135;
    if (!AT_CUBEMAP_PASS && elevation>.015) {

        if (layered_weather) {
            float vanishing = smoothstep(.035,.25,elevation);
            vec2 bearing = normalize(cloud_wind + vec2(.0001,0.));
            vec2 crosswind = vec2(-bearing.y,bearing.x);
            vec2 sky_plane = EYEDIR.xz/(elevation+.38);
            vec2 projection = vec2(dot(sky_plane,bearing),dot(sky_plane,crosswind));
            vec2 atlas_uv = projection*vec2(.186,.347)+cloud_phase*.027;
            vec2 lower = texture(cloud_layers,atlas_uv).rg;
            vec2 upper = texture(cloud_layers,atlas_uv*vec2(.63,.9)+vec2(.38,-.17)).rg;
            float first_mass = lower.r*.79+lower.g*.21;
            float second_mass = upper.r*.71+upper.g*.29;
            float lower_cover = smoothstep(layer_profile.x,layer_profile.x+layer_profile.y,first_mass)*vanishing;
            float upper_cover = smoothstep(.50,.76,second_mass)*vanishing*layer_profile.w;
            float thickness = smoothstep(layer_profile.x,layer_profile.x+.36,first_mass);
            float rim = smoothstep(.89,.999,facing)*lower_cover*(1.-thickness)*sun_power;
            vec3 high_ice = mix(horizon.rgb,cloud_tint.rgb,.68);
            vec3 underside = mix(cloud_tint.rgb*.58,horizon.rgb*.75,layer_profile.z);
            vec3 body = mix(cloud_tint.rgb,underside,thickness*.79);
            body += .25*sunlight.rgb*rim;
            color = mix(color,high_ice,upper_cover*.7);
            color = mix(color,body,lower_cover*mix(.68,.96,cloud_amount));
            float disk = smoothstep(.999984,.999994,facing);
            color += sunlight.rgb*disk*sun_power*1.4*(1.-lower_cover);
        } else {

        // Static directional clouds keep one coherent sky per battle. Broad
        // features sit away from the fog band and require no additional pass.
        vec2 cloud_uv = EYEDIR.xz*vec2(3.9,6.5)/(elevation+.48)+cloud_phase;
        float clouds = field_sky_noise(cloud_uv)*.74 + field_sky_noise(cloud_uv*2.07+.7)*.26;
        float cutoff = mix(.72,.24,cloud_amount);
        if (abs(clouds-cutoff-.06)<.23) {
            clouds += (field_sky_noise(cloud_uv*4.17+1.4)-.5)*.14;
        }
        float coverage = smoothstep(cutoff,cutoff+.19,clouds)*smoothstep(.015,.17,elevation);
        vec3 pearl = mix(cloud_tint.rgb*.75,cloud_tint.rgb,clamp(clouds*1.09+halo*.21,0.,1.));
        color = mix(color,pearl,coverage*mix(.59,.96,cloud_amount));
        // A physical-size solar disk where the thinner layer leaves a gap.
        float disk = smoothstep(.999984,.999994,facing);
        color += sunlight.rgb*disk*sun_power*1.4*(1.-coverage);
        }
    }
    COLOR = color;
}
