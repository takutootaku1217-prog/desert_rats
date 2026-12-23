#include "press.h"
// Transfer a continuous colour field under the outer two transparent pixels.
// Godot samples per-cell UVs with a half-texel margin.
void wet(Pic& pic,int n){
    auto original=pic;
    for(int r=1;r<3;r++){
        for(int y=1;y<n-1;y++)for(int x=1;x<n-1;x++){
            int j=y*n+x;
            if(original[j].a)continue;
            V sum{};float k=0;
            for(auto m:{j-1,j+1,j+n,j-n,j-1-n,j-1+n,j+1-n,j+1+n}){
               float a=float(original[m].a);
               sum+=rgb(original[m])*a;k+=a;
            }
            if(k>0)pic[j]=pack(sum/k,1.f/255);
        }
        original=pic;
    }
    for(auto& p:pic)if(p.a<2)p.a=0;
}
int main(int argc,char** argv){
    if(argc!=3)return 1;
    const string src=argv[1],out=argv[2];
    fs::create_directories(out);
    string file;
    int from,count,direction,cols;
    float q;
    while(cin>>file>>from>>count>>direction>>cols>>q){
        string ext=file.substr(file.rfind('.')+1);
        bool mask=ext=="map" || ext=="way";
        int n=ext=="art"?448:(ext=="way"?80:(mask?96:160));
        ensure(count>0&&count%cols==0&&n*cols<=4096,"sheet dimensions");
        Pic sheet(n*n*count);
        #pragma omp parallel for schedule(static)
        for(int i=0;i<count;i++){
            char id[90];snprintf(id,90,"%03d-%02d.",from+i,direction);
            Pic a(n*n);
            ifstream f(src+"/"+id+ext,ios::binary);
            f.read((char*)a.data(),a.size()*4);ensure(bool(f),id);
            if(!mask)wet(a,n);
            int to=(i%cols)*n+(i/cols)*n*n*cols;
            for(int j=0;j<n;j++){
                memcpy(sheet.data()+to+j*n*cols,a.data()+j*n,n*4);
            }
        }
        webp(out+"/"+file+".webp",n*cols,n*(count/cols),sheet,q);
    }
}
