shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun_direction;
uniform vec4 sun_tint : source_color = vec4(1.0);
uniform float strength = 0.0;
uniform float aspect = 1.7778;
varying flat vec2 sun_uv;

void vertex() {
    vec4 sun_clip = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * sun_direction, 0.0);
    vec2 center = sun_clip.xy / max(sun_clip.w, 0.001);
    sun_uv = center * 0.5 + 0.5;
    // Rasterize only the halo footprint, not a fullscreen post pass.
    POSITION = vec4(center + VERTEX.xy * vec2(1.04 / max(aspect, 0.5), 1.04), 1.0, 1.0);
}

void fragment() {
    vec2 offset = SCREEN_UV - sun_uv;
    float radius = length(offset * vec2(max(aspect, 0.5), 1.0));
    if (radius >= 0.52) {
        discard;
    }
    // Godot 4.4 uses reverse Z on both renderers. Only sky gaps pass light.
    // Gather near the sun, so silhouettes stretch into rays instead of a flat halo.
    float light = 0.0;
    float distance_step = 0.028 / max(0.10, radius);
    vec2 across = vec2(-offset.y / max(aspect, 0.5), offset.x * max(aspect, 0.5)) / max(0.05, radius);
    for (int i = 0; i < 6; i++) {
        vec2 p = sun_uv + offset * (0.035 + (float(i) + 0.5) * distance_step);
        p += across * (float(i % 3) - 1.0) * 0.0016;
        if (all(greaterThan(p, vec2(0.0))) && all(lessThan(p, vec2(1.0)))) {
            light += 1.0 - step(0.000001, texture(opaque_depth, p).r);
        }
    }
    float fade = 1.0 - smoothstep(0.015, 0.52, radius);
    ALBEDO = sun_tint.rgb;
    ALPHA = strength * (light / 6.0) * fade * fade;
}
