shader_type canvas_item;
render_mode unshaded;
uniform sampler2D other : filter_linear, repeat_disable;
uniform vec4 cell0;
uniform vec4 cell1;
uniform vec4 align;
uniform vec4 level;
vec2 patch_uv(vec4 box,vec2 coord) {
	return box.xy+clamp(coord,vec2(.006),vec2(.994))*box.zw;
}
// Keep fully transparent texels out of the fragment stage. Source atlas
// lengths and pivots are unchanged; no adjacent cells become visible.
uniform vec4 bounds=vec4(0.,0.,1.,1.);
void vertex(){
	vec2 q=mix(bounds.xy,bounds.zw,UV);
	VERTEX+=(q-UV)/TEXTURE_PIXEL_SIZE;
	UV=q;
}
void fragment(){
	vec2 o=vec2(.5,.700892857);
	vec2 uv=(UV-o)/max(.6,level.z)+o;
	float weight=1.-texture(TEXTURE,patch_uv(cell0,uv-align.xy)).a;
	if(level.x>.001){
		weight=mix(weight,1.-texture(other,patch_uv(cell1,uv-align.zw)).a,level.x);
	}
	COLOR=vec4(.121,.047,.121,weight*level.y);
}
