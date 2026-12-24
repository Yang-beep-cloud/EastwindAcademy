shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec4 tint: source_color = vec4(1.);
uniform int finish = 0;
uniform float lamps = 0.;
uniform float occupancy = .6;
varying vec3 point;
varying vec3 face;

void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float dice(vec2 uv) {
    vec3 p=fract(uv.xyx*vec3(.1031,.1030,.0973));
    p+=dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
vec3 ink(vec3 c) {
    return OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
// Fade a repeating pattern below two pixels. Camera distance is not a
// useful measure of detail in the orthographic overview.
float mortar(vec2 st,float w) {
    vec2 fw=max(fwidth(st),vec2(.0001));
    vec2 line=1.-smoothstep(vec2(w),vec2(w)+fw*.55,abs(fract(st+.5)-.5));
    line*=1.-smoothstep(vec2(.12),vec2(.52),fw);
    return max(line.x,line.y);
}
void fragment(){
    vec3 c=tint.rgb;
    vec2 wall=vec2(dot(point.xz,vec2(face.z,-face.x)),point.y);
    vec2 uv=abs(face.y)>.64 ? point.xz : wall;
    vec2 cell=floor(uv*8.);
    float scale=length(fwidth(point));
    float fine=1.-smoothstep(.05,.22,scale);
    float middle=1.-smoothstep(.25,.94,scale);
    float speck=dice(cell);
    float patch=dice(floor(cell*.25));
    if(finish==1){
        vec2 turf=floor(uv*2.);
        float moss=dice(floor(turf/9.));
        float meadow=dice(floor((turf+vec2(2.,3.))/4.));
        c*=.946+.085*moss+.05*meadow;
        c+=ink(vec3(.063,.031,.002))*smoothstep(.66,.91,meadow)*middle;
        // Two sizes of contiguous grass pixels, with an occasional two-blade tuft.
        c*=1.+(patch-.5)*.105*middle+(floor(speck*4.)-1.5)*.021*fine;
        vec2 mark=mod(cell,4.);
        float tufts=step(.78,patch)*step(mark.x+mark.y,1.);
        c+=vec3(.102,.064,.002)*tufts*fine;
        c*=1.-.075*step(.96,speck)*fine;
    } else if(finish==2){
        c*=1.+(patch-.5)*.057*middle;
        c+=(step(.92,speck)-step(speck,.12))*.044*fine;
        c+=.017*(dice(floor(uv*2.5))-.5)*middle;
    } else if(finish==3){
        vec2 stone=uv*vec2(1.,2.);
        stone.x+=mod(floor(stone.y),2.)*.5;
        c*=1.+(dice(floor(stone))-.5)*.084*middle;
        c*=1.-.14*mortar(stone,.017);
        c+=.034*step(.91,speck)*fine;
    } else if(finish==4){
        vec2 tile=uv*vec2(2.,4.);
        tile.x+=mod(floor(tile.y),2.)*.5;
        c=mix(c,ink(vec3(.808,.43,.322)),.24);
        c*=1.+(dice(floor(tile))-.5)*.185*fine;
        c=mix(c,ink(vec3(.96,.774,.597)),.37*mortar(tile,.046));
    } else if(finish==5){
        float pane=dice(floor(wall*vec2(.49,.31)));
        float glint=mod(cell.x-cell.y*.5,28.);
        float height=mod(cell.y,26.)/26.;
        vec3 glass=mix(ink(vec3(.135,.193,.294)),ink(vec3(.461,.697,.787)),.14+pane*.50+height*.30);
        c=mix(glass,c,.42);
        c+=vec3(.093,.128,.135)*step(glint,3.)*fine;
        c=mix(c,ink(vec3(.85,.756,.558)),.63*step(.968,pane));
        float room=dice(floor(wall/vec2(3.25,3.18))+floor(point.xz*.037));
        float lit=lamps*smoothstep(1.-occupancy-.065,1.-occupancy+.065,room);
        vec3 inside=mix(vec3(1.,.646,.296),vec3(1.,.884,.577),pane);
        EMISSION=c*mix(.23,.14,lamps)+ink(inside)*lit*.85;
        c*=1.-.56*lit;
    } else if(finish==6){
        vec2 ripple=floor(cell*vec2(.18,.5));
        float tick=floor(TIME*3.);
        float sun=dice(ripple+vec2(0.,floor((tick+mod(ripple.x,7.))/8.)));
        c=mix(ink(vec3(.152,.576,.718)),ink(vec3(.244,.766,.819)),.38+(patch-.5)*.3*middle);
        c+=.083*(sun-.5)*middle;
        c=mix(c,ink(vec3(.81,1.,.968)),.78*step(.93,sun)*step(mod(cell.y,2.),.1)*fine);
        EMISSION=c*mix(.14,.045,lamps)+vec3(.28,.34,.6)*step(.954,sun)*fine*lamps;
    } else if(finish==7){
        vec2 shingles=uv*vec2(3.,2.);
		// Keep the source roof hue. The official campus reference mixes red,
		// terracotta, blue and pale roofs across neighbouring buildings.
		c*=1.+(dice(floor(shingles))-.5)*.11*fine-.08*mortar(shingles,.035);
    } else if(finish==8){
        c=mix(c,ink(vec3(.956,.875,.76)),.056);
        c*=.94;
        c*=1.+(patch-.5)*.044*middle-.04*mortar(uv*vec2(.5,1.),.009);
        c*=1.-.105*(1.-smoothstep(.2,1.26,point.y));
    } else if(finish==9){
        c*=1.+(floor(speck*3.)-1.)*.026*fine;
    }
    ALBEDO=clamp(c,vec3(0.),vec3(1.));
    ROUGHNESS=1.;
}
