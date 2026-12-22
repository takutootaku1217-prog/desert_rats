shader_type canvas_item;
render_mode unshaded;
// The opaque and translucent parts of each actual bucket are always the
// foreground for this bank. Only the optional, body-following reveal is shared.
uniform vec3 lens;
uniform vec3 opening;
void fragment(){
	if(opening.z>.001){
		vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
		vec2 d=p-opening.xy+vec2(0.,.75);
		float r=length(d*vec2(.79,1.08));
		float edge=1.-smoothstep(1.83,4.24,r);
		float core=1.-smoothstep(1.26,2.37,r);
		float amount=opening.z*(.755*edge+.237*core);
		COLOR.a*=1.-amount;
	}
}
