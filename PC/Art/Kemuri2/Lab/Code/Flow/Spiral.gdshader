shader_type canvas_item;
render_mode unshaded;
// Six closed volumes in one ordered canvas draw. Position and light both
// use the same projection as the heart. No additive stack or TIME uniform.
uniform sampler2D paint : source_color,filter_linear,repeat_disable;
uniform sampler2D between : filter_linear,repeat_disable;
uniform vec4 common_box[6];
uniform sampler2D windmap : filter_linear,repeat_disable;
uniform sampler2D air : filter_linear,repeat_enable;
uniform vec4 extent[6];            // local rectangle of each 3D bank
uniform vec4 tile[6];              // (origin, extent) at age 0
uniform vec4 pulse[6];             // age / rise / erosion / opacity
uniform vec4 motion[3];            // drift x/y, curl, amplitude
uniform vec3 lag;                  // drag by region
uniform vec4 camera;               // heading / gate / residual yaw sin, cos
uniform vec4 hearth;               // xy rest eyes, zw translated eyes
uniform vec4 force;                // 3D wake / collect / launch / hit
uniform vec4 pace;                 // local time / dispersion / stop / profile speed
uniform vec4 wind;                 // xy direction, inertia, roughness
uniform vec4 style;                // edge hardness, emission, material, debug tint
uniform vec4 knobs;                // advect, distortion, dissolve, mesh
uniform float articulated;

