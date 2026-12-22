#pragma once
#include <embree4/rtcore.h>
#include <zlib.h>
#include <cstdio>
#include <fstream>
#include <iostream>
#include <vector>
#include <array>
#include <cstdint>
#include <cstring>
#include <cmath>
#include <string>
#include <sstream>
#include <stdexcept>
#include <algorithm>
#include <chrono>
#include <filesystem>
using namespace std;
namespace fs=std::filesystem;
using u32=uint32_t;
using ByteVec=vector<unsigned char>;
struct V{
 float x{},y{},z{};
 V operator+(const V& b)const{return{x+b.x,y+b.y,z+b.z};}
 V operator-(const V& b)const{return{x-b.x,y-b.y,z-b.z};}
 V operator-()const{return{-x,-y,-z};}
 V operator*(float t)const{return{x*t,y*t,z*t};}
 V operator*(const V& t)const{return{x*t.x,y*t.y,z*t.z};}
 V operator/(float t)const{return{x/t,y/t,z/t};}
 V& operator+=(const V& b){x+=b.x;y+=b.y;z+=b.z;return *this;}
};
float dot(V x,V y){return x.x*y.x+x.y*y.y+x.z*y.z;}
float mag(V x){return sqrtf(dot(x,x));}
V unit(V x){return x/max(1e-8f,mag(x));}
V cross(V a,V b){return{a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
float s(float a){return clamp(a,0.f,1.f);}
float ss(float l,float r,float a){float t=s((a-l)/(r-l));return t*t*(3-2*t);}
V mix(V a,V b,float t){return a+(b-a)*s(t);}
float lerpf(float a,float b,float t){return a+t*(b-a);}
V color(const string& str){u32 x=stoul(str,0,16);return{float(x>>16),float((x>>8)&255),float(x&255)};}
u32 hash32(u32 x){
 x^=x>>16;x*=0x7feb352dU;x^=x>>15;x*=0x846ca68bU;x^=x>>16;return x;
}
float rnd(u32 i){return hash32(i)*2.32830643654e-10f;}
float noise(V p){
 float x=floor(p.x),y=floor(p.y),z=floor(p.z);
 u32 k=u32(int(x))+u32(int(y))*3701u+u32(int(z))*1046527u;
 float a=ss(0,1,p.x-x),b=ss(0,1,p.y-y),c=ss(0,1,p.z-z);
 auto plane=[&](u32 q){return lerpf(lerpf(rnd(q),rnd(q+1),a),lerpf(rnd(q+3701u),rnd(q+3702u),a),b);};
 return lerpf(plane(k),plane(k+1046527u),c);
}
void ensure(bool a,const string& what){if(!a)throw runtime_error(what);}
struct RGBA{unsigned char r,g,b,a;};
unsigned char conv(float v){return (unsigned char)(clamp(v,0.f,255.f)+.5f);}
RGBA pack(V c,float a=1){return{conv(c.x),conv(c.y),conv(c.z),conv(255*a)};}
V rgb(RGBA q){return{float(q.r),float(q.g),float(q.b)};}
void pushint(ByteVec& v,u32 a){for(int k=3;k>=0;k--)v.push_back((a>>(8*k))&255);}
void png(const string& file,int w,int h,const vector<RGBA>& pix,int level=4){
 ByteVec out={137,80,78,71,13,10,26,10};
 auto chunk=[&](const char* tag,const ByteVec& v){
  pushint(out,v.size());size_t base=out.size();
  for(int j=0;j<4;j++)out.push_back(tag[j]);
  out.insert(out.end(),v.begin(),v.end());
  pushint(out,crc32(0,out.data()+base,v.size()+4));
 };
 ByteVec hdr;pushint(hdr,w);pushint(hdr,h);hdr.insert(hdr.end(),{8,6,0,0,0});chunk("IHDR",hdr);
 ByteVec data((w*4+1)*h);
 for(int y=0;y<h;y++)memcpy(data.data()+y*(w*4+1)+1,pix.data()+y*w,w*4);
 uLongf z=compressBound(data.size());ByteVec zipped(z);
 ensure(compress2(zipped.data(),&z,data.data(),data.size(),level)==Z_OK,"compression");zipped.resize(z);
 chunk("IDAT",zipped);chunk("IEND",{});
 ofstream f(file,ios::binary);f.write((char*)out.data(),out.size());ensure(bool(f),file);
}
const V Z={0,0,1},white={255,255,255};
constexpr float pi=3.14159265359f,K=.564565552227082f,H=.82538823616f;
struct Camera{
 V u,h,v,eye,sun,spec;
 float scale=1;
 Camera(float degrees,int dim,float late=0){
  float az=(180-degrees)*pi/180.f;
  u={cosf(az),-sinf(az),0};h={sinf(az),cosf(az),0};
  v=h*K+Z*H;eye=-h*H+Z*K;
  float d=lerpf(.61f,1.38f,late);
  sun=unit(Z-u*d+h*(d*.39016f/K));
  spec=unit(unit(Z-u*.77f-h*.52f)+eye);scale=dim/896.f;
 }
 V basis(float a,float b,float c)const{return u*a+h*b+Z*c;}
};
enum Mode{PAINT,STEEL,GOLD,METAL,RUBBER,WOOL,LEATHER,PAPER,INK,LINEN,PLANT,SOIL,MATTE,LENS,SCREEN,AMBER,CYAN,RED,SPARKLE,GLASS};
struct Pigment{
 string name;V c[5];Mode type;float wear;
 V ramp(float k)const{
  k=clamp(k,0.f,3.999f);int l=int(k);
  return mix(c[l],c[l+1],k-l);
 }
};
vector<Pigment> palette;
void loadPigments(string path){
 ifstream s(path);
 vector<string> types={"paint","steel","gold","metal","rubber","wool","leather","paper","ink","linen","plant","soil","matte","lens","screen","amber","cyan","red","sparkle","glass"};
 string line;
 while(getline(s,line)){
  if(line.empty()||line[0]=='#')continue;
  istringstream l(line);Pigment p;
  l>>p.name;string x;for(auto& c:p.c){l>>x;c=color(x);}
  l>>x>>p.wear;
  auto i=find(types.begin(),types.end(),x);ensure(i!=types.end(),x);
  p.type=Mode(i-types.begin());palette.push_back(p);
 }
 ensure(palette.size()>20,"palette reading "+path);
}
struct Mat{float e[3][4];
 V rot(V p)const{
 V r;float* f=&r.x;
 for(int i=0;i<3;i++)f[i]=p.x*e[i][0]+p.y*e[i][1]+p.z*e[i][2];return r;
 }
 V move(V p)const{return rot(p)+V{e[0][3],e[1][3],e[2][3]};}
 V normal(V p)const{
 V a{e[0][0],e[1][0],e[2][0]},b{e[0][1],e[1][1],e[2][1]},c{e[0][2],e[1][2],e[2][2]};
 return unit(cross(b,c)*p.x+cross(c,a)*p.y+cross(a,b)*p.z);
 }
};
struct Vertex{V p,n;};
struct Tri{u32 a,b,c;};
struct Mesh{u32 nv,nt,bone,mat;};
struct Hit{u32 i=~0u;float t=1e30f,u=0,v=0;};
struct Surf{V p,n,b;u32 id,mat;};
struct Window{int l,r,t,b;};
class Model{
 RTCDevice device{};RTCScene space{};
 vector<Mat> poseData;
 vector<Vertex> ref;
 vector<Mesh> shapes;
 vector<Tri> triangles;
 vector<V> pos,nor;
 vector<u32> id;
 u32 joints,nFrames;
 vector<u32> geomToMesh;
public:
 bool glass=false;float radius=0;
 template<class T>void read(ifstream& f,vector<T>& data,u32 n){data.resize(n);f.read((char*)data.data(),sizeof(T)*n);ensure(bool(f),"short model");}
 Model(string file){
  device=rtcNewDevice("threads=4");ensure(device,"embree device");
  ifstream f(file,ios::binary);u32 a[6];f.read((char*)a,24);ensure(f.good()&&a[0]==8082026&&a[4]<10000000,"model version "+file);
  joints=a[1];nFrames=a[5];read(f,shapes,a[2]);read(f,ref,a[3]);read(f,triangles,a[4]);read(f,poseData,joints*nFrames);
  for(unsigned i=0;i<shapes.size();i++){
    auto& e=shapes[i];ensure(e.mat<palette.size()&&e.bone<joints,"mismatch: pigment or pose");
    glass|=palette[e.mat].type==GLASS;
    id.insert(id.end(),e.nt,i);
  }
  pos.resize(ref.size());nor.resize(ref.size());
 }
 ~Model(){if(space)rtcReleaseScene(space);rtcReleaseDevice(device);}
 void pose(int f){
  ensure(f>=0&&u32(f)<nFrames,"pose index");
  if(space)rtcReleaseScene(space);
  space=rtcNewScene(device);
  rtcSetSceneBuildQuality(space,RTC_BUILD_QUALITY_LOW);
  u32 vc=0,tc=0;
  vector<Tri> tri[2];geomToMesh.clear();
  vector<u32> face[2];
  for(auto m:shapes){
   const auto& p=poseData[f*joints+m.bone];
   for(u32 i=vc;i<vc+m.nv;i++){pos[i]=p.move(ref[i].p);nor[i]=p.normal(ref[i].n);}
   bool g=palette[m.mat].type==GLASS;
   for(u32 j=tc;j<tc+m.nt;j++){tri[g].push_back(triangles[j]);face[g].push_back(j);}
   vc+=m.nv;tc+=m.nt;
  }
  for(unsigned g=0;g<2;g++){
   if(tri[g].empty())continue;
   RTCGeometry geo=rtcNewGeometry(device,RTC_GEOMETRY_TYPE_TRIANGLE);
   V* p=(V*)rtcSetNewGeometryBuffer(geo,RTC_BUFFER_TYPE_VERTEX,0,RTC_FORMAT_FLOAT3,sizeof(V),pos.size());
   memcpy(p,pos.data(),sizeof(V)*pos.size());
   Tri* x=(Tri*)rtcSetNewGeometryBuffer(geo,RTC_BUFFER_TYPE_INDEX,0,RTC_FORMAT_UINT3,sizeof(Tri),tri[g].size());
   memcpy(x,tri[g].data(),tri[g].size()*sizeof(Tri));
   rtcSetGeometryMask(geo,1u<<g);rtcCommitGeometry(geo);rtcAttachGeometryByID(space,geo,g);rtcReleaseGeometry(geo);
   if(g==0)border=tri[0].size();
   geomToMesh.insert(geomToMesh.end(),face[g].begin(),face[g].end());
  }
  rtcCommitScene(space);ensure(rtcGetDeviceError(device)==RTC_ERROR_NONE,"build error");
 }
 // The lowest vertices are sampled after animation, including joint corrections.
 const vector<V>& surface()const{return pos;}
 u32 border;
 Hit ray(V e,V d,u32 mask=1,float near=.18f,float far=4500)const{
  RTCRayHit q;
  q.ray={e.x,e.y,e.z,near,d.x,d.y,d.z,0,far,mask,0,0};
  q.hit.geomID=RTC_INVALID_GEOMETRY_ID;rtcIntersect1(space,&q);
  if(q.hit.geomID==RTC_INVALID_GEOMETRY_ID)return {};
  return{geomToMesh[q.hit.primID+(q.hit.geomID?border:0)],q.ray.tfar,q.hit.u,q.hit.v};
 }
 bool occluded(V e,V d,float far)const{
  RTCRay q={e.x,e.y,e.z,.18f,d.x,d.y,d.z,0,far,1,0,0};rtcOccluded1(space,&q);return q.tfar<0;
 }
 Surf at(Hit h)const{
  auto t=triangles[h.i];float r=1-h.u-h.v;
  auto v=[&](const vector<V>& p){return p[t.a]*r+p[t.b]*h.u+p[t.c]*h.v;};
  return{v(pos),unit(v(nor)),ref[t.a].p*r+ref[t.b].p*h.u+ref[t.c].p*h.v,id[h.i],shapes[id[h.i]].mat};
 }
 Window extent(const Camera& cam,int dim,bool shadow=false)const{
  float l=dim,t=l,r=0,b=0;
  V drift=shadow?cam.sun/cam.sun.z:V{};
  for(auto p:pos){
   p=p-drift*p.z;
   float x=dim*.5f+dot(p,cam.u)*cam.scale,y=dim*(628.f/896)-dot(p,cam.v)*cam.scale;
   l=min(x,l);r=max(x,r);t=min(y,t);b=max(y,b);
  }
  float margin=2+(shadow?88.f:8.f)*cam.scale;
  return{max(0,(int)(l-margin)),min(dim,(int)(r+margin+1)),max(0,(int)(t-margin)),min(dim,(int)(b+margin+1))};
 }
};
