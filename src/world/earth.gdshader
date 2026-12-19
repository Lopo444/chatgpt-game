shader_type canvas_item;
render_mode unshaded;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform sampler2D relief : source_color, filter_linear, repeat_enable;
uniform vec2 center;
uniform vec2 viewport;
uniform float scale_px;
uniform float tint = 0.22;
varying vec2 atlas_uv;
void vertex() {
	vec2 degrees_xy = (VERTEX-viewport*0.5)/scale_px + center;
	atlas_uv = vec2(degrees_xy.x/360.0+0.5,degrees_xy.y/180.0+0.5);
}
uniform int selected = 0;

int country(vec2 value) {
	ivec2 bytes = ivec2(round(value * 255.0));
	return bytes.x + 256 * bytes.y;
}

void fragment() {
	int id = country(texture(TEXTURE, UV).rg);
	vec3 fill = texelFetch(palette, ivec2(id, 0), 0).rgb;
	vec3 terrain = texture(relief,clamp(atlas_uv,vec2(-50.,0.0001),vec2(50.,0.9999))).rgb;
	fill = id>0 ? mix(terrain,fill,tint) : mix(fill,terrain,0.42);
	if (id > 0) {
		bool edge = country(texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x,0.0)).rg) != id ||
			country(texture(TEXTURE, UV + vec2(0.0,TEXTURE_PIXEL_SIZE.y)).rg) != id;
		if (edge && tint>0.02) fill = mix(texelFetch(palette, ivec2(id, 1), 0).rgb,vec3(0.95,0.95,0.83),0.64);
		if (id == selected) fill = mix(fill, vec3(1.0,0.79,0.33), edge ? 1.0 : mix(0.55,0.12,smoothstep(10.0,22.0,scale_px)));
	}
	COLOR = vec4(fill,1.0);
}
