shader_type canvas_item;
render_mode unshaded;
varying vec2 stone;
uniform vec2 pitch=vec2(.5);
uniform float t=0.;
uniform float finish=0.;
uniform float layer=0.;
uniform float small=0.;
void vertex(){
    stone=VERTEX*pitch+vec2(0.,44.);
}
void fragment(){
    vec2 d=stone;
    float r=length(d);
    float milk=exp(-dot(d,d)/68.);
    float centre=exp(-dot(d,d)/21.);
    float prism=.5+.5*cos(.14*t-.19*d.x+.16*d.y);
    float peak=1.-smoothstep(.0,21.,t);
    vec4 base=COLOR;
    if(layer<.5){
        float bright=smoothstep(.64,.98,base.r);
        float body=smoothstep(.32,.92,base.g);
        float margin=1.-body;
        base.rgb=mix(base.rgb,vec3(.704,1.,.785),body*.16);
        base.rgb=mix(base.rgb,vec3(.005,.44,.26),margin*.45+.17*small*(1.-smoothstep(.31,.7,base.r)));
        base.rgb=mix(base.rgb,vec3(.998,.994,.748),.68*milk);
        base.rgb=mix(base.rgb,vec3(.942,1.,.838),.58*bright);
        float lip=exp(-.16*pow(length(d-vec2(-.62,-10.61))-6.45,2.)-.03*pow(d.x+2.59,2.));
        float glaze=exp(-.06*pow(d.x+d.y*.64+7.+.63*sin(.08*t),2.));
        base.rgb=mix(base.rgb,vec3(1.,1.,.95),.25*lip+.086*glaze+.071*centre);
        base.a*=.748+.092*prism+.15*bright+.062*milk+.052*peak;
    }else{
        float f=.972-.27*smoothstep(4.,14.,r);
        base.rgb=mix(base.rgb,vec3(1.,.96,.697),.275*milk);
        base.rgb=mix(base.rgb,vec3(1.,.996,.906),.91*centre);
        base.a*=f+.08*peak;
    }
    base.a*=1.-.12*finish;
    COLOR=base;
}
