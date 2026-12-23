// Paints the ground swatches and the relief of the campaign map. See docs/WORLD_MAP.md.
// gcc -O3 -march=native -ffast-math -fopenmp world_ground_bake.c -lm -o bake && ./bake outdir
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#define N 1024
#define M 2048
typedef struct{float r,g,b;}V;
static V col[N*N];static float hgt[N*N];
static unsigned long long S=88172645463325252ULL;
static float rnd(){S^=S<<13;S^=S>>7;S^=S<<17;return (S>>40)/16777216.f;}
static float hashi(int x,int y,int s){unsigned h=x*374761393u+y*668265263u+s*2246822519u;h=(h^(h>>13))*1274126177u;h^=h>>16;return (h&0xffffff)/16777216.f;}
static int md(int a,int m){a%=m;return a<0?a+m:a;}
static float sm(float a,float b,float x){x=(x-a)/(b-a);x=x<0?0:x>1?1:x;return x*x*(3-2*x);}
// Periodic value noise: p periods over the unit square.
static float vn(float u,float v,int p,int s){float x=u*p,y=v*p;int i=floorf(x),j=floorf(y);float f=x-i,g=y-j;f=f*f*f*(f*(f*6-15)+10);g=g*g*g*(g*(g*6-15)+10);
 float a=hashi(md(i,p),md(j,p),s),b=hashi(md(i+1,p),md(j,p),s),c=hashi(md(i,p),md(j+1,p),s),d=hashi(md(i+1,p),md(j+1,p),s);return (a+(b-a)*f)+((c+(d-c)*f)-(a+(b-a)*f))*g;}
static float gn(float u,float v,int p,int s){float x=u*p,y=v*p;int i=floorf(x),j=floorf(y);float f=x-i,g=y-j;float o[4];for(int k=0;k<4;k++){int a=k&1,b=k>>1;float t=6.28318f*hashi(md(i+a,p),md(j+b,p),s);o[k]=cosf(t)*(f-a)+sinf(t)*(g-b);}
 float q=f*f*f*(f*(f*6-15)+10),r=g*g*g*(g*(g*6-15)+10);return ((o[0]+(o[1]-o[0])*q)*(1-r)+(o[2]+(o[3]-o[2])*q)*r)*1.45f;}
static float fb(float u,float v,int p,int o,int s){float a=.5,t=0,n=0;for(int i=0;i<o;i++){t+=a*vn(u,v,p,s+i*17);n+=a;a*=.5;p*=2;}return t/n;}
static V hex(int h){V c={((h>>16)&255)/255.f,((h>>8)&255)/255.f,(h&255)/255.f};return c;}
static V mx(V a,V b,float t){V c={a.r+(b.r-a.r)*t,a.g+(b.g-a.g)*t,a.b+(b.b-a.b)*t};return c;}
static V ml(V a,float k){a.r*=k;a.g*=k;a.b*=k;return a;}
static void put(int x,int y,V c,float a,float h){int i=md(y,N)*N+md(x,N);col[i]=mx(col[i],c,a);if(h>=0)hgt[i]+= (h-hgt[i])*a;}
// One tapered, bent stroke from root to tip.
static void stroke(float x,float y,float ang,float len,float w,float bend,V a,V b,float ha,float hb){
 int n=len*1.6+2;for(int i=0;i<=n;i++){float t=i/(float)n;float an=ang+bend*t;x+=cosf(an)*len/n;y+=sinf(an)*len/n;float r=w*(1-t*.85)+.35;V c=mx(a,b,t);
  int R=ceilf(r)+1;for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){float px=floorf(x)+dx,py=floorf(y)+dy;float d=hypotf(px-x,py-y);float al=r-d+.5;if(al<=0)continue;put(px,py,c,al>1?1:al,ha+(hb-ha)*t);}}}
