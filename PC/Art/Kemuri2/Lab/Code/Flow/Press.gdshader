shader_type canvas_item;
render_mode unshaded,blend_premul_alpha;
// One compound instance per animal. Put steering, two-bank circulation,
// pose interpolation and local UV drift on a small lattice. The fragment
// stage consumes only two neighbours from the same premultiplied page.
uniform sampler2D tables : filter_nearest,repeat_disable;
uniform sampler2D layout_map : filter_nearest,repeat_disable;
uniform sampler2D linework : filter_linear,repeat_disable;
uniform sampler2D noise_map : filter_linear,repeat_enable;
uniform int first=0;
uniform vec4 playhead;
uniform vec4 spec;
uniform vec4 style;
uniform vec4 order[3];
uniform vec4 puffs;
const vec2 pin=vec2(.5,.70089285714);
const float P=2.35/896.;
varying vec4 coord;
varying vec4 modulate_color;
varying flat float blend_rate;
vec4 row(int i,int j){return texelFetch(tables,ivec2(i,j),0);}
vec4 strip(int i,int j){return texelFetch(layout_map,ivec2(i,j),0);}
vec4 zone(int i){return strip(i%64,i/64);}
vec2 rect_uv(int i,vec2 st){
	vec4 s=strip(i%64,27+i/64);
	return s.xy+st*s.zw;
}
vec2 pair_pos(int i,int j,vec2 st,float k){
	vec4 r=mix(zone(i),zone(j),k);
	return r.xy+st*r.zw;
}
float lane_age(float time,int index){
	int j=index/2;
	vec4 c=order[j];
	float u=time*c.x+c.y;
	float w=u+style.y*(.028*sin(3.26*u+.73*float(j))+.021*sin(u*1.79+2.76*float(j)));
	return fract(w-float(index%2)*(spec.y+.026*style.y*sin(u*2.09+.5+float(j))));
}
mat2 pivot(float angle){
	float a=cos(angle),b=sin(angle);
	return mat2(vec2(a,b),vec2(-b,a));
}
void vertex(){
	int layer=int(floor(VERTEX.x*.5+.0001));
	int id=int(INSTANCE_CUSTOM.y+.5);
	int d=int(INSTANCE_CUSTOM.z+.5);
	int page=d*9;
	float phase=row(id,6).r;
	float clock=playhead.y+9.*phase;
	float age=fract(playhead.x+phase)*16.;
	int a=int(floor(age));
	int b=(a+1)%16;
	float t=fract(age);
	vec4 la=row(a,page),lb=row(b,page),ra=row(a,page+1),rb=row(b,page+1);
	vec2 pa=(la.xy+ra.xy)*.5*P,pb=(lb.xy+rb.xy)*.5*P;
	vec2 head=mix(pa,pb,t);
	vec3 action=mix(row(a,page+5),row(b,page+5),t).rgb;
	vec2 breeze=action.gb;
	float trail=action.x;
	float edge=spec.x;
	vec2 pos=vec2(0.);
	float opacity=1.;
	vec3 tint=vec3(1.);
	int index=1200+first+16*d;
	int left=0;int right=0;
	vec2 uv=UV;
	if(layer<2){
		int start=index+(layer==1?256:0);
		left=start+a;
		right=start+b;
		vec2 p=pair_pos(left,right,UV,t);
		pos=p-pin;
		if(layer==0){
			pos*=1.42;
			opacity=style.x;
		}else{
			vec2 rel=pos-head;
			float r=dot(rel,rel);
			float weight=smoothstep(.015,.086,r);
			float wa=lane_age(clock,4),wb=lane_age(clock,5);
			float billow=sin(wa*3.14159)+sin(wb*3.14159)-1.;
			pos+=weight*(vec2(.018*sin(2.2*clock+7.*rel.y),.024*cos(2.1*clock+8.*rel.x))-breeze*(trail*.044+.011*billow));
			vec3 n=textureLod(noise_map,p*1.82-clock*(vec2(.028,-.09)-.11*breeze*trail),0.).rgb;
			opacity=1.-smoothstep(.02,.16,r)*(.31+.20*n.g);
			tint+=weight*(n.b-.4)*vec3(.20,.17,.16);
			uv+=weight*((n.rg-.5)*.037+.021*breeze*trail);
		}
	}else if(layer<8){
		int lane=layer-2;
		int site=lane/2;
		int ix=d*6+lane;
		float q=lane_age(clock,lane);
		float eruption=smoothstep(.0,spec.z,q);
		float loss=smoothstep(1.-spec.w,1.,q);
		opacity=style.z*eruption*(1.-loss)*(site==0?.98:(site==1?.93:.94));
		if(opacity>.005){
			float key=q*24.;
			left=ix*25+int(floor(key));
			right=min(left+1,ix*25+24);
			t=fract(key);
			vec4 shape=strip(ix,54);
			vec2 delta=shape.xy+pair_pos(left,right,UV,t)*shape.zw;
			vec2 eye=(row(16,page).xy+row(16,page+1).xy)*.5*P;
			vec2 pt=delta+eye+pin;
			vec2 address=(clamp((pt-pin)/1.5+pin,vec2(.005),vec2(.995))+vec2(float(d),float(lane)))/vec2(8.,6.);
			vec2 advect=(textureLod(linework,address,0.).rg*255.-128.)/126.;
			float w=smoothstep(.006,.108,dot(delta,delta));
			pos=delta+head;
			if(site==0){pos.y+=.057*smoothstep(.08,.37,-delta.y);}
			if(site==2){pos-=delta*.10*w;}
			vec2 flutter=vec2(.026*sin(2.3*clock+7.*pt.y+float(lane)),.034*cos(2.6*clock+9.*pt.x+float(lane)));
			pos+=w*(flutter*order[site].w+delta*(.16*(q-.5))-breeze*(.085*trail*order[site].z));
			vec3 f=textureLod(noise_map,pt*2.+vec2(.057,.024)*clock-.49*advect*q,0.).rgb;
			float hard=smoothstep(-.32,.16,f.b+.29-.92*loss);
			float clear=smoothstep(.004,.018,dot(delta,delta));
			opacity*=hard*clear;
			tint+=(f.g-.47)*vec3(.23,.24,.16);
			uv+=style.w*(.033*(f.rg-.5)+advect*(f.b-.48)*.030);
		}
	}else if(layer>=14){
		bool second=layer==15;
		left=1712;right=1712;
		vec4 look=mix(row(a,page+2),row(b,page+2),t);
		vec4 eye=second?mix(ra,rb,t):mix(la,lb,t);
		opacity=second?look.w:look.y;
		bool tiny=edge<119.;
		vec2 radius=vec2(eye.z*(tiny?1.21:1.09),max(.98,eye.w)*(tiny?1.39:1.10));
		if(opacity>.002){pos=(eye.xy+pivot(second?-look.z:-look.x)*((UV-.5)*radius*8.))*P;}
	}else{
		int j=layer-8;
		int lane=(j*5+2)%6;
		vec4 r=row(id,j+72);
		vec4 paths=strip(d*6+lane,55);
		float theta=lane_age(clock,lane);
		float q=fract((playhead.z+phase*9.)*puffs.x*(.731+.46*r.w)+r.x);
		float ang=6.283185*(r.z+phase*.26);
		vec2 origin=mix(paths.xy,paths.zw,.12+.56*r.z+.19*sin(6.283185*(theta-.32)));
		pos=head+origin*.81+vec2(cos(ang),sin(ang))*(.043+q*q*.127);
		pos.y+=.033-q*puffs.y*(1.24+r.z);
		pos-=breeze*(.126*q*trail*puffs.w);
		pos+=pivot(ang+q*2.3)*((UV-.5)*vec2(1.,-1.))*(.104+.131*r.y)*(.49+.82*q);
		opacity=smoothstep(.0,.21,q)*(1.-smoothstep(.31,1.,q))*(.33+.31*r.w)*puffs.z;
		tint=vec3(.97,.88,.96);
		left=1713;right=1713;
	}
	uv=clamp(uv,vec2(0.),vec2(1.));
	coord=vec4(rect_uv(left,uv),rect_uv(right,uv));
	blend_rate=t;
	modulate_color=vec4(tint*opacity,opacity);
	VERTEX=pos*edge;
}
void fragment(){
	COLOR=mix(texture(TEXTURE,coord.xy),texture(TEXTURE,coord.zw),blend_rate)*modulate_color;
}
