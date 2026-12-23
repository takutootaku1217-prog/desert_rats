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