static void tuft(float x,float y,float size,V root,V tip,int n){
 // shade under the tuft
 int R=size*.9;for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){float d=hypotf(dx/1.0f,dy*1.5f)/R;if(d<1)put(x+dx+size*.12,y+dy+size*.12,ml(root,.62),.55*(1-d*d),-1);}
 for(int i=0;i<n;i++){float k=(i+.5f)/n-.5f;float an=-1.5708f+k*2.5f+(rnd()-.5f)*.35f;float l=size*(1.f-.55f*fabsf(k)*1.3f)*(.75f+.5f*rnd());float br=.82f+.36f*rnd();stroke(x+k*size*.5f,y,an,l,size*.085f+.5f,k*.9f,ml(root,br),ml(tip,br),.35f,.9f);}}
// A round bush or crown, lit from the north-west.
static void crown(float x,float y,float r,V dark,V light){
 int R=r*1.5;for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){float d=hypotf(dx-r*.32f,dy-r*.36f)/(r*1.15f);if(d<1)put(x+dx,y+dy,ml(dark,.42),.72f*sm(1,.55,d),-1);}
 float ph=rnd()*6.28f;int lobes=5+rnd()*4;
 for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){float a=atan2f(dy,dx);float rim=r*(.90f+.10f*sinf(a*lobes+ph)+.05f*sinf(a*(lobes*2+1)+ph*2));float d=hypotf(dx,dy);float al=rim-d+.5f;if(al<=0)continue;
  float u=dx/rim,v=dy/rim,z=sqrtf(fmaxf(0,1-u*u-v*v));float leaf=vn((x+dx)/N,(y+dy)/N,190,7)*.6f+vn((x+dx)/N,(y+dy)/N,340,9)*.4f;
  float l=.30f+.62f*fmaxf(0,(-u*.52f-v*.56f+z*.64f))+(leaf-.5f)*.62f;l=l<0?0:l>1?1:l;put(x+dx,y+dy,mx(dark,light,l),al>1?1:al,.45f+.5f*z);}}
static void stone(float x,float y,float r,V dark,V light){float a0=rnd()*6.28f;float k[7];for(int i=0;i<7;i++)k[i]=.72f+.4f*rnd();int R=r*1.6;
 for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){float d=hypotf(dx-r*.3f,(dy-r*.34f)*1.2f)/(r*1.1f);if(d<1)put(x+dx,y+dy,ml(dark,.45),.6f*sm(1,.5,d),-1);}
 for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){float a=(atan2f(dy,dx)+a0)/6.2832f*7;a=fmodf(a+14,7);int i=a;float f=a-i;float rim=r*(k[i%7]+(k[(i+1)%7]-k[i%7])*f);float d=hypotf(dx,dy*1.15f);float al=rim-d+.5f;if(al<=0)continue;
  float l=.5f-(dx*.45f+dy*.6f)/rim*.62f+(vn((x+dx)/N,(y+dy)/N,260,5)-.5f)*.3f;put(x+dx,y+dy,mx(dark,light,l<0?0:l>1?1:l),al>1?1:al,.75f);}}
