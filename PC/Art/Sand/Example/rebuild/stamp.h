#pragma once
// A local brush bundle. The gouache face, broken edge and curved fur strokes can
// be placed independently in marks.py. Positive values are the lit bristles.
struct Stroke{
 int family=0;
 V ctr{},d{},e{},n{};
 float length=0,width=0,amount=0,bend=0;
 void load(istream& in){
    in>>family;
    for(auto a:{&ctr,&d,&e,&n})in>>a->x>>a->y>>a->z;
    in>>length>>width>>amount>>bend;
 }
 static float ink(float x,float y,float fx,float fy,float start,float space,float tilt){
    float u=(x-start)/fx;
    if(abs(u)>=1)return 0;
    float t=u*.5f+.5f;
    float v=fabsf(y-space-u*tilt);
    float w=fy*ss(.0f,.23f,t)*(1-t*.92f);
    return ss(w+.24f,w-.15f,v)*ss(1.f,.83f,abs(u));
 }
 float apply(V point)const{
   V q=point-ctr;
   float z=fabsf(dot(q,n));
   if(z>length*.945f)return 0;
   float x=dot(q,d)/length;if(abs(x)>1.67f)return 0;
   float y=(dot(q,e)+bend*length*(x*x-.33f))/width;
   if(fabsf(y)>3.32f)return 0;
   float grain=0;
   if(family==1){ // the three bristles of a lock
     grain=ink(x,y,1.12f,1.03f,-.08f,.0f,.08f)+ink(x,y,.68f,.70f,.29f,1.02f,.14f)*.67f
          -ink(x,y,.8f,.75f,.08f,-.97f,-.43f)*.84f+ink(x,y,.58f,.57f,.53f,-1.68f,-.19f)*.41f;
   }else if(family==2){ // broad angular stone chip on a light plane
     float u=abs(x+.31f*y);
     grain=ss(1.f,.72f,max(u+.35f*abs(y),fabsf(y-.12f*x)))*ss(1.2f,-.47f,x)
         +ink(x,y,.39f,.76f,.82f,-.99f,.21f)*.80f-ink(x,y,.93f,.64f,-.11f,.95f,.05f)*.68f;
   }else if(family==3){
     grain=ink(x,y,1.01f,.98f,.03f,.0f,.245f)+.68f*ink(x,y,.42f,.72f,.35f,.92f,-.19f);
   }else{
     grain=ink(x,y,.71f,.75f,.0f,-.2f,-.115f)-ink(x,y,.82f,.89f,-.36f,.83f,.18f)+ink(x,y,.4f,.57f,.44f,1.84f,-.22f);
   }
   return amount*ss(length*.9f,length*.28f,z)*clamp(grain,-1.f,1.f);
 }
};
