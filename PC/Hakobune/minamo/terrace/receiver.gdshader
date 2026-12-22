shader_type canvas_item;
render_mode unshaded;
// The contact print and the projected cast are geometry separate from the body.
// Reconstruct the visible stair tread / bridge planks, then follow sunlight up
// (or down on an uphill grade) to the calibration plane of the supplied sheet.
uniform sampler2D measure : filter_nearest, repeat_disable;
uniform sampler2D pavement : filter_nearest, repeat_disable;
uniform vec3 lens;
uniform vec3 foot;
uniform vec4 light;
uniform vec2 hour;
uniform float aperture;
uniform bool pilot;
uniform float fade;
uniform vec2 first_texel;
uniform float unit_length;
uniform vec2 contact_span;
uniform bool silhouette;
uniform vec4 tile; // atlas dimensions and pivot in texels
const vec2 SHADOW=vec2(.61,1.06338493); // x, H + K * .42155884
const vec2 UV0=vec2(42.,24.50);
const vec2 WORLD=vec2(84.,47.25);
const vec2 ZW=vec2(63.75,.2490234375);
varying vec4 tint;
void vertex(){tint=COLOR;}
void fragment() {
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec2 map=(p+UV0)/WORLD;
	vec4 terrain=texture(measure,map);
	float offset=dot(terrain.rg,ZW)-6.-foot.z;
	float allow=1.;
	if (abs(offset)>.69 || terrain.a*255.<26. || (terrain.b*255.>2.5 && terrain.b*255.<9.5 && abs(offset)>.08)){
		allow=0.;
		if (pilot && aperture>.005 && offset>.18) {
			vec2 d=p-foot.xy+vec2(0.,.75);
			allow=aperture*(1.-smoothstep(1.24,2.21,length(d*vec2(.79,1.08))));
			offset=dot(texture(pavement,map).rg,ZW)-6.-foot.z;
		}
	}
	allow*=1.-smoothstep(.61,.69,abs(offset));
	vec2 base=p-foot.xy+SHADOW*offset;
	// Jacobian of the original projection, independent of discontinuities
	// between neighbouring treads. UV is in unaltered atlas texels.
	vec2 dp=vec2(lens.z,0.);
	vec2 frame, span, dx, dy, local;
	if(TEXTURE_PIXEL_SIZE.y>.022){
		frame=vec2(0.);
		span=1./TEXTURE_PIXEL_SIZE;
		vec2 inv=span/contact_span;
		local=span*.5+base*inv;
		dx=dp*inv;
		dy=dp.yx*inv;
	}else{
		frame=first_texel;
		vec2 anchor=tile.zw;
		span=tile.xy;
		if(silhouette){
			base.y/=-.28830;
			base.x+=.7391*base.y;
		}
		local=anchor+base/unit_length;
		dx=dp/unit_length;
		dy=silhouette ? vec2(.7391,1.)*(dp.x/(-.28830*unit_length)) : dx.yx;
	}
	// No spill from the next frame when a long cast crosses the atlas border.
	vec2 edge=min(local,span-local);
	allow*=step(.0,min(edge.x,edge.y));
	vec2 uv=(frame+clamp(local,vec2(.5),span-.5))*TEXTURE_PIXEL_SIZE;
	vec2 du=dx*TEXTURE_PIXEL_SIZE;
	vec2 dv=dy*TEXTURE_PIXEL_SIZE;
	vec2 a=(du+dv)*.24, b=(du-dv)*.24;
	vec2 sx=du*.56, sy=dv*.56;
	vec4 ink=.25*(textureGrad(TEXTURE,uv+a,sx,sy)+textureGrad(TEXTURE,uv-a,sx,sy)
	  +textureGrad(TEXTURE,uv+b,sx,sy)+textureGrad(TEXTURE,uv-b,sx,sy));
	float power=mix(light.r,light.a,hour.x);
	COLOR=tint*ink;
	COLOR.a*=mix(.28,1.,power)*(1.-.34*hour.y)*allow*fade;
}
