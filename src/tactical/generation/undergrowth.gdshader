shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic;
uniform float breeze;
uniform float snow;
uniform float wet;
uniform float dry;
uniform bool branch;
varying float tint;
varying float top;
void vertex(){
    vec3 p = MODEL_MATRIX[3].xyz;
    float phase = dot(p.xz, vec2(.51,.36));
    float wind = sin(TIME*1.53+phase)+.35*sin(TIME*3.1+phase*.4+VERTEX.z);
    VERTEX.xz += vec2(.088,.046)*min(1.,max(0.,VERTEX.y))*wind*breeze;
    tint=.84+.15*cos(phase*11.);
    top = abs((MODEL_NORMAL_MATRIX*NORMAL).y);
}
void fragment(){
    vec4 tex = texture(leaves,UV);
    ALPHA=tex.a;
    ALPHA_SCISSOR_THRESHOLD=.39;
    vec3 leaf=tex.rgb*tint*vec3(1.17,1.18,.97);
    if(!branch){
        leaf=mix(leaf,vec3(.44,.265,.107)*(.4+tex.g),dry*.72);
        leaf=mix(leaf,vec3(.74,.8,.84),snow*smoothstep(.13,.86,top)*.85);
    }
    ALBEDO=leaf*(1.-.28*wet);
    NORMAL=normalize((FRONT_FACING ? NORMAL : -NORMAL)+1.08*VIEW_MATRIX[1].xyz);
    EMISSION=ALBEDO*.11;
    ROUGHNESS=.87-.29*wet;
    SPECULAR=.26;
    BACKLIGHT=ALBEDO*.35;
}
