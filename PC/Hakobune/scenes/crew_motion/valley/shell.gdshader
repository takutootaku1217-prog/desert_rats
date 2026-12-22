shader_type canvas_item;
render_mode unshaded;
// Material pass for the six east-facing poses bundled with this visit.
// Directional sheets, feedback, dust, reticles and labels are untouched.
uniform sampler2D chitin : source_color, filter_linear, repeat_disable;
vec2 iris(int col){
 if(col==0)return vec2(46.4,43.);
 if(col==1)return vec2(46.5,46.);
 if(col==2)return vec2(49.7,49.5);
 if(col==3)return vec2(45.,45.);
 if(col==4)return vec2(42.3,40.);
 return vec2(45.7,44.6);
}
void fragment(){
 if(textureSize(TEXTURE,0)==ivec2(384,64)){
  vec2 p=UV*vec2(384.,64.);
  int pose=int(p.x/64.);
  p.x=mod(p.x,64.);
  vec4 orig=texture(chitin,UV);
  vec3 rgb=orig.rgb;
  float bright=rgb.r;
  float hi=clamp((45.-p.y)*.04,0.,1.);
  float shade=clamp((bright-.12)*1.72 + hi*.16,0.,1.);
  vec3 armor=mix(vec3(.127,.073,.148),vec3(.53,.25,.35),clamp(shade*1.62,0.,1.));
  armor=mix(armor,vec3(.88,.48,.34),max(0.,shade-.63)*2.48);
  if(rgb.r>.43 && rgb.g>rgb.b*1.12){
   armor=mix(vec3(.57,.22,.15),vec3(1.,.844,.48),clamp((rgb.g-.25)*2.3,0.,1.));
  }
  float glint=texture(chitin,UV-vec2(.0026,.015625)).r;
  if(bright>.29 && glint<bright-.126 && p.y<46.){
   armor+=vec3(.17,.14,.065)*smoothstep(.13,.25,bright-glint);
  }
  vec2 d=p-iris(pose);
  float eye=length(d*vec2(.89,1.));
  if(eye<3.1){ armor=mix(armor,vec3(.19,.046,.076),1.-smoothstep(2.1,3.1,eye)); }
  if(eye<1.95){ armor=mix(vec3(1.,.89,.23),vec3(1.,.37,.054),smoothstep(.78,1.95,eye)); }
  if(length(d+vec2(.54,.54))<.76){ armor=vec3(1.,.994,.73); }
  COLOR=vec4(armor,orig.a);
 }
}
