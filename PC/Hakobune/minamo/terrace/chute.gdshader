shader_type canvas_item;
render_mode unshaded;
// Mesh laid on the true overshot path. V is arc length, U is the bucket width.
uniform float ticks;
uniform vec3 opening;
uniform vec2 hour;
uniform sampler2D measure : filter_nearest, repeat_disable;
varying vec2 p;
varying float h;
void vertex(){
	p=VERTEX;
	h=COLOR.r*12.0-2.0;
}
float hash(vec2 a){
	vec3 t=fract(vec3(a.xyx)*vec3(.1031,.1030,.0973));
	t+=dot(t,t.yzx+33.33);
	return fract((t.x+t.y)*t.z);
}
float wool(vec2 a){
	vec2 q=floor(a);
	vec2 k=smoothstep(vec2(0.),vec2(1.),fract(a));
	return mix(mix(hash(q),hash(q+vec2(1.,0.)),k.x),mix(hash(q+vec2(0.,1.)),hash(q+1.),k.x),k.y);
}
void fragment(){
	vec4 geom=texture(measure,(p+vec2(42.,24.5))/vec2(84.,47.25));
	float back=dot(geom.rg,vec2(63.75,.2490234375))-6.;
	float z=smoothstep(-.117,.0,h-back);
	float s=UV.y;
	float v=4.*sqrt(1.+s*.64);
	float run=v-4.-ticks*3.21;
	float x=UV.x+.018*sin(5.*s-12.*ticks+UV.x*6.);
	float band=wool(vec2(x*13.,run*2.18));
	float line=wool(vec2(x*46.+1.3,run*5.14));
	float broken=wool(vec2(x*26.,run*9.73+ticks));
	float streak=.28*band+.25*broken+.47*line;
	float foam=smoothstep(.493,.85,streak);
	float base=smoothstep(.38,1.79,s);
	float catch_basin=smoothstep(9.643,12.5,s);
	float curtain=.15+.78*smoothstep(.84,2.11,s)-.51*smoothstep(3.,6.32,s);
	float light=.64*foam+.19*catch_basin+.27*smoothstep(.625,.71,band)+.10*streak;
	vec3 mid=mix(vec3(.097,.565,.656),vec3(.312,.808,.826),base);
	vec3 c=mix(mid,vec3(.923,.998,.945),clamp(light*1.36,0.,1.));
	float glow=1.+.137*sin(run*8.1);
	float alpha=clamp(.38*base+light+.44*curtain,0.,.964);
	alpha*=mix(.34,1.,smoothstep(.18,.42,band+line*.247));
	alpha*=.492+.502*smoothstep(.026,.184,min(UV.x,1.-UV.x));
	c*=mix(mix(vec3(1.),vec3(1.08,.822,.827),hour.x),vec3(.462,.629,.826),hour.y);
	float shade=1.-opening.z*(1.-smoothstep(1.41,2.95,length((p-opening.xy+vec2(0.,.75))*vec2(.79,1.08))));
	COLOR=vec4(c*glow,alpha*z*shade);
}
