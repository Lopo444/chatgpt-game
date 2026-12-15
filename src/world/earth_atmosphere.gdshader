shader_type spatial;
render_mode blend_add, cull_front, unshaded, depth_draw_never;
uniform vec4 atmosphere_color : source_color = vec4(0.12, 0.45, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.58;
void fragment() {
    float rim = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.3);
    ALBEDO = atmosphere_color.rgb;
    ALPHA = clamp(rim * intensity, 0.0, 0.65);
}
