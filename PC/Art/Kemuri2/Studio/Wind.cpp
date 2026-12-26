// Attribute transfer from the source .blend AND six new volumes. No tracing
// or file I/O is needed in the game. Analytic vector extension past a contour
// keeps lookup well conditioned when a vertex stretches into clear air.
#include "plume.h"
#include <iomanip>
#include <omp.h>

constexpr int MAP=128, BOX=56, HEADS=8, BANKS=6, ROWS=30, FRAMES=145;
constexpr float PIN=.70089285714f, PX=2.35f/896, EXT=1.5f;
struct Way { V point; float rad=0, arc=0; V tangent; int thread=0; };
struct Course {
    vector<Way> samples;
    void read(int index, string path, Camera &cam){
        ifstream in(path);
        ensure(bool(in),"read centerline "+path);
        vector<Way> line;V p;float r,tot=0,ar=0;
        V prev;
        while(in>>p.x>>p.y>>p.z>>r){
            if(!line.empty())tot+=mag(p-prev);
            prev=p;
            Way w{{dot(p,cam.u),-dot(p,cam.v),dot(p,cam.eye)},r,tot,{},index};
            line.push_back(w);
        }
        const int size=int(line.size());
        for(int k=0;k<size;k++){
            auto q=line[k];
            q.arc/=tot;
            q.tangent=unit(line[min(k+2,size-1)].point-line[max(k-2,0)].point);
            samples.push_back(q);
        }
    }
    RGBA evaluate(float x,float y) const {
        V flow{};float s0=0.,len=0,dep=0;
        float nearest=1e10;
        // Primary fold defines the eddy; the thin dry strokes affect its banks.
        float scores[768];
        int k=0;
        for(auto w:samples){
            float dx=w.point.x-x,dy=w.point.y-y;
            float q=dx*dx+dy*dy+.37f*powf(max(0.f,11-w.rad),2);
            if(w.thread)q+=w.thread==1?139.f:230.f;
            nearest=min(q,nearest);
            scores[k++]=q;
        }
        k=0;
        float span=106.f+min(3000.f,nearest)*.62f;
        for(auto &w:samples){
            float dist=scores[k++]-nearest;if(dist>span*5.2f)continue;
            float wt=expf(-dist/span)*(w.thread==0?1.f:.51f);
            flow+=w.tangent*wt;len+=w.arc*wt;dep+=w.point.z*wt;s0+=wt;
        }
        flow=flow/s0;dep/=s0;
        const float u=len/s0;
        float scale=1.f/max(.54f,sqrtf(flow.x*flow.x+flow.y*flow.y));
        return {conv(128+flow.x*scale*126),conv(128+flow.y*scale*126),
                conv(255.f*u),conv(255.f*clamp(.5f+dep/480.f,.012f,.99f))};
    }
};
void currents(string mesh,string out){
    vector<RGBA> wind(MAP*MAP*HEADS*BANKS);
    ofstream arrows(out+"/Waypoints.json");
    arrows<<fixed<<setprecision(6)<<"[";
    for(int d=0;d<HEADS;d++){
        Camera cam(d*45,896);
        if(d)arrows<<",";
        arrows<<"[";
        for(int g=0;g<BANKS;g++){
            Course study;
            for(int j=0;j<4;j++)study.read(j,mesh+"/p"+to_string(g)+"/line"+to_string(j)+".xyz",cam);
            ensure(study.samples.size()<768,"stroke capacity");
            if(g)arrows<<",";
            arrows<<"[";
            for(int k=0;k<int(study.samples.size());k+=3){
                Way u=study.samples[k];
                if(u.thread!=0)break;
                if(k)arrows<<",";
                arrows<<.5f+PX*u.point.x<<","<<PIN+PX*u.point.y;
            }
            arrows<<"]";
            #pragma omp parallel for schedule(static)
            for(int y=0;y<MAP;y++)for(int x=0;x<MAP;x++){
                float tx=((x+.5f)/MAP-.5f)*EXT/PX,ty=((y+.5f)/MAP-PIN)*EXT/PX;
                wind[d*MAP+x+(g*MAP+y)*MAP*HEADS]=study.evaluate(tx,ty);
            }
        }
        arrows<<"]";
    }
    arrows<<"]\n";
    png(out+"/Courses.png",MAP*HEADS,MAP*BANKS,wind,8);
}
struct Id {
    int region;
    string name;
    // The distant loops fade first. Do not punch a hole in the face or its brow.
    float amount(float arc,float mat,V v) const {
        if(!region)return 0;
        if(name=="Crown"||name=="Brow.wind"||name=="Wake")return .13f+.87f*ss(.14f,.56f,arc);
        if(name=="Wrap"||name=="Mantle")return .14f+.49f*ss(.26f,.91f,arc);
        if(name=="Wake.root"||name=="Wake.fold")return .04f+.93f*ss(.23f,.88f,arc);
        if(name.find("Reverse.split")==0||name=="Spill.reed"||name=="River.rear"||name=="Reverse.tail")
            return .30f+.70f*ss(.24f,.80f,arc);
        return .46f+.54f*ss(.1f,.57f,arc);
    }
};
void source(string mesh,string stock,string out){
    int stride=BOX*ROWS;
    vector<RGBA> weight(stride*stride*2,{0,0,0,255});
    Shapes sculpture(stock);
    vector<Id> tags;int k;string part;
    ifstream inp(mesh+"/layers.txt");
    while(inp>>k>>part)tags.push_back({k,part});
    ensure(tags.size()==55,"mesh manifest");
    // Chronological frame changes keep the grid layout identical in all views.
    for(int fr=1;fr<=FRAMES;fr++){
        sculpture.pose(fr);
        #pragma omp parallel for schedule(static)
        for(int d=0;d<8;d++){
            Camera cam(d*45,896);
            int id=(fr-1)*8+d,x0=id%ROWS*BOX,y0=id/ROWS*BOX;
            // Coverage-weighted extrapolation into a short, soft UV collar.
            int sub=BOX*2;
            vector<Wash> hits(sub*sub);
            for(int y=0;y<sub;y++)for(int x=0;x<sub;x++){
                V o=cam.eye*590+cam.u*(((x+.5f)/sub-.5f)/PX)+cam.v*((PIN-(y+.5f)/sub)/PX);
                float visible=1.f;V zones{};
                for(int n=0;n<8;n++){
                    auto q=sculpture.trace(o,-cam.eye);
                    if(q.hit.geomID==RTC_INVALID_GEOMETRY_ID)break;
                    V v=o-cam.eye*q.ray.tfar;
                    o=v-cam.eye*.045f;
                    V normal{q.hit.Ng_x,q.hit.Ng_y,q.hit.Ng_z};
                    if(dot(normal,cam.eye)<=0)continue;
                    auto ids=sculpture.index[q.hit.primID];
                    auto a=sculpture.data[ids.a],b=sculpture.data[ids.b],c=sculpture.data[ids.c];
                    float arc=a.f+(b.f-a.f)*q.hit.u+(c.f-a.f)*q.hit.v;
                    auto &label=tags[int(a.id)];
                    float den=a.kind==0?1.f:a.kind==4?.48f:.86f;
                    float area=label.amount(arc,a.kind,v)*visible*den;
                    if(label.region==1)zones.x+=area;
                    if(label.region==2)zones.y+=area;
                    if(label.region==3)zones.z+=area;
                    visible*=1-den;
                    if(visible<.018f)break;
                }
                hits[y*sub+x]={zones,{},1-visible};
            }
            auto soft=average(hits,sub,2);
            auto halo=average(soft,sub,3);
            for(int y=0;y<BOX;y++)for(int x=0;x<BOX;x++){
                int p=sub*(2*y+1)+(2*x+1);
                auto q=(soft[p]*.68f+halo[p]*.32f);
                auto colour=q.up().col*ss(.004f,.048f,halo[p].a);
                weight[(y0+y)*stride+x0+x]=pack(colour*255,clamp(.04f+halo[p].a*.96f,.04f,1.f));
            }
        }
        if(fr%30==0)cout<<fr<<" "<<flush;
    }
    png(out+"/Sectors.png",stride,BOX*((8*FRAMES+ROWS-1)/ROWS),weight,8);
    cout<<"masks: "<<8*FRAMES<<endl;
}
int main(int c,char**v){
    ensure(c==4,"Wind VOLUMES ORIGINAL_STOCK TARGET");
    fs::create_directories(v[3]);
    currents(v[1],v[3]);source(v[1],v[2],v[3]);return 0;
}
