// Bake independent, moving volumes with the same ink, lens and key light as #31.
// Compile with the first-stage Kemuri/Studio as an include directory.
#include "press.h"
#include <omp.h>
constexpr int SAMPLES=25;
constexpr float EXPAND=1.5f, PIN=628.f/896;
struct Box {
    int x0=9999,y0=9999,x1=0,y1=0;
    void add(int x,int y){
        x0=min(x,x0);y0=min(y,y0);x1=max(x1,x+1);y1=max(y1,y+1);
    }
    int w()const{return x1-x0;}
    int h()const{return y1-y0;}
    void pad(int n,int w) {
        ensure(x1>x0&&y1>y0,"empty bank");
        x0=max(0,(x0-n)&~1);y0=max(0,(y0-n)&~1);
        x1=min(w,(x1+n+1)&~1);y1=min(w,(y1+n+1)&~1);
    }
};
struct Slice{
    Box box;
    int edge=0;
    vector<Pic> frames;
    void append(Pic&& pic,int n) {
        for(int y=0;y<n;y++)for(int x=0;x<n;x++){
            if(pic[y*n+x].a>2)box.add(x,y);
        }
        frames.push_back(std::move(pic));edge=n;
    }
};
// Every region has an independent aperture, shared across all 25 moments.
// Stack two columns of three 5x5 sheets. Keep a transparent gutter in every tile.
void save(const string& folder, const string& code, vector<Slice>& group){
    int W=0,H=0;
    array<int,3> rows{};
    array<int,2> cols{};
    for(int j=0;j<6;j++){
        auto& band=group[j];int n=band.edge;
        auto& box=band.box;
        box.pad(n>400?6:4,n);
        rows[j/2]=max(rows[j/2],5*box.h());
        cols[j%2]=max(cols[j%2],5*box.w());
    }
    W=cols[0]+cols[1];H=rows[0]+rows[1]+rows[2];
    ensure(W<=4096&&H<=4096,code+" oversize "+to_string(W)+"x"+to_string(H));
    Pic page(W*H);
    ofstream desc(folder+"/"+code+".json");
    desc<<fixed<<setprecision(8)<<"{\"size\":["<<W<<","<<H<<"],\"banks\":[";
    for(int j=0;j<6;j++){
        auto& band=group[j];auto& box=band.box;
        int n=band.edge;
        int x0=j%2?cols[0]:0;
        int y0=j>=4?rows[0]+rows[1]:j>=2?rows[0]:0;
        // Coordinates in the untrimmed body frame, and the UV of age zero.
        auto u=[&](int x){return (float(x)/n-.5f)*EXPAND+.5f;};
        auto v=[&](int y){return (float(y)/n-PIN)*EXPAND+PIN;};
        if(j)desc<<",";
        desc<<"["<<u(box.x0)<<","<<v(box.y0)<<","<<u(box.x1)<<","<<v(box.y1)<<","
            <<float(x0)/W<<","<<float(y0)/H<<","<<float(box.w())/W<<","<<float(box.h())/H<<"]";
        for(int i=0;i<(int)band.frames.size();i++){
            int x=x0+(i%5)*box.w(),y=y0+(i/5)*box.h();
            for(int k=0;k<box.h();k++)
                memcpy(&page[(y+k)*W+x],&band.frames[i][(box.y0+k)*n+box.x0],box.w()*4);
        }
        band.frames.clear();
    }
    desc<<"]}\n";
    cout<<"  "<<code<<" "<<W<<"x"<<H<<flush;
    webp(folder+"/"+code+".webp",W,H,page,code[0]=='F'?86.f:94.f);
}
void poses(const string& folder,const string& out,int dir,int base,int rays,bool check){
    auto start=chrono::steady_clock::now();
    vector<Slice> art(6),dot(6);
    cerr<<"turn "<<dir<<endl;
    const int w=int(base*EXPAND);
    for(int g=0;g<6;g++){
        auto path=folder+"/p"+to_string(g);
        Shapes mesh(path);
        for(int i=0;i<SAMPLES;i++){
            if(check && i!=16)continue;
            char name[32];snprintf(name,sizeof(name),"/%02d.bin",i);
            ifstream in(path+name,ios::binary);
            in.read((char*)mesh.data.data(),mesh.data.size()*sizeof(P));
            ensure(in.good(),"read stroke vertices");
            mesh.pose(1);
            Render pass(mesh,dir*45,w,rays,.186f*i+.337f*g,0.f);
            pass.cam.scale/=EXPAND;pass.px*=EXPAND;
            Plume wet(pass);
            // Do not put an opaque colour into empty pixels. The shader mixes
            // successive wet strokes in premultiplied space, before compositing.
            auto ink=body(wet.out,w,w,false);
            if(check)png(out+"/sample"+to_string(g)+".png",w,w,ink);
            art[g].append(std::move(ink),w);
            dot[g].append(body(wet.out,w,240,true),240);
        }
        cout<<" "<<g<<flush;
    }
    cout<<" bearing "<<dir;
    save(out,"F"+to_string(dir),art);save(out,"N"+to_string(dir),dot);
    cout<<"   "<<chrono::duration<float>(chrono::steady_clock::now()-start).count()<<"s"<<endl;
}
int main(int argc,char**argv){
    if(argc<7)return 2;
    string in=argv[1],out=argv[2];fs::create_directories(out);
    auto first=stoi(argv[3]),last=stoi(argv[4]);
    for(int j=first;j<=last;j++)poses(in,out,j,stoi(argv[5]),stoi(argv[6]),argc>7);
}
