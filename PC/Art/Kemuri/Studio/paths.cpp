#include "press.h"
// A path atlas transports the actual 3D surface motion to the space between
// consecutive poses. Compute the residual after tracking the eye anchor. UV
// scroll noise in the game is independent of this geometric reconstruction.
struct Movement {
    V sum{};
    float alpha=0;
    Movement operator+(const Movement& p)const{return {sum+p.sum,alpha+p.alpha};}
    Movement operator-(const Movement& p)const{return {sum-p.sum,alpha-p.alpha};}
    Movement operator*(float k)const{return {sum*k,alpha*k};}
};
void vectors(const Shapes& m, const Camera& cam, const vector<V>& delta, const string& output){
    int width=80,w=width*2;float px=896.f/(w*2.35f);
    vector<Movement> samples(w*w);
    #pragma omp parallel for schedule(dynamic,8)
    for(int row=0;row<w;row++)for(int x=0;x<w;x++){
        V o=cam.eye*570+cam.u*((x+.5f-w*.5f)*px)+cam.v*((w*628.f/896-.5f-row)*px);
        Movement e;
        for(int i=0;i<6;i++){
            auto hit=m.trace(o,-cam.eye);
            if(hit.hit.geomID==RTC_INVALID_GEOMETRY_ID)break;
            o=o-cam.eye*(hit.ray.tfar+.023f);
            V normal=unit({hit.hit.Ng_x,hit.hit.Ng_y,hit.hit.Ng_z});
            float light=dot(normal,cam.eye);
            if(light<0)continue;
            auto tri=m.index[hit.hit.primID];
            float y=hit.hit.u,z=hit.hit.v;
            V residual=delta[tri.a]*(1-y-z)+delta[tri.b]*y+delta[tri.c]*z;
            float trail=(m.data[tri.a].kind==4?.53f:.95f);
            float a=(1-e.alpha)*trail*(.48f+.52f*ss(.02f,.43f,light));
            e.sum+=residual*a;
            e.alpha+=a;
            if(e.alpha>.94f)break;
        }
        samples[row*w+x]=e;
    }
    auto mid=reduce_area(samples,w,width);
    auto fine=average(mid,width,1), broad=average(fine,width,4);
    auto edge=average(broad,width,5);
    Pic pix(width*width);
    for(int i=0;i<width*width;i++){
        auto any=mid[i]*.51f+fine[i]*.41f+broad[i]*.08f+edge[i]*.01f;
        V r=any.sum/max(.0003f,any.alpha);
        r=r*ss(.0001f,.004f,any.alpha);
        float x=dot(r,cam.u)*3.2f;
        float y=-dot(r,cam.v)*3.2f;
        pix[i]=pack({128+x,128+y,128+x});
    }
    raw(output+".way",pix);
}
void adjust(const Shapes& m,float d,float lost,const string& base){
    Pic old(96*96);
    ifstream f(base+".map",ios::binary);
    f.read((char*)old.data(),old.size()*4);ensure(bool(f),"existing mask file");
    auto sh=shade(Render(m,d,96,1,0,lost),96);
    for(int i=0;i<96*96;i++)old[i].a=conv(255*(1.f-roundf(sh[i]*125)/125.f));
    raw(base+".map",old);
}
int main(int argc,char**argv){
    if(argc<3)return 2;
    bool retrofit=argc>3 && string(argv[3])=="--shade";
    Shapes m(argv[1]);
    string folder=argv[2];
    int fr,next;
    float lost;
    V gaze;
    while(cin>>fr>>next>>lost>>gaze.x>>gaze.y>>gaze.z){
        m.pose(fr);
        if(retrofit)for(int i=0;i<8;i++){
            char id[40];snprintf(id,40,"/%03d-%02d",fr,i);
            adjust(m,i*45.f,lost,folder+id);
        }
        auto previous=m.pos;
        m.pose(next);
        vector<V> delta(m.pos.size());
        for(size_t i=0;i<m.pos.size();i++){
            delta[i]=m.pos[i]-previous[i]-gaze;
            m.pos[i]=(m.pos[i]+previous[i])*.5f;
        }
        m.build();
        for(int i=0;i<8;i++){
            char id[40];snprintf(id,40,"/%03d-%02d",fr,i);
            vectors(m,Camera(i*45.f,896),delta,folder+id);
        }
        cout<<fr<<' '<<next<<endl;
    }
}
