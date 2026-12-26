shader_type canvas_item;
render_mode unshaded;
uniform sampler2D pigment : source_color, filter_linear, repeat_disable;

// Dual atlas interpolation. This shader always uses cell-local UVs. Even a
// stretched wisp is clamped to its own cell, including the last frame of a row.
uniform sampler2D next_page : source_color, filter_linear, repeat_disable;
uniform sampler2D guide : filter_linear, repeat_disable;
uniform sampler2D next_guide : filter_linear, repeat_disable;
uniform sampler2D paths : filter_linear, repeat_disable;
uniform bool follow_surface = false;
uniform sampler2D air : filter_linear, repeat_enable;
uniform vec4 cell0;
uniform vec4 cell1;
uniform vec4 pivots;           // eyes in the source cells
uniform vec4 anchor;           // xy eyes now, zw direction on the screen
uniform vec4 beat;             // trail, compression, release, impact
uniform vec4 roll;             // time, interpolation, disperse, stop
uniform vec4 profile;          // speed, density, edge, curl width
uniform vec4 profile2;         // emission, rise, lateral drift, inertia
uniform int method;            // 0 baked, 1 static, 2 hybrid, 3 opt-in smoke LOD
uniform int substance;
uniform bool show_field = false;
uniform bool far_view = false;

#include "res://Code/FlowInk.gdshaderinc"
// Keep fully transparent texels out of the fragment stage. Source atlas
// lengths and pivots are unchanged; no adjacent cells become visible.
uniform vec4 bounds=vec4(0.,0.,1.,1.);
void vertex(){
	vec2 q=mix(bounds.xy,bounds.zw,UV);
	VERTEX+=(q-UV)/TEXTURE_PIXEL_SIZE;
	UV=q;
}
// Between adjacent views, reconstruct the two surface coordinates from
// one virtual camera. Horizontal travel comes from the evaluated rotating
// mesh. Vertical travel is fixed by 2 * tan(22.5 degrees) * sin(elevation).
uniform sampler2D turn_map : filter_linear, repeat_disable;
uniform vec4 turn = vec4(0.);
vec2 arc(vec2 at){
	vec2 st=clamp(at,vec2(.021),vec2(.979));
	float r=texture(turn_map,(turn.yz+st)/vec2(8.,turn.w)).r;
	return vec2((r*255.-128.)*(.52/127.),(at.x-.5)*.467695)*turn.x;
}
void fragment(){
	vec4 sockets=pivots;
	bool spinning=abs(turn.x)>.5;
	if(spinning){
		float t=roll.y;
		vec2 exact=pivots.zw-pivots.xy;
		vec2 local=UV-anchor.xy;
		vec2 q=local+mix(pivots.xy,pivots.zw,t);
		vec2 v=arc(q);
		v=arc(q-(t-.5)*v);
		v=arc(q-(t-.5)*v);
		vec2 residual=(v-exact)*smoothstep(.01,.095,length(local));
		sockets.xy-=t*residual;
		sockets.zw+=(1.-t)*residual;
	}
	vec4 color=paint_vapour(pigment,next_page,guide,next_guide,paths,air,
		UV,cell0,cell1,sockets,anchor,beat,roll,profile,profile2,method,
		substance,show_field,far_view,follow_surface);
	if(spinning){
		float agreement=4.*roll.y*(1.-roll.y);
		color.a=mix(color.a,smoothstep(.16,.80,color.a),.67*agreement);
	}
	COLOR=color;
}
