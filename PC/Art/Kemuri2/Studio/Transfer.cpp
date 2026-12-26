// Signed inter-frame travel for each of the added curl volumes. Unlike a
// screen-space optical flow approximation the two poses share real vertices.
// BA carries the evolving pigment tangent. 40*40 cells, 40 x 30 cells per page.
#include "press.h"
#include <omp.h>

constexpr int N=40, W=N*40, Ht=N*30;
constexpr float PIN=.70089285714f, PX=2.35f/896;

vector<P> frame(string folder,int i, size_t n){
    char filename[32];snprintf(filename,sizeof(filename),"/%02d.bin",i);
    vector<P> a(n);
    ifstream src(folder+filename,ios::binary);
    src.read((char*)a.data(),a.size()*sizeof(P));
    ensure(src.good(),"incoming shape segment");
    return a;
}

void solve(const Shapes& m, const Camera& cam,const vector<V>& delta,const array<float,4>& box,
           int d,int g,int i,Pic &sheet){
    int w=N*3;
    vector<Wash> samples(w*w);
    for(int y=0;y<w;y++)for(int x=0;x<w;x++){
        float u=lerpf(box[0],box[2],(x+.5f)/w);
        float v=lerpf(box[1],box[3],(y+.5f)/w);
        V o=cam.eye*600+cam.u*((u-.5f)/PX)+cam.v*((PIN-v)/PX);
        Wash p{};
        for(int layer=0;layer<5;layer++){
            auto hit=m.trace(o,-cam.eye);
            if(hit.hit.geomID==RTC_INVALID_GEOMETRY_ID)break;
            o=o-cam.eye*(hit.ray.tfar+.024f);
            V normal=unit({hit.hit.Ng_x,hit.hit.Ng_y,hit.hit.Ng_z});
            float weight=dot(normal,cam.eye);
            if(weight<0)continue;
            auto ids=m.index[hit.hit.primID];
            auto a=m.data[ids.a];
            float r=hit.hit.u,t=hit.hit.v,s=1-r-t;
            auto lerp=[&](const vector<V>& v){return v[ids.a]*s+v[ids.b]*r+v[ids.c]*t;};
            float radius=a.width*s+m.data[ids.b].width*r+m.data[ids.c].width*t;
            float blend=(a.kind==4?.41f:.9f)*(.35f+.65f*ss(.08f,.55f,weight))*(1-p.a)*ss(.12f,2.f,radius);
            p.col+=lerp(delta)*blend;
            p.field+=lerp(m.flow)*blend;
            p.a+=blend;
            if(p.a>.91f)break;
        }
        samples[y*w+x]=p;
    }
    auto body=reduce_area(samples,w,N);
    auto fine=average(body,N,1),wide=average(fine,N,3);
    int tx=((d%4)*10+(g%2)*5+i%5)*N;
    int ty=((d/4)*15+(g/2)*5+i/5)*N;
    for(int y=0;y<N;y++)for(int x=0;x<N;x++){
        int j=y*N+x;
        Wash q=body[j]*.61f+fine[j]*.34f+wide[j]*.05f;
        float weight=ss(.0004f,.012f,q.a);
        auto value=q.up();
        float dx=dot(value.col,cam.u),dy=-dot(value.col,cam.v);
        auto tangent=unit(value.field);
        float vx=dot(tangent,cam.u),vy=-dot(tangent,cam.v);
        sheet[(ty+y)*W+tx+x]={conv(128+dx*7*weight),conv(128+dy*7*weight),
                                conv(128+119*vx*weight),conv(128+119*vy*weight)};
    }
}
int main(int c,char**v){
    ensure(c==4,"Transfer VOLUMES EXTENTS OUTPUT");
    Pic page(W*Ht,{128,128,128,128});
    array<array<array<float,4>,6>,8> boxes;
    ifstream in(v[2]);
    for(auto &d:boxes)for(auto &g:d)for(auto &val:g)in>>val;
    ensure(in.good(),"extent table");
    for(int group=0;group<6;group++){
        string folder=string(v[1])+"/p"+to_string(group);
        Shapes sculpture(folder);
        auto n=sculpture.data.size();vector<V> delta(n);
        for(int i=0;i<24;i++){
            auto a=frame(folder,i,n),b=frame(folder,i+1,n);
            for(size_t k=0;k<n;k++){
                delta[k]=b[k].rest-a[k].rest;
                sculpture.pos[k]=(a[k].rest+b[k].rest)*.5f;
                sculpture.data[k]=a[k];sculpture.data[k].width=.5f*(a[k].width+b[k].width);
            }
            sculpture.build();
            #pragma omp parallel for schedule(dynamic,1)
            for(int d=0;d<8;d++)
                solve(sculpture,Camera(45*d,896),delta,boxes[d][group],d,group,i,page);
        }
        cout<<group<<" "<<flush;
    }
    png(v[3],W,Ht,page,8);cout<<"1152 directed transitions"<<endl;
}
