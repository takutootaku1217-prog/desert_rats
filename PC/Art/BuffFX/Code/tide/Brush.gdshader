shader_type canvas_item;
render_mode unshaded;
#include "res://fx/Distance.gdshaderinc"
varying vec2 p;
uniform vec2 pen_scale=vec2(.5);
uniform float heat=0.;
uniform float hue=0.;
uniform bool guard=false;
uniform float strength=1.0;
void vertex(){
    p=VERTEX*pen_scale*vec2(1.,-1.);
}
void fragment(){
    vec4 raw=distance_ink(COLOR);
    float lit=smoothstep(.44,.93,raw.g)*smoothstep(.1,.7,raw.a);
    vec3 color=mix(vec3(.28,.84,1.),vec3(.70,1.,.57),hue);
    float v=lit*(.41+.59*cos(.14*p.y-.086*p.x-heat));
    raw.rgb+=.108*color*(1.-raw.rgb)*v;
    // Dim the portions of FRONT tendrils at face level only. The back passes continuously.
    if(guard){
        float in_face=(1.-smoothstep(25.,35.,abs(p.x)))*smoothstep(25.,36.,p.y)*(1.-smoothstep(51.,59.,p.y));
        raw.a*=1.-.83*in_face;
    }
    raw.a*=strength;
    COLOR=raw;
}
