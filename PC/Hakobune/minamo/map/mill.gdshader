shader_type canvas_item;
render_mode unshaded;
// Front timbers on a projected 3D axle. The stone axle stand, leaves, brass cap
// and railing in front remain part of the original, untransformed mill.
float grain(vec2 q) {
	vec3 p = fract(vec3(q.xyx) * vec3(.1031, .1030, .0973));
	p += dot(p,p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}
float bar(float x, float half_width){
	return 1.0-smoothstep(half_width-.36,half_width+.36,abs(x));
}
vec2 space(vec2 xy){
	xy -= vec2(592.1,223.45);
	return vec2((xy.x+.057*xy.y)*1.519, xy.y);
}
vec3 axle(vec2 uv, vec3 orig,float t){
	vec2 p=space(uv);
	float r=length(p);
	float phase=t*.227;
	float theta=atan(p.y,p.x);
	float each=6.28318530718/12.0;
	float arc=mod(theta+phase+each*.5,each)-each*.5;
	float light=clamp(0.68-dot(p,vec2(.55,.5))/100.,.45,1.55);
	float sideways=sin(arc)*r;
	float rivet=length(vec2(sideways,r-67.0));
	float cells=grain(floor(vec2(r,sideways*2.)));
	float g=grain(floor(uv*1.2));
	float a=theta + phase;
	vec3 behind=vec3(.068,.057,.076)+.04*g;
	float distance_beam=sin(a*6.+.74)*r*.165;
	behind+=bar(distance_beam,4.)*vec3(.13,.065,.025);
	behind+=bar(r-54.,3.)*vec3(.07,.06,.032);
	behind+=bar(r-54.,1.)*vec3(.15,.19,.12);
	behind*=light;
	behind+=vec3(.10,.13,.108)+vec3(.085,.027,.001)*sin(r*.12);
	behind+=vec3(.103,.13,.146)*smoothstep(62.,94.,r);
	vec3 wood=vec3(.625,.293,.077);
	wood += vec3(.09,.04,.02)*(cells-.5);
	wood *= 1.0+.09*sin(sideways*2.3) + .06*floor(sideways);
	wood *= light;
	wood+=vec3(.072,.033,.014);
	wood=mix(wood,vec3(.98,.67,.20)*light,bar(sideways+4.3,1.0));
	wood=mix(wood,vec3(.15,.06,.024)*light,step(3.35,sideways));
	wood=mix(wood,vec3(.74,.53,.18)*light,bar(r-59.,1.5));
	wood=mix(wood,vec3(.095,.04,.024),step(6.0,abs(sideways)));
	wood=mix(wood,vec3(.105,.064,.044),bar(rivet,2.4));
	wood=mix(wood,vec3(.9,.69,.31)*light,bar(rivet,1.1));
	vec3 col=mix(behind,wood,bar(sideways,6.3));
	float hatch=mod(a*3.82+.31,1.);
	float corrosion=grain(floor(vec2(r*.72,hatch*6.)));
	vec3 rim=mix(vec3(.129,.393,.363),vec3(.54,.254,.11),smoothstep(.3,.66,corrosion+.09*sin(a*13.0)));
	rim*=light*(.86+g*.26);
	rim*=1.0-.56*bar(hatch-.04,.045);
	rim=mix(rim,vec3(.15,.065,.03),bar(r-79.,1.75));
	rim=mix(rim,vec3(.95,.54,.13)*light,bar(r-80.,.9));
	rim=mix(rim,vec3(.93,.54,.12)*light,bar(r-90.,1.3));
	vec2 screw=vec2(r-85.,sideways);
	rim=mix(rim,vec3(.15,.084,.062),bar(length(screw),3.2));
	rim=mix(rim,vec3(.96,.69,.22)*light,bar(length(screw+vec2(.3,.4)),1.85));
	col=mix(col,rim,smoothstep(76.,78.,r));
	col*=.94+.12*g;
	col+=vec3(.08,.05,.02)*(1.0-smoothstep(20.,50.,r));
	float gate=1.0-smoothstep(93.3,96.2,r);
	// Cap is slightly in front of the timber centre.
	float cap=length((uv-vec2(605.,226.))*vec2(1.21,1.));
	gate*=smoothstep(20.,22.,cap);
	gate*=smoothstep(9.,18.,r);
	if (uv.x>602.0 && uv.y>241.0)gate=0.;
	if (uv.x>619. && uv.y>222.)gate=0.;
	if (uv.x>633. && uv.y>232.)gate=0.;
	return mix(orig,col,gate);
}
void fragment(){
	vec2 px=UV/ TEXTURE_PIXEL_SIZE;
	vec3 rgb=texture(TEXTURE,UV).rgb;
	float t=TIME;
	if(px.x>=523.0 && px.y<324.){
		rgb=axle(px,rgb,t);
	}
	// Water off the crown, individual separated films with gravity.
	if(px.x>474. && px.x<557. && px.y>140. && px.y<356.){
		vec2 q=px-vec2(519.,140.);
		float xx=q.x-max(0.,63.-q.y)*.651-min(38.,max(0.,q.y-86.))*.252;
		float yy=q.y;
		float stream = smoothstep(0.,20.,yy)*(1.-smoothstep(199.,211.,yy));
		stream *= (1.-smoothstep(17.,25.,abs(xx+11.)))*smoothstep(-.011,.11,rgb.b-rgb.r+.043);
		float column=grain(vec2(floor(xx*1.24),.5));
		float rill=sin(9.0*sqrt(max(0.,yy+21.))-t*(7.7+column*3.9)+column*82.);
		rgb+=stream*vec3(.50,.56,.54)*(.66*smoothstep(.32,1.,rill)-.18);
	}
	COLOR=vec4(rgb,1.);
}
