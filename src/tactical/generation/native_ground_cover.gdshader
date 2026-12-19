shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec2 wind_dir = vec2(1.,0.);
uniform float breeze = .0;
uniform float snow = .0;
uniform float wet = .0;
uniform bool fine_leaves = false;
varying float variation;

void vertex() {
    vec2 origin = MODEL_MATRIX[3].xz;
    float phase = dot(origin,vec2(.32,.47));
    float gust = sin(TIME*1.55-phase)+.34*sin(TIME*2.63-phase*.71+VERTEX.x*1.7);
    vec2 bend = wind_dir*gust*breeze*.035*UV.y*UV.y;
    VERTEX += transpose(MODEL_NORMAL_MATRIX)*vec3(bend.x,0.,bend.y);
    variation = .90+.19*fract(sin(dot(origin,vec2(12.989,78.233)))*43758.54);
}

void fragment() {
    vec3 leaves = COLOR.rgb*variation*.80;
    if (fine_leaves && UV2.y >= 0.) {
        float side = abs(UV2.x);
        float midrib = 1.-smoothstep(.019,.10,side);
        float branch = abs(fract(UV2.y*10.5-side*.82)-.5);
        float vein = (1.-smoothstep(.035,.09+fwidth(UV2.y)*9.,branch))*(1.-side*.48);
        float wear = smoothstep(.82,.99,side)*(.48+.52*sin(UV2.y*38.));
        leaves = leaves*(.91+.13*midrib+.14*vein)+vec3(.052,.035,.008)*wear;
    }
    if (!OUTPUT_IS_SRGB) {
        leaves = pow(leaves,vec3(2.2));
    }
    ALBEDO = mix(leaves,vec3(.70,.73,.71),snow*.23)*(1.-wet*.18);
    ROUGHNESS = .94-wet*.13;
    NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL)+VIEW_MATRIX[1].xyz*1.45);
}
