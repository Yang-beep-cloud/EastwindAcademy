shader_type sky;
uniform float daylight = 1.;
uniform float twilight = 0.;
uniform vec3 sun_dir = vec3(0.,1.,0.);
uniform vec3 moon_dir = vec3(0.,1.,0.);


float hash21(vec2 uv) {
    vec3 p=fract(vec3(uv.xyx)*vec3(.1031,.1030,.0973));
    p+=dot(p,p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}
float cloud_noise(vec2 p) {
    vec2 cell=floor(p);
    vec2 f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash21(cell),hash21(cell+vec2(1,0)),f.x),
               mix(hash21(cell+vec2(0,1)),hash21(cell+1.),f.x),f.y);
}
// Rectangular cloud banks and a banded summer sky. No panorama or sprites.
void sky() {
    float h=max(0.,EYEDIR.y);
    float band=floor(h*29.)/29.;
    vec3 blue=mix(vec3(1.,.936,.801),vec3(.616,.86,.971),smoothstep(0.,.165,band));
    blue=mix(blue,vec3(.21,.58,.907),smoothstep(.04,.61,band));
    vec2 uv=EYEDIR.xz*vec2(1.65,1.34)/(h+.215);
    vec2 snapped=floor(uv*14.)/14.;
    float coverage=cloud_noise(snapped)*.8+cloud_noise(snapped*2.9+41.)*.2;
    vec3 cloud=mix(vec3(.835,.911,.99),vec3(1.,.993,.92),step(.696,coverage));
    float az=atan(EYEDIR.z,EYEDIR.x)/6.2831853+.5;
    float night=1.-daylight;
    vec3 indigo=mix(vec3(.21,.235,.405),vec3(.036,.064,.175),smoothstep(0.,.53,band));
    vec3 sunset=mix(vec3(1.,.665,.369),vec3(.79,.397,.498),smoothstep(.03,.30,band));
    sunset=mix(sunset,vec3(.225,.212,.475),smoothstep(.22,.74,band));
    vec3 sky=mix(mix(indigo,blue,daylight),sunset,twilight*.92);
    vec2 star_pixel=floor(vec2(az*1728.,asin(clamp(EYEDIR.y,-1.,1.))*275.));
    float seed=hash21(star_pixel);
    sky+=vec3(.83,.906,1.)*smoothstep(.996,1.,seed)*night*night*smoothstep(.08,.28,h);
    vec3 ray=normalize(floor(EYEDIR*235.+.5)/235.);
    float solar=distance(ray,sun_dir);
    sky+=vec3(.23,.116,.025)*(1.-smoothstep(.02,.34,solar))*daylight;
    sky=mix(sky,vec3(1.,.968,.745),step(solar,.052)*smoothstep(.1,.45,daylight));
    float moon=distance(ray,moon_dir);
    sky+=vec3(.117,.157,.256)*(1.-smoothstep(0.,.18,moon))*night;
    sky=mix(sky,vec3(.99,.945,.796),step(moon,.045)*night);
    cloud=mix(mix(vec3(.175,.215,.375),cloud,daylight),vec3(1.,.729,.549),twilight);
    sky=mix(sky,cloud,step(.635,coverage)*smoothstep(.045,.17,h));
    // Illustrative, non-interactive horizon beyond the campus survey. Keep the
    // silhouettes below the campus rooftops and out of the orthographic map.
    float y=floor(EYEDIR.y*194.);
    float u=floor(az*1216.);
    float tower=floor(u/8.);
    float district=cloud_noise(vec2(floor(az*152.)*.14,12.));
    float roof=floor((3.+hash21(vec2(tower,9.))*17.)*(.43+district));
    roof+=step(abs(mod(u,8.)-3.),1.)*step(.53,hash21(vec2(tower,7.)))*2.;
    if(y<roof){
        float side=step(5.,mod(u,8.));
        float light=step(.5,mod(y,2.))*step(.5,mod(u,2.));
        sky=mix(vec3(.69,.815,.858),vec3(.79,.87,.89),side)+light*.035;
        sky=mix(vec3(.139,.174,.29)+side*.046,sky,daylight);
        sky=mix(sky,vec3(.99,.733,.395),night*light*step(.49,hash21(vec2(u,y))));
    }
    float tree=floor(2.+cloud_noise(vec2(u*.19,7.))*5.+hash21(vec2(floor(u*.33),2.))*2.);
    if(y<tree) sky=mix(vec3(.38,.635,.575),vec3(.577,.775,.666),step(3.,y));
    if(y<0.) sky=mix(vec3(.49,.67,.372),vec3(.695,.806,.545),clamp((y+25.)*.04,0.,1.));
    if(y<tree) sky*=mix(vec3(.18,.28,.52),vec3(1.),daylight);
    COLOR=sky;
}
