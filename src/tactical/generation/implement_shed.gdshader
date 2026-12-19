shader_type spatial;
render_mode cull_disabled;
#include "res://src/tactical/generation/fracture.gdshaderinc"

uniform sampler2D shed_atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float wet = 0.;
uniform float snow = 0.;
uniform float damage = 0.;
varying vec3 position_world;
varying float height_local;
varying vec3 normal_world;

void vertex() {
    position_world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    height_local = VERTEX.y;
    normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
    float edge = breach > 0. ? edge_distance(position_world) : 5.;
    if (edge < 0.) { discard; }
    bool metal = UV.x > .5 && UV.y > .5;
    bool timber = UV.x < .5 && UV.y > .5;
    vec3 atlas_color = texture(shed_atlas,UV).rgb;
    vec3 paint = atlas_color * COLOR.rgb;
    if (metal) {
        float luma = dot(paint,vec3(.26,.57,.17));
        paint = mix(paint,luma*vec3(.96,1.05,1.11),.45);
        METALLIC = .16;
    }
    if (timber) {
        // Lift only the wood lane: the live shaded frontage crushed to
        // near-black, while roof, iron hardware and masonry already read.
        vec3 silvered_wood = vec3(.48,.43,.37);
        if (!OUTPUT_IS_SRGB) { silvered_wood *= silvered_wood; }
        vec3 timber_tint = mix(COLOR.rgb,vec3(1.),.36);
        paint = mix(atlas_color*timber_tint,silvered_wood,.30)
            * mix(.90,1.,smoothstep(.5,2.3,height_local));
    }
    float cover = metal ? snow*smoothstep(.52,.94,normal_world.y)*.88 : 0.;
    vec3 snowy = vec3(.76,.80,.83);
    if (!OUTPUT_IS_SRGB) { snowy *= snowy; }
    ALBEDO = mix(paint*(1.-wet*.18),snowy,cover) * (1.-damage*.5)
        * mix(.23,1.,smoothstep(0.,.69,edge));
    ROUGHNESS = mix(.89,.58,wet);
    SPECULAR = metal ? .32 : .23;
}
