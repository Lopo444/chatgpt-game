shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Only the close crop mesh uses the photographs. The far mesh keeps its cheap
// opaque material. UV.x identifies photographed surfaces; UV.y drives wind.
uniform sampler2D photo : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform int variety = 0;
uniform vec2 wind_dir = vec2(1.,0.);
uniform float breeze;
uniform float snow;
uniform float wet;
varying float variation;

void vertex() {
    vec2 origin = MODEL_MATRIX[3].xz;
    float phase = dot(origin,vec2(.32,.47));
    float gust = sin(TIME*1.55-phase)+.34*sin(TIME*2.63-phase*.71+VERTEX.x*1.7);
    vec2 bend = wind_dir*gust*breeze*.035*UV.y*UV.y;
    VERTEX += transpose(MODEL_NORMAL_MATRIX)*vec3(bend.x,0.,bend.y);
    variation = .92+.16*fract(sin(dot(origin,vec2(12.989,78.233)))*43758.54);
}

void fragment() {
    vec3 leaf = COLOR.rgb*.80;
    if (!OUTPUT_IS_SRGB) {
        leaf = pow(leaf,vec3(2.2));
    }
    float opacity = 1.;
    if (variety == 0 && UV.x > .5) {
        vec3 observed = texture(photo,UV2).rgb;
        float sky = smoothstep(.015,.086,observed.b-max(observed.r,observed.g));
        opacity = 1.-sky;
        float grain = dot(observed,vec3(.26,.62,.12));
        leaf *= .55+.69*smoothstep(.105,.74,grain);
    } else if (variety == 1 && UV2.y >= 0.) {
        vec2 leaf_uv = vec2(.52+.33*UV2.x,.13+.72*UV2.y);
        vec3 observed = texture(photo,leaf_uv).rgb;
        float vein = 1.-smoothstep(.025,.095,abs(UV2.x));
        float lucency = mix(.87,1.15,observed.g);
        leaf = mix(leaf*lucency,observed*vec3(.39,.56,.46),.31);
        leaf *= 1.+.13*vein;
    } else if (variety == 2 && UV.x > 1.5) {
        vec3 observed = texture(photo,UV2).rgb;
        if (UV.x < 2.5) {
            float seed = dot(observed,vec3(.24,.64,.12));
            leaf = mix(leaf,vec3(.38,.25,.094)*(.29+seed*.63),.82);
        } else {
            leaf = mix(leaf,observed*vec3(.81,.66,.46),.48);
        }
    } else if (variety==2 && UV2.y>=0.) {
        float side = abs(UV2.x);
        float rib = 1.-smoothstep(.019,.105,side);
        float vein = abs(fract(UV2.y*9.5-side*.83)-.5);
        leaf *= .88+.23*rib+.11*(1.-smoothstep(.036,.13,vein));
    }
    ALBEDO = mix(leaf*variation,vec3(.70,.73,.71),snow*.18)*(1.-wet*.17);
    ROUGHNESS = .84-wet*.13;
    NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL)+VIEW_MATRIX[1].xyz*1.22);
    ALPHA = opacity;
    ALPHA_SCISSOR_THRESHOLD = .43;
}
