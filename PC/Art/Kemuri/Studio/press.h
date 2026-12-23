#pragma once
#include "plume.h"
#include <iomanip>
extern "C" size_t WebPEncodeRGBA(const uint8_t*,int,int,int,float,uint8_t**);
extern "C" void WebPFree(void*);

using Pic = vector<RGBA>;
void webp(string file, int w, int h, const Pic& pix, float quality){
    unsigned char* out=nullptr;
    const auto n=WebPEncodeRGBA((const uint8_t*)pix.data(),w,h,w*4,quality,&out);
    ensure(n&&out,"webp encoding");
    ofstream f(file,ios::binary);f.write((char*)out,n);WebPFree(out);ensure(bool(f),file);
}
void raw(string file,const Pic& pix){
    ofstream f(file,ios::binary);f.write((const char*)pix.data(),pix.size()*4);ensure(bool(f),file);
}
template<typename U>vector<U> reduce_area(const vector<U>& in,int w,int n){
    if(n==w)return in;
    vector<U> a(n*n);
    float g=float(w)/n;
    #pragma omp parallel for schedule(static)
    for(int y=0;y<n;y++)for(int x=0;x<n;x++){
        U v{};
        float l=x*g,r=min(float(w),(x+1)*g),t=y*g,b=min(float(w),(y+1)*g);
        for(int j=int(t);j<b;j++)for(int i=int(l);i<r;i++){
            float amount=(min(i+1.f,r)-max(l,float(i)))*(min(j+1.f,b)-max(t,float(j)));
            v=v+in[j*w+i]*amount;
        }
        a[y*n+x]=v*(1.f/(g*g));
    }
    return a;
}
// The mask is a second atlas, not the transparency of the body. A carries
// inverted ground density in a 1.42x window. This preserves RG under WebP.
constexpr float SHADOW=1.42f;
vector<float> shade(const Render& art,int n){
    int w=n*2;
    vector<float> ground(w*w),root(w*w);
    vector<V> vert;
    auto &obj=art.obj;auto &cam=art.cam;
    float g=w*2.35f/(896*SHADOW),k=w*628.f/896;
    for(auto p:obj.pos){
        V a={w*.5f+g*(dot(p,cam.u)+p.z*.61f),k+g*(-dot(p,cam.h)*K+p.z*.61f*.39016f),p.z};
        vert.push_back(a);
    }
    for(auto t:obj.index){
        V a=vert[t.a],b=vert[t.b],c=vert[t.c];
        int l=max(0,int(min({a.x,b.x,c.x}))),r=min(w-1,int(max({a.x,b.x,c.x})));
        int u=max(0,int(min({a.y,b.y,c.y}))),v=min(w-1,int(max({a.y,b.y,c.y})));
        float den=cross(b-a,c-a).z;
        if(fabs(den)<1.e-6)continue;
        float weight=clamp(obj.data[t.a].width*.073f,.12f,1.f);
        bool heart=(obj.data[t.a].kind==0);
        for(int j=u;j<=v;j++)for(int i=l;i<=r;i++){
            V p=V{i+.5f,j+.5f,0}-a;
            float f=cross(p,c-a).z/den,h=cross(b-a,p).z/den,e=1-f-h;
            if(min({e,f,h})<0)continue;
            float z=max(0.f,e*a.z+f*b.z+h*c.z);
            int m=j*w+i;
            float a0=(heart?.91f:.54f)*weight*(1-.53f*ss(75,200,z))*ss(9,58,z);
            ground[m]=1-(1-ground[m])*(1-a0);
            if(heart||z<86){
                float ct=heart?.9f:.48f;
                root[m]=max(root[m],ct*weight*ss(110,23,z)*ss(13,48,z));
            }
        }
    }
    auto filter=[&](vector<float> v,int r,int passes){
        for(int i=0;i<passes;i++)v=average(v,w,r);
        return reduce_area(v,w,n);
    };
    auto a=filter(ground,max(1,int(.034f*w)),3);
    auto flank=filter(ground,max(1,int(.013f*w)),2);
    auto d=filter(root,max(1,int(.012f*w)),2);
    float vis=1-ss(.02f,.74f,art.scatter);
    for(size_t i=0;i<a.size();i++)a[i]=vis*s(.17f*a[i]+.147f*ss(.12f,.72f,flank[i])+.17f*d[i]);
    return a;
}
Pic packed(const vector<Wash>& pix,const Render& art, int n){
    vector<float> shadow=shade(art,n);
    vector<Wash> ink=reduce_area(pix,art.dim,n);
    auto one=average(ink,n,1),two=average(one,n,2);
    Pic mask(n*n);
    for(int p=0;p<n*n;p++){
        // A low-pass band extrapolates paths beyond the true silhouette.
        Wash w=(ink[p]*.41f+one[p]*.43f+two[p]*.16f);
        V f=w.up().field;
        float s0=ss(.008f,.13f,w.a);
        f=f*s0;
        float alpha=1.f-roundf(shadow[p]*125.f)/125.f;
        mask[p]=pack({128+126*f.x,128+126*f.y,255*f.z},alpha);
    }
    return mask;
}
Pic body(const vector<Wash>& pix, int w,int n, bool small=false,bool proof=false){
    auto a=reduce_area(pix,w,n);
    auto soft=average(a,n,small?1:max(1,n/250));
    Pic out(n*n);
    for(int p=0;p<n*n;p++){
        auto c=a[p].up(),q=soft[p].up();
        V shade=c.col;
        float alpha=c.a;
        if(alpha<.007f)continue;
        if(small){
            // The small in-game sprite has a deeper lower contour, fewer
            // intermediate values, firmer interlocks, and lighter lit tips.
            float drift=ss(.14f,.75f,c.field.z);
            float low=ss(62.f,142.f,shade.x);
            float outside=ss(.54f,.24f,alpha)*ss(.02f,.4f,q.a)*ss(-.38f,.005f,alpha-q.a);
            float sharpen=clamp(shade.x-q.col.x,-38.f,40.f)*ss(.07f,.48f,alpha);
            shade+=V{1,.72,.85}*sharpen*.62f;
            float rise=ss(.14f,.63f,c.a);
            shade=mix(shade,{52,20,57},outside*.32f);
            shade+=V{13,6,11}*(drift*low*rise);
            shade+=V{-5,-4,-2}*((1-low)*rise);
            alpha=s(alpha+(.45f*alpha+.039f)*ss(.96f,.26f,alpha)*ss(.024f,.27f,alpha));
        }else{
            float strength=ss(.15f,.86f,alpha);
            shade+=(shade-q.col)*(.21f*strength);
        }
        if(!proof){
            // Use the full dynamic range on sparse edges.
            alpha=alpha>.992f?1.f:roundf(alpha*(small?95.f:159.f))/(small?95.f:159.f);
        }
        out[p]=pack(shade,alpha);
    }
    return out;
}
// The light is authored in its own, unwarped local coordinates. Render this
// texture with the combinations of anchor and foreshortening stored in poses.
RGBA lens(float x,float y){
    float r=x*x+powf(fabsf(y),1.55f);
    float bloom=s(1-sqrtf(r)/3.18f);
    float v=ss(1.7f,.97f,r);
    V col=mix({232,74,10},{255,125,5},v);
    col=mix(col,{255,211,19},ss(1.19f,.55f,r));
    col=mix(col,{255,252,184},ss(.75f,.03f,r));
    return pack(col,lerpf(.74f*bloom*bloom,1,v));
}
struct Light{
    V p;
    float ux=0,uy=0,width=0,thick=0,ang=0,a=0;
    void project(const Camera& cam,int side,float aperture,float gold){
        float vis=dot(cam.eye,unit(V{.36f*side,-.9f,.4f}));
        float front=dot(cam.eye,V{0,-1,0});
        float tapered=ss(.049f,.56f,vis),far=ss(.77f,.45f,vis);
        p.y+=far*4.5f+5.5f*ss(.37f,.01f,fabsf(front));p.z-=7.f;
        ux=dot(p,cam.u);uy=-dot(p,cam.v);
        width=7.85f*(tapered*.29f+.825f);
        thick=4.37f*clamp(aperture/max(.06f,gold),.07f,1.24f);
        ang=side*.906f;
        a=ss(.03f,.25f,vis)*ss(-.45f,-.1f,front)*gold;
    }
    RGBA at(float x,float y)const{
        float dx=x-ux,dy=y-uy;
        RGBA t=lens((dx*cosf(ang)-dy*sinf(ang))/width,(dx*sinf(ang)+dy*cosf(ang))/thick);
        t.a=conv(float(t.a)*a);
        return t;
    }
};
RGBA over(RGBA back, RGBA top){
    float v=top.a/255.f,w=(1-v)*(back.a/255.f),t=(v+w);
    return t<1.e-6f?RGBA{}:pack((rgb(top)*v+rgb(back)*w)/t,t);
}
Pic gaze(Pic pic,int dim,const array<Light,2>& eyes,bool layer=false){
    for(auto eye:eyes){
        if(eye.a<.001f)continue;
        int sx=int(dim*(.5f+2.35f*eye.ux/896));
        int sy=int(dim*((628.f+2.35f*eye.uy)/896));
        int band=int(37*dim*2.35f/896)+1;
        for(int i=max(0,sx-band);i<min(dim,sx+band+1);i++)for(int j=max(0,sy-band);j<min(dim,sy+band+1);j++){
            float dx=(i+.5f-dim*.5f)*(896.f/dim/2.35f),dy=(j+.5f-dim*628.f/896)*(896.f/dim/2.35f);
            RGBA l=eye.at(dx,dy);
            auto& dst=pic[j*dim+i];
            if(!layer)l.a=conv(l.a*ss(15,204,dst.a));
            dst=over(dst,l);
        }
    }
    return pic;
}
