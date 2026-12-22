shader_type canvas_item;
render_mode unshaded;
// Nico's original coveralls, scarf, pack and hood. Restrict the treatment
// to Nico's atlas cells, never the haul icon, axe or shared effects.
vec4 cloth(vec4 v,vec4 nw,vec4 rim,vec4 under,vec2 uv,vec2 ts){
 vec2 p=mod(floor(uv/ts),vec2(160.,128.));
 vec3 c=v.rgb;
 float warmstep=clamp((p.y-58.)/30.,0.,1.);
 float dir=clamp((74.-p.x)*.037,0.,1.);
 float exposed=clamp((c.g-nw.g)*3.,0.,1.);
 float edge=1.-min(nw.a,rim.a);
 if(c.r<.28 && c.g>.20 && c.b>.22){
  float t=clamp((c.g-.26)*2.2+.20*dir+.17*exposed+.19*edge-.2*warmstep,.0,1.);
  c=mix(vec3(.045,.15,.224),vec3(.10,.48,.55),min(1.,t*1.42));
  c=mix(c,vec3(.41,.79,.72),max(0.,(t-.70)*3.0));
  if(p.y>60. && p.y<76. && under.g<.20){ c*=vec3(.76,.82,.94); }
 }else if(c.r>.32 && c.g<c.r*.74 && c.g>c.b*1.12){
  if(c.r>.75 && c.b<.21){
   c=mix(vec3(.76,.22,.08),vec3(1.,.77,.18),clamp((c.g-.24)*1.6+.33*exposed,0.,1.));
  }else if(p.y>57.){
   float l=clamp((c.r-.35)*1.75+dir*.23+.2*exposed-.13*step(under.r,.26),0.,1.);
   c=mix(vec3(.28,.13,.14),vec3(.72,.34,.16),min(l*1.42,1.));
   c=mix(c,vec3(1.,.73,.34),max((l-.65)*2.3,0.));
  }
 }else if(c.r>.6&&c.g>.38&&c.b>.25){
  c=mix(c,vec3(1.,.77,.50),.24+.30*exposed);
 }
 if(dot(c,vec3(.3333))<.14){ c=max(c,vec3(.086,.060,.11)); }
 if(c.g>.15)c+=vec3(.11,.078,.039)*edge;
 // Reinforce seams only on the simpler walk/idle body. Keep Niko's own
 // carried-crate and pickaxe poses, whose coat already has a gold trim.
 if(ts.x<.00073){
  float row=mod(floor(uv.y/ts.y/128.),8.);
  float lateral=(row==0.||row==4.)?0.:(row<4.?1.:-1.);
  float cx=64.+lateral*((row==2.||row==6.)?9.:5.);
  float x=p.x-cx;
  int f=int(floor(uv.x/ts.x/160.));
  float up=f==0?0.:(f%4==3?3.:(f%2==0?2.:0.));
  p.y+=up;
  if(p.y>=60. && p.y<82. && c.b>c.r && c.g>.19) c=mix(c,vec3(.05,.32,.37),.26);
  if(v.r<.28&&v.g>.20&&v.b>.22){
   if(p.y<57.) {
    float crown=clamp(1.-distance(p,vec2(56.,24.))*.040,0.,1.);
    c+=vec3(.11,.096,.044)*crown;
   }else if(p.y<77.){
    if(abs(x)<10. && p.y<72.){
     if(abs(x)<1.6)c*=.60;
     if(abs(x)<1.3 && (p.y==66.||p.y==70.))c=vec3(.99,.72,.34);
     if(abs(x+5.)<3. && p.y==66.)c=vec3(.29,.61,.64);
     if(abs(x+5.)<3. && p.y==67.)c=vec3(.065,.19,.24);
    }
    if(rim.g<.2&&p.y<70.)c+=vec3(.084,.15,.075);
    if(under.g<.17&&p.y>68.)c=vec3(.94,.61,.25);
   }
  }
  if(v.r>.44&&v.g<.42&&v.b<.19&&p.y>=72.&&p.y<=79.&&abs(x)<4.){
   c=abs(x)>2.||p.y==74.||p.y==78.?vec3(.97,.65,.25):vec3(.42,.20,.10);
  }
  if(p.y>=78.&&v.b>.2&&v.r<.25&&v.g<.25) c+=vec3(.066,.066,.089)*clamp(exposed+dir*.45,.1,1.);
  if(p.y>82. && v.r>.4 && v.b<.25){
   c+=vec3(.22,.13,.056)*exposed;
   if(under.r<.2)c*=vec3(.66,.59,.74);
  }
  if(p.y>69.&&v.r>.72&&v.g>.48&&v.b>.3)c=mix(vec3(.47,.21,.12),vec3(.9,.53,.2),dir*.57+exposed*.43);
  // Round the clipped bottom of the orange scarf on the walking atlas.
  float collar=row==0.?60.:(row==1.||row==7.?55.:(row==2.||row==6.?58.:(row==4.?56.:60.)));
  float neck=p.x-65.-lateral*3.;
  float turn=abs(neck)*.23;
  float fold=p.y-collar+floor(turn);
  if(abs(neck)<13. && fold>=2. && fold<8. && p.y>=collar) {
   if(fold>=7.)c=vec3(.21,.085,.12);
   else if(fold>=6.)c=vec3(.60,.18,.083);
   else if(fold>=4.)c=mix(vec3(1.,.43,.094),vec3(.69,.21,.057),.5+.5*lateral*sign(neck));
   else c=vec3(1.,.54,.12);
   if(neck< -5.&&fold==4.)c=vec3(1.,.73,.22);
  }
 }
 return vec4(c,v.a);
}
#define READ(q,s) cloth(texture(TEXTURE,(q)),texture(TEXTURE,(q)-(s)*2.0),texture(TEXTURE,(q)-(s)*vec2(2.,0.)),texture(TEXTURE,(q)+(s)*vec2(0.,2.)),(q),(s))
void fragment(){
 if(textureSize(TEXTURE,0)==ivec2(1440,2048)||textureSize(TEXTURE,0)==ivec2(1280,2048)||textureSize(TEXTURE,0)==ivec2(1280,1024)){
  vec2 s=TEXTURE_PIXEL_SIZE;
  // Smooth only minification. Preserve the hand-placed clusters when zoomed.
  vec2 d=clamp((fwidth(UV)/s-vec2(.86))*.42,vec2(0.),vec2(.42))*s;
  vec4 a=READ(UV-d,s);vec4 b=READ(UV+d,s);
  vec4 c=READ(UV+vec2(-d.x,d.y),s);vec4 e=READ(UV+vec2(d.x,-d.y),s);
  float w=a.a+b.a+c.a+e.a;
  COLOR=vec4((a.rgb*a.a+b.rgb*b.a+c.rgb*c.a+e.rgb*e.a)/max(w,.001),w*.25);
 }
}
