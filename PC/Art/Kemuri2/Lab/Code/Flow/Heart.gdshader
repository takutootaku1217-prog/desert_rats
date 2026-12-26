shader_type canvas_item;
render_mode unshaded;
// The old ink transfer, path interpolation and sockets are preserved. We
// sample the same 8-direction plates. Displacement is evaluated on a grid,
// not by rotating a flattened portrait. Surface IDs stay in atlas space.
uniform sampler2D pigment : source_color, filter_linear, repeat_disable;
uniform sampler2D next_page : source_color, filter_linear, repeat_disable;
uniform sampler2D guide : filter_linear, repeat_disable;
uniform sampler2D next_guide : filter_linear, repeat_disable;
uniform sampler2D paths : filter_linear, repeat_disable;
uniform bool follow_surface = false;
uniform sampler2D air : filter_linear, repeat_enable;
uniform sampler2D sectors : filter_linear, repeat_disable;
uniform sampler2D field : filter_linear, repeat_disable;
uniform vec4 cell0;
uniform vec4 cell1;
uniform vec4 pivots;
uniform vec4 anchor;
uniform vec4 beat;
uniform vec4 roll;
uniform vec4 profile;
uniform vec4 profile2;
uniform int method;
uniform int substance;
uniform bool show_field = false;
uniform bool far_view = false;
uniform vec4 areas;            // two offsets for the #31 mesh-ID atlas
uniform vec4 center;           // pose reference xy, view, distortion
uniform vec4 pressure;             // broad pressure and ridge amplitudes
uniform vec4 hearth;           // grid, local dissolve, advect, opacity
uniform vec4 drifting;         // current phases, local clock
uniform vec3 parts;            // crown, chest, wake visibility
uniform vec4 bounds=vec4(0.,0.,1.,1.);
uniform sampler2D turn_map : filter_linear, repeat_disable;
uniform vec4 turn = vec4(0.);
#include "res://Code/FlowInk.gdshaderinc"
void vertex(){
	vec2 uv=mix(bounds.xy,bounds.zw,UV);
	vec2 point=uv-MID;
	vec2 v=uv-anchor.xy;
	float time=drifting.w;
	if (hearth.x>0.001 && method==3){
		float w=smoothstep(.015,.086,dot(v,v));
		point+=w*vec2(.018*sin(2.2*time+7.*v.y),.024*cos(2.1*time+8.*v.x));
		point-=w*anchor.zw*(beat.x*.044+.013*pressure.z+.012*roll.w);
	}else if (hearth.x>0.001){
		float ctl=smoothstep(.059,.224,length(v));
		float crown=smoothstep(.074,.385,-v.y);
		float lean=dot(v,anchor.zw);
		float trailing=smoothstep(.104,.377,-lean);
		float over=sin(2.651*time+9.5*v.y+5.7*v.x);
		float crossway=sin(-1.931*time+13.2*v.x-7.8*v.y);
		vec2 pulse=vec2(.015*over-.008*crossway, .012*crossway+.006*over);
		vec2 draft=vec2(.021*sin(2.345*time+6.5*v.y),-.030*pressure.x-.012*over)*crown;
		draft+=vec2(.008*sin(3.16*time+5.*v.y),.018*cos(3.46*time+12.*v.x))*trailing;
		draft-=trailing*anchor.zw*(.031*pressure.z+.045*beat.x+.021*roll.w);
		draft+=vec2(-v.y,v.x)*.095*cos(1.92*time+3.4*length(v))*pressure.w;
		draft+=v*(.12*beat.z-.065*beat.y+.32*roll.z);
		point+=ctl*(pulse+draft)*hearth.x;
	}
	VERTEX=point;
	UV=uv;
}
vec2 arc(vec2 at){
	vec2 st=clamp(at,vec2(.021),vec2(.979));
	float r=texture(turn_map,(turn.yz+st)/vec2(8.,turn.w)).r;
	return vec2((r*255.-128.)*(.52/127.),(at.x-.5)*.467695)*turn.x;
}
vec3 regions(vec2 p,vec2 corner){
	return texture(sectors,(corner+clamp(p,vec2(.010),vec2(.990)))/vec2(30.,39.)).rgb;
}
vec2 way(vec2 q,float view,float lane){
	vec2 u=clamp(MID+(q-MID)/1.5,vec2(.005),vec2(.995));
	return (texture(field,(u+vec2(view,lane))/vec2(8.,6.)).rg*255.-128.)/126.;
}
void fragment(){
	vec4 sockets=pivots;
	bool spinning=abs(turn.x)>.5;
	vec2 local=UV-anchor.xy;
	if(spinning){
		float t=roll.y;
		vec2 exact=pivots.zw-pivots.xy;
		vec2 q=local+mix(pivots.xy,pivots.zw,t);
		vec2 v=arc(q);
		v=arc(q-(t-.5)*v);
		v=arc(q-(t-.5)*v);
		vec2 residual=(v-exact)*smoothstep(.01,.095,length(local));
		sockets.xy-=t*residual;
		sockets.zw+=(1.-t)*residual;
	}
	if(method==3){
		// Zoomed-out swarms keep two adjacent poses, one roll of pigment
		// and the original eye path. Drop second-order surface transport.
		vec2 lift=vec2(.028,-.09)-.11*anchor.zw*beat.x;
		vec3 n=texture(air,UV*1.82-drifting.w*lift).rgb;
		float rim=smoothstep(.0041,.041,dot(local,local));
		vec2 dq=local+rim*((n.rg-.5)*.029+.014*anchor.zw*beat.x);
		vec4 a=texture(pigment,cell_uv(dq+sockets.xy,cell0));
		vec4 b=texture(next_page,cell_uv(dq+sockets.zw,cell1));
		vec4 composite=lerp_alpha(a,b,roll.y);
		composite.a*=1.-smoothstep(.02,.16,dot(local,local))*(.31+.22*n.g);
		composite.rgb+=rim*(n.b-.39)*vec3(.12,.079,.096)+vec3(.12,.081,.062)*(beat.y+beat.z);
		COLOR=composite;
	}else{
	vec3 w=regions(local+sockets.xy,areas.xy);
	if(roll.y>.001){w=mix(w,regions(local+sockets.zw,areas.zw),roll.y);}
	vec2 point=local+center.xy;
	float free=smoothstep(.064,.193,length(local));
	float time=drifting.w;
	// Site-specific flow maps also steer the exposed 39efde5 billows.
	float lane=w.z>max(w.x,w.y)?4.:(w.y>w.x?2.:0.);
	vec2 force=way(point,center.z,lane)*min(1.,dot(w,vec3(1.)));
	vec3 waves=texture(air,point*2.47+vec2(.032,.12)*time-force*.12).rgb-.5;
	vec2 gust=force*(.73*waves.r+.39*waves.b);
	gust+=vec2(-force.y,force.x)*waves.g*.74;
	vec2 source=UV+free*center.w*hearth.z*(gust*.052+waves.gb*.011);
	vec4 color=paint_vapour(pigment,next_page,guide,next_guide,paths,air,
		source,cell0,cell1,sockets,anchor,beat,roll,profile,profile2,method,
		substance,show_field,far_view,follow_surface);
	if(spinning){
		float agreement=4.*roll.y*(1.-roll.y);
		color.a=mix(color.a,smoothstep(.16,.80,color.a),.67*agreement);
	}
	// Local transfer from old outer wisps into the two rising banks. The
	// regions are parts of the actual 55-object mesh, not screen rectangles.
	float outer=dot(w,vec3(1.12,1.,1.17));
	float shell=clamp(dot(w*parts,vec3(1.10,.95,1.19)),0.,1.);
	float left=clamp(dot(w,1.-parts),0.,1.);
	float loss=waves.r*.65+waves.b*.48;
	float skim=clamp(shell*.97+loss*shell*.76,0.,1.);
	// Keep a shoulder underneath the passing spiral. The old rim can
	// disappear outboard, never at the root of the new fold.
	float far_bank=smoothstep(.226,.418,length(local));
	float rim=max(far_bank,1.-smoothstep(.16,.76,color.a));
	float exposure=mix(.32,.74,rim)*(.93+.13*pressure.y);
	float edge=mix(skim,smoothstep(.27,.96,skim),.49)*hearth.y*exposure;
	color.a*=1.-free*clamp(edge+left*1.22,0.,1.);
	color.rgb+=free*outer*hearth.z*vec3(.051,.027,.055)*waves.b;
	color.a*=mix(1.,hearth.w,free);
	if(roll.z>.001){
		float peel=.87-.29*free+.42*waves.r+.23*waves.g-.21*outer;
		color.a*=1.-hearth.y*smoothstep(peel-.16,peel+.33,roll.z);
	}
	COLOR=color;
	}
}
