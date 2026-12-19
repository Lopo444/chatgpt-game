shader_type spatial;
render_mode cull_disabled;
uniform vec4 roads[32];
uniform float widths[32];
uniform int count;
uniform float extent;
uniform bool mapped = false;
uniform sampler2D base0 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D base1 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D data0 : repeat_enable, filter_linear_mipmap;
uniform sampler2D data1 : repeat_enable, filter_linear_mipmap;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
    TANGENT=vec3(1.,0.,0.);
    BINORMAL=vec3(0.,0.,-1.);
}

void fragment() {
    if (COLOR.r>.24 && COLOR.g<.98) discard;
	float edge = -1000.0;
	float stripe = 0.0;
	float rubber = 0.0;
	float shoulder = 0.0;
	for (int i=0; i<count; i++) {
		vec2 p = ground - roads[i].xy;
		vec2 axis = roads[i].zw;
		float along = dot(p,axis);
		float across = abs(dot(p,vec2(-axis.y,axis.x)));
		float d = min(widths[i]-across,extent-abs(along));
		if (d>edge) rubber = 1.0-smoothstep(0.05,0.39,abs(across-widths[i]*0.5));
		edge = max(edge,d);
		if (d>0.0 && across<0.10 && fract(along/5.0)<0.5) stripe=0.22;
	}
	float grit = fract(sin(dot(floor(ground*12.),vec2(12.9898,78.233))) * 43758.5453);
	shoulder = 0.22*grit;
	if (edge < -shoulder) discard;
	ALBEDO = mix(vec3(0.62,0.58,0.45),vec3(0.22,0.23,0.23)-rubber*0.042,smoothstep(0.0,0.65,edge+shoulder))+stripe*(.76+.24*grit) + (grit-.5)*.026;
	ROUGHNESS = 0.92;
    if (mapped) {
    vec2 uv = ground*.25;
    float verge = 1.-smoothstep(-.05,.56,edge+shoulder);
    vec3 c = mix(texture(base0,uv).rgb,texture(base1,uv*1.49).rgb,verge);
    vec4 d = mix(texture(data0,uv),texture(data1,uv*1.49),verge);
    ALBEDO = c*(.82-.19*rubber)+stripe*(.62+.35*grit);
    vec2 xy = (d.rg*2.-1.)*.76;
    NORMAL_MAP = vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5;
    ROUGHNESS = clamp(d.b,.22,1.);
    METALLIC = 1.-d.a;
    }
}
