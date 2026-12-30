shader_type canvas_item;
render_mode unshaded;
varying vec4 meta;
varying vec4 paint;
uniform float far_scale=0.;
void vertex(){
    meta=INSTANCE_CUSTOM;
    paint=COLOR;
}
float sat(float f){return clamp(f,0.,1.);}
void fragment(){
    vec2 a=UV*2.-1.;
    vec2 d=abs(a);
    float r2=dot(a,a);
    float section=meta.x;
    vec3 mint=mix(vec3(.32,.973,.523),vec3(.902,1.,.481),meta.y);
    vec3 sugar=mix(vec3(.95,1.,.873),vec3(1.,.997,.834),meta.y);
    vec3 ice=vec3(.03,.615,.339);
    float light=0.;
    float surround=0.;
    float shade=0.;
    float gold=0.;
    if(section<.2){
        // A four-point star made of four concave arcs, with a tiny warm lozenge inside.
        float form=pow(d.x,.39)+pow(d.y,.39);
        float aa=clamp(fwidth(form)*.29,.034,.29);
        float brush=1.-smoothstep(.94-aa,1.07+aa,form);
        float diag=1.-smoothstep(.068,.189+aa*.21,(d.x+.93*d.y));
        float centre=1.-smoothstep(.031,.139,r2*5.);
        float glint=exp(-29.*min(d.x,d.y))*exp(-2.71*r2);
        shade=(1.-smoothstep(1.06,1.39+aa,form))*(.42+.44*far_scale);
        surround=exp(-4.82*r2)*.42+exp(-10.5*r2)*.23+glint*.49;
        light=brush+.71*diag+centre*.27+.27*glint;
        gold=brush*.96+.48*centre;
    }else if(section<.47){
        float len=1.-smoothstep(.022,.97,d.y);
        float core=1.-smoothstep(.0,.074+.061*far_scale+.102*len,d.x);
        float end=smoothstep(-1.,-.38,a.y)*(1.-smoothstep(.41,1.,a.y));
        light=core*len*(.79+.28*end);
        surround=exp(-12.*d.x*d.x)*len*.65;
        shade=exp(-5.6*d.x*d.x)*len*(.21+.35*far_scale);
        gold=core*end*.83;
    }else if(section<.75){
        float pearl=length(a);
        float facet=mix(pearl,d.x+d.y,.76*meta.z);
        light=1.-smoothstep(.086,.237+.14*far_scale,facet);
        surround=.71*exp(-8.4*r2);
        gold=light*.92;
        shade=exp(-6.67*r2)*.51;
    }else{
        // Soft little concentrations of light on the surface under the feet.
        float ground=exp(-5.25*r2);
        light=ground*.46;
        surround=ground*.97;
        gold=.55*exp(-14.*r2);
        shade=ground*.14;
    }
    float alpha=sat(light+surround+.74*shade)*(1.-smoothstep(.78,1.,max(d.x,d.y)));
    vec3 base=mix(ice,mint,sat(light*1.82+surround));
    base=mix(base,sugar,sat(.91*light+1.09*gold));
    COLOR=vec4(base,alpha)*paint;
}
