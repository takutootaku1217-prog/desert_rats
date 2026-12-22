shader_type canvas_item;
render_mode unshaded;
// Match the exact frame selected by AnimatedSprite2D.  The 2x sprite has
// transparent gutters trimmed. Keep UVs, shadow, cues and FX independent.
uniform sampler2D detail : source_color, filter_linear, repeat_disable;
void fragment(){
 vec2 full = vec2(192.0);
 vec2 kept = vec2(160.0,144.0);
 vec2 atlas = vec2(textureSize(detail,0));
 vec2 tile = UV*(atlas/kept);
 vec2 p = fract(tile)*full-vec2(16.,20.);
 vec2 dp = clamp(fwidth(tile)*full*0.74,vec2(0.10),vec2(1.));
 vec2 nearest = floor(p+0.5);
 vec2 uv = floor(tile)*kept + nearest + clamp((p-nearest)/dp,vec2(-0.5),vec2(0.5));
 vec4 c=texture(detail,uv/atlas);
 if(any(lessThan(p,vec2(0.0))) || any(greaterThanEqual(p,kept))){c=vec4(0.);}
 COLOR=c;
}
