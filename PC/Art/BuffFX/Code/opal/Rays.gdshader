shader_type canvas_item;
render_mode unshaded;
uniform float tick=0.;
uniform float force=1.;
uniform float zoom=1.;
varying vec4 paint;
void vertex(){paint=COLOR;}
float sat(float p){return clamp(p,0.,1.);}
float wing(vec2 d,vec2 v,float size,float radius,float onset,float sustain){
    float run=dot(d,v);
    float t=tick-onset;
    float life=1.-smoothstep(1.4,sustain,t);
    float rise=smoothstep(-1.,2.8,t);
    float reach=size*(.24+.76*(1.-pow(1.-rise,2.)));
    float u=sat(run/reach);
    float tail=smoothstep(0.,.11,u)*(1.-smoothstep(.25,1.,u));
    float bar=abs(dot(d,vec2(-v.y,v.x)));
    float cut=radius*mix(.64,1.,rise)*(.11+.87*u)*(.61+.39*life)+.035;
    float shaft=(1.-smoothstep(.0,cut*1.25,bar));
    float slim=1.-smoothstep(.01,.6/zoom+cut*.16,bar);
    return (shaft+.44*slim)*tail*rise*life;
}
void fragment(){
    vec2 p=(UV-.5)*vec2(262.,-190.);
    vec2 d=p-vec2(21.,17.8);
    float t=tick;
    float focus=length(d);
    // A wide cool fan behind the original glass, anchored to the moving corner.
    float hot=smoothstep(3.,8.,t)*(1.-smoothstep(9.,24.,t));
    float air=smoothstep(4.,10.,t)*(1.-smoothstep(18.,54.,t));
    float kick=smoothstep(5.,8.,t)*(1.-smoothstep(10.,15.,t));
    float stays=.68+.32*hot;
    float fan=wing(d,vec2(-.87,-.493),154.,19.,4.,26.)*.94
              +wing(d,vec2(-.919,-.394),147.,30.,6.,35.)*.56
              +wing(d,vec2(-.727,-.687),132.,14.,6.,25.)*.64
              +wing(d,vec2(-.95,.312),146.,21.,7.,24.)*.69
              +wing(d,vec2(-.84,.543),118.,13.,5.,16.)*.34
              +wing(d,vec2(.726,.688),94.,20.,3.,39.)*.99
              +wing(d,vec2(.631,.776),87.,16.,6.,49.)*.71
              +wing(d,vec2(.875,.484),105.,8.,6.,24.)*.86
              +wing(d,vec2(.981,.193),112.,18.,5.,33.)*.71
              +wing(d,vec2(.49,.872),90.,11.,7.,24.)*.36
              +wing(d,vec2(.574,-.818),96.,15.,5.,25.)*.38
              +wing(d,vec2(-.098,.995),76.,8.,7.,20.)*.33;
    float fade=1.-smoothstep(.77,.998,2.*max(abs(UV.x-.5),abs(UV.y-.5)));
    float base=exp(-focus*.061)*(.63*hot+.32*air);
    float flare=fan*stays;
    vec3 rgb=mix(vec3(.031,.248,.819),vec3(.15,.71,1.),sat(.58*flare+base));
    rgb=mix(rgb,vec3(.79,.984,1.),sat(.33*hot*flare+kick*base));
    float alpha=(1.-exp(-1.01*(base+flare)))*fade*force;
    COLOR=vec4(rgb,alpha)*paint;
}
