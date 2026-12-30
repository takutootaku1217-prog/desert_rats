shader_type canvas_item;
render_mode unshaded;
uniform vec3 tint:source_color=vec3(0.7,0.88,1.);
void fragment(){
    vec2 uv = UV-vec2(.5,.58);
    float halo=exp(-dot(uv,uv)*6.8);
    vec3 base=mix(vec3(.031,.046,.10),vec3(.080,.112,.196),halo);
    vec2 horizon=(uv-vec2(0.,.24))*vec2(3.2,17.);
    vec3 shade=tint*(.037*halo+.080*exp(-dot(horizon,horizon)));
    COLOR=vec4(base+shade,1.);
}
