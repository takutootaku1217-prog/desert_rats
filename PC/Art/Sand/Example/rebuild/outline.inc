 // Linked exterior and interior contours. The native game pass uses its own
 // radii, eye exception and coverage. The design drawing is never shrunk for it.
 struct Twin{vector<RGBA> b,c;};
 inline float pressure(const Paint& p,float lit,bool field)const{
    float v=ss(.87f,3.94f,p.key);
    float base=field?1.106f:5.60f;
    float drift=1.13f-.15f*v-.20f*lit+.26f*p.grain;
    if(p.role==NAIL||p.role==TINE||p.role==ANT||p.role==EAR)drift*=.91f;
    return base*drift;
 }
 inline V lineColor(const Paint& q,float lit,int mode)const{
    float beam=ss(.48f,3.65f,q.key);
    float a=s(.34f*beam+.72f*lit+.10f*q.grain);
    V sepia={44,14,26},russet={106,43,32};
    if(q.role==PELT||q.role==MASK||q.role==TINE||q.role==ANT||q.role==NAIL)russet={122,50,32};
    if(q.role==RUFF||q.role==EAR)russet={95,24,40};
    if(q.role==ORBIT||q.role==PUPIL)russet={53,14,25};
    return mix(sepia,russet,a*(mode?.79f:1.f));
 }
 Twin resolve(int side,bool field,bool makeC=true)const{
    Twin pic;pic.b.resize(side*side);if(makeC)pic.c.resize(side*side);
    float step=float(len)/side;
    float ext=field?step:1.f/px;
    float dep=field?.64f*step:3.83f/px;
    int r=ceilf((field?1.46f:7.85f)*ext+.64f);
    int ri=ceilf(dep+.53f);
    auto box=m.extent(cam,len);
    int x0=max(0,int((box.l-r)/step)-1),x2=min(side,int((box.r+r)/step)+2);
    int y0=max(0,int((box.t-r)/step)-1),y2=min(side,int((box.b+r)/step)+2);
    #pragma omp parallel for schedule(dynamic,3)
    for(int v=y0;v<y2;v++)for(int u=x0;u<x2;u++){
       int ci=v*side+u;
       V sum[2]{},strong[2]{},weak[2]{},glint{};float a[2]{},bright=-1,dim=300;
       float gleams=0,covered=0;const int styles=makeC?2:1;
       float x1=u*step,y1=v*step,xend=(u+1)*step,yend=(v+1)*step;
       for(int y=int(y1);y<yend;y++)for(int x=int(x1);x<xend;x++){
          float filter=(min(xend,float(x+1))-max(x1,float(x)))*(min(yend,float(y+1))-max(y1,float(y)));
          if(filter<1e-6f)continue;
          const Paint& p=at(x,y);
          if(p.id<0){
             // Closest strong outline wins. The contact side is heavier; lit tips taper.
             float best[2]{};
             const Paint* neighbor[2]{};float ray[2]{};
             for(int j=-r;j<=r;j++)for(int i=-r;i<=r;i++){
               if(i*i+j*j>r*r)continue;
               const auto& q=at(x+i,y+j); if(q.id<0)continue;
               float dis=sqrtf(float(i*i+j*j));
               float lit=s((.48f+.49f*(.62f*i+.78f*j)/dis)*(.36f+.64f*ss(.5f,3.72f,q.key)));
               float w=pressure(q,lit,field)*ext;
               for(int b=0;b<styles;b++){
                 float pen=w*(b?1.23f+.24f*q.grain:1.f);
                 if(pen+.56f-dis>best[b]){best[b]=pen+.56f-dis;neighbor[b]=&q;ray[b]=lit;}
               }
             }
             for(int b=0;b<styles;b++)if(neighbor[b]){
                 float w=filter*s(best[b]);sum[b]+=lineColor(*neighbor[b],ray[b],b)*w;a[b]+=w;
             }
             continue;
          }
          covered+=filter;
          float line=0,join=0,border=0,accent=0;int facing=-1;
          bool eye=p.role==IRIS||p.role==STAR||p.role==PUPIL||p.role==ORBIT;
          bool fur=p.role==PELT||p.role==RUFF||p.role==EAR||species==1&&p.role==MASK;
          for(int j=-ri;j<=ri;j++)for(int i=-ri;i<=ri;i++){
             if((!i&&!j)||i*i+j*j>ri*ri)continue;
             const auto &q=at(x+i,y+j);
             float sep=sqrtf(float(i*i+j*j));
             if(q.id<0){border=max(border,s(dep*.39f+.59f-sep));continue;}
             float delta=q.z-p.z;bool same=q.id==p.id;
             if(same&&delta<px*sep*3.f+.9f)continue;
             float depth=ss(.13f,11,delta),fall=ss(.63f,-.26f,dot(q.n,p.n));
             float back=ss(6.f,23.f,delta);
             float w=dep,amount=0;
             if(delta>0){
               amount=same?depth*fall*.83f:s(.53f+.48f*depth+.26f*fall);
               if(!same&&q.mat==p.mat)amount*=.29f+.70f*ss(1.f,14.f,delta);
               if(q.role==STAR||q.role==IRIS||q.role==PUPIL)amount=.10f;
               if(p.role==DETAIL||q.role==DETAIL)amount*=.58f;
               if(fur){
                 if(q.role==PELT&&p.role==PELT)amount*=.34f+.58f*back;
                 if((q.role==MASK||p.role==MASK)&&q.role!=ORBIT&&p.role!=ORBIT)amount*=.38f+.52f*back;
               }
               if(q.role==ROOT&&p.role==SLAB)amount*=.71f;
               float cut=w*(.63f+.42f*depth+.20f*fall+.13f*back-.19f*ss(1.7f,3.42f,p.key));
               float v=amount*s(cut+.59f-sep);
               if(v>line){line=v;facing=q.role;}
               if(delta>8)join=max(join,s(w*1.28f+.54f-sep)*back);
             }else if(!same){
               if(i+j<0 && p.key>1.94f)accent=max(accent,ss(7,29,-delta)*s(w*.63f+.57f-sep));
               if(delta< -4)line=max(line,s(w*.31f+.49f-sep)*.23f*fall);
             }
          }
          if(p.role==IRIS||p.role==STAR){gleams+=filter;glint+=p.rgb[0]*filter;}
          bool peak=luma(p.rgb[0])>bright;
          bool hollow=luma(p.rgb[0])<dim;
          if(peak)bright=luma(p.rgb[0]);
          if(hollow)dim=luma(p.rgb[0]);
          for(int b=0;b<styles;b++){
             V c=p.rgb[b];
             if(!eye){
                V ink=mix(V{48,16,33},V{122,50,35},ss(.25f,3.48f,p.key)*(b?.54f:.76f));
                if(p.role==RUFF)ink={78,13,35};
                float mass=(.86f+.21f*b)*(1-.10f*ss(2,3.3f,p.key));
                if(facing==ORBIT)mass=1;
                c=mix(c,ink,s(line*mass+join*(.085f+.17f*b)));
                c=mix(c,lineColor(p,.35f,b),border*(.46f+.16f*b));
                if(p.role!=ORBIT&&p.role!=GROOVE)c=mix(c,{255,214,145},(.13f+.095f*b)*accent*(.73f+p.grain));
             }
             if(peak)strong[b]=c;
             if(hollow)weak[b]=c;
             sum[b]+=c*filter;a[b]+=filter;
          }
       }
       for(int b=0;b<styles;b++){
          auto& rgba=b?pic.c[ci]:pic.b[ci];
          if(a[b]<.0001f)continue;
          V c=sum[b]/a[b];float alpha=s(a[b]/(step*step));
          if(field){
             // Tighten the silhouette without an all-black 1px fringe.
             alpha=ss(.115f,.88f,alpha);
             if(alpha<.025f)continue;
             if(covered>0){
               float span=ss(62,154,bright-dim);
               float bias=(luma(c)-dim)/max(1.f,bright-dim);
               if(bias<.40f)c=mix(c,weak[b],.23f*span);
               if(bias>.65f)c=mix(c,strong[b],.21f*span);
               if(gleams>0)c=mix(c,glint/gleams,.84f*ss(.04f,.41f,gleams/a[b]));
             }
          }
          rgba=pack(c,alpha);
       }
    }
    return pic;
 }
