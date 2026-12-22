shader_type canvas_item;
render_mode unshaded;
void fragment(){
	// Apply to the hand-traced water surface only. Reflected window lines break
	// in little bands; no distortion on the banking, stairs or lilies.
	vec2 px=UV/TEXTURE_PIXEL_SIZE;
	float y=px.y;
	float t=TIME;
	float x=px.x;
	float p=.76*sin(y*1.03+x*.069+t*1.82);
	p+=.77*sin(y*.33-x*.084+t*2.14);
	p+=.42*cos(y*.548+x*.04-t*2.95);
	p+=.32*cos(y*1.372+x*.029+t*1.49);
	float band=cos(x*.078+y*1.534+t*2.1+sin(x*.123+t));
	float power=0.76+0.24*sin(.5*x);
	vec3 orig=texture(TEXTURE,UV).rgb;
	float gain=smoothstep(.01,.16,orig.g-orig.r+.03);
	vec3 col=texture(TEXTURE,UV+vec2(1.17*p,p*.47)*TEXTURE_PIXEL_SIZE).rgb;
	col+=vec3(.035,.054,.051)*(p+.2);
	col+=vec3(.78,.77,.6)*smoothstep(2.9,3.8,p+.95*band+orig.g*.6);
	COLOR=vec4(mix(orig,col,gain*power),1.0);
}
