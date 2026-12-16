shader_type canvas_item;
render_mode unshaded;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform int selected = 0;

int country(vec2 value) {
	ivec2 bytes = ivec2(round(value * 255.0));
	return bytes.x + 256 * bytes.y;
}

void fragment() {
	int id = country(texture(TEXTURE, UV).rg);
	vec3 fill = texelFetch(palette, ivec2(id, 0), 0).rgb;
	if (id > 0) {
		bool edge = country(texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x,0.0)).rg) != id ||
			country(texture(TEXTURE, UV + vec2(0.0,TEXTURE_PIXEL_SIZE.y)).rg) != id;
		if (edge) fill = texelFetch(palette, ivec2(id, 1), 0).rgb;
		if (id == selected) fill = mix(fill, vec3(1.0,0.79,0.33), edge ? 1.0 : 0.55);
	}
	COLOR = vec4(fill,1.0);
}
