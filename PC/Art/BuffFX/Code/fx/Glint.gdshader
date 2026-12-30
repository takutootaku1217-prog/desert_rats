shader_type canvas_item;
render_mode unshaded;
#include "res://fx/Distance.gdshaderinc"
// Prevent even travelling sparks from masking the original yellow eye pixels.
// UVs are supplied independently of the current exposure and playback clock.
uniform bool protect = false;
uniform sampler2D body : source_color, filter_linear, repeat_disable;
uniform vec4 actor_affine;
uniform vec4 crop;
uniform vec2 step_uv;
uniform vec2 paper_scale;
uniform vec2 paper_shift;
varying vec2 sole;
void vertex(){
    sole=VERTEX*paper_scale+paper_shift;
}
float light_window(vec2 uv) {
    vec4 q=texture(body,clamp(uv,crop.xy,crop.zw));
    return smoothstep(.80,.94,q.r)*smoothstep(.57,.75,q.g)*smoothstep(.003,.28,q.g-q.b)*smoothstep(.26,.73,q.a);
}
void fragment(){
    COLOR=distance_ink(COLOR);
    if(protect && sole.y < -22.0 && sole.y>-64.0 && abs(sole.x)<38.0){
        vec2 a=sole*actor_affine.xy+actor_affine.zw;
        vec2 x=vec2(step_uv.x,0.);
        vec2 y=vec2(0.,step_uv.y);
        float n=max(max(light_window(a+x),light_window(a-x)),max(light_window(a+y),light_window(a-y)));
        float gate=max(light_window(a),n*.87);
        COLOR.a*=1.-gate;
    }
}
