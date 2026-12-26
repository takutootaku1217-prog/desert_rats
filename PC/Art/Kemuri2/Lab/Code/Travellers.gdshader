shader_type canvas_item;
render_mode unshaded;
// A bounded analytic particle pool. One random seed per instance, new launch
// angle and size per lifetime. Positions are solved from particle age, so
// inspection, pause and reverse formation do not depend on the display rate.
uniform vec4 tumble;         // local time, wake, contraction, recoil
uniform vec4 volume;         // x,y centre, dispersion, forward burst
uniform vec4 wind;           // unit heading, speed, variation
uniform vec4 physics;        // rate, rise, drift, inertia
uniform vec4 style;          // substance, opacity, addition, particle size
uniform vec2 slide;
float rng(float x){return fract(sin(x*12.471+1.1)*8932.441);}
void vertex(){
	vec4 id=INSTANCE_CUSTOM;
	float age_clock=tumble.x*physics.x*(.61+.48*id.w)+id.x;
	float born=floor(age_clock);
	float age=fract(age_clock);
	float seed=born*.137+id.y*144.181;
	float dispersed=volume.z;
	float shift=age*age;
	float ang=6.283185*(id.z+rng(seed+5.)*.24)+wind.w*.71;
	vec2 radial=vec2(cos(ang),sin(ang));
	vec2 normal=vec2(-radial.y,radial.x);
	float swing=(rng(seed+43.)-.5)*2.;
	vec2 launch=volume.xy+radial*vec2(.149,.119)*(1.-tumble.z*.39);
	float tumble_angle=ang+.48*age*swing;
	vec2 now=launch+radial*(.054*age+.092*shift+.18*dispersed);
	now+=normal*swing*sin(age*3.6)*.056;
	now.y-=age*physics.y*(1.32+id.z);
	now.x+=physics.z*age*sin(id.z*17.+3.*age);
	now+=vec2(0.,.02*id.x)*sin(5.*age);
	// Old particles lag behind the travelling heart; the brake term
	// releases this accumulated distance over the settling interval.
	now-=wind.xy*(.15*age*tumble.y+.05*age*wind.z*physics.w);
	now+=slide*age*physics.w;
	now+=wind.xy*volume.w*shift*(.14+.15*rng(seed));
	now+=radial*(abs(tumble.w)*age*.14);
	if(style.x==3.){now.y+=shift*.18;}
	if(style.x==2.){now.x+=.084*age;}
	float arc=tumble_angle+age*swing*3.26;
	float co=cos(arc),si=sin(arc);
	float radius=(.086+.118*id.y)*(.39+age*1.01)*style.w;
	VERTEX=mat2(vec2(co,si),vec2(-si,co))*VERTEX*radius+now;
	UV.x=(UV.x+style.x)*.25;
	float weight=smoothstep(.0,.27,age)*(1.-smoothstep(.34,1.,age));
	float shade=.49+.37*id.w;
	COLOR=vec4(vec3(1.,.90,.97)+style.z*vec3(.7,.4,.09),
			weight*style.y*shade*(.78+tumble.z*.21+.22*abs(tumble.w)+dispersed*.25));
}