uniform float lean;
const vec2 PIN=vec2(.5,.70089285714);
const float K=.56456555;
const float H=.82538824;
const float P=.00262276786;
varying flat vec4 page;
varying flat vec4 state;
varying flat vec4 recipe;
varying flat vec4 box;
varying flat vec4 reference_box;
varying flat vec2 where;
varying flat float type;
varying vec2 rel;
varying vec2 traced;
vec2 flow_uv(vec2 p,vec2 bank){
	return (clamp((p-PIN)/1.5+PIN,vec2(.005),vec2(.995))+bank)/vec2(8.,6.);
}
void vertex(){
	int index=int(floor(UV.x*.5+.0001));
	int band=index/2;
	float channel=float(index%2);
	type=channel;
	vec2 st=UV-vec2(2.*float(index),0.);
	box=extent[index];
	reference_box=common_box[index];
	page=tile[index];
	state=pulse[index];
	where=vec2(camera.x,float(index));
	recipe=motion[band];
	// B changes the UV only. Its unanimated rectangle needs its own
	// transparent bleed beyond the texture, especially while braking.
	if(articulated<.5){
		vec2 bleed=vec2(.128,.111)/(box.zw-box.xy);
		st+=(2.*st-1.)*bleed;
	}
	vec2 q=mix(box.xy,box.zw,st);
	traced=q;
	vec2 delta=q-hearth.xy;
	vec2 p=q-PIN;
	float age=state.x;
	float scatter=pace.y;
	// Especially important on software renderers: collapse invisible draws
	// before rasterization. The six lattices share a single index buffer.
	if(state.w*camera.y<.001 || scatter>.9985){
		VERTEX=vec2(0.);
	}else{
		if(lean>1.){
			float w=smoothstep(.006,.108,dot(delta,delta));
			p+=hearth.zw-hearth.xy;
			if(band==0){p.y+=.057*smoothstep(.08,.37,-delta.y);}
			if(band==2){p-=delta*.10*w;}
			vec2 flutter=vec2(.026*sin(2.3*pace.x+7.*q.y+float(index)),.034*cos(2.6*pace.x+9.*q.x+float(index)));
			p+=w*(flutter+delta*(.16*(age-.5)+.50*pace.y+.27*force.z-.18*force.y)
				-wind.xy*(.085*force.x*lag[band]+.034*pace.z));
			VERTEX=p;
		}else{
		float face=smoothstep(.032,.181,length(delta));
		vec4 guide=textureLod(windmap,flow_uv(q,where),0.);
		float fraction=guide.b;
		float broad=smoothstep(.025,.33,length(delta));
		float load=clamp(broad*.56+.44*fraction,.0,1.);
		float chrono=pace.x;
		float at=age*6.283185;
		float seed=float(index)*2.891;
		float rolling=chrono*(1.4+.156*float(band));
		float spin=rolling+6.2*q.y+2.5*q.x+seed;
		vec2 offset=hearth.zw-hearth.xy;
		if(camera.w<.999999){
			// Reproject to the intermediate yaw with the measured signed
			// depth of this strand. Reduces doubling during a rapid turn.
			float depth=(guide.a-.5)*(480.*P);
			float h=-K*p.y-H*depth;
			p=vec2(p.x*camera.w+h*camera.z,
				p.y+K*(p.x*camera.z+h*(1.-camera.w)));
		}
		// Sink the base of the plume into the mantle and roll it over
		// the crown rather than pushing it vertically out of the frame.
		if(band==0){p.y+=.061*smoothstep(.08,.37,-delta.y);}
		if(band==2){p-=delta*.093*smoothstep(.05,.41,length(delta));}
		if(knobs.w>.001){
			float spin_c=sin(spin);
			vec2 wave=vec2(.016*cos(spin),.021*sin(rolling+seed+8.7*q.x-4.4*q.y));
			vec2 curl=vec2(-delta.y,delta.x);
			if(band==0){
				wave.x+=.027*sin(2.13*chrono+7.*q.y+seed);
				wave.y+=.022*cos(1.61*chrono-8.*q.x+seed)-.034*(age-.41);
				wave+=curl*.071*sin(1.08*chrono+seed+q.y*5.);
			}else if(band==1){
				vec2 pivot=(box.xy+box.zw)*.5+vec2(.012,-.023);
				vec2 v=q-pivot;
				wave+=vec2(-v.y,v.x)*(.235*sin(1.48*chrono+seed)+.37*(age-.53));
				wave+=v*(.13*sin(1.85*chrono-6.*length(v))+.11*age);
			}else{
				wave.y+=.044*sin(2.84*chrono+seed+11.*dot(delta,wind.xy));
				wave-=wind.xy*(.067*(age-.32)+.026*sin(2.71*chrono+seed));
				wave.x+=.014*cos(3.01*chrono+seed+7.*q.x);
			}
			// Keep deformation smooth at the roots. The animated 3D plates
			// already own fine vortices. This mesh carries only broad motion.
			wave+=recipe.xy*(.089*age+.027*age*age);
			wave+=delta*(.069*spin_c-.065*(1.-state.y)+.077*state.z);
			float trail=lag[band]*(.078*force.x+.052*pace.z*wind.z);
			vec2 action=delta*(-.26*force.y+.29*force.z+.61*scatter);
			action-=wind.xy*(trail+force.z*.064);
			action.y+=abs(delta.y)*force.x*.135;
			action+=force.w*vec2(.057*spin_c,.062*cos(3.*spin+age));
			action+=vec2(-delta.y,delta.x)*(.45*scatter);
			p+=knobs.w*face*(broad*recipe.w*wave+action*(.33+.67*broad));
		}
		// Reference eye sockets are outside the deformation field.
		p+=offset*(1.-broad*(.11+.14*abs(force.w)));
		VERTEX=p;
		}
	}
	rel=delta;
	UV=st;
}
vec4 pigment_at(vec2 st,float frame){
	vec2 loc=vec2(mod(frame,5.),floor(frame*.2+.00001));
	return texture(paint,page.xy+(loc+clamp(st,vec2(.004),vec2(.996)))*page.zw);
}
vec4 wetmix(vec4 a,vec4 b,float k){
	float v=mix(a.a,b.a,k);
	return vec4(mix(a.rgb*a.a,b.rgb*b.a,k)/max(v,.0003),v);
}
void fragment(){
	float time=pace.x;
	float age=state.x;
	float spill=pace.y;
	float band=floor(where.y*.5);
	vec4 map=texture(windmap,flow_uv(traced,where));
	vec2 tangent=(map.rg*255.-128.)/126.;
	float u=map.b;
	vec2 normal=vec2(-tangent.y,tangent.x);
	if(lean>1.){
		// Short path for the population test. Keep independent phase,
		// photographed growth, true local direction, dissolve and mesh.
		float q=age*24.;
		vec3 n=texture(air,traced*2.+vec2(.057,.024)*time-.49*tangent*age).rgb;
		vec2 st=UV+.028*(n.xy-.5)+tangent*(n.b-.48)*.031;
		vec4 ink=wetmix(pigment_at(st,floor(q)),pigment_at(st,min(24.,floor(q)+1.)),fract(q));
		float cut=smoothstep(-.32,.16,n.b+.27*u+.18-.92*state.z-1.27*spill);
		ink.a*=cut*state.w*camera.y*(1.-smoothstep(.54,.99,spill))*smoothstep(.006,.023,dot(rel,rel));
		ink.rgb+=vec3(.12,.075,.11)*(n.g-.49);
		COLOR=ink;
	}else{
	float seed=where.y*1.714;
	float speed=(.81+.193*band+.10*type)*pace.w;
	vec2 span=box.zw-box.xy;
	float frame=mix(15.,clamp(age*24.,0.,24.),articulated);
	float i=floor(frame);
	vec2 travel=vec2(0.);
	// Attribute transport from the two 3D poses. The UV at an in-between
	// time is traced backwards / forwards on its own visible surface.
	if(articulated>.5 && lean<.5){
		vec2 bounds=(traced-reference_box.xy)/(reference_box.zw-reference_box.xy);
		vec2 block=vec2(mod(where.x,4.)*10.+mod(where.y,2.)*5.,floor(where.x*.25)*15.+band*5.);
		vec2 uv=(block+vec2(mod(i,5.),floor(i*.2+.00001))+clamp(bounds,vec2(.014),vec2(.986)))/vec2(40.,30.);
		vec4 follow=texture(between,uv)*255.-128.;
		travel=(P/7.)*follow.rg/span;
		tangent=mix(tangent,follow.ba/119.,.57*smoothstep(.1,.75,length(follow.ba/119.)));
		normal=vec2(-tangent.y,tangent.x);
	}
	float erosion=state.z;
	vec2 world=traced*1.97+vec2(seed,-.071*time);
	vec3 wide=texture(air,world+vec2(.029*time,0.)-.15*recipe.xy*time).rgb;
	// Dual quadrature advection. At either reset the discontinuous lookup
	// contributes exactly zero. A second, independent lifetime clock moves
	// the boundary, so a paint period never resets the visible silhouette.
	float crank=time*(.53+.09*type)*speed+.273*where.y;
	float phase=fract(crank);
	vec2 gust=knobs.x*(.45*recipe.z*tangent+.14*recipe.xy);
	vec2 st=traced*3.13+wide.gr*.146+vec2(-.019,.023)*time+seed;
	vec3 a=texture(air,st-gust*(phase-.5)).rgb;
	vec3 b=texture(air,st-gust*(fract(phase+.5)-.5)).rgb;
	float blend=abs(phase*2.-1.);
	vec3 plume=mix(a,b,smoothstep(.0,1.,blend));
	float swirl=sin((u-age*.81)*15.7+3.24*wide.g+seed+1.2*plume.r);
	vec2 flow=(plume.xy-.5)*.58+(wide.gb-.5)*.66;
	vec2 curl=normal*(.40*swirl+.76*(plume.b-.5))*knobs.x;
	float tip=smoothstep(.06,.76,u);
	float active=clamp(.36+tip*.55+erosion+.71*spill,0.,1.68);
	vec2 distortion=.016*flow+.010*curl+tangent*(plume.b-.41)*.017*knobs.x;
	if(articulated<.5){
		distortion*=1.28;
		distortion+=tangent*(.049*(.5-age))*knobs.x;
		distortion+=wind.xy*(.043*force.x+.047*pace.z+.052*force.z)*tip;
		// In the fixed B patch, expand about its own centre. Using the
		// distant eyes as pivot pushed most of a dying wake into its last
		// few transparent pixels, leaving straight vertical streaks.
		vec2 local=traced-(box.xy+box.zw)*.5;
		distortion+=local*(.22*force.y-.136*force.z-.19*spill);
		distortion+=rel*(.038*force.y-.018*force.z-.021*spill);
	}
	distortion+=.016*(plume.br-.5)*abs(force.w);
	vec2 disp=distortion*(active*knobs.y);
	if(articulated<.5){
		// Bound the pull inside the gutter, with a smooth derivative at
		// every edge. UV velocity is independent of rectangle boundaries.
		vec2 range=vec2(.112,.096);
		disp=range*disp/sqrt(disp*disp+range*range);
	}
	vec2 tt=UV+disp/span;
	vec4 rgba=pigment_at(tt-travel*fract(frame),i);
	if(articulated>.5){
		vec4 next=pigment_at(tt+travel*(1.-fract(frame)),min(24.,i+1.));
		rgba=wetmix(rgba,next,fract(frame));
	}
	if(rgba.a<.002){discard;}
	float speck=.38*wide.r+.31*plume.g+.18*plume.b+.13*wide.b;
	// Carry rising wisps a little longer than their denser roots. The
	// terminal gate is continuous in both directions of the summon clip.
	float break_up=erosion*(1.03+.18*(1.-tip))+(1.03+.29*tip)*spill;
	float front=smoothstep(u*.39-.05+.16*(.50-speck),u*.39+.14+.16*(.50-speck),age);
	float cut=smoothstep(.07,.59,speck+.45*tip+.32-break_up);
	float coverage=mix(1.,cut*front,knobs.z)*(1.-smoothstep(.44+.19*tip,.985,spill));
	float airiness=.11+.37*tip+.49*erosion+.32*spill;
	float taper=mix(1.,1.-.50*smoothstep(.71,1.,u),.66+.24*erosion);
	float shade=dot(rgba.rgb,vec3(.39,.29,.32));
	float sharp=smoothstep(.5,.77,plume.r)*smoothstep(.44,.9,wide.b);
	float wash=(speck-.5)*.26+swirl*.029+sharp*.085;
	float fine=smoothstep(.07,.47,rgba.a);
	rgba.rgb+=vec3(1.,.76,1.1)*wash*fine;
	rgba.rgb+=vec3(.12,.072,.037)*force.z+vec3(.13,.035,.04)*abs(force.w);
	rgba.rgb*=.945+.069*fine;
	// Other materials are optional parameter studies; no change to the
	// accepted smoke palette when style.z == 0.
	if(style.z>.5&&style.z<1.5){
		rgba.rgb=mix(vec3(.44,.05,.13),vec3(1.,.47,.06),smoothstep(.2,.63,shade));
		rgba.rgb=mix(rgba.rgb,vec3(1.,.94,.58),smoothstep(.45,.85,shade));
		rgba.rgb+=vec3(.36,.18,.05)*style.y;
	}else if(style.z>1.5&&style.z<2.5){
		rgba.rgb=mix(vec3(.44,.43,.62),vec3(.96,.93,.96),shade);
	}else if(style.z>2.5){
		rgba.rgb=mix(vec3(.09,.24,.48),vec3(.63,.94,.98),smoothstep(.18,.71,shade));
	}
	rgba.rgb+=vec3(.45,.34,.45)*(style.y-.035)*smoothstep(.15,.56,shade);
	float oval=length(rel*vec2(.87,1.1));
	float clear=smoothstep(.072,.164,oval);
	float hue=(.985+.045*swirl);
	rgba.rgb=(rgba.rgb-vec3(.52,.21,.56))*1.085+vec3(.51,.20,.55);
	rgba.a+=min(.25,rgba.a*(1.-rgba.a))*(.50+.17*plume.b)*smoothstep(.09,.49,rgba.a);
	// The rear surface is darker and recedes behind the substantial
	// contour of the heart rather than flattening the entire back view.
	float shade_behind=1.-smoothstep(.27,.69,map.a);
	float root_cover=smoothstep(.029,.23,oval);
	float seat=1.-shade_behind*(1.-root_cover)*.84;
	rgba.rgb*=1.-shade_behind*.115;
	rgba.rgb-=vec3(.047,.029,.039)*(1.-smoothstep(.06,.52,u));
	rgba.a=clamp(rgba.a+rgba.a*(1.-rgba.a)*(1.72*(speck-.5)*airiness+1.8*(style.x-.5)*(rgba.a-.5)),0.,1.);
	rgba.a*=coverage*state.w*camera.y*clear*taper*hue*seat;
	// Break a dying strand into curved folds instead of leaving an even
	// veil. A light ridge outlasts the thin coat directly beside it.
	// Density and roll travel through the volume's own moving UVs,
	// independent of the sky/grass underneath. No screen grab or dithering.
	if(style.z<.5 && knobs.z>.001){
		float thinning=smoothstep(.10,.68,erosion+.53*spill);
		float opening=(1.-state.y)*.38;
		float wisp=max(thinning,opening)*(.45+.55*tip);
		// The small striations are advected by the same two alternating
		// streams as the broader veins, not by a new clock.
		float flute=.36*(plume.b-.5)+.16*(wide.g-.62)
			+.084*sin(20.*u-4.5*age+9.*plume.r+6.8*wide.b);
		float ridge=clamp(.49+1.04*(shade-.43)+1.02*(speck-.535)+flute
			+.23*(plume.r-wide.b)+.115*swirl+.12*(plume.g-.48),.0,1.);
		float pleat=smoothstep(.31,.689,ridge-.138*thinning+.059*tip);
		// Concentrate the remaining opacity on the moving ridge and
		// preserve the transparent channels. Thin ends stay cool in sun.
		float loom=mix(.041,1.98,pleat);
		float pigment=clamp(rgba.a*loom,.0,.962);
		rgba.a=mix(rgba.a,pigment,wisp);
		rgba.rgb+=vec3(.024,-.017,.143)*wisp*(.63+.37*pleat);
	}
	if(style.w>.5){
		vec3 dye=type>.5?vec3(.23,.87,.83):vec3(1.,.55,.36);
		rgba.rgb=mix(rgba.rgb,dye*(.42+shade*.93),.78);
	}
	COLOR=clamp(rgba,vec4(0.),vec4(1.));
	}
}
