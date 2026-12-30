shader_type canvas_item;
render_mode unshaded, blend_add;
// Reflected light underneath the soles. The fracture and travelling arcs are ink.
uniform float strength=.0;
void fragment(){
    vec2 p=UV*2.-1.;
    float cloud=max(0.,1.-dot(p,p));
    float glint=max(0.,1.-dot(p*vec2(1.02,1.96),p*vec2(1.02,1.96)));
    vec3 pigment=mix(vec3(.24,.035,.73),vec3(.85,.43,1.),glint*.64);
    COLOR=vec4(pigment,strength*(.70*cloud*cloud+.30*glint*glint*glint));
}