static void flower(float x,float y,float r,V c){int R=r+1;for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){float al=r-hypotf(dx,dy)+.5f;if(al>0)put(x+dx,y+dy,c,al>1?1:al,.95f);}}
static void worley(float u,float v,int p,int s,float*f1,float*f2,int*id){float x=u*p,y=v*p;int i=floorf(x),j=floorf(y);*f1=*f2=9;for(int b=-1;b<=1;b++)for(int a=-1;a<=1;a++){int c=md(i+a,p),d=md(j+b,p);float px=i+a+.1f+.8f*hashi(c,d,s),py=j+b+.1f+.8f*hashi(c,d,s+1);float q=hypotf(px-x,py-y);if(q<*f1){*f2=*f1;*f1=q;*id=c*977+d;}else if(q<*f2)*f2=q;}}
static void base(V a,V b,V c,int p,int s){for(int y=0;y<N;y++)for(int x=0;x<N;x++){float u=x/(float)N,v=y/(float)N;float n=fb(u,v,p,5,s),m=fb(u,v,p*5,3,s+99);int i=y*N+x;col[i]=ml(mx(mx(a,b,sm(.36,.62,n)),c,sm(.54,.72,fb(u,v,p*2,4,s+50))*.8f),.86f+.28f*m);hgt[i]=.25f+.35f*m;}}
static void save(const char*dir,int k){char f[300];sprintf(f,"%s/layer%d.rgba",dir,k);FILE*o=fopen(f,"wb");double s[3]={0};for(int i=0;i<N*N;i++){unsigned char q[4];float c[4]={col[i].r,col[i].g,col[i].b,hgt[i]};for(int j=0;j<4;j++){float t=c[j]<0?0:c[j]>1?1:c[j];q[j]=t*255+.5f;if(j<3)s[j]+=t;}fwrite(q,1,4,o);}fclose(o);printf("%d mean %.3f %.3f %.3f\n",k,s[0]/N/N,s[1]/N/N,s[2]/N/N);}
// Painter's order from the top of the sheet to the bottom, jittered, so tufts overlap downward.
#define SOW(count) for(int q=0,Q=(count);q<Q;q++)
static void meadow(){base(hex(0x5f8a34),hex(0x7ea243),hex(0x4d7a35),4,11);
 SOW(5200){float y=N*(q+rnd()*60)/Q,x=rnd()*N;float n=fb(x/N,md(y,N)/(float)N,6,3,71),w=fb(x/N,md(y,N)/(float)N,4,3,23);if(rnd()>sm(.30,.62,n)*.9+.12)continue;
  V r=mx(hex(0x3c6a2a),hex(0x567d2e),w),t=mx(hex(0x86b046),hex(0xb4c45c),sm(.35,.7,w)*(.4+.6*rnd()));tuft(x,y,9+11*rnd()*sm(.3,.7,n)+3,r,t,6+rnd()*4);
  if(n>.60&&rnd()<.20){V f[4]={hex(0xf2ecd2),hex(0xf0cf52),hex(0xc98fc0),hex(0xf2ecd2)};V c=f[(int)(vn(x/N,md(y,N)/(float)N,7,5)*3.99)];int k=3+rnd()*4;while(k--)flower(x+(rnd()-.5)*22,y-6+(rnd()-.5)*18,1.3+rnd()*.7,c);}}
 SOW(70){float x=rnd()*N,y=rnd()*N;if(fb(x/N,y/N,6,3,71)<.52)crown(x,y,8+rnd()*8,hex(0x2f5a28),hex(0x7fa046));}
 SOW(60)stone(rnd()*N,rnd()*N,3+rnd()*4,hex(0x6d6a5c),hex(0xc2bda6));}
static void steppe(){base(hex(0xa39653),hex(0xbcab64),hex(0x8d8a4a),4,211);
 for(int i=0;i<N*N;i++){float u=(i%N)/(float)N,v=(i/N)/(float)N;float d=sm(.56,.70,fb(u,v,7,4,260));col[i]=mx(col[i],hex(0xb39a68),d*.62);}
 SOW(4300){float y=N*(q+rnd()*60)/Q,x=rnd()*N;float yy=md(y,N)/(float)N;float n=fb(x/N,yy,7,4,260),w=fb(x/N,yy,4,3,223);if(n>.60||rnd()>.25+.6*sm(.6,.35,n))continue;
  V r=mx(hex(0x7a7434),hex(0x8f7f40),w),t=mx(hex(0xd8c97e),hex(0xb9bd66),sm(.5,.7,w)*rnd());tuft(x,y,8+11*rnd(),r,t,6+rnd()*4);}
 SOW(60){crown(rnd()*N,rnd()*N,5+rnd()*7,hex(0x566130),hex(0xa3a552));}
 SOW(170)stone(rnd()*N,rnd()*N,2+rnd()*5,hex(0x7d6c52),hex(0xd3c4a0));}
