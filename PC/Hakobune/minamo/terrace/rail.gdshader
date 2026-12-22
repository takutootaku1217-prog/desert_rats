shader_type canvas_item;
render_mode unshaded;
// A rigid displacement of the chassis on the service rails. Per-texel heights
// are in the same coordinate frame as the town, irrespective of roof state.
// Solving the two depth tests from the camera and the sun keeps the outer
// arch in front and the moving shadows underneath. No frame sequences here.
uniform sampler2D hangar:filter_linear_mipmap,repeat_disable;
uniform sampler2D hangar_z:filter_nearest,repeat_disable;
uniform sampler2D hangar_sun:filter_nearest,repeat_disable;
uniform sampler2D carriage:filter_linear_mipmap,repeat_disable;
uniform sampler2D carriage_z:filter_nearest,repeat_disable;
uniform sampler2D carriage_sun:filter_nearest,repeat_disable;
uniform vec2 travel=vec2(0.);
uniform float detail_level=0.;
const vec2 sun=vec2(.61,.42155884);
const float K=.5645655522;
const float H=.82538823425;
const vec4 fixed_atlas=vec4(6.25,5.25,38.5,38.5);
const vec4 moving_atlas=vec4(16.,7.25,18.5,22.);
float level(vec4 v){return dot(v.rg,vec2(255.,.99609375))-2.;}
vec2 mapxy(vec2 screen,float h){return vec2(screen.x,(screen.y+H*h)/K);}
bool inside(vec2 w){return min(w.x,w.y)>.0001&&max(w.x,w.y)<.9999;}
float covered(sampler2D field,vec4 atlas,vec2 p,float z){
	vec2 address=(p+sun*z-atlas.xy)/atlas.zw;
	if(!inside(address))return 0.;
	float v=level(textureLod(field,address,0.))-z;
	float r=clamp(.046*v,.024,.287);
	float a=smoothstep(.012,.082,v)*2.;
	for(int i=0;i<8;++i){
		float angle=float(i)*2.399963+.625;
		vec2 d=vec2(cos(angle),sin(angle))*sqrt(float(i+1)*.125);
		float h=level(textureLod(field,address+d*r/atlas.zw,0.))-z;
		a+=smoothstep(.012,.082,h);
	}
	return a*.1;
}
vec3 transfer(vec3 col,vec4 proj,float shadow){
	vec3 attenuation=vec3(proj.b*1.057,proj.b*.928,max(0.,proj.a-.122));
	return col*(vec3(1.)-attenuation*shadow);
}
vec3 resolve(vec2 uv){
	vec4 base=textureLod(hangar,uv,detail_level);
	vec2 p=vec2(3.50,-1.875)+uv*vec2(37.50,25.);
	vec4 floor_tex=textureLod(hangar_z,uv,0.);
	float floor_z=level(floor_tex);
	vec2 slip=travel*vec2(1.,K);
	vec2 cell=(p-slip-vec2(18.25,.25))/vec2(12.,15.);
	float coverage=0.;
	vec3 paint=vec3(0.);
	if(inside(cell)){
		vec4 plate=textureLod(carriage,cell,detail_level);
		vec4 tex=textureLod(carriage_z,cell,0.);
		float z=level(tex);
		if(plate.a>.0004&&z>floor_z+.001){
			coverage=plate.a;
			vec2 xy=mapxy(p,z);
			float lit=covered(hangar_sun,fixed_atlas,xy,z);
			paint=transfer(plate.rgb,tex,lit);
			// Short occlusion under an arch reduces ambient fill as well.
			float overhead=level(textureLod(hangar_sun,(xy-fixed_atlas.xy)/fixed_atlas.zw,0.))-z;
			paint*=1.-.083*smoothstep(.03,.55,overhead);
		}
	}
	vec3 town=base.rgb;
	if(coverage<.9999){
		vec2 xy=mapxy(p,floor_z)-travel;
		float shade=covered(carriage_sun,moving_atlas,xy,floor_z);
		town=transfer(town,floor_tex,shade);
		vec2 at=(xy-moving_atlas.xy)/moving_atlas.zw;
		if(inside(at)&&floor_z<.9){
			float local=textureLod(carriage_sun,at,0.).b;
			town*=1.-.348*local*(1.-smoothstep(.085,.86,floor_z));
		}
	}
	return mix(town,paint,coverage);
}
void fragment(){
	vec2 shift=fwidth(UV)*.232;
	vec3 a=resolve(UV-shift);
	vec3 b=resolve(UV+shift);
	vec3 c=resolve(UV+vec2(shift.x,-shift.y));
	vec3 d=resolve(UV+vec2(-shift.x,shift.y));
	// Small white-balance trim against the wholly ray-traced transit plates.
	COLOR=vec4((a+b+c+d)*.25*vec3(.986,.989,1.006),1.);
}
