shader_type canvas_item;
render_mode unshaded;
// Illuminated, textureless architectural model. Same orthographic camera,
// geometry, solar disc and local visibility rays as the colour plate;
// the character, turning mechanism, doors, water jets, clock, smoke and
// other live effects remain in their original layers above the model.
uniform sampler2D plaster:source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 lens;
uniform vec4 hero;
uniform float divider;
void fragment(){
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec2 uv=(p+vec2(42.,24.5))/vec2(84.,47.25);
	float lod=max(0.,log2(float(textureSize(plaster,0).x)*lens.z/84.));
	vec3 col=textureLod(plaster,uv,lod).rgb;
	float aperture=hero.w*(1.-smoothstep(1.56,3.95,length((p-hero.xy+vec2(0.,.75))*vec2(.79,1.08))));
	float line=abs(FRAGCOORD.x-divider);
	if(line<2.5)col=line<1.1?vec3(.997,.82,.38):vec3(.074,.135,.173);
	COLOR=vec4(col,(1.-aperture)*step(FRAGCOORD.x,divider+2.5));
}
