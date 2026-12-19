shader_type spatial;
render_mode cull_disabled;
#include "res://src/tactical/generation/fracture.gdshaderinc"
uniform bool mapped = false;
uniform sampler2D base0 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D base1 : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D data0 : repeat_enable, filter_linear_mipmap;
uniform sampler2D data1 : repeat_enable, filter_linear_mipmap;
uniform int mode;
uniform float wall_scale = 1.;
uniform bool regional = false;
uniform float wet = 0.;
uniform float snow = 0.;
uniform float damage = 0.;
varying vec3 p;
varying vec3 n;
varying vec3 local;
void vertex() {
    local = VERTEX;
    p = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    vec3 t = abs(n.y)>.75 ? vec3(1,0,0) : normalize(cross(vec3(0,1,0),n));
    TANGENT = normalize(inverse(mat3(MODEL_MATRIX)) * t);
    BINORMAL = normalize(cross(NORMAL,TANGENT));
}
void fragment() {
    float edge = breach>0. ? edge_distance(p) : 5.;
    if(edge<0.) discard;
    vec2 uv = abs(n.y)>.75 ? vec2(p.x,-p.z) : vec2(abs(n.x)>abs(n.z) ? -sign(n.x)*p.z : sign(n.z)*p.x,p.y);
    uv *= vec2(.35,-.35);
    float roof = mode==2 ? step(.4,n.y) : step(5.30,local.y);
    if(mode==4){ roof = step(.3,COLOR.a)*(1.-step(.7,COLOR.a)); }
    uv *= mix(wall_scale,1.,roof);
    vec3 tex = mix(texture(base0,uv).rgb,texture(base1,uv).rgb,roof);
    vec4 d = mix(texture(data0,uv),texture(data1,uv),roof);
    float mask = 1.;
    if (mode<=1) {
        mask = max(step(max(abs(local.x),abs(local.z)),4.04),roof);
        if (mode==1 && local.y<5.2 && max(abs(local.x),abs(local.z))>4.04) mask=0.;
    }
    if(mode==4){ mask = step(.3,COLOR.a); tex *= mix(vec3(1.),COLOR.rgb*1.65,.72); }
    if(regional && mode==4){
        // The shell already encodes finish swatches. Retain their hue
        // through the tile texture and darken soffits without tinting glass.
        float slate = smoothstep(-.06,.025,COLOR.b-COLOR.r);
        vec3 tile = mix(tex*(.42+COLOR.rgb*.58),vec3(dot(tex,vec3(.28,.54,.18)))*vec3(.33,.39,.45),slate);
        tex = mix(tex*(.69+.34*COLOR.rgb),tile,roof);
        tex *= mix(.71,1.,smoothstep(-.12,.36,n.y)+.5*(1.-roof));
    }
    float damp = mix(.59,1.,smoothstep(.0,1.14,local.y));
    ALBEDO = mix(COLOR.rgb,tex,mask*.83)*damp*mix(.18,1.,smoothstep(0.,.77,edge))*(1.-damage*(.27+.55*smoothstep(.1,.9,tex.r)));
    vec2 xy = (d.rg*2.-1.)*.7*mask;
    NORMAL_MAP = vec3(xy,sqrt(max(.001,1.-dot(xy,xy))))*.5+.5;
    ROUGHNESS = mix(.8,d.b,mask);
    METALLIC = regional ? 0. : mask*(1.-d.a);
    if(regional) {
        METALLIC = 0.;
        SPECULAR = .29;
        ROUGHNESS = clamp(ROUGHNESS,.52,.98);
        AO = mix(1.,.80+.20*d.a,mask);
        AO_LIGHT_AFFECT = .12;
        float dust = smoothstep(.44,.9,n.y)*snow*smoothstep(.18,.48,d.a+.1);
        ALBEDO = mix(ALBEDO*(1.-wet*.19),vec3(.68,.76,.82),dust*.89);
        float exposure = .4+.6*max(n.y,0.);
        ROUGHNESS = mix(ROUGHNESS,.36,wet*exposure);
        ROUGHNESS = mix(ROUGHNESS,.93,dust);
        if(COLOR.a>.17 && COLOR.a<.28){
            ROUGHNESS = .19;
            ALBEDO = vec3(.049,.095,.117)*(.74+.35*sin(floor(local.x)*4.+floor(local.y*.4)));
            vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
            float sky = smoothstep(-.24,.19,ray.y+.045*sin(ray.x*18.));
            // Keep a cold reflected horizon on panes even in fully shaded facades.
            EMISSION = mix(vec3(.012,.022,.027),vec3(.036,.061,.091),sky);
            if(OUTPUT_IS_SRGB) EMISSION = sqrt(EMISSION)*.84;
            ALBEDO *= .63+.53*sky;
            SPECULAR = .72;
        }
    }
}
