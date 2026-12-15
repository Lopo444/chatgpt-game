shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D political_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D country_id_texture : filter_nearest, repeat_enable;
uniform vec3 selected_id = vec3(0.0, 0.0, 0.0);
uniform bool selection_active = false;
uniform int map_mode = 0; // 0 political, 1 terrain-inspired, 2 dark strategic
uniform bool show_grid = false;
uniform vec4 selection_color : source_color = vec4(1.0, 0.83, 0.20, 1.0);
uniform float brightness : hint_range(0.5, 2.0) = 1.0;

void fragment() {
    vec3 base = texture(political_texture, UV).rgb;
    vec3 id_color = texture(country_id_texture, UV).rgb;
    bool ocean = length(id_color) < 0.004;
    if (map_mode == 1) {
        // Stylized relief palette, not actual satellite/elevation data.
        if (ocean) {
            base = vec3(0.025, 0.19, 0.31);
        } else {
            float latitude = abs(UV.y - 0.5) * 2.0;
            float noise = sin(UV.x * 245.0) * sin(UV.y * 137.0) * 0.055;
            base = mix(vec3(0.25, 0.37, 0.20), vec3(0.73, 0.67, 0.48), clamp(latitude * 0.55 + noise, 0.0, 1.0));
            if (latitude > 0.80) { base = mix(base, vec3(0.86, 0.89, 0.89), smoothstep(0.80, 0.99, latitude)); }
        }
    } else if (map_mode == 2) {
        base = mix(base, vec3(0.035, 0.085, 0.12), 0.63);
    }
    if (selection_active && !ocean && distance(id_color, selected_id) < 0.007) {
        base = mix(base, selection_color.rgb, 0.68);
    }
    if (show_grid) {
        vec2 grid = abs(fract(UV * vec2(12.0, 6.0)) - 0.5);
        float line = (1.0 - smoothstep(0.487, 0.499, max(grid.x, grid.y))) * 0.10;
        base += vec3(line);
    }
    ALBEDO = clamp(base * brightness, vec3(0.0), vec3(1.0));
    ROUGHNESS = ocean ? 0.35 : 0.90;
    METALLIC = 0.0;
}
