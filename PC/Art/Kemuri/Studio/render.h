#pragma once
// Surface-density renderer for the 31 vapour model. K, H, Camera, value noise,
// and PNG output in common.h follow the Sand B orthographic pipeline.
#include "common.h"
struct P { V rest; float arc,cu,si,f,width,kind,phase,id; };
struct Face { unsigned a,b,c; };
struct Pixel {
 V col{}, motion{};
 float alpha=0, z=-2000, id=-1, h=0;
};
struct Shapes{
 vector<P> data;
 vector<V> pos,nor,flow;
 vector<Face> index;
 RTCDevice cpu{};
 RTCScene mesh{};
 string dir;
 Shapes(string f):dir(f){
    cpu=rtcNewDevice("threads=3");
    ensure(cpu,"Embree 4");
    ifstream file(f+"/cage.bin",ios::binary);
    u32 n=0,m=0;
    file.read((char*)&n,4);file.read((char*)&m,4);
    ensure(n>0&&n<500000&&m>0&&m<1000000,"mesh dimensions");
    data.resize(n);pos.resize(n);nor.resize(n);flow.resize(n);
    index.resize(m);
    file.read((char*)data.data(),n*sizeof(P));file.read((char*)index.data(),m*sizeof(Face));ensure(file.good(),"mesh file");
 }
 ~Shapes(){if(mesh)rtcReleaseScene(mesh);rtcReleaseDevice(cpu);}
 void pose(int frame){
    if(frame==1){for(int i=0;i<(int)data.size();i++)pos[i]=data[i].rest;}
    else{
       char nm[99];snprintf(nm,sizeof(nm),"/%03d.bin",frame);
       ifstream f(dir+nm,ios::binary);f.read((char*)pos.data(),pos.size()*sizeof(V));ensure(f.good(),"pose");
    }
    build();
 }
 void build(){
    if(mesh)rtcReleaseScene(mesh);
    mesh=rtcNewScene(cpu);
    rtcSetSceneBuildQuality(mesh,RTC_BUILD_QUALITY_LOW);
    RTCGeometry geo=rtcNewGeometry(cpu,RTC_GEOMETRY_TYPE_TRIANGLE);
    rtcSetSharedGeometryBuffer(geo,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,pos.data(),0,sizeof(V),pos.size());
    rtcSetSharedGeometryBuffer(geo,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,index.data(),0,sizeof(Face),index.size());
    rtcCommitGeometry(geo);rtcAttachGeometry(mesh,geo);rtcReleaseGeometry(geo);rtcCommitScene(mesh);
    fill(nor.begin(),nor.end(),V{});fill(flow.begin(),flow.end(),V{});
    for(auto t:index){
       auto v=pos[t.b]-pos[t.a],w=pos[t.c]-pos[t.a];
       V n=unit(cross(v,w));
       // Surface gradient of arc length is a tangent; projected into R and G.
       float x=data[t.b].arc-data[t.a].arc,y=data[t.c].arc-data[t.a].arc;
       V g=unit(cross(w*x-v*y,n));
       for(auto j:{t.a,t.b,t.c}){nor[j]+=n;flow[j]+=g;}
    }
    for(size_t j=0;j<data.size();j++){nor[j]=unit(nor[j]);flow[j]=unit(flow[j]);}
 }
 RTCRayHit trace(V o,V d,float far=1250)const{
    RTCRayHit q{};
    q.ray={o.x,o.y,o.z,.019f,d.x,d.y,d.z,0,far,1,0,0};q.hit.geomID=RTC_INVALID_GEOMETRY_ID;
    rtcIntersect1(mesh,&q);
    return q;
 }
 bool blocked(V o,V d,float far=390)const{
    RTCRay q={o.x,o.y,o.z,.15f,d.x,d.y,d.z,0,far,1,0,0};
    rtcOccluded1(mesh,&q);return q.tfar<0;
 }
};
// Colours are authored in sRGB in the same units as Sand B's pigment table.
const array<V,8> silk={color("251331"),color("3a194a"),color("572363"),color("783582"),color("974f9b"),color("bf70b1"),color("e899c7"),color("ffbcaf")};
const array<V,8> coal={color("130f22"),color("201027"),color("2b1536"),color("3c1c44"),color("572751"),color("793566"),color("92477a"),color("b76591")};
V ramp(float l,bool core){
    float key=s(l)*6.997f;
    int k=int(key);float f=key-k;
    f=lerpf(f,ss(.17f,.83f,f),.58f);
    auto &p=core?coal:silk;
    return mix(p[k],p[k+1],f);
}
struct Render{
 const Shapes& obj;
 Camera cam;
 int dim;
 float px,clock,scatter;
 int rays;
 vector<V> raysun;
 Render(const Shapes&m,float deg,int w,int n,float time,float fade):obj(m),cam(deg,w),dim(w),clock(time),scatter(fade),rays(n){
    cam.scale*=2.35f;px=1.f/cam.scale;
    for(int i=0;i<n;i++){
       float radius=.235f*sqrtf((i+.5f)/n),a=i*2.3999632f;
       raysun.push_back(unit(cam.sun+cam.u*(radius*cosf(a))+cam.h*(radius*sinf(a))));
    }
 }
 Pixel brush(const RTCRayHit &hit,V x)const{
    auto f=obj.index[hit.hit.primID];
    float b=hit.hit.u,c=hit.hit.v,a=1-b-c;
    auto &A=obj.data[f.a], &B=obj.data[f.b], &C=obj.data[f.c];
    V n=unit(obj.nor[f.a]*a+obj.nor[f.b]*b+obj.nor[f.c]*c);
    V g=unit(obj.flow[f.a]*a+obj.flow[f.b]*b+obj.flow[f.c]*c);
    V p=A.rest*a+B.rest*b+C.rest*c;
    float arc=A.arc*a+B.arc*b+C.arc*c,ca=A.cu*a+B.cu*b+C.cu*c,si=A.si*a+B.si*b+C.si*c;
    float u=A.f*a+B.f*b+C.f*c, thick=A.width*a+B.width*b+C.width*c;
    int kind=int(A.kind);
    bool core=kind==0;
    float seed=A.phase;
    float fres=s(dot(n,cam.eye));
    float light=dot(n,cam.sun),top=n.z;
    float aol=.0f;
    V start=x+n*.72f;
    if(light>-.19f)for(auto d:raysun)aol+=!obj.blocked(start,d);
    aol/=float(rays);
    // Two scales of wavering pigment are fixed to intrinsic stream coordinates.
    float inv=core?2.8f:1.f;
    float t=arc*.087f+seed*5;
    float curl=noise({t*.52f,ca*2.9f,si*2.9f+seed})-.5f;
    float longpaint=noise({t*.74f+21,ca*4+curl,si*4-curl})-.5f;
    float dry=noise({t*1.36f,ca*9.5f+curl*2,si*9.5f-curl*1.4f})-.5f;
    float grain=noise(p*.78f)-.5f;
    float dust=noise(p*1.74f)-.5f;
    float fleck=(grain*.097f+dust*.072f)*ss(1.3f,.09f,px);
    float l=.345f+.148f*light+.066f*top+.093f*aol+.073f*aol*light;
    float rim=ss(.64f,.014f,fres);
    float zen=ss(30,232,x.z);
    l+=.128f*zen+.053f*ss(.03f,.77f,u)+.127f*rim;
    l+=.116f*longpaint+.155f*curl+.091f*dry+fleck*1.12f;
    if(kind==1)l-=.202f;
    if(kind==2)l-=.054f;
    if(kind==3)l+=.038f;
    if(kind==4)l+=.014f;
    float glint=ss(.78f,.95f,noise({t*1.25f+61,ca*10+curl*2.8f,si*10-curl*2.5f}));
    l+=glint*.12f*s(.6f+light);
    float caustic=ss(.17f,.54f,longpaint+.37f*dry+.1f*curl);
    l+=.098f*caustic;
    float alpha=(.71f+.179f*ss(.03f,.7f,fres)+.118f*longpaint+.09f*dry+.137f*curl);
    alpha*=.32f+.68f*ss(.002f,.52f,fres);
    if(kind==1)alpha*=.89f;
    if(kind==4)alpha*=.64f;
    if(!core)alpha*=.26f+.74f*ss(.45f,8.5f,thick);
    float motion=.2f+.50f*ss(0,1,u)+.20f*zen+.14f*rim;
    if(core){
       float base=ss(-50,-84,p.y);
       l=.17f+.27f*rim+.058f*light+.056f*aol+.17f*zen+.2f*(1-base)+curl*.07f+dry*.035f+fleck*.55f-.073f*base;
       l+=.10f*ss(110,39,p.z);
       alpha=.997f-.18f*rim;
       motion=.022f+.18f*(1-base)+.13f*rim;
    }
    if(kind==4)motion=max(.78f,motion);
    float foot=ss(30,100,x.z+12*curl+9*dry);
    if(kind>=2 && A.id>=11 && p.y>4)foot=.75f+.25f*foot;
    float sweep=.36f*noise(p*.057f)+.22f*noise(p*.15f)+.18f*longpaint+.07f*dry;
    float breakage=(core?.8f:.48f)+sweep-.22f*u;
    alpha*=ss(.10f,-.10f,scatter*1.36f-breakage)*(.10f+.9f*foot);
    float clear=ss(.70f,.09f,fres);
    V col=ramp(l-(1.f-foot)*.17f,core);
    col+=V{2,-2,9}*s((1-aol)*.5f+.34f*rim+.20f*zen);
    col+=V{9.5f,6.f,0}*s(light*1.5f)*aol;
    V flow={dot(g,cam.u),-dot(g,cam.v),s(motion)};
    if(core)flow={0,-.18f,s(motion)};
    return {col,flow,alpha,dot(x,cam.eye),A.id,fres};
 }
 Pixel ray(V o)const{
    Pixel result;
    for(int i=0;i<12;i++){
       RTCRayHit q=obj.trace(o,-cam.eye);
       if(q.hit.geomID==RTC_INVALID_GEOMETRY_ID)break;
       V x=o-cam.eye*q.ray.tfar;
       V n={q.hit.Ng_x,q.hit.Ng_y,q.hit.Ng_z};
       o=x-cam.eye*.032f;
       if(dot(n,cam.eye)<0)continue;
       Pixel p=brush(q,x);
       float w=p.alpha*(1-result.alpha);
       if(w<.0002f)continue;
       if(result.id<0 || result.alpha<.15f){result.id=p.id;result.z=p.z;result.h=p.h;}
       result.col+=p.col*w;
       result.motion+=p.motion*w;
       result.alpha+=w;
       if(result.alpha>.985f)break;
    }
    if(result.alpha>.0f){result.col=result.col/result.alpha;result.motion=result.motion/result.alpha;}
    return result;
 }
 vector<Pixel> run(bool parallel=true)const{
    vector<Pixel> output(dim*dim);
    #pragma omp parallel for schedule(dynamic,8) if(parallel)
    for(int y=0;y<dim;y++)for(int x=0;x<dim;x++){
       V o=cam.eye*570+cam.u*((x+.5f-dim*.5f)*px)+cam.v*((dim*628.f/896-.5f-y)*px);
       output[y*dim+x]=ray(o);
    }
    return output;
 }
};
