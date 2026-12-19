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
uniform bool modern_cottage = false;
uniform bool cottage_uv = false;
uniform bool trim_atlas_enabled = false;
uniform bool estate_tall_casement = false;
uniform sampler2D trim_atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D chimney_brick : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool cottage_normals = true;
uniform bool slate_roof = false;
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
    if (!cottage_uv) {
        vec3 t = abs(n.y)>.75 ? vec3(1,0,0) : normalize(cross(vec3(0,1,0),n));
        TANGENT = normalize(inverse(mat3(MODEL_MATRIX)) * t);
        BINORMAL = normalize(cross(NORMAL,TANGENT));
    }
}
void fragment() {
    float edge = breach>0. ? edge_distance(p) : 5.;
    if(edge<0.) discard;
    bool estate_frame = estate_tall_casement && abs(COLOR.a-.163)<.004;
    bool estate_pane = estate_tall_casement && abs(COLOR.a-.225)<.005;
    bool authored_trim = trim_atlas_enabled && (abs(COLOR.a - .15) < .006 || estate_frame);
    float shutter_seam = COLOR.g < .39 ? mix(.80,1.,smoothstep(.004,.018,abs(UV.x-.6245)/.225)) : 1.;
    if (modern_cottage) {
        bool roof = COLOR.a>.30 && COLOR.a<.70;
        bool glass = COLOR.a>.17 && COLOR.a<.28;
        bool wall = COLOR.a>=.70;
        vec3 color = COLOR.rgb;
        vec4 material_data = vec4(.5,.5,.78,1.);
        if (roof || wall) {
            vec2 uv = roof ? vec2(p.x,-p.z)*.36 :
                vec2(abs(n.x)>abs(n.z) ? -sign(n.x)*p.z : sign(n.z)*p.x,-p.y)*(.34*wall_scale);
            if (cottage_uv) {
                // The roof UV follows the pitch and rotates with the house.
                uv = UV;
            }
            if (roof) {
                color = texture(base1,uv).rgb;
                if (cottage_normals) { material_data = texture(data1,uv); }
                float luma = dot(color,vec3(.28,.56,.16));
                color = slate_roof ? luma*vec3(.72,.80,.84) : mix(luma*vec3(1.10,.91,.79),color,.52);
                color *= .93 + .14 * COLOR.g;
                if (slate_roof) {
                    vec3 slate_mid = vec3(.24,.27,.29);
                    if (!OUTPUT_IS_SRGB) { slate_mid *= slate_mid; }
                    color = mix(color,slate_mid,.26);
                }
            } else {
                color = texture(base0,uv).rgb;
                if (cottage_normals) { material_data = texture(data0,uv); }
                // Build up a small, irregular dirt band on exposed plinths.
                float runoff = sin(dot(p.xz,vec2(1.83,2.61))) * .16 + .11*sin(p.x*3.4+p.z*.59);
                float dirt = 1.-smoothstep(.12,.89,local.y+runoff);
                float luma = dot(color,vec3(.25,.57,.18));
                vec3 wall_mid = OUTPUT_IS_SRGB ? vec3(.40,.365,.32) : vec3(.16,.133,.102);
                color = mix(mix(luma*vec3(1.035,1.,.942),color,.76),wall_mid,.14);
                color *= (.70+.30*COLOR.rgb)*(1.-dirt*.20);
            }
            vec2 slope = (material_data.rg*2.-1.) * (roof ? .56 : .37);
            NORMAL_MAP = vec3(slope,sqrt(max(.01,1.-dot(slope,slope))))*.5+.5;
            AO = .86 + .14*material_data.a;
            AO_LIGHT_AFFECT = .10;
        }
        if (cottage_uv && COLOR.a>=.28 && COLOR.a<.30) {
            vec2 brick_uv = vec2(abs(n.x)>abs(n.z) ? p.z : p.x,-p.y)*.53;
            color = texture(chimney_brick,brick_uv).rgb * (.76+.28*COLOR.r);
        } else if (cottage_uv && COLOR.a<=.17) {
            // Small weather streaks on the new painted wood and stone trim.
            float wash = sin(local.x*8.1+local.z*6.7+local.y*3.1);
            float age = sin(local.x*3.5-local.z*4.6+local.y*1.8+wash);
            color *= .98+.034*wash+.045*age;
        }
        if (authored_trim) {
            float splash = 1.0 - smoothstep(.21,.88,local.y);
            vec3 finish = texture(trim_atlas,UV).rgb;
            if (estate_frame) {
                // Keep the shared timber grain, but not its saturated old green paint.
                float grain = dot(finish,vec3(.2126,.7152,.0722));
                vec3 warm_gray = OUTPUT_IS_SRGB ? vec3(1.035,1.0,.948) : vec3(1.071,1.0,.899);
                finish = mix(vec3(grain)*warm_gray,finish,.08) * (OUTPUT_IS_SRGB ? 1.17 : 1.30);
            }
            color = finish * (estate_frame ? 1. : shutter_seam) * mix(.85,1.12,COLOR.r) * (1.0 - .12*splash);
            material_data.b = .86;
        }
        ROUGHNESS = clamp(material_data.b,.55,.98);
        SPECULAR = .24;
        float snow_cover = roof ? snow*smoothstep(.54,.91,n.y)*(.78+.20*material_data.a) : 0.;
        color = mix(color*(1.-wet*(roof ? .15 : .11)),vec3(.69,.75,.79),snow_cover);
        ROUGHNESS = mix(ROUGHNESS,.48,wet*(roof ? .64 : .33));
        ROUGHNESS = mix(ROUGHNESS,.89,snow_cover);
        if (glass) {
            vec3 reflection = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
            float skyline = smoothstep(-.34,.35,reflection.y);
            float pane = fract(sin(dot(floor((local.xz+vec2(.17,1.11))*1.11),vec2(13.7,61.7)))*4739.12);
            vec3 interior = mix(vec3(.037,.043,.038),vec3(.109,.109,.086),pane*.8);
            color = mix(interior,vec3(.21,.27,.30),skyline*.43);
            vec3 glow = mix(vec3(.022,.026,.026),vec3(.058,.086,.102),skyline);
            if (estate_pane) {
                // The new panes remain opaque; a muted horizon and slight depth gradient suggest glass.
                float top = smoothstep(.84,2.83,local.y);
                vec3 dim = mix(vec3(.058,.067,.072),vec3(.092,.112,.123),.55*top+.45*pane);
                float cosine = clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
                float fresnel = pow(1.-cosine,2.4);
                float sheen = min(.035,mix(.018,.035,skyline)*fresnel);
                color = mix(dim,vec3(.168,.200,.218),skyline*.48) + vec3(.83,.94,1.)*sheen;
                glow = vec3(0.);
                ROUGHNESS = mix(.38,.30,skyline);
                SPECULAR = mix(.48,.55,fresnel);
            } else {
                ROUGHNESS = mix(.43,.28,skyline);
                SPECULAR = .59;
            }
            EMISSION = OUTPUT_IS_SRGB ? glow : glow*glow*1.7;
        }
        ALBEDO = color*mix(.26,1.,smoothstep(0.,.64,edge))*(1.-.47*damage);
    } else {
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
    if (authored_trim) {
        float splash = 1.0 - smoothstep(.21,.88,local.y);
        ALBEDO = texture(trim_atlas,UV).rgb * shutter_seam * mix(.85,1.12,COLOR.r) * (1.-.12*splash) *
            (1.-.19*wet) * (1.-.47*damage) * mix(.18,1.,smoothstep(0.,.77,edge));
    }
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
}
