shader_type canvas_item;
render_mode unshaded;
// The glass layer still samples the *original* D atlas. Only light reflected IN the
// painted inner rim changes. All coordinates are relative to the soles, not atlas UV.
#include "res://fx/Distance.gdshaderinc"
uniform vec2 page_scale = vec2(.5);
uniform float tick = 0.0;
uniform float finish = 1.0;
uniform bool in_front = true;
uniform float sweep = 1.0;
varying vec2 local_p;
void vertex(){
    local_p=VERTEX*page_scale*vec2(1.,-1.);
}
float sat(float v) { return clamp(v,0.,1.); }
float glass(vec2 p){
    float top_left=22.08+7.58*pow(sat((p.x+7.33)/24.72),2.04);
    float top_right=26.1+3.67*pow(sat((29.71-p.x)/12.32),2.39);
    float crown=p.x<17.34?top_left:top_right;
    float a=1.-sat((p.y+5.18)/27.72);
    float b=1.-sat((p.y+5.18)/31.82);
    float left=-8.14+22.87*pow(a,1.89);
    float right=29.2-14.94*pow(b,2.4);
    float d=min(crown-p.y,min(p.x-left,right-p.x));
    return smoothstep(.04,.72,d);
}
void fragment(){
    vec2 p=local_p;
    vec4 base=distance_ink(COLOR);
    if(in_front){
        // One exposure at the expansion peak. Preserve a blue silhouette inside the white rim.
        if(tick>6.5 && tick<7.5){
            base.rgb*=vec3(.68,.939,1.);
        }
        float u=smoothstep(13.0,40.0,tick);
        float progress=mix(-32.,32.,u);
        float d=p.x-.867*p.y-progress;
        float cut=glass(p)*smoothstep(12.,17.,tick)*(1.-smoothstep(36.,42.,tick))*finish;
        float fill=1.-smoothstep(.16,4.23,abs(d+1.97));
        float edge=1.-smoothstep(.08,1.08,abs(d-1.14));
        float echo=1.-smoothstep(.22,1.32,abs(d+8.74));
        float thin=1.-smoothstep(.03,.49,abs(d-4.36));
        float wash=1.-smoothstep(1.3,12.,abs(d-.28));
        float gloss=cut*sat(.57*fill+.86*edge+.43*echo+.62*thin+.22*wash)*sweep;
        // Primary band rolls across, and a cool trailing line follows the plane.
        vec3 tint=mix(vec3(.13,.81,1.),vec3(.9,.996,1.),.88*edge+.31*fill);
        float w=smoothstep(.0,.64,base.a);
        base.rgb=mix(base.rgb,max(tint,base.rgb),gloss*w);
        base.a+=gloss*(1.-base.a)*w*.72;
    }
    COLOR=base;
}
