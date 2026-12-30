shader_type canvas_item;
render_mode unshaded;
// GP artwork in front is recessed at the moving eye sockets. No UV motion.
uniform vec4 gaze;
uniform vec4 face_zone;
uniform float radius=5.4;
uniform vec3 horizontal;
uniform vec3 vertical;
uniform float contrast=0.;
varying vec2 at;
void vertex(){
    vec3 q=vec3((MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy,1.);
    at=vec2(dot(q,horizontal),dot(q,vertical));
}
void fragment(){
    vec2 a=at-gaze.xy;
    vec2 b=gaze.zw-gaze.xy;
    vec2 d=a-b*clamp(dot(a,b)/max(.001,dot(b,b)),0.,1.);
    float face=smoothstep(radius*.92,radius*1.68,length(d*vec2(1.,1.10)));
    float distance_from_head=length((at-face_zone.xy)/face_zone.zw);
    COLOR.a*=face*smoothstep(.57,1.04,distance_from_head);
    float lift=smoothstep(.22,.94,COLOR.a);
    COLOR.rgb=mix(COLOR.rgb,COLOR.rgb*vec3(.72,.65,.96),contrast*(1.-lift));
}
