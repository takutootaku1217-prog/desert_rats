shader_type canvas_item;
render_mode unshaded;
// Local illumination only. No screen texture and no full-screen bloom.
uniform float cold=0.;
uniform float age=0.;
varying vec4 hue;
void vertex(){hue=COLOR;}
void fragment(){
    vec2 p=(UV-.5)*2.;
    float r=length(p);
    float tight=exp(-dot(p,p)*17.);
    float soft=exp(-dot(p,p)*4.8);
    vec3 color=mix(vec3(.29,.962,.47),vec3(.061,.52,1.),cold);
    color=mix(color,mix(vec3(1.,.98,.679),vec3(.816,.995,1.),cold),tight);
    float breath=.86+.105*sin(.13*age+.51)+.07*cos(.18*age-.92);
    float gate=(1.-smoothstep(.72,1.,r))*breath;
    COLOR=vec4(color,gate*(tight*.47+soft*.43))*hue;
}
