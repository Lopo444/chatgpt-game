shader_type spatial;
render_mode cull_disabled;
#include "res://src/tactical/generation/fracture.gdshaderinc"

uniform sampler2D wood_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_data : repeat_enable, filter_linear_mipmap;
uniform sampler2D iron_data : repeat_enable, filter_linear_mipmap;
uniform sampler2D brick_data : repeat_enable, filter_linear_mipmap;
uniform bool use_normals = true;
uniform float finish_variant = .46;
uniform float wet = 0.;
uniform float snow = 0.;
uniform float damage = 0.;

varying vec3 world_position;
varying vec3 local_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	local_position = VERTEX;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float edge = breach > 0. ? edge_distance(world_position) : 5.;
	if (edge < 0.) { discard; }

	float flag = COLOR.a;
	bool timber = flag > .70;
	bool metal = flag > .40 && flag <= .70;
	bool masonry = flag > .21 && flag <= .40;
	vec3 color = COLOR.rgb;
	vec4 data = vec4(.5,.5,.84,1.);
	float close_detail = 1.-smoothstep(12.,49.,length(VERTEX));
	bool detail = use_normals && close_detail>.01;
	if (timber) {
		color = texture(wood_color,UV).rgb;
		if (detail) { data = texture(wood_data,UV); }
		float damp = smoothstep(.50,1.85,local_position.y);
		float aged = dot(color,vec3(.27,.57,.16));
		color = mix(color,aged*vec3(1.005,1.02,1.05),finish_variant);
		color *= (.78+.32*damp)*(.68+.42*COLOR.rgb);
	} else if (metal) {
		color = texture(iron_color,UV).rgb;
		if (detail) { data = texture(iron_data,UV); }
		float rusty = smoothstep(.02,.26,color.r-color.b);
		float luma = dot(color,vec3(.25,.58,.17));
		vec3 zinc = vec3(.35,.39,.40);
		if (!OUTPUT_IS_SRGB) { zinc *= zinc; }
		color = mix(luma*vec3(.92,1.07,1.16)+zinc*.27,color,.20+.48*rusty);
		color *= .69+.39*COLOR.rgb;
		METALLIC = (1.-rusty)*.23;
	} else if (masonry) {
		color = texture(brick_color,UV).rgb;
		float mortar = dot(color,vec3(.26,.57,.17));
		vec3 midtone = OUTPUT_IS_SRGB ? vec3(.39,.355,.31) : vec3(.121,.103,.081);
		color = mix(mix(color,vec3(mortar),.16),midtone,.14) * (.77+.20*COLOR.rgb);
		if (detail) { data = texture(brick_data,UV); }
	}

	vec2 xy = (data.rg*2.-1.) * (metal ? .32 : .44)*close_detail;
	NORMAL_MAP = vec3(xy,sqrt(max(.01,1.-dot(xy,xy))))*.5+.5;
	float coverage = metal ? snow*smoothstep(.54,.92,world_normal.y)*(.77+.21*data.a) : 0.;
	vec3 snowy = vec3(.73,.79,.83);
	if (!OUTPUT_IS_SRGB) { snowy *= snowy; }
	color = mix(color*(1.-wet*(metal ? .16 : .22)),snowy,coverage);
	ALBEDO = color * mix(.24,1.,smoothstep(0.,.69,edge))*(1.-.51*damage);
	AO = .81+.19*data.a;
	AO_LIGHT_AFFECT = .12;
	SPECULAR = metal ? .35 : .25;
	ROUGHNESS = mix(mix(clamp(data.b,.59,.98),.46,wet*(metal ? .66 : .39)),.90,coverage);
}
