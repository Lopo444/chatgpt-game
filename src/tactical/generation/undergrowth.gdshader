shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
uniform float breeze;
uniform vec2 wind_dir;
uniform bool tree;
uniform bool flutter;
uniform float snow;
uniform float wet;
uniform float dry;
uniform bool branch;
varying float tint;
varying float top;
varying float warmth;
void vertex(){
    vec3 p = MODEL_MATRIX[3].xyz;
    float phase = dot(p.xz,wind_dir)*.22;
    float flex = smoothstep(0.,tree ? 8. : .82,VERTEX.y);
    float gust = sin(TIME*1.43-phase)+.38*sin(TIME*2.36-phase*.61);
    float ripple = 0.;
    if(flutter && !branch){
        ripple = .019*sin(TIME*6.4-phase*3.+VERTEX.x*4.+VERTEX.y*2.8);
    }
    vec2 drift = wind_dir*(tree ? .235 : .109)*gust+vec2(wind_dir.y,-wind_dir.x)*ripple;
    // Convert the shared world-space wind into each rotated instance's basis.
    VERTEX += transpose(MODEL_NORMAL_MATRIX)*vec3(drift.x,0.,drift.y)*flex*breeze;
    warmth = .5+.5*cos(dot(p.xz,vec2(2.17,3.45)));
    tint=.91+.11*cos(phase*11.);
    top = abs((MODEL_NORMAL_MATRIX*NORMAL).y);
}
void fragment(){
    vec4 tex = texture(leaves,UV);
    ALPHA=tex.a;
    ALPHA_SCISSOR_THRESHOLD=mix(.43,.31,smoothstep(22.,112.,length(VERTEX)));
    vec3 leaf=tex.rgb*tint*vec3(1.17,1.18,.97);
    if(!branch){
        leaf*=mix(vec3(.88,1.,.9),vec3(1.15,.99,.79),warmth);
        leaf=mix(leaf,vec3(.44,.265,.107)*(.4+tex.g),dry*.72);
        leaf=mix(leaf,vec3(.74,.8,.84),snow*smoothstep(.13,.86,top)*.85);
    }
    ALBEDO=leaf*(1.-.28*wet);
    NORMAL=normalize((FRONT_FACING ? NORMAL : -NORMAL)+1.08*VIEW_MATRIX[1].xyz);
    EMISSION=ALBEDO*.034;
    ROUGHNESS=.87-.29*wet;
    SPECULAR=.26;
    BACKLIGHT=ALBEDO*(branch ? .04 : .48)*(1.-.68*snow);
}
