#pragma once
#include "render.h"
struct Wash{
 V col{},field{};
 float a=0;
 Wash operator+(const Wash &p)const{return {col+p.col,field+p.field,a+p.a};}
 Wash operator-(const Wash &p)const{return {col-p.col,field-p.field,a-p.a};}
 Wash operator*(float k)const{return {col*k,field*k,a*k};}
 Wash up()const{return a>.0001f?Wash{col/a,field/a,a}:Wash{};}
};
template <typename F>
vector<F> average(const vector<F>& a,int dim,int r){
 vector<F> b(a.size()),c(a.size());
 float gain=1.f/float(2*r+1);
 for(int y=0;y<dim;y++){
    F sum{};
    auto row=y*dim;
    for(int x=-r;x<dim;x++){
       if(x+r<dim)sum=sum+a[row+x+r];
       if(x>r)sum=sum-a[row+x-r-1];
       if(x>=0)b[row+x]=sum*gain;
    }
 }
 for(int x=0;x<dim;x++){
    F sum{};
    for(int y=-r;y<dim;y++){
       if(y+r<dim)sum=sum+b[(y+r)*dim+x];
       if(y>r)sum=sum-b[(y-r-1)*dim+x];
       if(y>=0)c[y*dim+x]=sum*gain;
    }
 }
 return c;
}
template <typename F> F sample(const vector<F>& a,int w,float x,float y){
 float l=floorf(x),t=floorf(y);
 if(l<0||l>=w-1||t<0||t>=w-1)return {};
 int k=(int)t*w+(int)l;float u=x-l,v=y-t;
 return (a[k]*(1-u)+a[k+1]*u)*(1-v)+(a[k+w]*(1-u)+a[k+w+1]*u)*v;
}
struct Plume{
 int w;
 float time,rate;
 vector<Wash> out,small;
 Plume(const Render &pass){
    w=pass.dim;time=pass.clock;
    rate=w/896.f;
    const auto painting=pass.run();
    vector<Wash> pigment(w*w);
    for(int i=0;i<w*w;i++){
        auto &p=painting[i];
        pigment[i]={p.col*p.alpha,p.motion*p.alpha,p.alpha};
    }
    small=average(pigment,w,max(1,int(2.1f*rate+.5f)));
    auto haze=average(pigment,w,max(2,int(6.6f*rate)));
    auto mist=average(haze,w,max(3,int(14.7f*rate)));
    out.resize(pigment.size());
    #pragma omp parallel for schedule(dynamic,14)
    for(int y=2;y<w-2;y++)for(int x=2;x<w-2;x++){
        int k=y*w+x;
        if(mist[k].a<.004f&&pigment[k].a<.001f)continue;
        auto m=mist[k].up();
        auto g=small[k].up();
        V pos=V{x-448.f*rate,y-480.f*rate,0}/rate;
        float shape=s(m.field.z*.8f+g.field.z*.2f);
        V wind={m.field.x,m.field.y,0};
        // Periodic, seeded variations are coherent within individual vortices.
        V v=pos*.02f+V{2*cosf(time),1.6f*sinf(time),4}*.25f;
        float wide=noise(v)-.5f;
        float warp=noise(v*2.77f+V{7,6,1})-.5f;
        float lobe=noise(v*6.9f+V{.4f,8,42})-.5f;
        float grain=noise(pos*.81f+V{1,-2,3})-.5f;
        float crack=noise(v*14.f+V{0,9,20})-.5f;
        float dy=wide*8.8f+warp*6.5f+lobe*3.25f+crack*1.7f;
        float dx=(noise(v*2.f)-.5f)*12.f+(noise(v*4.7f)-.5f)*4.8f+grain*1.2f;
        float turbulence=rate*(.17f+shape*.72f);
        float ux=x+turbulence*dx,uy=y+turbulence*dy;
        Wash raw=sample(pigment,w,ux,uy);
        Wash soft=sample(small,w,ux,uy);
        Wash drift=sample(haze,w,ux-.58f*turbulence*dy,uy-.55f*turbulence*dx);
        float lp=.075f+.12f*shape;
        Wash q=(raw*.82f+soft*.18f)*(1-lp)+drift*lp;
        // Radiance carried through a thin feathered edge. Vary width and density
        // around the silhouette; do not add a white glow on bright backgrounds.
        float fog=ss(.035f,.34f,m.a)*(.33f+wide*.47f+warp*.41f+lobe*.58f+grain*.3f);
        float vapor=ss(.02f,.58f,drift.a)*(.37f+wide*.45f+warp*.58f+crack*.49f);
        float back=.06f*s(fog)+.174f*s(vapor);
        float opacity=s(q.a+back*(1-q.a));
        if(opacity<.007f)continue;
        opacity=s(opacity*(1.f+.09f*ss(.90f,.29f,opacity)));
        float paper=ss(.4f,.04f,q.a);
        V colour=mix(q.up().col,m.col,paper*.82f);
        V field=mix(q.up().field,m.field,paper*.78f);
        float halo=ss(.86f,.05f,q.a);
        float edge=ss(.58f,.09f,drift.a)*ss(.02f,.45f,opacity);
        float hair=s((q.a-.07f)*6)*ss(.92f,.38f,q.a)*s(1.72f*(raw.a-soft.a)+.5f);
        colour+=V{23,17,19}*hair;
        float ridge=clamp((raw.up().col.x-drift.up().col.x)/72.f,-1.f,1.f)*ss(.08f,.8f,q.a);
        colour+=V{22,16,17}*ridge;
        colour+=V{23,0,13}*halo;
        colour=mix(colour,{48,17,59},edge*.57f);
        colour+=V{22,16,27}*(grain*.84f+lobe*.27f);
        float fray=.52f*grain+.64f*lobe+.56f*wide+.5f*crack;
        opacity=s(opacity+fray*halo*.41f*ss(.015f,.32f,opacity));
        opacity*=1-ss(.80f,1.f,pass.scatter);
        if(opacity<.014f)continue;
        out[k]=Wash{colour*opacity,field*opacity,opacity};
    }
 }
};
