shader_type canvas_item;
render_mode unshaded;
// Front and rear smoke are native cels. Advection only moves the light *within*
// each cel and ripples the edges. UVs are clamped to this exposure on the sheet.
uniform sampler2D flow : filter_linear, repeat_enable;
uniform vec4 crop;
uniform vec2 pitch=vec2(.5);
uniform float age=0.;
uniform float plane=0.;
uniform float strength=1.;
uniform float curl=1.;
uniform float tiny=0.;
varying vec2 pos;
varying vec4 vertex_color;
void vertex(){
    pos=VERTEX*pitch;
    vertex_color=COLOR;
}
void fragment(){
    vec2 px=TEXTURE_PIXEL_SIZE/pitch;
    vec2 p=vec2(pos.x+plane*13.,pos.y+44.);
    float t=age*.0166666667;
    float rush=.41*t+.37*(1.-exp(-5.*t))+.081*sin(t*5.7);
    vec2 q=p/vec2(65.,57.)+vec2(.063,-.043)*plane;
    vec3 a=texture(flow,q*.78+vec2(.44,-.84)*rush).xyz;
    vec3 b=texture(flow,q.yx*vec2(1.33,-1.12)+vec2(-.63,.25)*rush).xyz;
    vec2 delta=((a.xy-.5)*2.01+(b.yx-.5)*.73)*curl;
    vec2 coord=clamp(UV+delta*px*vec2(1.02,.85),crop.xy,crop.zw);
    vec4 ink=texture(TEXTURE,coord);
    // Surface wash under a hard, mostly unblurred upper edge.
    vec2 shift=px*vec2(.53,.29);
    vec4 gloss=texture(TEXTURE,clamp(coord-shift,crop.xy,crop.zw));
    vec4 diffuse=texture(TEXTURE,clamp(coord+shift.yx*1.78,crop.xy,crop.zw));
    float part=(.41*a.z+.59*b.z);
    float lid=smoothstep(.29,.91,ink.g);
    float spec=smoothstep(.31,.84,.53*a.b+.24*b.r+.23*lid);
    float light=smoothstep(.13,.86,ink.a)*spec;
    vec3 paint=mix(ink.rgb,gloss.rgb,.18);
    paint+=vec3(.14,.08,.024)*lid;
    paint=mix(paint,vec3(.69,.946,1.),light*.65);
    float film=ink.a*(.57+.43*part)+.167*gloss.a+.11*diffuse.a;
    film*=strength*(1.+.27*tiny);
    // Slight blue outer tint keeps the silhouette on light ground.
    paint=mix(paint,vec3(.058,.33,.93),tiny*.25*(1.-lid));
    COLOR=vec4(clamp(paint,vec3(0.),vec3(1.)),min(.965,film))*vertex_color;
}
