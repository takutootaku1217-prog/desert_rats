shader_type canvas_item;
render_mode unshaded;
// Isolated world pass. The HUD never receives the grade. Local window pools
// are painted in screen space with three classes of light: emission, ground
// bounce and reflections on water. Daytime bypasses this pass completely.
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D lamps : filter_linear, repeat_disable;
uniform float hour_mix : hint_range(0.,1.) = 0.;
uniform float night_mix : hint_range(0.,1.) = 0.;
uniform sampler2D figure0 : filter_linear, repeat_disable;
uniform sampler2D figure1 : filter_linear, repeat_disable;
uniform sampler2D figure2 : filter_linear, repeat_disable;
uniform sampler2D figure3 : filter_linear, repeat_disable;
uniform sampler2D figure4 : filter_linear, repeat_disable;
uniform vec4 people[5];
uniform vec4 poses[5];
float silhouette(sampler2D strip,vec2 xy,vec4 foot,vec4 frame) {
	vec2 p=(xy-foot.xy)*foot.zw;
	if(p.x<0.0 || p.x>=1.0 || p.y<0.0 || p.y>=1.0){return 0.;}
	return texture(strip,frame.xy+p*frame.zw).a;
}
void fragment() {
	vec2 uv=SCREEN_UV;
	vec3 c=texture(scene,uv).rgb;
	vec3 pool=texture(lamps,uv).rgb;
	float darkness=night_mix;
	float sun_side=clamp(1.-distance(uv*vec2(1.,.67),vec2(.03,.017)),0.,1.);
	float sun=pow(sun_side,4.);
	float mid=dot(c,vec3(.25,.59,.16));
	float detail=dot(c,vec3(.9,-.24,-.2));
	float warm=smoothstep(.55,1.,c.r)*smoothstep(.3,.61,c.g)*smoothstep(.13,.38,c.r-c.b+.14);
	float window_mask=warm*pool.r;
	vec3 sunset=c * vec3(.92,.642,.582)+vec3(.036,.024,.082);
	sunset+=mid*vec3(.015,.03,.025);
	sunset+=sun*vec3(.414,.199,.029)*(.45+mid);
	vec3 blue=vec3(.029,.051,.152)+vec3(.228,.368,.56)*mix(c,vec3(mid),.19);
	blue+=vec3(.016,.044,.081)*mid;
	vec3 graded=mix(sunset,blue,darkness);
	// Rim light restores the values of the walkers after the night grade.
	// Limit this operation to small, moving footprints. Pupils and antennae
	// glow in their local colour, including the amber travel hood.
	float character=0.;
	if(uv.y>.35){
		vec2 pixel=uv*vec2(1280.,720.);
		character=max(character,silhouette(figure0,pixel,people[0],poses[0]));
		character=max(character,silhouette(figure1,pixel,people[1],poses[1]));
		character=max(character,silhouette(figure2,pixel,people[2],poses[2]));
		character=max(character,silhouette(figure3,pixel,people[3],poses[3]));
		character=max(character,silhouette(figure4,pixel,people[4],poses[4]));
	}
	float gleam=smoothstep(.12,.44,c.r-c.b)*smoothstep(.53,.83,c.r)*smoothstep(.38,.69,c.g);
	gleam=max(gleam,smoothstep(.18,.54,c.b-c.r)*smoothstep(.53,.86,c.g));
	graded=mix(graded,vec3(.015,.022,.069)+c*vec3(.807,.87,.917),character*(.57+.15*darkness));
	graded+=c*character*gleam*.40;
	graded+=sun*vec3(.172,.198,.255)*darkness;
	graded+=vec3(.045,.117,.14)*darkness*mid*exp(-88.*dot(uv-vec2(.397,.405),uv-vec2(.397,.405)));
	float twinkle=.925+.045*sin(TIME*2.25+uv.x*82.)+.03*sin(TIME*7.+uv.y*43.);
	float reflections=pool.b*(.65+.28*sin(uv.y*505.0+sin(uv.x*206.+TIME*1.8)+TIME*2.2));
	float incident=clamp(pool.g*.76 + pool.r*.18 + reflections*.56,0.,1.0);
	vec3 albedo=c*vec3(1.045,.785,.508);
	graded+=max(vec3(0.),albedo-graded)*incident*twinkle;
	graded+=vec3(.96,.405,.086)*mix(.30,.44,darkness)*window_mask*twinkle;
	graded+=vec3(.59,.263,.064)*.19*pool.r*twinkle;
	graded+=vec3(.64,.41,.21)*reflections*(mid*.59);
	// A warm LED remains bright even outside a window rectangle.
	float amber=smoothstep(.95,1.,c.r)*smoothstep(.775,.96,c.g)*smoothstep(.38,.52,c.r-c.b);
	graded+=vec3(.29,.169,.08)*amber*.71;
	COLOR=vec4(mix(c,graded,hour_mix),1.);
}
