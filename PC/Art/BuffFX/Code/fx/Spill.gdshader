shader_type canvas_item;
render_mode unshaded, blend_add;
// Diffuse, stationary floor bounce through the original shadow. No swept radius.
uniform vec3 hue;
uniform float weight=0.0;
void fragment(){
    vec2 p=UV*2.-1.;
    float d=dot(p,p);
    float low=max(0.,1.-d);
    float core=low*low*(.68+.32*low);
    COLOR=vec4(hue,core*weight);
}
