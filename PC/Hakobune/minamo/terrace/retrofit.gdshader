shader_type canvas_item;
render_mode unshaded;
// Full receiver in town space. Identical world units, off-centre lens,
// occlusion opening and evening field as for the walls underneath.
uniform vec3 lens;
uniform vec2 clock_light;
uniform vec4 hero;
uniform sampler2D lamps:filter_linear, repeat_disable;
uniform sampler2D measure:filter_nearest, repeat_disable;
uniform float scale_level;
void fragment(){
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec2 surface=(p+vec2(42.,24.5))/vec2(84.,47.25);
	vec4 paint=textureLod(TEXTURE,UV,scale_level);
	if(paint.a<.002)discard;
	if(hero.w>.002){
		vec4 g=texture(measure,surface);
		float z=dot(g.rg,vec2(63.75,.2490234375))-6.;
		vec2 d=p-hero.xy+vec2(0.,.75);
		float cover=smoothstep(.16,.42,z-hero.z-max(0.,(hero.y-p.y)*1.21155));
		float r=length(d*vec2(.79,1.08));
		paint.a*=1.-cover*hero.w*(1.-smoothstep(1.83,4.24,r));
	}
	if(clock_light.x>.001||clock_light.y>.001){
		vec3 rays=texture(lamps,surface).rgb;
		vec3 c=paint.rgb;
		vec3 dusk=c*mix(vec3(.805,.623,.722),vec3(1.298,.927,.597),rays.g);
		dusk+=vec3(.048,.006,.047)+vec3(.44,.278,.07)*rays.r*(.17+.76*c);
		vec3 dark=c*vec3(.302,.386,.602)+vec3(.014,.021,.070);
		dark+=vec3(.948,.57,.23)*rays.r*(.256+.957*c);
		paint.rgb=mix(mix(c,dusk,clock_light.x),dark,clock_light.y);
	}
	COLOR=paint;
}
