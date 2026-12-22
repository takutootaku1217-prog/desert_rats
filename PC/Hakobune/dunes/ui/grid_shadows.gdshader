shader_type canvas_item;
// Fade the furthest tips of cast shadows only on the contact sheet.
// Individual images, feet and the open field are unaffected.
uniform bool table;
void fragment() {
	if (table) {
		vec2 delta = 192. * (fract(UV / (TEXTURE_PIXEL_SIZE * 192.)) - vec2(0.5,0.7008928571));
		vec2 q = vec2(delta.x / 53., delta.y / (delta.y > 0. ? 34. : 74.));
		float fade = smoothstep(.65,1.,length(q));
		COLOR.a *= 1. - fade;
	}
}
