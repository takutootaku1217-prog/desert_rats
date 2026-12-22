shader_type canvas_item;
render_mode unshaded;
void fragment(){
 vec2 p=UV*vec2(48.,20.)-vec2(24.,10.);
 float soft=length((p-vec2(4.,.1))*vec2(.049,.127));
 float core=length(p*vec2(.070,.201));
 float a=0.24*(1.-smoothstep(.45,1.,soft))+.31*(1.-smoothstep(.28,1.,core));
 COLOR=vec4(.19,.109,.18,a);
}
