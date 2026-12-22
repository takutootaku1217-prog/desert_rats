#pragma once
#include "base.h"
#include <omp.h>
// Separate the mark-making from the animation. The same intersection, bind position,
// surface normal, direct visibility and occlusion are used by both character styles.
enum Region { HIDE, SLAB, ANT, TINE, NAIL, ORBIT, IRIS, STAR, PUPIL, PELT, RUFF, EAR, MASK, GROOVE, DETAIL, PAW, ROOT };
#include "stamp.h"
struct Part{
 vector<Stroke> brush;
 int role=0;
 V center,d,e,f,rad;
 V coords(V pt)const{
   V m=pt-center;return{dot(m,d),dot(m,e),dot(m,f)};
 }
};
vector<Part> body;
int species=0;
void brushes(string file){
 ifstream s(file);int count;
 s>>species>>count;ensure(s.good()&&count>100&&count<900,"missing part metadata "+file);
 body.resize(count);
 for(auto& a:body){
   s>>a.role;
   for(auto v:{&a.center,&a.d,&a.e,&a.f,&a.rad})s>>v->x>>v->y>>v->z;
   int n; s>>n;ensure(s.good()&&n>=0&&n<=12,"incomplete part");
   a.brush.resize(n); for(auto& b:a.brush)b.load(s);
   ensure(bool(s),"missing stamp");
 }
}
constexpr float SPIRAL=2.399963229728653f;
constexpr float UNIT=896.f;
float luma(V c){return c.x*.232f+c.y*.654f+c.z*.114f;}
float sq(float v){return v*v;}
struct Paint{
 V rgb[2];
 V n;
 float z=0;
 float key=0,grain=0;
 int id=-1,mat=-1,role=-1;
};
struct Cel{
 const Model& m;
 Camera cam;
 int len,ao,key;
 float px;
 vector<Paint> sheet;
 V sx,sy,skylight,halfway;
 V hemi[88],sunrays[88];
 Cel(const Model& mod,float deg,int side,int n):m(mod),cam(deg,side),len(side),ao(n),key(max(6,int(n*.56f))),px(UNIT/side),sheet(side*side){
   cam.sun=unit(Z-cam.u*.421f+cam.h*(.421f*.39016f/K));
   V z=cam.sun;sx=unit(cross(z,Z));sy=cross(z,sx);
   skylight=unit(Z-cam.u*.65f-cam.h*.24f);
   halfway=unit(skylight+cam.eye);
   for(int i=0;i<ao;i++){
     float a=i*SPIRAL,r=sqrtf((i+.5f)/ao);
     hemi[i]={cosf(a)*r,sinf(a)*r,sqrtf(max(0.f,1-r*r))};
   }
   for(int i=0;i<key;i++){
     float a=i*SPIRAL,r=.214f*sqrtf((i+.36f)/key);
     sunrays[i]=unit(cam.sun+sx*(r*cosf(a))+sy*(r*sinf(a)));
   }
 }
 float occlusion(V p,V n)const{
    // Use an almost continuous tangent frame. There is no random per-frame rotation.
    V a;
    if(n.z<-.9989f)a={0,-1,0};
    else a=unit({1.f-n.x*n.x/(1.f+n.z),-n.x*n.y/(1.f+n.z),-n.x});
    V b=cross(n,a);
    float occ=0;
    for(int i=0;i<ao;i++){
       V ray=a*hemi[i].x+b*hemi[i].y+n*hemi[i].z;
       Hit h=m.ray(p+n*.64f,ray,1,.23f,108.f);
       if(h.i!=~0u)occ+=1-ss(3.f,108.f,h.t);
       else if(ray.z<0)occ+=.56f*ss(0,47,-53*ray.z-p.z);
    }
    return occ/ao;
 }
 float visible(V p,V n,float nl)const{
    if(nl<-.22f)return 0;
    float sun=0;
    for(int i=0;i<key;i++)
       if(dot(n,sunrays[i])>-.025f&&!m.occluded(p+n*.69f,sunrays[i],1400.f))sun++;
    return sun/key;
 }
 // The knots are deliberately not equal steps. A wide honey mid-tone unifies the
 // up-facing planes. The two deepest values are reserved for sockets and belly.
 float swatch(float u,float span)const{
    return .20f+.71f*ss(.55f-span,.55f+span,u)+.86f*ss(1.37f-span,1.37f+span,u)+
       .92f*ss(2.15f-span,2.15f+span,u)+.82f*ss(3.06f-span,3.06f+span,u)+
       .34f*ss(3.85f-span,3.85f+span,u);
 }
 Paint gouache(Surf h) const {
    const auto& p=palette[h.mat]; const auto& shape=body[h.id];
    const int j=shape.role;
    V n=dot(h.n,cam.eye)>0.f?h.n:-h.n;
    V pos=h.p;float facing=s(dot(n,cam.eye)),rise=n.z;
    float sky=dot(n,skylight),sun=dot(n,cam.sun);
    float occ=occlusion(pos,n),ds=visible(pos,n,sun);
    Paint out;out.id=h.id;out.mat=h.mat;out.n=n;out.role=j;out.z=dot(pos,cam.eye);
    const bool hard=j==ANT||j==TINE||j==NAIL;
    const bool fur=j==PELT||j==RUFF||j==EAR||(species==1&&j==MASK);
    const bool slab=j==SLAB||j==ROOT||j==PAW||j==HIDE;
    // Use undeformed geometry as brush paper. No mark is fixed to screen pixels.
    V uv=shape.coords(h.b);
    V pp=h.b+V{41,53,61}*(rnd(h.id*31+1457)*4);
    float cloud=noise(pp*.021f)-.5f, patch=noise(pp*.047f+V{4,19,71})-.5f;
    float chip=noise(pp*.125f+V{37,1,51})-.5f, flex=noise(pp*.0065f)-.5f;
    float rough=.50f*cloud+.23f*patch+.18f*chip+.09f*flex;
    float rake=rnd(h.id*11+23)*155;
    float tooth=noise(pp*.39f+uv*.068f)-.5f;
    float shaft=uv.x/shape.rad.x;
    float arc=uv.y+sq(shaft)*shape.rad.y*.20f-uv.x*.09f;
    V fibril=V{uv.x*.045f,arc*.225f,uv.z*.196f}+V{rake,8.f*cloud,4.f*patch};
    float fiber=noise(fibril)*.67f+noise(fibril*.61f+V{0,68,5})*.33f-.5f;
    float dry=0,shadeStroke=0;
    if(fur){
      dry=ss(.156f,.285f,fiber)*ss(-.2f,.31f,patch+.13f);
      shadeStroke=ss(-.148f,-.262f,fiber)*ss(-.4f,.44f,cloud+.16f);
    }else if(hard){
      dry=ss(.16f,.292f,fiber)*ss(-.37f,.1f,cloud);
      shadeStroke=.5f*ss(-.161f,-.225f,fiber)*ss(-.28f,.26f,patch);
    }else{
      float ochre=ss(.14f,.318f,.64f*patch+.36f*chip);
      float vein=noise(V{pp.x*.019f,pp.y*.042f,(pp.z+.225f*pp.x-pp.y*.14f)*.18f+2*cloud})-.5f;
      dry=ochre*.52f+ss(.174f,.29f,vein+.16f*chip)*s(.25f+1.65f*patch);
      shadeStroke=ss(-.14f,-.28f,vein-.1f*chip)*ss(.11f,.34f,cloud-patch);
    }
    float mark=0;
    for(const auto& a:shape.brush)mark+=a.apply(h.b);
    out.grain=rough;
    // Diffuse bounce is grouped by orientation, not by final pixel colour.
    float sf=ss(-.62f,.42f,sky);
    float sunPatch=ss(.13f,.82f,ds);
    float light=ss(-.04f,.90f,sky);
    float up=ss(-.72f,.84f,rise);
    float direct=ss(-.08f,.97f,sun)*sunPatch;
    float bright=s(.58f*direct+.42f*light);
    float d=.28f+1.02f*up+.77f*sf+.44f*light+.78f*direct+.53f*bright+.18f*facing;
    d-=.41f*(1.f-sunPatch)*ss(.07f,.65f,sun);
    d-=occ*(1.12f+.67f*ss(.12f,.62f,occ));
    float far=ss(18.f,186.f,dot(pos,cam.h))*ss(230.f,45.f,pos.z);
    d-=.49f*far;
    bool sea=j==PELT&&(p.name=="tide"||p.name=="blade"||p.name=="cedar"||p.name=="sprout");
    bool indigo=j==PELT&&(sea||p.name=="bluecoat"||p.name=="wolf");
    // Root-to-tip colour is painted on oriented locks, firmly in the bind mesh.
    // Break the band with broad triangular splits and finer local strands.
    const float parting=sin(uv.y*.16f+uv.z*.057f+.82f*flex+.5f*fiber);
    const float tip=shaft+.19f*parting+.55f*cloud+.26f*patch+.25f*fiber;
    if(indigo)d+=.26f*(ss(-.41f,.95f,shaft)-.48f);
    if(j==ROOT)d-=.19f;
    if(j==PAW)d+=.03f;
    if(j==RUFF)d+=.08f;
    if(j==PELT||j==MASK)d+=.08f;
    if(j==ANT||j==TINE)d+=.13f;
    // Recede the shoulder at the web of a horn and separate the tip.
    if(j==TINE)d+=.38f*(ss(-.65f,.86f,shaft)-.43f);
    if(j==GROOVE||j==ORBIT)d*=.77f;
    float k=d+(slab?.50f:fur?.28f:.22f)*rough+.027f*tooth;
    k+=.073f*fiber*(fur?1.f:.2f);
    out.key=k;
    // Wider brush decisions on skin, sharpest on keratin. A glint on horn or nail
    // lives inside a light plane and is never added on the velvet or hide.
    float enamel=ss(.962f,.991f,dot(n,halfway))*(.77f+.54f*patch)*(1.f-occ)*s(.64f+ds);
    float glancing=ss(.56f,.91f,sky)*ss(.61f,.23f,facing)*s(1.1f-occ*2.3f);
    float full=ss(.50f,2.42f,k);
    float bandB=swatch(k,fur?.195f:.157f);
    float bandC=swatch(k+.052f+.057f*patch,.070f);
    for(int mode=0;mode<2;mode++){
       bool c=mode;
       float ratio=c?.954f:(fur?.57f:hard?.59f:.622f);
       float tone=lerpf(k,c?bandC:bandB,ratio);
       tone+=.078f*ss(.18f,.68f,-rise)*(1.f-occ);
       if(j==MASK)tone=lerpf(tone,2.f+.70f*(tone-2),.41f);
       if(j==PELT)tone+=.019f;
       tone+=((slab?.38f:.17f)*rough+(fur?.185f:.068f)*fiber+.064f*tooth)*(c?1.29f:1.f);
       V col=p.ramp(tone);
       // Retain midtone colour on sunlit sandstone and the ear; cap sugar-white broad peaks.
       if(!hard){
          float f=ss(2.51f,3.57f,tone);
          col=mix(col,p.c[3],.132f*f);
          col+=V{2,0,0}*(1.f-f);
       }
       if(sea){
          float lightTip=ss(.035f,.83f,tip)*ss(.76f,2.85f,tone);
          float tea=(p.name=="cedar"||p.name=="sprout")?.80f:p.name=="tide"?.66f:.31f;
          V leaf=mix(V{74,131,113},V{211,219,138},ss(1.9f,3.89f,tone));
          col=mix(col,leaf,lightTip*tea);
          float ray=ss(.49f,.81f,tip)*ss(.16f,.53f,parting)*ss(1.55f,3.28f,tone);
          col=mix(col,{232,229,167},ray*tea*.59f);
          col+=V{7,11,6}*(ss(.2f,.31f,fiber)*ss(1.26f,2.88f,tone));
       }
       // Umber on ivory, mauve in the belly, warm reflected soil on joints.
       float dark=ss(2.18f,-.10f,tone);
       col=mix(col,col*V{.69f,.71f,.94f}+V{6,2,11},dark*.81f);
       col=mix(col,{39,13,32},ss(.44f,.91f,occ)*(j==GROOVE?.22f:.58f));
       col+=V{15,5,2}*(ss(.07f,-.69f,rise)*ss(.28f,.91f,facing)*(1.f-occ));
       col+=V{5,3,1}*full;
       if(c){
           V shadowTint=slab?V{45,14,42}:V{99,29,39};
           col=mix(col,shadowTint,.18f*dark);
           col+=V{7,4,-6}*ss(1.2f,3.4f,tone);
       }
       if(hard){
          col=mix(col,{255,238,185},(c?.32f:.44f)*enamel);
          col+=V{24,20,12}*glancing;
       }else if(j==PELT||j==RUFF){
          col+=V{12,6,4}*(glancing*(.62f+fiber));
       }
       if(j!=ORBIT&&j!=GROOVE&&j!=PUPIL){
          float fleck=(c?1.75f:1.17f)*s(.68f+.87f*bright)*ss(-.06f,1.76f,k);
          V mark=fur?V{19,17,9}:hard?V{13,13,7}:V{29,21,13};
          if(j==RUFF)mark={29,13,7};
          col+=mark*(dry*fleck)-V{15,10,8}*(shadeStroke*fleck);
          if(slab)col=mix(col,p.c[3],s(ss(.238f,.304f,chip-.27f*patch)*ss(.078f,.34f,cloud)*full*.46f));
       }
       if(c&&j!=ORBIT&&j!=GROOVE){
          // Push a warm plane against a cool shadow, with a short edge of pigment.
          float dip=ss(1.13f,1.58f,d)*ss(2.14f,1.52f,d);
          float brow=ss(2.40f,2.67f,d)*ss(3.34f,2.78f,d);
          col=mix(col,V{96,26,40},.185f*dip);
          col=mix(col,V{255,170,69},.142f*brow);
          col+=V{16,9,-3}*(full*(.34f+fiber));
          if(!hard)col+=V{25,9,3}*(ss(.47f,-.65f,rise)*ss(.80f,.25f,occ)*ss(.12f,.95f,facing));
       }
       if(mark!=0){
          float bristle=c?1.33f:.665f;
          V ochre=j==RUFF?V{255,137,87}:fur?V{255,246,201}:hard?V{255,251,204}:V{255,193,102};
          V coffee=j==RUFF?V{97,12,36}:V{89,33,28};
          float q=bristle*abs(mark)*ss(.18f,1.73f,k);
          if(mark>0){
             col=mix(col,ochre,(hard?.82f:.64f)*q);
             col+=V{9,9,5}*q;
          }else col=mix(col,coffee,.61f*q);
       }
       if(c && j!=ORBIT && j!=GROOVE && j!=PUPIL){
          // Dry brush over a steeper half-tone, only around selected terminators.
          float mid=ss(.47f,1.75f,k)*ss(2.42f,1.82f,k);
          float charcoal=ss(-.06f,-.27f,fur?fiber:patch*.46f+fiber*.69f);
          col=mix(col,{67,18,32},.32f*mid*charcoal);
          col+=V{19,14,2}*(ss(.13f,.28f,patch)*ss(.62f,2.36f,k));
          if(hard)col=mix(col,p.c[4],.21f*ss(2.52f,3.12f,k));
          if(fur)col=mix(col,V{255,247,200},.21f*ss(2.7f,3.32f,k)*ss(.12f,.27f,fiber));
       }
       // Painted dark eye rim, honey iris and one pinpoint. No diffuse visor/bloom.
       if(j==IRIS){
          float shine=ss(-.22f,.85f,.42f*rise+.58f*facing);
          col=mix({195,76,21},{255,195,60},shine);
          col+=V{12,15,28}*(ss(.59f,.959f,facing));
       }
       if(j==STAR)col={255,250,202};
       if(j==PUPIL)col=species==1?V{49,14,28}:V{128,45,29};
       if(j==ORBIT)col=mix(V{40,12,27},V{68,23,31},ss(.48f,3.4f,k));
       out.rgb[mode]=col;
    }
    return out;
 }
 Paint sample(float x,float y)const{
    V o=cam.u*((x-len*.5f)*px)+cam.v*((628*cam.scale-y)*px)+cam.eye*1400.f;
    auto ray=m.ray(o,-cam.eye,1);
    if(ray.i==~0u)return {};
    return gouache(m.at(ray));
 }
 const Paint& at(int x,int y)const{
    static const Paint clear{};
    if(x<0||x>=len||y<0||y>=len)return clear;
    return sheet[y*len+x];
 }
 void trace(){
    auto bb=m.extent(cam,len);
    #pragma omp parallel for schedule(dynamic,7)
    for(int y=bb.t;y<bb.b;y++)for(int x=bb.l;x<bb.r;x++)sheet[y*len+x]=sample(x+.5f,y+.5f);
 }
 #include "outline.inc"
};
