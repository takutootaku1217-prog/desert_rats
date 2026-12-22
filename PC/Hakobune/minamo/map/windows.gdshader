shader_type canvas_item;
render_mode unshaded;
// Red = openings to the exterior, green = local lamps, blue = reflected
// light above a workbench. Only the world is sampled. The menu is drawn last.
uniform sampler2D view : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D openings : filter_linear, repeat_disable;
uniform bool fields = false;
uniform float hour_mix = 0.;
uniform float night_mix = 0.;
void fragment(){
	vec2 uv = SCREEN_UV;
	vec3 orig = texture(view,uv).rgb;
	vec3 matte = texture(openings,uv).rgb;
	float mid = dot(orig,vec3(.24,.59,.17));
	float cool = smoothstep(-.1,.18,orig.b-orig.r+.035);
	float warm = smoothstep(.16,.62,orig.r-orig.b)*smoothstep(.52,.93,orig.r);
	float glow = smoothstep(.34,.86,orig.g)*warm;
	float lamp = matte.g*(.933+.03*sin(TIME*2.1+uv.x*38.)+.017*sin(TIME*3.8+uv.y*19.));
	float key = min(1.,matte.b*.94+lamp*.73);
	float outfield = matte.r;
	float outdoors = outfield*(1.-(fields?.19:.84)*warm)*(1.-.66*lamp);
	vec3 golden = orig*vec3(1.,.756,.67)+vec3(.031,.014,.029);
	golden += vec3(.06,.064,.043)*mid;
	golden += vec3(.13,.034,.044)*outdoors*mid;
	golden += vec3(.10,.094,.075)*key*mid;
	vec3 inside = orig*vec3(.656,.573,.59)+vec3(.012,.017,.043);
	inside += vec3(.052,.037,.081)*mid;
	vec3 outside = mix(orig,vec3(mid),.26)*vec3(.148,.263,.524)+vec3(.018,.042,.114);
	outside += vec3(.01,.034,.073)*mid*cool;
	vec3 dusk=mix(inside,outside,outdoors);
	dusk += key*(orig*vec3(.287,.268,.205)+vec3(.024,.007,.002));
	dusk += glow*vec3(.125,.126,.102)*(1.-outdoors);
	vec3 night=mix(golden,dusk,night_mix);
	night += (orig*.46+vec3(.85,.58,.18))*lamp*(.12+glow*.22+.05*night_mix);
	COLOR=vec4(mix(orig,night,hour_mix),1.);
}
