shader_type spatial;
render_mode cull_disabled;
#include "res://src/tactical/generation/fracture.gdshaderinc"
uniform sampler2D paint : source_color, hint_default_white, repeat_enable;
uniform vec4 tint : source_color = vec4(1.);
uniform float damage;
varying vec3 world;
void vertex(){ world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz; }
void fragment(){
    float edge = edge_distance(world);
    if(edge < 0.) discard;
    vec4 c = texture(paint,UV)*tint;
    if(c.a < .28) discard;
    ALBEDO = c.rgb * (1.-.36*damage)*mix(.14,1.,smoothstep(0.,.78,edge));
    ROUGHNESS = .91;
}
