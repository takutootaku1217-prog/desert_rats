shader_type canvas_item;
render_mode unshaded;
// Fourteen different eddies in one draw. Every crest has a narrow
// opaque band and a pair of feathered edges measured in world metres.
uniform vec4 centres[14]; // wake xy, age, starting angle
uniform vec3 water_ink;
vec2 sample_arc(vec2 centre,vec2 axes,float theta) {
	return centre + axes*vec2(cos(theta),sin(theta));
}
void vertex(){
	vec4 flow=centres[int(UV.x)];
	float age=flow.z;
	// Each row has four vertices from the inner skirt to the outer skirt.
	int row=int(UV.y);
	int column=VERTEX_ID%4;
	float step_angle=.239;
	float theta=flow.w+step_angle*float(clamp(row-1,0,16));
	vec2 axes=(vec2(.457,.172)+vec2(.74,.284)*age)*(.5+age);
	vec2 p=sample_arc(flow.xy,axes,theta);
	vec2 before=normalize(p-sample_arc(flow.xy,axes,theta-step_angle));
	vec2 after=normalize(sample_arc(flow.xy,axes,theta+step_angle)-p);
	vec2 dir=row<2?after:(row>16?before:normalize(before+after));
	vec2 n=vec2(dir.y,-dir.x);
	// Elliptical arcs are convex. Compensate for adjacent strip angles.
	if(row>=2&&row<=16)n*=min(3.,1./max(.01,dot(dir,before)));
	float along=row==0?-.0225:(row==18?.0225:0.);
	bool edge=column==0 || column==3;
	float d=(edge?.0315:.009)*(column>=2?-1.:1.);
	VERTEX=p+d*n+dir*along;
	COLOR=vec4(water_ink,edge||row==0||row==18?0.:.423*sin(PI*age));
}
