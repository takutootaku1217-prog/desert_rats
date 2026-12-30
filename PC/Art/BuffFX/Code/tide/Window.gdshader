shader_type canvas_item;
render_mode unshaded;
// Small, feathered holdout for the original face. A single extra pass from the
// actor itself also protects it from a neighbouring unit's flash. No redraw.
varying vec2 p;
uniform vec2 pitch=vec2(1.);
uniform vec2 centre=vec2(16.,43.);
uniform vec2 radius=vec2(16.,12.);
uniform vec2 slope=vec2(1.,0.);
uniform bool visible_face=true;
void vertex(){
    p=VERTEX*pitch*vec2(1.,-1.);
}
void fragment(){
    vec4 src=COLOR;
    vec2 a=p-centre;
    vec2 q=vec2(dot(a,slope),dot(a,vec2(-slope.y,slope.x)))/radius;
    float mask=visible_face?1.-smoothstep(.68,1.12,length(q)):0.;
    float eye=smoothstep(.67,.89,src.r)*smoothstep(.43,.69,src.g)*smoothstep(.26,.52,src.g-src.b);
    float area=smoothstep(28.,33.,p.y)*(1.-smoothstep(55.,62.,p.y));
    mask=max(mask,eye*area);
    COLOR=vec4(src.rgb,mask*src.a);
}
