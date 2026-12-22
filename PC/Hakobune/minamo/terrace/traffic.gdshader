shader_type canvas_item;
render_mode unshaded;
// This is a visualisation of the pathfinding cells, in the coordinates
// reconstructed from the surface in front of the camera, not a second map.
uniform sampler2D measure : filter_nearest, repeat_disable;
uniform sampler2D court : filter_nearest, repeat_disable;
uniform vec3 lens;
uniform vec4 hero;
uniform vec3 origin; // origin on the ground, pitch
const float K=.5645655522;
const float H=.82538823425;
vec4 record_at(vec2 xy){
	vec2 dims=vec2(textureSize(court,0));
	vec2 coord=(xy-origin.xy)/origin.z;
	return texture(court,(coord+.5)/dims);
}
void fragment(){
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec4 m=texture(measure,(p+vec2(42.,24.5))/vec2(84.,47.25));
	float z=dot(m.rg,vec2(63.75,.2490234375))-6.;
	vec2 q=vec2(p.x,(p.y+H*z)/K);
	vec4 plot=record_at(q);
	float code=round(plot.r*255.);
	float h=dot(plot.gb,vec2(65.28,.255))-6.;
	float aperture=1.-hero.w*(1.-smoothstep(1.4,3.4,length((p-hero.xy+vec2(0.,.75))*vec2(.79,1.08))));
	vec4 result=vec4(.023,.071,.124,.43);
	if(code>0.5 && abs(h-z)<.223){
		vec3 tone=vec3(.22,.967,.641);
		if(code>1.5)tone=vec3(1.,.667,.09);
		if(code>2.5)tone=vec3(.23,.87,1.);
		float floorline=fract((q.x+q.y*.723)*1.94);
		float belt=step(.84,floorline);
		float outline=0.;
		float e=max(.174,lens.z*2.);
		vec2 step_x=vec2(e,0.);
		vec2 step_y=vec2(0.,e);
		float around=min(min(record_at(q+step_x).r,record_at(q-step_x).r),min(record_at(q+step_y).r,record_at(q-step_y).r));
		outline=1.-step(.001,around);
		tone=mix(tone,vec3(.967,.995,.802),.88*outline);
		result=vec4(tone,.422+.429*outline+.183*belt*step(1.5,code));
	}
	COLOR=vec4(result.rgb,result.a*aperture);
}
