shader_type canvas_item;
render_mode unshaded;
// A low, green-white cushion under the spark stems. No circular wave.
uniform float age=0.;
uniform float afterglow=1.;
varying vec4 hue;
void vertex(){ hue=COLOR; }
float sq(float x){return x*x;}
float bed(vec2 p,float x,float w,float h){
    return exp(-sq((p.x-x)/w)-sq((p.y-.079)/h));
}
void fragment(){
    vec2 d=vec2((UV.x-.5)*2.,1.-UV.y);
    float u=age*.066;
    float slow=.74+.26*cos(u*.38);
    float halo=bed(d,0.,.58,.142)*.34;
    float rear=bed(d,.025,.56,.51)*.18;
    float light=bed(d,-.468,.149,.033)*(.89+.11*cos(u))+bed(d,.469,.155,.031)*(.78+.22*sin(u));
    float lower=bed(d,.0,.69,.012);
    float grove=bed(d,-.43,.094,.182)*(.43+.28*slow)
               +bed(d,.44,.12,.117)*.54
               +bed(d,-.31,.085,.292)*.41
               +bed(d,.27,.097,.25)*.31;
    float strength=(halo+slow*rear+grove*.44+light*.61+lower*.14)*afterglow;
    vec3 tint=mix(vec3(.082,.847,.338),vec3(.803,1.,.512),clamp(light+grove+.23*lower,0.,1.));
    float edge=smoothstep(.0,.058,d.y)*(1.-smoothstep(.81,.997,abs(d.x)));
    COLOR=vec4(tint,clamp(strength*edge,0.,.83))*hue;
}
