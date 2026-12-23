#include "press.h"
// Seamless, non-repeating in time when two differently advected samples are
// combined. The texture is analytic 2D value noise on a torus.
float tile(float x,float y,int cells,int seed){
    float u=x*cells,v=y*cells;
    int a=int(floorf(u)),b=int(floorf(v));
    auto t=[&](int i,int j){return rnd((i+cells)%cells+1837u*((j+cells)%cells)+319177u*seed);};
    float hu=ss(0,1,u-a),hv=ss(0,1,v-b);
    return lerpf(lerpf(t(a,b),t(a+1,b),hu),lerpf(t(a,b+1),t(a+1,b+1),hu),hv);
}
float roll(float x,float y,int seed){
    float f=tile(x,y,5,seed)*.50f+tile(x+.19f,y,11,seed+3)*.277f+tile(x,y,21,seed+11)*.127f;
    f+=tile(x,y,38,seed+42)*.064f+tile(x,y,81,seed+71)*.032f;
    return ss(.12f,.89f,f);
}
RGBA veil(float x,float y,int variant){
    // Tapered coil for shed smoke, pointed tongue, thin mist and water drop.
    float best=0,shine=0;
    int count=72;
    V pos={x,y,1.1f*variant};
    float rough=noise(pos*5.5f)-.5f;
    float grain=noise(pos*34.1f)-.5f;
    for(int i=0;i<=count;i++){
        float f=i/float(count),t=f*6.52f+.48f;
        float a0=1-f;
        float rad=.71f*powf(a0,1.26f);
        float cx=cosf(t)*rad,cy=sinf(t)*rad;
        float w=.195f*(.4f+.6f*sinf(f*pi))*(.95f+.16f*sinf(10*t));
        if(variant==1){cx=.128f*sinf(5.35f*f);cy=.23f-.93f*f;w=.33f*(1-f)*(.84f+.4f*sinf(4.8f*f));}
        if(variant==2){cx=.7f-1.4f*f;cy=.135f*sinf(f*8.8f);w=.27f*sqrtf(s(max(.0f,sinf(pi*f))));}
        if(variant==3){cx=.0f;cy=.18f-.71f*f;w=.44f*(1-f);}
        float u=x-cx,v=y-cy;
        float l=sqrtf(u*u+v*v)/max(.001f,w);
        float n=l+rough*.52f+grain*.15f;
        float val=ss(1.39f,.2f,n)*(.31f+.69f*ss(.0f,.18f,f)*ss(1.f,.79f,f));
        if(variant==3)val=ss(1.18f,.62f,l);
        if(val>best){best=val;shine=.47f-.45f*(v+u*.3f)/max(.001f,w)+rough*.31f+grain*.19f;}
    }
    auto dark=color("632965"),bright=color("f4b2e2");
    if(variant==1){dark=color("99519c");bright=color("ffd3b7");}
    if(variant==2){dark=color("744882");bright=color("eee2ff");}
    if(variant==3){dark=color("563478");bright=color("c0dbf8");}
    return pack(mix(dark,bright,shine),best);
}
int main(int argc,char** argv){
    if(argc!=2)return 1;
    string dir=argv[1];fs::create_directories(dir);
    int n=256;
    Pic currents(n*n),eye(n*n);
    for(int j=0;j<n;j++)for(int i=0;i<n;i++){
        float u=(i+.5f)/n,v=(j+.5f)/n;
        currents[j*n+i]=pack(V{roll(u,v,107),roll(u,v,311),roll(u,v,17)}*255);
        eye[j*n+i]=lens((u-.5f)*8,(v-.5f)*8);
    }
    png(dir+"/Flow.png",n,n,currents,8);
    png(dir+"/Amber.png",n,n,eye,8);
    n=112;
    Pic fibers(n*n*4);
    for(int i=0;i<4;i++)for(int y=0;y<n;y++)for(int x=0;x<n;x++){
        float u=(x+.5f)/n-.5f,v=(y+.5f)/n-.5f;
        fibers[x+n*i+y*n*4]=veil(u*2.2f,v*2.2f,i);
    }
    png(dir+"/Wisps.png",n*4,n,fibers,8);
}
