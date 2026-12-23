#include "press.h"
using Clock = std::chrono::steady_clock;
// Input stream: evaluated frame id, degrees, clock in cycles, density loss,
// aperture, visibility, two 3D anchor positions. No animation interpolation
// here. The original Blender keys are left intact.
int main(int argc,char** argv){
    if(argc!=6){
        cerr<<"bake <evaluated-dir> <out> <edge> <rays> <frames|probe|spin|plates>\n";return 1;
    }
    string folder=argv[2],mode=argv[5];
    fs::create_directories(folder);
    int n=atoi(argv[3]),rays=atoi(argv[4]),prev=-1,fr;
    auto start=Clock::now();
    Shapes m(argv[1]);float d,t,lost,open,gold;
    array<Light,2> eyes;
    cout<<fixed<<setprecision(6);
    while(cin>>fr>>d>>t>>lost>>open>>gold){
        for(auto& e:eyes)cin>>e.p.x>>e.p.y>>e.p.z;
        ensure(bool(cin),"anchors");
        if(prev!=fr)m.pose(fr);
        prev=fr;
        Render art(m,d,n,rays,2*pi*t,lost);
        for(int j=0;j<2;j++)eyes[j].project(art.cam,j*2-1,open,gold);
        char id[90];snprintf(id,90,"%03d-%02d",fr,(int)roundf(d/45.f));
        if(mode=="spin")snprintf(id,90,"spin-%03d",(int)roundf(d/3.75f));
        auto pix=lost>=.99999f?vector<Wash>(n*n):Plume(art).out;
        auto base=folder+"/"+id;
        int hi=(mode=="frames"?448:n);
        Pic ink=body(pix,n,hi,false,mode!="frames");
        int margin=hi;
        float mass=0,sum=0;
        int lo=hi,top=hi,right=0,bottom=0;
        for(int y=0;y<hi;y++)for(int x=0;x<hi;x++){
            auto &p=ink[y*hi+x];
            if(p.a>8){
                lo=min(lo,x);right=max(right,x);top=min(top,y);bottom=max(bottom,y);
                margin=min({margin,x,y,hi-1-x,hi-1-y});
                mass+=p.a/255.f;sum+=p.r/255.f*(p.a/255.f);
            }
        }
        cout<<id<<' '<<margin<<' '<<mass/(hi*hi)<<' '<<sum/(hi*hi);
        for(auto& e: eyes){
            int x=int(hi*(.5f+e.ux*2.35f/896)),y=int(hi*(628.f+e.uy*2.35f)/896);
            auto test=ink[clamp(y,0,hi-1)*hi+clamp(x,0,hi-1)];
            cout<<' '<<e.ux<<' '<<e.uy<<' '<<e.width<<' '<<e.thick<<' '<<e.ang<<' '<<e.a<<' '<<int(test.a)<<' '<<int(test.r);
        }
        cout<<' '<<lo<<' '<<top<<' '<<right<<' '<<bottom;
        if(mode=="frames"){
            raw(base+".art",ink);
            raw(base+".dot",body(pix,n,160,true));
            raw(base+".map",packed(pix,art,96));
        }else if(mode=="plates"){
            png(base+"-body.png",n,n,ink,8);
            png(base+"-eyes.png",n,n,gaze(Pic(n*n),n,eyes,true),8);
            png(base+"-plate.png",n,n,gaze(ink,n,eyes),8);
            png(base+"-mask.png",224,224,packed(pix,art,224),8);
        }else if(mode=="probe"||mode=="spin"){
            auto pic=gaze(ink,n,eyes);
            for(auto& p:pic)p=over(pack({39,14,35}),p);
            png(base+".png",n,n,pic,2);
        }else throw invalid_argument(mode);
        cout<<' '<<chrono::duration<float>(Clock::now()-start).count()<<endl;
    }
}
