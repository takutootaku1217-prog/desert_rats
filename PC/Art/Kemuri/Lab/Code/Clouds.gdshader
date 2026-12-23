shader_type canvas_item;
render_mode unshaded;
uniform sampler2D pigment : source_color, filter_linear, repeat_disable;
// A depth-ordered set of instances. Geometry and motion still come from the
// same sheets. Atlas, shadow, drifting pieces, and the eyes share one surface.
uniform sampler2D floor_map : filter_linear,repeat_disable;
#include "res://Code/FlowInk.gdshaderinc"
uniform sampler2D motion : filter_linear,repeat_disable;
uniform int approach=3;
uniform bool match_motion=true;
uniform bool midflight=false;
uniform float hardness=.58;
uniform sampler2D tables : filter_nearest,repeat_disable;
uniform sampler2D air : filter_linear,repeat_enable;
uniform sampler2D amber : source_color,filter_linear,repeat_disable;
uniform sampler2D coil : source_color,filter_linear,repeat_disable;
uniform vec4 physics;
uniform vec4 palette;
uniform vec4 playhead;
varying vec2 flow;
varying vec2 quadrant;
const vec2 pin=vec2(.5,.7008928571);
const float scale3=2.35/896.;
varying vec4 src;
varying vec4 cells;
varying vec4 k;
varying vec4 tint;
varying vec4 loc;
vec4 row(int x,int y){return texelFetch(tables,ivec2(x,y),0);}
float rng(float x){return fract(sin(x*12.471+1.1)*8932.441);}
vec2 start(int slot){return vec2(float(slot%4),float(slot/4))*.25;}
mat2 rotation(float a){
	float s=sin(a),c=cos(a);
	return mat2(vec2(c,s),vec2(-s,c));
}
void vertex(){
	// VERTEX.x stores the part, the unit quad itself is in UV.
	int part=int(floor(VERTEX.x*.5+.001));
	float phase=row(int(INSTANCE_CUSTOM.y+.5),6).r;
	float size=palette.x;
	bool distant=size<119.;
	float clock=playhead.y+phase*9.;
	float fr=16.*fract(playhead.x+phase);
	int a=int(floor(fr));
	int b=(a+1)%16;
	float t=fract(fr);
	int heading=int(INSTANCE_CUSTOM.z+.5);
	int page=heading*9;
	quadrant=vec2(float(heading%4),float(heading/4));
	vec2 wind=row(a,page+5).gb;
	flow=wind;
	float trail=mix(row(a,page+5).r,row(b,page+5).r,t);
	vec4 la=row(a,page),lb=row(b,page),ra=row(a,page+1),rb=row(b,page+1);
	vec2 pa=(la.xy+ra.xy)*.5*scale3;
	vec2 pb=(lb.xy+rb.xy)*.5*scale3;
	vec2 centre=mix(pa,pb,t);
	vec2 point=UV;
	tint=vec4(1.);
	k=vec4(float(part),t,clock,trail);
	cells=vec4(start(a),start(b));
	loc=vec4(0.);
	src=vec4(0.);
	if(part<=1){
		int index=page+4-part;
		vec4 r=row(a,index);
		vec4 v=row(b,index);
		float spare=part==0?.018:(approach==0?.027:.052);
		if(approach==1){
			pa=(row(16,page).xy+row(16,page+1).xy)*.5*scale3;
			pb=pa;
			r=row(16,index);
			v=r;
			k.y=0.;
			cells=vec4(0.);
			spare=part==0?.052:.095;
		}
		vec2 u=mix(min(r.xy,v.xy)-spare,max(r.zw,v.zw)+spare,UV);
		if(approach==1 && midflight){u=UV;}
		point=(u-pin)*(part==0?1.42:1.);
		if(part==0){
			src=vec4(u-(centre-pa)*(.74/1.42),u-(centre-pb)*(.74/1.42));
		}else{
			src=vec4(pin+pa,pin+pb);
			loc=vec4(pin+centre,u);
		}
	}else if(part>=14){
		bool first=part==14;
		vec4 eye=mix(first?la:ra,first?lb:rb,t);
		vec4 look=mix(row(a,page+2),row(b,page+2),t);
		float ang=first?look.x:look.z;
		tint.a=first?look.y:look.w;
		vec2 extent=vec2(eye.z*(distant?1.21:1.09),max(.98,eye.w)*(distant?1.39:1.10));
		point=(eye.xy+rotation(-ang)*((UV-.5)*extent*8.))*scale3;
		if(tint.a<.002){point=vec2(0.);}
	}else{
		vec4 id=row(int(INSTANCE_CUSTOM.y+.5),part+70);
		float stream=(playhead.z+phase*9.)*physics.x*(.61+.48*id.w)+id.x;
		float seed=floor(stream)*.137+id.y*144.181;
		float age=fract(stream);
		float ang=6.283185*(id.z+rng(seed+5.)*.24)+phase*3.14*.71;
		vec2 radial=vec2(cos(ang),sin(ang));
		float swing=(rng(seed+43.)-.5)*2.;
		vec2 p=centre*.51+vec2(0.,-.173)-wind*(.013*trail+.024);
		p+=radial*(vec2(.149,.119)+.054*age+.092*age*age);
		p+=vec2(-radial.y,radial.x)*swing*sin(age*3.6)*.056;
		p.y-=age*physics.y*(1.32+id.z);
		p.x+=physics.z*age*sin(id.z*17.+3.*age);
		p.y+=.02*id.x*sin(5.*age);
		p-=wind*(.15*age*trail+.05*age*sin(clock+phase)*.084*physics.w);
		float radius=(.086+.118*id.y)*(.39+age*1.01);
		// Match the local Y orientation of Godot's QuadMesh UVs.
		float spin=ang+.48*age*swing+age*swing*3.26;
		point=p+rotation(spin)*((UV-.5)*vec2(1.,-1.))*radius;
		UV.x*=.25;
		tint=vec4(vec3(1.,.90,.97)+palette.w*vec3(.7,.4,.09),
			smoothstep(.0,.27,age)*(1.-smoothstep(.34,1.,age))*.84*palette.z*(.49+.37*id.w)*.78);
	}
	VERTEX=size*point;
}
void fragment(){
	vec4 out_color;
	if(k.x<1.5){
		vec2 step_size=(approach==1?1.:.25)*vec2(.25,.5);
		vec4 start_xy=(cells+quadrant.xyxy)*vec4(.25,.5,.25,.5);
		if(k.x<.5){
			vec4 p=clamp(src,vec4(.006),vec4(.994))*step_size.xyxy+start_xy;
			float w=texture(floor_map,p.xy).a;
			if(k.y>.001){
				w=mix(w,texture(floor_map,p.zw).a,k.y);
			}
			out_color=vec4(.121,.047,.121,(1.-w)*(approach==0?1.:palette.z));
		}else{
			out_color=paint_vapour(pigment,pigment,floor_map,floor_map,motion,air,loc.zw,
				vec4(start_xy.xy,step_size),vec4(start_xy.zw,step_size),src,vec4(loc.xy,flow),
				vec4(k.w,0.,0.,0.),vec4(k.z,k.y,0.,0.),
				vec4(physics.x,palette.z,hardness,palette.y),vec4(palette.w,physics.yzw),
				approach,0,false,palette.x<119.,match_motion);
		}
	}else if(k.x<13.5){
		out_color=texture(coil,UV)*tint;
	}else{
		out_color=texture(amber,UV)*tint;
	}
	COLOR=out_color;
}