static void desert(){for(int y=0;y<N;y++)for(int x=0;x<N;x++){float u=x/(float)N,v=y/(float)N;int i=y*N+x;
  float wx=fb(u,v,3,4,301),wy=fb(u,v,3,4,340);float ph=(v*9+wx*5.2f+(u*3))+0;float t=ph-floorf(ph);
  // Long back, short lee side.
  float h=t<.74f?t/.74f:(1-t)/.26f;float lee=t>=.74f?1:0;float amp=sm(.30,.60,wy);
  float ripple=.5f+.5f*sinf(6.2832f*(v*74+fb(u,v,8,3,360)*9+u*12));
  float l=.50f+(t<.74f?.22f*(h*h):-.42f*sm(0,.35,h)*sm(1.02,.75,h)-.06f)*amp+(ripple-.5f)*.12f*(1-lee)+(fb(u,v,40,3,380)-.5f)*.16f;
  col[i]=mx(hex(0xb98a52),hex(0xf0d296),l<0?0:l>1?1:l);col[i]=mx(col[i],hex(0xc98f5b),sm(.55,.75,fb(u,v,5,3,390))*.45);hgt[i]=.3f+.5f*h*amp;}
 SOW(90)stone(rnd()*N,rnd()*N,2+rnd()*5,hex(0x8a5f3c),hex(0xdcb884));
 SOW(60)tuft(rnd()*N,rnd()*N,8+rnd()*6,hex(0x7d7440),hex(0xc6b56a),6);}
static void mesa(){for(int y=0;y<N;y++)for(int x=0;x<N;x++){float u=x/(float)N,v=y/(float)N;int i=y*N+x;float h=fb(u,v,4,6,401);float hx=fb(u-.006f,v-.006f,4,6,401);
  float st=h*13;float f=st-floorf(st);float ledge=sm(.0,.22,f);float light=(h-hx)*9;V a=hex(0xa8714e),b=hex(0xcfa277),c=hex(0x87573f);V k=mx(mx(a,b,hashi((int)floorf(st),1,5)),c,hashi((int)floorf(st),2,5)*.4f);
  float f1,f2;int id;worley(u+vn(u,v,30,9)*.01f,v,26,430,&f1,&f2,&id);float crack=sm(.0,.09,f2-f1);col[i]=ml(k,(.74f+.30f*ledge)*(.88f+.12f*crack)*(1+light)*(.9f+.2f*fb(u,v,60,3,440)));hgt[i]=.25f+.5f*ledge*crack;}
 SOW(260)stone(rnd()*N,rnd()*N,2+rnd()*6,hex(0x74503b),hex(0xd8b08a));SOW(130)tuft(rnd()*N,rnd()*N,7+rnd()*6,hex(0x6d6a35),hex(0xb3a95a),6);}
static void tundra(){for(int y=0;y<N;y++)for(int x=0;x<N;x++){float u=x/(float)N,v=y/(float)N;int i=y*N+x;float w=fb(u,v,9,3,500)*.05f;float f1,f2;int id;worley(u+w,v+w,17,510,&f1,&f2,&id);float edge=sm(.02,.20,f2-f1);
  float n=fb(u,v,6,5,520);V a=mx(hex(0x7f8460),hex(0x9c9668),sm(.38,.62,n));a=mx(a,hex(0x9a6248),sm(.57,.72,fb(u,v,9,4,530))*.45f);a=mx(a,hex(0xc3c1a6),sm(.60,.74,fb(u,v,12,4,540))*.55f);
  col[i]=ml(mx(hex(0x5f6a4c),a,.62f+.38f*edge),(.84f+.32f*fb(u,v,70,3,550))*(.93f+.14f*hashi(id,3,3)));hgt[i]=.2f+.45f*edge;}
 SOW(1500){float x=rnd()*N,y=rnd()*N;tuft(x,y,6+rnd()*6,hex(0x5d6640),hex(0xb0ab72),5);}
 SOW(260)stone(rnd()*N,rnd()*N,2+rnd()*7,hex(0x5f625d),hex(0xc9cac0));}
