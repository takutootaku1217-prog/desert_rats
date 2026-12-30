shader_type canvas_item;
render_mode unshaded, blend_add;
// A new reflection on a separate surface, never a modification of the actor texture.
uniform vec4 crop;
uniform vec2 pitch;
uniform vec2 shift;
uniform vec2 step_uv;
uniform sampler2D ink:source_color,filter_linear,repeat_disable;
uniform vec4 plate_clip;
uniform vec4 map;
uniform vec3 hue;
uniform float weight=.5;
uniform float light_phase=0.;
uniform float bias=0.;
varying vec2 pt;
void vertex(){
    pt=VERTEX*pitch+shift;
}
// Inline the built-in sampler so the dummy renderer can validate the same shader.
#define GATE(uv) texture(TEXTURE,clamp((uv),crop.xy,crop.zw)).a
void fragment(){
    vec2 base=pt*map.xy+map.zw;
    vec4 q=texture(ink,clamp(base,plate_clip.xy,plate_clip.zw));
    float turn=.5+.5*sin(pt.y*.123+pt.x*.079+light_phase*6.2831853*3.);
    vec2 u=step_uv*(.28+.28*turn);
    vec2 x=vec2(u.x,0.);
    vec2 y=vec2(0.,u.y);
    float a=GATE(UV);
    float lo=min(min(GATE(UV+x),GATE(UV-x)),min(GATE(UV+y),GATE(UV-y)));
    float hi=max(max(GATE(UV+x*1.2),GATE(UV-x*1.2)),max(GATE(UV+y*1.2),GATE(UV-y*1.2)));
    float soft=0.25*(GATE(UV+2.22*x)+GATE(UV-2.22*x)+GATE(UV+2.22*y)+GATE(UV-2.22*y));
    float rim=max(hi-a,0.)*.34+.67*max(a-lo,0.)+.33*abs(a-soft);
    float bright=max(max(q.r,q.g),q.b)*q.a;
    float hit=min(1.,smoothstep(.035,.69,bright)*.77+bias*(.12+.44*turn));
    float f=(.39+.58*turn)*hit*weight;
    vec3 glow=mix(hue,vec3(1.0),.24*smoothstep(.2,.8,q.g*bright));
    COLOR=vec4(glow,rim*f);
}
