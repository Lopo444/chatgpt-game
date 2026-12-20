shader_type spatial;
render_mode cull_disabled, depth_draw_never;

#include "res://src/tactical/generation/field_water.gdshaderinc"

uniform vec2 size_metres = vec2(100.,12.);
uniform float wetness = 0.;
uniform bool ripples_enabled = true;
uniform bool directional_current = false;
varying vec2 field_water_metres;

void vertex() {
    // Local X follows the strip. Rotating the mesh also rotates its waves.
    field_water_metres = VERTEX.xz;
    TANGENT = vec3(1.,0.,0.);
    BINORMAL = vec3(0.,0.,-1.);
}

void fragment() {
    float footprint = length(fwidth(field_water_metres));
    float bank_distance = size_metres.y * .5 - abs(field_water_metres.y);
    float end_distance = size_metres.x * .5 - abs(field_water_metres.x);
    float shallow = 1. - smoothstep(.15,min(1.6,size_metres.y * .32),bank_distance);
    vec4 flow = vec4(0.);
    if (directional_current && footprint < .28) {
        float phase = field_water_metres.x*.42;
        flow = vec4(1.,0.,cos(phase),sin(phase));
    }
    FieldWaterLook water = field_water_look(field_water_metres,vec2(1.,0.),TIME,footprint,
        shallow,wetness,ripples_enabled,flow,abs(dot(normalize(NORMAL),VIEW)));
    ALBEDO = OUTPUT_IS_SRGB ? water.color : water.color * water.color;
    NORMAL_MAP = water.tangent_normal;
    ROUGHNESS = water.roughness;
    SPECULAR = water.specular;
    METALLIC = 0.;
    // Hide the plane's hard border without moving its physical registration.
    float feather = clamp(footprint,.22,.58);
    float coverage = smoothstep(0.,feather,bank_distance)*smoothstep(0.,feather*2.,end_distance);
    ALPHA = coverage * mix(.84,.64,shallow);
}
