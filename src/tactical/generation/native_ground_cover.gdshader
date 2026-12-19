shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec2 wind_dir = vec2(1.,0.);
uniform float breeze = .0;
uniform float snow = .0;
uniform float wet = .0;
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
    if (!OUTPUT_IS_SRGB) {
        leaves = pow(leaves,vec3(2.2));
    }
    ALBEDO = mix(leaves,vec3(.70,.73,.71),snow*.23)*(1.-wet*.18);
    ROUGHNESS = .94-wet*.13;
    NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL)+VIEW_MATRIX[1].xyz*1.45);
}
