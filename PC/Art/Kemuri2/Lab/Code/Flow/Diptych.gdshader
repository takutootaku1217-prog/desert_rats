shader_type canvas_item;
render_mode unshaded,blend_disabled;
// Two pixel-exact copies of the same crop from the live terrain pass.
uniform sampler2D land : hint_screen_texture,filter_nearest,repeat_disable;
void fragment(){
 vec2 sample_at=SCREEN_UV;
 sample_at.x += SCREEN_UV.x < 0.5 ? 0.25 : -0.25;
 COLOR=textureLod(land,sample_at,0.0);
}
