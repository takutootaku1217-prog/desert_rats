shader_type canvas_item;
render_mode unshaded;
// One MultiMesh. Custom data = phase, width, azimuth, rate. Origins use
// projected points of the same six centre lines as the volume geometry.
// The analytic clock can pause and rewind without accumulating particles.
uniform vec4 tumble;              // phase, movement, gather, hit
uniform vec4 volume;              // body offset x/y, dispersion, burst
uniform vec4 wind;                // projected travel, breeze, seed
uniform vec4 physics;             // speed, buoyancy, lateral drag, inertia
uniform vec4 style;               // medium, coverage, light, width
uniform vec2 slide;
uniform vec4 banks[6];           // two positions in each bank, relative to gaze
uniform vec3 clock_a;            // phase by region
uniform vec3 clock_b;
uniform vec2 socket;             // current eyes
uniform sampler2D turbulence : filter_linear,repeat_enable;
uniform vec2 extracts;           // both / solo A / solo B, debug
varying vec4 tint;
varying float fade;
varying float spark;
float random_value(float x){return fract(sin(x*10.713+1.63)*2231.423);}
void vertex(){
	vec4 id=INSTANCE_CUSTOM;
	int lane=(INSTANCE_ID*5+2)%6;
	int site=lane/2;
	float bank=float(lane%2);
	float phi=mix(clock_a[site],clock_b[site],bank);
	vec2 wind_dir=wind.xy;
	float u=tumble.x*physics.x*(.731+.46*id.w)+id.x;
	float age=fract(u);
	float seed=floor(u)*.427+id.y*36.17;
	float coast=age*age;
	float dice=random_value(seed+2.);
	float a=6.283185*(id.z+.34*dice)+wind.w*.51;
	vec2 radial=vec2(cos(a),sin(a));
	vec2 tangent=vec2(-radial.y,radial.x);
	float bias=(random_value(seed+43.)-.5)*2.;
	vec4 path=banks[lane];
	float crest=sin(6.283185*(phi-.32));
	float dispersal=volume.z;
	// The outer edge becomes a mobile source. No discontinuous jump
	// between A and B: a channel owns its pieces for the whole lifetime.
	float start=.12+.56*id.z+.19*crest;
	vec2 root=mix(path.xy,path.zw,start);
	root*=1.-.28*tumble.z+.12*volume.w+.18*dispersal;
	root+=radial*vec2(.047,.032)*(1.+.38*bias);
	vec2 position=socket+root;
	// Keep the spring at the half-grown spiral, not at the whole
	// projected length. Let only old, thin wisps escape the body.
	position=mix(position,volume.xy,.17+.092*id.x);
	float swirl=sin((.86*age+.076)*3.14159);
	if(site==0){
		// Rise, lean, tip back over the same shoulder.
		position+=vec2(.046*swirl+.025*bias*age,-.048*age+.039*coast);
		position.y+=.061;
	}else if(site==1){
		vec2 arc=vec2(-root.y,root.x);
		position+=arc*(.153*swirl+.123*coast);
		position-=wind_dir*.036*age;
	}else{
		float tail=.118+.053*dice+.048*tumble.y;
		position-=wind_dir*tail*age;
		position.y+=.053*bias*sin(4.2*age)-.018*coast;
	}
	// Local erosion, the changing wind and excess pressure from a hit.
	float lift=physics.y*age*(1.24+id.z*.94);
	position+=radial*(.059*age+.092*coast+.25*dispersal);
	position+=tangent*bias*swirl*.066;
	position+=vec2(physics.z*age*sin(17.*id.z+age*3.),-lift);
	position-=wind_dir*(.126*age*tumble.y+.051*age*wind.z*physics.w);
	position+=slide*age*physics.w;
	position+=wind_dir*volume.w*coast*(.18+.14*dice);
	position+=radial*(abs(tumble.w)*age*.175);
	if(style.x==3.){position.y+=coast*.216;}
	if(style.x==2.){position.x+=.096*age;}
	float rotation=a+age*bias*3.53+.37*swirl;
	float co=cos(rotation),si=sin(rotation);
	float radius=(.102+.123*id.y)*(.42+age*1.05)*(1.+.19*swirl)*style.w;
	vec2 spread=vec2(.78+.29*bias+.16*swirl,.98-.21*bias+.29*swirl);
	float weight=smoothstep(0.,.21,age)*(1.-smoothstep(.31,1.,age));
	float active=smoothstep(.09,.56,phi)*(1.-smoothstep(.71,1.,phi));
	float allow=(extracts.x<.5 || extracts.x>2.5 || abs(bank+1.-extracts.x)<.5?1.:0.);
	float density=weight*style.y*(.47+.39*id.w)*(.39+active*.64+.40*dispersal+.15*abs(tumble.w));
	density*=allow;
	if(density<.001){VERTEX=vec2(0.);}else{
		VERTEX=mat2(vec2(co,si),vec2(-si,co))*(VERTEX*spread)*radius+position;
	}
	
	vec3 dye=bank>.5?vec3(.48,1.48,1.17):vec3(1.57,1.15,.59);
	vec3 glow=vec3(1.,.921,.98)+style.z*vec3(.67,.34,.09);
	tint=vec4(mix(glow,dye,extracts.y),min(density,1.));
	fade=age;
	spark=dice;
}
void fragment(){
	// Sculpt each of the inherited little brush strokes at its changing
	// boundary. The seed is fixed for a lifetime, including during pause.
	vec2 q=UV-.5;
	float radius=length(q);
	vec2 taste=vec2(spark+fade*.07,2.*spark-.21*fade);
	vec3 f=texture(turbulence,UV*.56+taste).rgb;
	q+=vec2(-q.y,q.x)*(spark-.47)*smoothstep(.08,.48,radius)*.93;
	q+=(f.gb-.5)*(.12+.29*fade);
	vec2 uv=clamp(q+.5,vec2(.006),vec2(.994));
	vec4 ink=texture(TEXTURE,vec2((uv.x+style.x)*.25,uv.y));
	ink.a*=smoothstep(.16,.46,f.r+.18-.37*fade+.15*ink.a)*(1.-smoothstep(.4,.50,radius));
	COLOR=ink*tint;
}
