// All three views and both draw paths share the same transfer function.
const vec2 MID = vec2(0.5,0.7008928571);
const vec2 PAD = vec2(.006);
vec2 cell_uv(vec2 p,vec4 box){
	return box.xy+clamp(p,PAD,1.0-PAD)*box.zw;
}
vec4 lerp_alpha(vec4 a,vec4 b,float t){
	float alpha=mix(a.a,b.a,t);
	return vec4(mix(a.rgb*a.a,b.rgb*b.a,t)/max(alpha,.0005),alpha);
}
vec2 static_motion(vec2 q,vec2 direction,float t,vec4 p_roll,vec4 p_beat,vec4 p_profile2){
	float ahead=dot(q,direction);
	float tail=smoothstep(.01,.41,-ahead);
	float m=smoothstep(.038,.125,length(q));
	float wobble=sin(11.0*q.x+19.0*q.y-8.0*t);
	// Reconstruct the body about the true gaze. The shoulders and the
	// downstream edge react at different rates without moving the face.
	q*=1.0+vec2(.13,.29)*p_beat.y;
	q.y*=1.0+p_beat.x*.18*m;
	q+=direction*tail*(.076*p_beat.x+.132*p_beat.z+.018*p_roll.w*p_profile2.w);
	q+=vec2(.046*wobble,.037*sin(q.x*26.0+t*13.0))*p_beat.w*m;
	q.x+=.024*p_roll.w*sin(q.y*9.0+t*2.0)*m;
	q.y+=p_beat.z*m*q.y*.22;
	q-=vec2(-q.y,q.x)*p_roll.z*.61;
	q/=1.0+.23*p_roll.z;
	return q;
}
vec4 paint_vapour(
	sampler2D p_texture,sampler2D p_next_page,sampler2D p_guide,sampler2D p_next_guide,sampler2D p_paths,sampler2D p_air,
	vec2 p_uv,vec4 p_cell0,vec4 p_cell1,vec4 p_pivots,vec4 p_anchor,vec4 p_beat,vec4 p_roll,
	vec4 p_profile,vec4 p_profile2,int p_method,int p_substance,bool p_show_field,bool p_far_view,bool p_follow_surface){
	vec2 heading=p_anchor.zw;
	vec2 leeward=vec2(-heading.y,heading.x);
	float time=p_roll.x*p_profile.x;
	float mix_frame=p_roll.y;
	float scatter=p_roll.z;
	vec2 local=p_uv-p_anchor.xy;
	if(p_method==1){local=static_motion(local,heading,time,p_roll,p_beat,p_profile2);}
	vec2 a=local+p_pivots.xy;
	vec2 b=local+p_pivots.zw;
	if(p_follow_surface && mix_frame>.001){
		vec2 u=(a+b)*.5;
		vec2 residual=(texture(p_paths,cell_uv(u,p_cell0)).rg*255.0-128.0)*(.002622767857/3.2);
		a-=residual*mix_frame;
		b+=residual*(1.-mix_frame);
	}
	vec4 col=vec4(0.);
	if(p_method==3){
		// Distant flock option. Keep both frames, eye stabilization and
		// the exact floor pin. One lookup drives both edge and inner flow.
		vec2 phase=vec2(-.026*time,.095*time)+.12*time*heading*p_beat.x;
		vec3 n=texture(p_air,p_uv*1.84+phase).rgb;
		float outside=smoothstep(.0064,.045,dot(local,local));
		vec2 shift=outside*((n.xy-.5)*p_profile.w*1.49+heading*.015*p_beat.x);
		vec4 body0=texture(p_texture,cell_uv(a+shift,p_cell0));
		vec4 body1=texture(p_next_page,cell_uv(b+shift,p_cell1));
		col=lerp_alpha(body0,body1,mix_frame);
		col.rgb+=outside*(n.b-.4)*vec3(.097,.085,.113)+vec3(.14,.08,.055)*(p_beat.y+p_beat.z);
	}else if(p_method==0 && !p_show_field){
		vec4 base=texture(p_texture,cell_uv(a,p_cell0));
		col=base;
		if(mix_frame>.001){
			col=lerp_alpha(base,texture(p_next_page,cell_uv(b,p_cell1)),mix_frame);
		}
	}else{
		vec3 track=texture(p_guide,cell_uv(a,p_cell0)).rgb;
		if(mix_frame>.001){
			track=mix(track,texture(p_next_guide,cell_uv(b,p_cell1)).rgb,mix_frame);
		}
		vec2 tangent=(track.rg*255.0-128.0)/126.0;
		float eddy=track.b;
		// Mask out the gaze and central core. Outside the silhouette the
		// wind is extrapolated so an edge can move in either direction.
		float protect=smoothstep(.07,.18,length(local));
		float shape=max(eddy,protect*.59)*(.27+.73*protect);
		vec2 sunflow=vec2(.021,-.070);
		vec2 drift=(sunflow-.121*heading*p_beat.x);
		float rough=abs(p_beat.w);
		vec2 q=p_uv+vec2(.12,-.3)*p_roll.z;
		vec3 n=texture(p_air,q*1.37-time*drift+vec2(.23,.41)).rgb;
		vec2 path=normalize(tangent+vec2(.001,-.0008));
		float cycle=fract(time*.49);
		// Two advected samples half a phase apart avoid a seam at phase 1.
		vec2 uv=q*2.56+(.13*n.rg)+vec2(-.048,.083)*time;
		vec2 impulse=.49*tangent;
		vec3 ink_a=texture(p_air,uv-impulse*cycle).rgb;
		vec3 ink_b=texture(p_air,uv-impulse*fract(cycle+.5)).rgb;
		vec3 ink=mix(ink_a,ink_b,abs(2.*cycle-1.));
		vec2 curl=n.rg-.5+.41*(ink.gr-.5);
		float twist=(ink.b-.5)*.7;
		vec2 spin=vec2(-tangent.y,tangent.x);
		vec2 disp=p_profile.w*(curl*1.06+spin*twist+path*(n.b-.5)*.67);
		disp+=heading*p_beat.x*(.012+.014*n.b);
		disp+=(n.br-.5)*rough*.057;
		disp-=p_profile2.w*leeward*p_roll.w*(n.g-.5)*.031;
		if(p_method==1){disp+=p_profile.w*curl*.51;}
		if(p_substance==1){
			disp.y+=.062*n.b*(.68+.62*sin(time*4.+p_uv.x*25.));
			disp.x+=sin(p_uv.y*17.+time*4.3)*.012;
		}
		if(p_substance==2){
			disp.x-=n.r*.043+sin(p_uv.y*13.+time)*.034;
			disp.y-=(p_uv.y-.54)*.17;
		}
		if(p_substance==3){
			disp.y+=.014*sin(time*4.1-p_uv.x*30.)+.009*sin(time*2.1+p_uv.y*31.);
			disp.x+=.012*sin(p_uv.y*23.+time*2.);
		}
		disp*=shape*(1.+.45*scatter)*(p_far_view?.75:1.);
		vec4 base=texture(p_texture,cell_uv(a+disp,p_cell0));
		col=base;
		if(mix_frame>.001){
			col=lerp_alpha(base,texture(p_next_page,cell_uv(b+disp,p_cell1)),mix_frame);
		}
		float flow=(ink.r-.5)*.11+(n.b-.5)*.10;
		float gleam=smoothstep(.64,.96,ink.g)*.094;
		float ribbon=1.-smoothstep(.0,.094,abs(ink.b*.69+n.r*.31-.55));
		col.rgb+=shape*(vec3(.9,.70,1.)*(flow+gleam)+vec3(.082,.047,.060)*ribbon);
		float soft=col.a*(1.-col.a);
		float density=(p_profile.z-.5)*1.55*(col.a-.51)+shape*(1.31*ink.g+.74*n.r-1.03);
		col.a=clamp(col.a+density*soft,0.,1.);
		col.a*=mix(1.,p_profile.y,.34+protect*.66);
		if(p_method==1){
			float loss=clamp(.77+.37*ink.r+.35*n.r-eddy*.49-.17*protect,.26,1.20);
			col.a*=1.-smoothstep(loss-.36,loss+.16,scatter*1.41);
		}
		// Other substances are opt-in studies. Keep the shadow inside the
		// face, leave both eye sockets alone and use surface coordinates so
		// bands emerge from folds, instead of painting the sprite uniformly.
		if(p_substance==1){
			float fire=dot(col.rgb,vec3(.48,.34,.18));
			float moving=sin(24.*p_uv.y+4.*time+7.*n.b+3.*tangent.x);
			float heat=clamp(fire+.11*(ink.b-.4)+.045*moving,0.,1.);
			vec3 hot=mix(vec3(.16,.018,.16),vec3(.89,.177,.13),smoothstep(.11,.58,heat));
			hot=mix(hot,vec3(1.,.61,.13),smoothstep(.45,.79,heat));
			hot=mix(hot,vec3(1.,.94,.63),smoothstep(.73,.99,heat));
			float exposed=smoothstep(.13,.52,fire)*smoothstep(.035,.19,length(local));
			col.rgb=mix(col.rgb,hot,.80*exposed);
			col.rgb+=vec3(.55,.31,.06)*p_profile2.x*shape*(.50+.31*ink.b+.44*ribbon);
			col.a*=1.-.22*shape*ink.g;
		}else if(p_substance==2){
			// Long streaks drift through thinner layers of the same shape.
			float band=sin(p_uv.y*28.+n.g*3.1+time*1.8+3.8*p_uv.x);
			float mist=clamp(.20+.71*protect+.065*band,0.0,1.0);
			vec3 milk=mix(col.rgb,vec3(col.b*.74,col.r*.84,col.b),.83);
			col.rgb=mix(col.rgb,mix(milk,vec3(.88,.87,.95),.32+.07*band),mist);
			col.a*=1.-.41*shape*(ink.g+.135*band);
		}else if(p_substance==3){
			// A cold lower edge and thin travelling sky reflections. The
			// highlight is gated twice to keep a hand-painted, matte finish.
			float light=dot(col.rgb,vec3(.47,.28,.25));
			float pool=smoothstep(.035,.157,length(local))*smoothstep(.07,.43,light);
			float crest=abs(sin(time*2.2+p_uv.y*37.+4.*ink.r+n.g*2.8+2.*tangent.y));
			float spec=(1.-smoothstep(.04,.33,crest))*smoothstep(.47,.78,light);
			vec3 blue=mix(vec3(.11,.07,.27),vec3(.11,.50,.72),smoothstep(.10,.61,light));
			blue=mix(blue,vec3(.47,.92,.92),smoothstep(.53,.82,light));
			blue=mix(blue,vec3(.96,1.,.955),smoothstep(.77,.995,light));
			col.rgb=mix(col.rgb,blue,pool*.86);
			col.rgb+=vec3(.66,.92,1.)*(spec*.43+.095*ribbon)*pool;
			col.a+=soft*.24;
		}
		col.rgb+=vec3(1.,.50,.24)*p_profile2.x*(.12+shape)*gleam;
		col.rgb+=vec3(.13,.054,.086)*p_beat.y*(.26+eddy)+vec3(.15,.11,.085)*p_beat.z*shape;
		col.rgb+=vec3(.16,.061,.032)*rough*rough;
		if(p_show_field){col=vec4(track,col.a);}
	}
	return vec4(clamp(col.rgb,vec3(0.),vec3(1.)),col.a);
}
