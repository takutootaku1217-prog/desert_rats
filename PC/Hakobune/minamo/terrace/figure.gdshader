shader_type canvas_item;
render_mode unshaded;
// All elements live in the same projected metre space. A single fragment can be
// hidden by a rail while another, one pixel away, is visible through its gap.
uniform sampler2D measure : filter_nearest, repeat_disable;
uniform vec3 lens;        // world origin on this viewport, inverse pixels/metre
uniform vec3 foot;        // projected feet, and real elevation
uniform vec4 light;       // low light, high light, tungsten, low sun
uniform vec2 hour; // sunset / dark
uniform vec2 foyer; // exposure, direction of the opening along the screen
uniform float aperture;
uniform bool original;
uniform bool pilot;
uniform float length_m;
uniform float fade;
uniform float clearance;

varying vec4 unlit;
void vertex(){unlit=COLOR;}
void fragment(){
	vec2 dx=dFdx(UV);
	vec2 dy=dFdy(UV);
	vec2 src_dx=dx/TEXTURE_PIXEL_SIZE, src_dy=dy/TEXTURE_PIXEL_SIZE;
	// Keep native sampling at full size. Four sub-pixel taps for a distant
	// traveller. Inlining keeps the headless and GL compilers in agreement.
	float footprint=max(length(src_dx),length(src_dy));
	if (footprint<1.07) {
		COLOR=unlit*textureLod(TEXTURE,UV,0.);
	} else {
		float band=.247*smoothstep(1.07,1.41,footprint);
		vec2 a=band*(dx+dy), b=band*(dx-dy);
		vec2 gx=dx*.535, gy=dy*.535;
		COLOR=unlit*.25*(textureGrad(TEXTURE,UV+a,gx,gy)+textureGrad(TEXTURE,UV-a,gx,gy)+
			textureGrad(TEXTURE,UV+b,gx,gy)+textureGrad(TEXTURE,UV-b,gx,gy));
	}
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec2 uv=(p+vec2(42.,24.5))/vec2(84.,47.25);
	vec4 rec=texture(measure,uv);
	float terrain=dot(rec.rg,vec2(63.75,.2490234375))-6.;
	float dz=(foot.y-p.y)*1.21155;
	float base=foot.z+max(0.,dz);
	float blocked=step(base+.165+clearance,terrain);
	float body=smoothstep(.15,length_m,dz);
	float low=mix(light.r,light.g,body);
	float lamplight=light.b;
	float lit=mix(low,light.a,hour.x);
	float lift=0.;
	if (pilot && aperture>.001) {
		vec2 d=p-foot.xy+vec2(0.,.66);
		lift=aperture*(1.-smoothstep(1.4,2.,length(d*vec2(1.,.94))));
	}
	if(!original){
		vec3 shade=mix(vec3(.70,.735,.849),vec3(1.),low);
		vec3 dusk=mix(vec3(.755,.61,.65),vec3(1.095,.875,.708),lit);
		shade=mix(shade,dusk,hour.x);
		shade=mix(shade,vec3(.465,.542,.724),hour.y);
		shade+=vec3(.63,.392,.165)*lamplight*(hour.x*.22+hour.y);
		if(foyer.x>0.) {
			float facing=clamp(.49+(p.x-foot.x)*foyer.y+body*.36,.12,1.);
			shade+=vec3(.277,.133,.049)*(foyer.x*facing*(.208+hour.x*.224+hour.y*.59));
		}
		COLOR.rgb*=shade;
	}
	float behind=blocked*(1.-lift);
	COLOR.a*=(1.-behind)*fade;
}