static void forest(){base(hex(0x39592a),hex(0x476a30),hex(0x2c4a26),4,611);
 SOW(2300){float y=N*(q+rnd()*30)/Q,x=rnd()*N;float yy=md(y,N)/(float)N;float n=fb(x/N,yy,6,3,630),w=fb(x/N,yy,4,3,640);if(n<.40&&rnd()<.75){tuft(x,y,8+rnd()*7,hex(0x35592a),hex(0x7f9d47),6);continue;}
  V d=mx(hex(0x1c3a20),hex(0x27471f),w),l=mx(hex(0x558238),hex(0x86a046),sm(.35,.7,w)*(.35+.65*rnd()));crown(x,y,9+12*rnd()*sm(.3,.65,n)+3,d,l);}}
static float H[M*M],F[M*M];
// Bare rock is the same erosion once more at a quarter of its size, with blocks and scree.
static void rock(){for(int y=0;y<N;y++)for(int x=0;x<N;x++){float u=x/(float)N,v=y/(float)N;int i=y*N+x;int X=x*2,Y=y*2;
  float gx=(H[Y*M+md(X+2,M)]-H[Y*M+md(X-2,M)])*.25f,gy=(H[md(Y+2,M)*M+X]-H[md(Y-2,M)*M+X])*.25f;float k=1/sqrtf(1+gx*gx+gy*gy);float l=.12f+k*(.62f+.62f*(gx+gy)*.8f);
  float f1,f2;int id;worley(u+(fb(u,v,20,3,9)-.5f)*.05f,v+(fb(u,v,20,3,29)-.5f)*.05f,44,730,&f1,&f2,&id);l+=(hashi(id,2,2)-.5f)*.16f+(fb(u,v,70,3,740)-.5f)*.34f;l*=.80f+.20f*sm(0,.12,f2-f1);l=l<0?0:l>1?1:l;
  V c=mx(hex(0x38342e),hex(0xaaa18c),l);c=mx(c,hex(0x84694e),sm(.50,.70,fb(u,v,6,4,750))*.45f*l);c=mx(c,hex(0x646c40),sm(.55,.70,fb(u,v,9,4,770))*sm(.80f,.97f,k)*.6f);col[i]=c;hgt[i]=.2f+.7f*l;}
 SOW(420)stone(rnd()*N,rnd()*N,2+rnd()*rnd()*8,hex(0x55503f),hex(0xcdc4ab));}
static void snow(){for(int y=0;y<N;y++)for(int x=0;x<N;x++){float u=x/(float)N,v=y/(float)N;int i=y*N+x;float h=fb(u,v,5,5,801),hx=fb(u-.008f,v-.008f,5,5,801);float w=fb(u,v,4,3,820);float r=.5f+.5f*sinf(6.2832f*(u*20+v*34+w*13));
  float l=.72f+(h-hx)*4.5f+(r-.5f)*.12f+(fb(u,v,60,3,830)-.5f)*.10f;col[i]=mx(hex(0x9fb2cc),hex(0xfafbfc),l<0?0:l>1?1:l);hgt[i]=.3f+.4f*h;}
 SOW(60)stone(rnd()*N,rnd()*N,2+rnd()*5,hex(0x6b7078),hex(0xd3d8de));}

