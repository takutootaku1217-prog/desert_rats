shader_type canvas_item;
render_mode unshaded;
// A person has an orthographic height and a facing in metres. From each wet
// pixel, test the reflected ray (R) or the sun ray (G) up to that height.
// reach is measured over the water, in 1/40 m increments. A rail occludes
// only the samples behind the rail, not the entire reflected figure.
uniform sampler2D measure : filter_nearest, repeat_disable;
uniform sampler2D reach : filter_nearest, repeat_disable;
uniform vec3 foot;
uniform vec3 lens;
uniform vec2 hour;
uniform vec3 intensity;
uniform vec2 cell;
uniform vec4 visible_tile;
uniform vec4 imprint;
uniform float scale_texel;
uniform float cast_step;
uniform bool silhouette;
uniform float ticks;
uniform bool waves;
const float H=.82538823616;
const vec2 CAST=vec2(.61,1.06338493);
varying float shadow;
void vertex(){shadow=COLOR.r;}
void fragment(){
	vec2 p=(FRAGCOORD.xy-lens.xy)*lens.z;
	vec2 map=(p+vec2(42.,24.5))/vec2(84.,47.25);
	float wet=round(texture(measure,map).a*255.);
	vec2 uv2=(p+vec2(16.,7.))/vec2(28.,32.);
	vec2 limits=texture(reach,uv2).rg*6.375;
	vec2 q=p-foot.xy;
	float w=sin(p.y*16.7-p.x*2.78-ticks*2.45);
	float xa=sin(p.y*8.17+p.x*1.83-ticks*1.32);
	float h=sin(p.y*31.1+p.x*4.37+ticks*2.56);
	float ripple=waves ? .45*w+.33*xa+.22*h : 0.;
	if (waves){
		q.x+=.069*w+.064*h+.038*xa;
		q.y+=.048*ripple;
	}
	float g=lens.z;
	vec2 local,span,du,dv;
	float bound=0.;
	if(shadow>.5){
		q-=CAST*foot.z;
		bound=smoothstep(foot.z-.22,foot.z+.14,limits.g);
		if(silhouette){
			q.y/=-.28830;
			q.x+=.7391*q.y;
		}
		span=imprint.xy;
		local=q/cast_step+imprint.zw;
		du=vec2(g/cast_step,0.);
		dv=silhouette ? vec2(.7391,1.)*(-du.x/.28830) : du.yx;
	}else{
		q.y=2.*H*foot.z-q.y;
		float surface=foot.z+max(0.,-q.y/H);
		bound=smoothstep(surface-.032,surface+.107,limits.r);
		span=visible_tile.xy;
		local=q/scale_texel+visible_tile.zw;
		du=vec2(g/scale_texel,0.);
		dv=-du.yx;
	}
	vec2 edge=min(local,span-local);
	vec2 tex=(span*cell+clamp(local,vec2(.5),span-.5))*TEXTURE_PIXEL_SIZE;
	vec2 along=du*TEXTURE_PIXEL_SIZE;
	vec2 down=dv*TEXTURE_PIXEL_SIZE;
	// Elongated ripple in physical units. No sprite edits or new colour maps.
	vec2 blur=along*.021/max(g,.001);
	vec4 pat=.5*textureGrad(TEXTURE,tex,along,down)
		+.25*(textureGrad(TEXTURE,tex+blur,along,down)+textureGrad(TEXTURE,tex-blur,along,down));
	float gate=(wet==25. ? 1.:0.)*bound*intensity.z*step(1.,min(edge.x,edge.y));
	if(shadow>.5){
		COLOR=vec4(.036,.123,.178,pat.a*gate*.57*intensity.x*(1.-.76*hour.y));
	}else{
		vec3 cool=pat.rgb*vec3(.54,.72,.74)*(.8+.18*intensity.x)+vec3(.004,.082,.136);
		cool=mix(cool,cool*vec3(.25,.43,.66)+pat.rgb*intensity.y*.47,hour.y);
		float glint=1.-smoothstep(.67,.99,ripple);
		COLOR=vec4(cool,pat.a*.438*gate*glint*(1.-.31*xa));
	}
}
