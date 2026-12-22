shader_type canvas_item;
render_mode unshaded;
// Metres > independent depth, material, and two incident-light fields.
// One projected sample has one surface altitude. The visible pixel can be a roof,
// a wall, one side of a wooden baluster, or the ground behind it.
uniform sampler2D measure : filter_nearest, repeat_disable;
uniform sampler2D passage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lamps : filter_linear, repeat_disable;
uniform vec3 foot;
// Signed delta RGB. Neutral = 128. Baked by tracing the same wheel angle as
// the sprite on the primary ray, from the surface and towards the sun.
uniform sampler2D relight : filter_linear, repeat_disable;
uniform vec4 receiver;
uniform vec4 phase_index;
uniform float aperture;
uniform vec2 hour;
uniform float ticks;
uniform bool motion;
uniform bool foliage_painted = false;
uniform float crown_mix = 0.;
uniform vec3 lens; // same projected origin and inverse px/m as the actors
uniform vec2 scale_levels; // colour and cutaway LOD at the current camera scale
const vec2 SPAN=vec2(84.,47.25);
const vec2 CORNER=vec2(-42.,-24.50);
void fragment(){
	// Whole pixel shifts must not change texture sampling. Local waves and
	// foliage offset UV across material seams, so implicit derivatives can
	// select a different mip level every time a seam moves one pixel.
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec2 world_uv=(p-CORNER)/SPAN;
	vec4 geo=texture(measure,world_uv);
	float k=round(geo.a*255.0);
	vec2 sample_uv=world_uv;
	float ripple=0.;
	float spray=0.;
	float phase=ticks;
	if (motion && k==25.) {
		// Advection in world space keeps the wake fixed when panning.
		float w=sin(p.y*16.7-p.x*2.78-phase*2.45);
		float q=sin(p.y*8.17+p.x*1.83-phase*1.32);
		float h=sin(p.y*31.1+p.x*4.37+phase*2.56);
		float swim=sin(p.y*56.3+p.x*1.2-phase*3.3);
		ripple=.45*w+.33*q+.22*h;
		spray=smoothstep(.746,.991,ripple)*(.51+.49*swim);
		sample_uv+=vec2(.062*w+.058*h,.037*ripple)/SPAN;
	}else if(motion && (k==75. || k==95.)){
		float canopy=k==75. ? 1. : .56;
		float h=sin(p.x*.89+p.y*1.04+phase*1.2)+.47*sin(p.x*1.75-p.y*3.06+phase*2.52);
		sample_uv+=vec2(.021*h,.005*h)*canopy/SPAN;
	}
	vec3 c=textureLod(TEXTURE,sample_uv,scale_levels.x).rgb;
	vec2 point=(sample_uv*SPAN+CORNER-receiver.xy)/receiver.zw;
	if(min(point.x,point.y)>.008&&max(point.x,point.y)<.992){
		vec3 transfer=texture(relight,(point+phase_index.xy)*phase_index.zw).rgb;
		c+=transfer-vec3(128./255.);
		c=clamp(c,vec3(0.),vec3(1.));
	}
	if(k==25.){
		c=c*(1.+ripple*.065)+vec3(.53,.76,.71)*spray;
	}
	if(aperture>.002){
		vec2 d=p-foot.xy+vec2(0.,.75);
		if(dot(d,d)<29.){
			float z=dot(geo.rg,vec2(63.75,.2490234375))-6.;
			float behind=smoothstep(.16,.42,z-foot.z-max(0.,(foot.y-p.y)*1.21155));
			float radius=length(d*vec2(.79,1.08));
			float edge=1.-smoothstep(1.83,4.24,radius);
			float core=1.-smoothstep(1.26,2.37,radius);
			vec3 lane=textureLod(passage,world_uv,scale_levels.y).rgb;
			// Leave a legible strip of the real passage, with a falloff that
			// retains the outline and direction of the vanishing roof.
			vec3 shade=lane*vec3(.594,.631,.734)+vec3(.048,.047,.038);
			float opening=.755*edge+.237*core;
			// A walker needs a small aperture through a tree crown. Preserve foliage around
			// the shoulders, the pot rim, and roots. Stone walls still use the wider reveal.
			if(foliage_painted){
				float local_weight=(k==75. || k==95. || round(geo.b*255.)==11.) ? 1. : crown_mix;
				float reach=length(d*vec2(1.24,1.0));
				float local_opening=.525*(1.-smoothstep(.51,1.57,reach))+.162*(1.-smoothstep(.78,2.31,reach));
				opening=mix(opening,local_opening,local_weight);
			}
			c=mix(c,shade,aperture*behind*opening);
		}
	}
	if(hour.x>.001 || hour.y>.001){
		vec3 incident=texture(lamps,world_uv).rgb;
		float warmth=incident.r;
		float low=incident.g;
		vec3 dusk=c*mix(vec3(.805,.623,.722),vec3(1.298,.927,.597),low);
		dusk+=vec3(.048,.006,.047);
		dusk+=vec3(.44,.278,.07)*warmth*(.17+.76*c);
		vec3 dark=c*vec3(.302,.386,.602)+vec3(.014,.021,.070);
		dark+=vec3(.948,.57,.23)*warmth*(.256+.957*c);
		if(k==25.){
			float across=incident.b*(.89+.39*ripple);
			dusk+=vec3(.878,.407,.085)*across;
			dark+=vec3(1.,.712,.233)*across+c*.092;
		}
		if(k==212. || k==245.){
			float warm=k==245. ? 1. : smoothstep(.15,.69,c.r-c.b);
			dusk=mix(dusk,min(c*vec3(1.176,1.07,1.006),vec3(1.)),warm);
			dark=mix(dark,min(c*vec3(1.366,1.26,.952)+vec3(.066,.035,.0),vec3(1.)),warm);
		}
		c=mix(mix(c,dusk,hour.x),dark,hour.y);
	}
	COLOR=vec4(c,1.);
}
