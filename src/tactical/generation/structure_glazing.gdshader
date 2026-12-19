shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0., 1.);
	// Clear face-on; reserve the cool sky sheen for the grazing view.
	float oblique = 1. - smoothstep(.342, .574, facing);
	vec3 reflected = normalize(mat3(INV_VIEW_MATRIX) * reflect(-normalize(VIEW), normalize(NORMAL)));
	float sky = smoothstep(-.45, .65, reflected.y);
	vec3 tint = mix(vec3(.33, .37, .39), mix(vec3(.44, .49, .53), vec3(.62, .68, .72), sky), oblique * .82);
	ALBEDO = OUTPUT_IS_SRGB ? tint : tint * tint;
	ALPHA = min(.41, .12 + .29 * oblique);
}
