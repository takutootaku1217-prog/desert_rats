shader_type canvas_item;
render_mode unshaded;
uniform vec4 pegs[8]; // body edge (x,y), illuminated radius, pressure
uniform vec4 gaze;
uniform vec4 arc;
uniform vec4 laces;
uniform float instep=0.;
uniform float eye_radius=5.4;
uniform float scale=1.;
uniform float unit=1.;
uniform vec2 shift;
uniform float hue=0.;
varying vec2 at;
void vertex(){
    at=VERTEX*scale+shift;
}
void fragment(){
    float alpha=COLOR.a;
    float pressure=0.;
    float local=0.;
    for(int j=0;j<8;j++){
        vec4 p=pegs[j];
        vec2 d=(at-p.xy)/p.z;
        float u=dot(d,d);
        pressure=max(pressure,p.w*max(0.,1.-u*.45));
        local=max(local,p.w*max(0.,1.-u*6.8));
    }
    float shoe=min(length(at-laces.xy),length(at-laces.zw))/max(1.,9.2*unit);
    float tread=instep*max(0.,1.-shoe*shoe);
    pressure=max(pressure,tread);
    local=max(local,tread*max(0.,1.-shoe*shoe*2.8));
    vec2 a=at-gaze.xy;
    vec2 b=gaze.zw-gaze.xy;
    vec2 d=a-b*clamp(dot(a,b)/max(.001,dot(b,b)),0.,1.);
    float face=smoothstep(eye_radius*.92,eye_radius*1.68,length(d*vec2(1.,1.10)));
    vec2 e=TEXTURE_PIXEL_SIZE*1.43*unit/scale;
    float side=min(texture(TEXTURE,UV+vec2(e.x,0.)).a,texture(TEXTURE,UV-vec2(e.x,0.)).a);
    float cap=min(texture(TEXTURE,UV+vec2(0.,e.y)).a,texture(TEXTURE,UV-vec2(0.,e.y)).a);
    float edge=max(0.,1.-min(side,cap));
    vec3 dark=vec3(.39,.117,.78);
    vec3 mid=vec3(.76,.358,1.);
    vec3 lit=vec3(.996,.915,1.);
    vec3 ink=mix(dark,mid,clamp(edge*.76+pressure*.49,0.,1.));
    ink=mix(ink,lit,smoothstep(.31,1.03,pressure*(.75*edge+.29)+.54*local));
    float level=clamp((.20+.61*edge)*pressure+local*.37+edge*hue,0.,1.);
    vec2 overhead=(at-arc.xy)/max(arc.z,.01);
    float sheen=arc.w*max(0.,1.-dot(overhead,overhead)*.63);
    float glint=sheen*(edge+.11);
    ink=mix(ink,mix(mid,lit,.97*edge),smoothstep(.012,.54,glint));
    level=max(level,glint);
    COLOR=vec4(ink,alpha*face*level);
}