static float hg(float x,float y,float*gx,float*gy){int i=floorf(x),j=floorf(y);float f=x-i,g=y-j;int a=md(j,M)*M+md(i,M),b=md(j,M)*M+md(i+1,M),c=md(j+1,M)*M+md(i,M),d=md(j+1,M)*M+md(i+1,M);*gx=(H[b]-H[a])*(1-g)+(H[d]-H[c])*g;*gy=(H[c]-H[a])*(1-f)+(H[d]-H[b])*f;return H[a]*(1-f)*(1-g)+H[b]*f*(1-g)+H[c]*(1-f)*g+H[d]*f*g;}
static void add(float x,float y,float q,float*T){int i=floorf(x),j=floorf(y);float f=x-i,g=y-j;T[md(j,M)*M+md(i,M)]+=q*(1-f)*(1-g);T[md(j,M)*M+md(i+1,M)]+=q*f*(1-g);T[md(j+1,M)*M+md(i,M)]+=q*(1-f)*g;T[md(j+1,M)*M+md(i+1,M)]+=q*f*g;}
static void relief(const char*dir){
 for(int y=0;y<M;y++)for(int x=0;x<M;x++){float u=x/(float)M,v=y/(float)M;float wx=(fb(u,v,4,4,901)-.5f)*.12f,wy=(fb(u,v,4,4,931)-.5f)*.12f;float r=0,a=.5f;int p=7;for(int o=0;o<6;o++){float n=gn(u+wx,v+wy,p,950+o*13);r+=a*(o<2?.5f+.62f*n:.75f*(1-fabsf(n)));a*=.47f;p*=2;}H[y*M+x]=r*150;}
 int drops=1700000;for(int q=0;q<drops;q++){float x=rnd()*M,y=rnd()*M,dx=0,dy=0,sp=1,wa=1,se=0;for(int s=0;s<90;s++){float gx,gy;float h=hg(x,y,&gx,&gy);dx=dx*.12f-gx*.88f;dy=dy*.12f-gy*.88f;float l=hypotf(dx,dy);if(l<1e-5f)break;dx/=l;dy/=l;float nx=x+dx,ny=y+dy,a,b;float nh=hg(nx,ny,&a,&b);float dh=nh-h;float cap=fmaxf(-dh,.012f)*sp*wa*4.5f;add(x,y,wa*.02f,F);
   if(se>cap||dh>0){float dep=dh>0?fminf(dh,se):(se-cap)*.28f;se-=dep;add(x,y,dep,H);}else{float er=fminf((cap-se)*.28f,-dh);for(int b2=-1;b2<=1;b2++)for(int a2=-1;a2<=1;a2++)add(x+a2,y+b2,-er*(a2==0&&b2==0?.28f:a2==0||b2==0?.12f:.06f),H);se+=er;}
   sp=sqrtf(fmaxf(.02f,sp*sp-dh*2.2f));if(sp>4)sp=4;wa*=.982f;x=nx;y=ny;}}
 // Light smoothing keeps the light calm.
 static float T[M*M];for(int k=0;k<2;k++){for(int y=0;y<M;y++)for(int x=0;x<M;x++){float s=H[y*M+x]*4;s+=(H[y*M+md(x+1,M)]+H[y*M+md(x-1,M)]+H[md(y+1,M)*M+x]+H[md(y-1,M)*M+x])*2;s+=H[md(y+1,M)*M+md(x+1,M)]+H[md(y-1,M)*M+md(x-1,M)]+H[md(y+1,M)*M+md(x-1,M)]+H[md(y-1,M)*M+md(x+1,M)];T[y*M+x]=s/16;}memcpy(H,T,sizeof H);}
 float lo=1e9,hi=-1e9;for(int i=0;i<M*M;i++){lo=fminf(lo,H[i]);hi=fmaxf(hi,H[i]);}printf("relief %f %f\n",lo,hi);
 char f[300];sprintf(f,"%s/relief.rgba",dir);FILE*o=fopen(f,"wb");for(int y=0;y<M;y++)for(int x=0;x<M;x++){float gx=(H[y*M+md(x+1,M)]-H[y*M+md(x-1,M)])*.5f,gy=(H[md(y+1,M)*M+x]-H[md(y-1,M)*M+x])*.5f;float k=1/sqrtf(1+gx*gx+gy*gy);unsigned char q[4]={(-gx*k*.5f+.5f)*255+.5f,(-gy*k*.5f+.5f)*255+.5f,(H[y*M+x]-lo)/(hi-lo)*255,fminf(1,logf(1+F[y*M+x]*3)/3.2f)*255};fwrite(q,1,4,o);}fclose(o);}
int main(int c,char**v){(void)c;void(*L[8])()={meadow,steppe,desert,mesa,tundra,forest,rock,snow};S=9123456789ULL;relief(v[1]);for(int i=0;i<8;i++){S=88172645463325252ULL+i*77777;memset(hgt,0,sizeof hgt);L[i]();save(v[1],i);}return 0;}
