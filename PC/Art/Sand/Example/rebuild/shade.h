#pragma once
#include "gouache.h"
// Separate projected silhouette and contact. Heights are measured from the posed
// 3D mesh and never from the bounding box. No static footprint in the air.
Cel::Twin shade(const Model& m,float deg,int w,int samples){
 Camera c(deg,w);
 c.scale=w/1472.f;
 V source=unit(Z-c.u*.421f+c.h*(.421f*.39016f/K));
 c.sun=source;
 auto box=m.extent(c,w,true);
 Cel::Twin dst;dst.b.resize(w*w);dst.c.resize(w*w);
 float meters=1.f/c.scale;
 vector<V> keys(samples),feet(samples);
 vector<float> dx(samples),dy(samples);
 for(int i=0;i<samples;i++){
    float radius=sqrtf((i+.46f)/samples),a=i*SPIRAL;
    V disk=c.u*(cosf(a)*radius)+c.h*(sinf(a)*radius);
    keys[i]=unit(source+disk*.035f);
    feet[i]=unit(disk*.91f+Z*(1-.63f*radius));
    dx[i]=meters*.64f*(rnd(179*i+573)*2.f-1.f);
    dy[i]=meters*.68f*(rnd(701*i+319)*2.f-1.f)/K;
 }
 // Add a penumbra attached to the sole. The horizon of the top light alone
 // is too small under a front-facing paw. Accumulate MAX, never stack opacity.
 vector<float> contact(w*w);
 for(auto v:m.surface())if(v.z<22.f){
    float z=ss(22.f,.0f,v.z);
    float u=w*.5f+(dot(v,c.u)+5.1f)*c.scale;
    float t=w*628.f/896.f+(-K*dot(v,c.h)+3.8f)*c.scale;
    float wide=(species==1?15.8f:21.8f)*c.scale;
    float tall=wide*.705f;
    int y0=max(0,int(t-tall)),y1=min(w,int(t+tall+1.f));
    int x0=max(0,int(u-wide)),x1=min(w,int(u+wide+1.f));
    for(int j=y0;j<y1;j++)for(int i=x0;i<x1;i++){
       float r=sq((i+.5f-u)/wide)+sq((j+.5f-t)/tall);
       contact[j*w+i]=max(contact[j*w+i],z*ss(1.f,.095f,r));
    }
 }
 int fringe=int(ceilf(80*c.scale))+2;
 #pragma omp parallel for schedule(dynamic,6)
 for(int j=max(0,box.t-fringe);j<min(w,box.b+fringe);j++)for(int i=max(0,box.l-fringe);i<min(w,box.r+fringe);i++){
    float x=(i+.5f-w*.5f)/c.scale;
    float y=((628.f/896.f)*1472.f-(j+.5f)/c.scale)/K;
    V org=c.u*x+c.h*y-Z*.67f;
    float sum=0,count=0,near=0,under=0,narrow=0;
    for(int t=0;t<samples;t++){
       V p=org+c.u*dx[t]+c.h*dy[t];
       if(i>=box.l&&i<box.r&&j>=box.t&&j<box.b){
         Hit h=m.ray(p,keys[t]);if(h.i!=~0u){sum+=h.t;count++;}
       }
       if(abs(x)<454.f&&abs(y)<454.f){
          Hit a=m.ray(p,feet[t],1,.08f,130.f);
          if(a.i!=~0u){
            near+=ss(62,3,a.t);narrow+=ss(27,1,a.t);under+=ss(125,18,a.t);
          }
       }
    }
    near/=samples;narrow/=samples;under/=samples;
    float r=count/samples;
    float heel=contact[j*w+i];
    if(r<.001f&&under<.006f&&heel<.008f)continue;
    float meanZ=sum/max(1.f,count);
    float height=ss(30,454,meanZ);
    float tips=ss(303,528,meanZ);
    for(int b=0;b<2;b++){
       float area=ss(.055f+.05f*b,.945f-.05f*b,r);
       float core=ss(.053f,.59f,near*.72f+narrow*.58f);
       float outer=ss(.03f,.54f,under);
       float opacity=(area*.72f+r*.28f)*(.716f-.145f*height-.185f*tips);
       core=max(core,heel);outer=max(outer,heel);
       float dark=1.f-(1.f-core*.89f)*(1.f-.31f*outer);
       opacity=opacity+(1.f-opacity)*dark;
       V colour=mix(mix({65,28,39},{90,45,46},height),{49,16,29},s(core+.72f*outer));
       if(opacity>.014f)(b?dst.c:dst.b)[j*w+i]=pack(colour,min(.965f,opacity));
    }
 }
 return dst;
}
