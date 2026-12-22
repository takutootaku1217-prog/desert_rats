shader_type canvas_item;
render_mode unshaded, blend_add;
// Reconstruct the visible tread in ground coordinates with the town's
// 16-bit elevations. The light widens across a landing, never on a roof.
uniform sampler2D measure: filter_nearest, repeat_disable;
uniform vec3 lens;
uniform vec3 sill;
uniform vec2 heading;
uniform vec4 gate; // half width, aperture, foundation, intensity
uniform float grade;
void fragment(){
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec4 sample_depth=texture(measure,(p+vec2(42.,24.50))/vec2(84.,47.25));
	float z=dot(sample_depth.rg,vec2(63.75,.2490234375))-6.;
	vec2 xy=vec2(p.x,(p.y+z*.82538823425)/.5645655522);
	vec2 rel=xy-sill.xy;
	float along=dot(heading,rel);
	float x=abs(dot(vec2(heading.y,-heading.x),rel));
	float cone=max(.0,along)*(.14+.115*gate.y)+gate.x*gate.y;
	float cap=step(gate.z-.095,z)*step(z,sill.z+.095);
	float chance=1.-smoothstep(cone-.075,cone+.14+max(.0,along)*.156,x);
	float strength=chance*cap*gate.y*smoothstep(-.19,.025,along);
	strength*=1.-smoothstep(.18,1.73+2.1*gate.y,along);
	vec3 cast=mix(vec3(.35,.167,.035),vec3(.685,.377,.111),grade);
	COLOR=vec4(cast,clamp(strength*gate.w,0.,1.));
}
