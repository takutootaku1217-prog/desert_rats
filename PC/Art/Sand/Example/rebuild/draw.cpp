#include "shade.h"
using Clock=chrono::steady_clock;
extern "C" size_t WebPEncodeRGBA(const uint8_t*,int,int,int,float,uint8_t**);
extern "C" void WebPFree(void*);
static void make_view(const string& path,int w,const vector<RGBA>& buf,float q){
 uint8_t* data=nullptr;size_t n=WebPEncodeRGBA(reinterpret_cast<const uint8_t*>(buf.data()),w,w,w*4,q,&data);
 ensure(n>0,"WebP encode");
 ofstream out(path,ios::binary);out.write(reinterpret_cast<const char*>(data),n);WebPFree(data);
 ensure(out.good(),"could not save "+path);
}
int main(int argc,char** argv) try{
 ensure(argc>=7,"draw key models maps shots.txt directory samples [one] [step]");
 string k=argv[1],path=argv[2],st=argv[3],dst=argv[5];
 auto start=Clock::now();
 loadPigments("rebuild/pigment.txt");
 brushes(st+"/"+k+".strokes");
 Model m(path+"/"+k+".ink3");
 int rays=stoi(argv[6]),side=164;
 bool only=argc>7&&string(argv[7])=="one";
 bool game=argc>7&&string(argv[7])=="game";
 ensure(rays>0&&rays<=86,"rays");
 string tag,channels;
 float deg;int pose,display,dim;
 ifstream input(argv[4]);ensure(input.good(),"list");
 for(auto style:{"B","C"})for(auto folder:{"Field","Frames","Masters","High","Shadows"})fs::create_directories(dst+"/"+style+"/"+folder+"/"+k);
 auto elapsed=[&](){return chrono::duration<double>(Clock::now()-start).count();};
 int last=-1;
 while(input>>tag>>pose>>deg>>display>>dim>>channels){
   auto shot=Clock::now();
   ensure(display<=dim&&dim<=2640,"invalid dimensions");
   auto has=[&](char v){return channels.find(v)!=string::npos;};
   auto write=[&](const Cel::Twin& p,string category,int w,string suffix=""){
     for(int i=0;i<(only?1:2);i++){
       string root=dst+(i?"/C/":"/B/")+category+"/"+k+"/"+tag+suffix;
       const auto& f=i?p.c:p.b;
       ensure(f.size()==w*w,"empty");
       if(game && i==1 && category=="Frames" && suffix.empty()){
         auto dir=dst+"/C/Inspect/"+k;fs::create_directories(dir);
         make_view(dir+"/"+tag+".webp",w,f,has('T')?89.f:93.f);
       }else png(root+".png",w,w,f,4);
     }
   };
   if(last!=pose){m.pose(pose);last=pose;}
   if(has('F')||has('H')){
     Cel cel(m,deg,dim,rays);cel.trace();
     if(has('H'))write(cel.resolve(display,false,!only),has('M')?"Masters":"Frames",display);
     if(has('F'))write(cel.resolve(side,true,!only),"Field",side);
   }
   if(has('S'))write(shade(m,deg,192,max(32,rays)),has('T')?"Frames":"Shadows",192,"_s");
   if(has('L'))write(shade(m,deg,display,max(36,rays)),"Masters",display,"_s");
   cout<<k<<" "<<tag<<" "<<pose<<" "<<deg<<" "<<channels<<" "<<elapsed()<<" sec   +"<<chrono::duration<double>(Clock::now()-shot).count()<<endl;
 }
 return 0;
}catch(const exception& e){cerr<<e.what()<<endl;return 1;}
