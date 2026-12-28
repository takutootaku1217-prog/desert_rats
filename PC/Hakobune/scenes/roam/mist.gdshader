shader_type canvas_item;
render_mode unshaded;
uniform sampler2D survey : filter_linear, repeat_disable;
uniform vec2 origin;
uniform vec2 a;
uniform vec2 b;
uniform vec2 third;
uniform vec2 fourth;
uniform float mag;
uniform vec4 vista; // centre + inverse radii, authored from the traveller's position
uniform float daylight;
void fragment(){
	vec2 p=(UV-vec2(.5))*vec2(1280.,720.)/mag+origin;
	vec2 t=floor(p/6.)*6.;
	float k=texture(survey,p/vec2(12800.,7296.)).r;
	float d=min(distance(p,a),distance(p,b));
	d=min(d,min(distance(p,third),distance(p,fourth)));
	float ripple=sin(t.y*.035+sin(t.x*.012)*2.)*.5+cos(t.x*.023+t.y*.008)*.5;
	float memory=1.-smoothstep(.04,.66,k+ripple*.055);
	float edge=smoothstep(299.,403.,d+13.*ripple);
	// Room visibility is revealed by walking. Never use camera distance
	// to disclose an unvisited chamber across a blocked ridge.
	float w=max(memory,mix(.52,1.,memory)*edge);
	// A visible facade fills a larger field of view than a footstep.
	// Only the scenery pass is extended. Actor and loot checks still use
	// the original sight radius, recorded survey and entrance tests.
	if(daylight>.001){
		vec2 delta=(p-vista.xy)*vista.zw;
		w*=1.-daylight*(1.-smoothstep(.58,1.,dot(delta,delta)+ripple*.046));
	}
	vec3 ink=mix(vec3(.045,.123,.148),vec3(.137,.245,.257),.37+floor(ripple*3.)*.055);
	COLOR=vec4(ink,w);
}
