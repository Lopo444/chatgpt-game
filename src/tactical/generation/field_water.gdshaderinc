// Shared water look for the painted district atlas and the non-district river plane.
// Coordinates and pixel footprint are in metres. Authored colors are display-space
// and should be converted by the spatial shader when OUTPUT_IS_SRGB is false.
struct FieldWaterLook {
    vec3 color;
    vec3 tangent_normal;
    float roughness;
    float specular;
};

FieldWaterLook field_water_look(vec2 p, vec2 flow_axis, float t, float footprint, float shallows, float wetness, bool ripples_enabled, vec4 current, float view_normal) {
    FieldWaterLook water;
    float shore = clamp(shallows, 0.0, 1.0);
    float rain = clamp(wetness, 0.0, 1.0);
    vec3 deep = mix(vec3(.052,.145,.157),vec3(.052,.125,.132),rain);
    vec3 silt = vec3(.169,.197,.147);
    water.color = mix(deep,silt,shore * .82);
    water.roughness = mix(.195,.34,shore) + rain * .07;
    water.specular = mix(.42,.27,shore);
    water.tangent_normal = vec3(.5,.5,1.);

    // Fade high-frequency detail well before sub-pixel shimmer, then skip
    // the wave math entirely in high command views.
    float wave_detail = 1.0 - smoothstep(.045,.23,footprint);
    float current_strength = smoothstep(.18,.68,length(current.xy));
    if (ripples_enabled && current_strength > .01 && wave_detail > .005) {
        vec2 axis = normalize(current.xy);
        vec2 across = vec2(-axis.y,axis.x);
        // The phase is arc length, interpolated on a circle to avoid wrapping seams.
        // Use world-space small waves separately so direction changes do not stretch them.
        float time_phase = t*1.20;
        float along = dot(current.zw,vec2(cos(time_phase),sin(time_phase)));
        float side_phase = dot(p,vec2(.43,1.28)) - t*.74;
        float side_wave = sin(side_phase);
        float fine = 1.-smoothstep(.03,.14,footprint);
        vec2 slope = (axis*(.11*along+.028*cos(side_phase)*fine) +
            across*(.065*side_wave+.024*along*fine)) * wave_detail * current_strength * mix(1.,.47,shore);
        water.tangent_normal = normalize(vec3(-slope.x,slope.y,1.))*.5+.5;
        float grazing = (1.-smoothstep(.08,.56,view_normal)) * wave_detail;
        vec3 reflected = mix(vec3(.263,.323,.345),vec3(.183,.224,.244),rain);
        water.color = mix(water.color,reflected,grazing*current_strength*(.34+.08*along));
        water.color *= 1.+wave_detail*current_strength*(.075*along+.032*side_wave*fine);
    } else if (ripples_enabled && wave_detail > .005) {
        float axis_length_squared = dot(flow_axis,flow_axis);
        vec2 axis = axis_length_squared > .0001 ? flow_axis * inversesqrt(axis_length_squared) : vec2(1.,0.);
        vec2 cross_axis = vec2(-axis.y,axis.x);
        vec2 wave_a = axis * 1.8 + cross_axis * 2.2;
        vec2 wave_b = axis * 2.8 - cross_axis * 4.2;
        float broad_phase = dot(p,wave_a) - t * 1.65;
        float fine_phase = dot(p,wave_b) - t * 2.47;
        float fine_detail = 1.0 - smoothstep(.028,.14,footprint);
        vec2 slope = wave_a * (cos(broad_phase) * .033)
                   + wave_b * (cos(fine_phase) * .010 * fine_detail);
        slope *= wave_detail * mix(1.,.54,shore) * (1.0 + rain * .38);
        // Tangent is +X and binormal is -Z on both callers.
        vec3 local_normal = normalize(vec3(-slope.x,slope.y,1.0));
        water.tangent_normal = local_normal * .5 + .5;
        water.color *= 1.0 + wave_detail * (.033*sin(broad_phase) + .020*fine_detail*sin(fine_phase));
    }
    return water;
}
