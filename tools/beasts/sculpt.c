// Distance field of an animal: lofted parts (elliptic sections along a curve) melted together.
// gcc -O3 -march=native -ffast-math -fopenmp -shared -fPIC sculpt.c -o sculpt.so -lm
#include <math.h>
#include <stdlib.h>
typedef struct { // one dense sample of a loft
  float c[3], s[3], u[3], t[3]; // centre, side, up, tangent
  float w, hu, hd, n;           // half width, half height up and down, squareness
} Ring;
typedef struct { int first, count; float melt, cap0, cap1, sign; float lo[3], hi[3]; } Part;

static inline float smin(float a,float b,float k){
  if(k<=1e-6f)return a<b?a:b;
  float h=k-fabsf(a-b);if(h<0)h=0;return (a<b?a:b)-h*h*.25f/k;
}
// The space round a curved part is divided by the planes of its rings, so sections change without steps.
static float part_distance(const Part*P,const Ring*R,const float*p,float*along){
  float best=1e9f;*along=0;int last=P->first+P->count-1;
  float before=0;
  for(int i=P->first;i<=last;i++){
    const Ring*r=R+i;
    float now=(p[0]-r->c[0])*r->t[0]+(p[1]-r->c[1])*r->t[1]+(p[2]-r->c[2])*r->t[2];
    int from=-1;float f=0,cap=0;
    if(i==P->first&&now<=0){from=i;f=0;cap=P->cap0;}
    else if(i>P->first&&before>=0&&now<=0){from=i-1;f=before/(before-now+1e-12f);}
    if(from>=0||(i==last&&now>=0)){
      if(from<0){from=last-1;f=1;cap=P->cap1;}
      const Ring*a=R+from,*b=R+from+1;float d[3],s[3],u[3];
      for(int k=0;k<3;k++){d[k]=p[k]-(a->c[k]+(b->c[k]-a->c[k])*f);s[k]=a->s[k]+(b->s[k]-a->s[k])*f;u[k]=a->u[k]+(b->u[k]-a->u[k])*f;}
      float x=d[0]*s[0]+d[1]*s[1]+d[2]*s[2],y=d[0]*u[0]+d[1]*u[1]+d[2]*u[2];
      float w=a->w+(b->w-a->w)*f,hu=a->hu+(b->hu-a->hu)*f,hd=a->hd+(b->hd-a->hd)*f,n=a->n+(b->n-a->n)*f;
      float h=y>0?hu:hd,ax=fabsf(x)/w,ay=fabsf(y)/h,rr=x*x+y*y;
      float g=n<=2.01f&&n>=1.99f?sqrtf(ax*ax+ay*ay):powf(powf(ax,n)+powf(ay,n),1.f/n);
      if(cap>0){float e=now;if(i!=last||P->count<2)e=(p[0]-a->c[0])*a->t[0]+(p[1]-a->c[1])*a->t[1]+(p[2]-a->c[2])*a->t[2];float ez=e/cap;g=sqrtf(g*g+ez*ez);rr+=e*e;}
      float r=sqrtf(rr),small=w<h?w:h,v;
      if(g<1e-4f)v=-small;else{v=r-r/g;if(v<-small)v=-small;}
      if(v<best){best=v;*along=(from-P->first+f)/(P->count-1);}
    }
    before=now;
  }
  return best;
}
// field at n points. order of parts matters: they are melted one after another
void field(const Part*P,int np,const Ring*R,const float*pts,long n,float band,float*out){
  #pragma omp parallel for schedule(dynamic,4096)
  for(long i=0;i<n;i++){
    const float*p=pts+3*i;float v=1e9f,al;
    for(int k=0;k<np;k++){
      const Part*q=P+k;float m=0;
      for(int j=0;j<3;j++){float o=p[j]<q->lo[j]?q->lo[j]-p[j]:p[j]>q->hi[j]?p[j]-q->hi[j]:0;m+=o*o;}
      m=sqrtf(m);
      if(q->sign>0){
        if(m>band+q->melt){if(m<v)v=smin(v,m,0);continue;}
        v=smin(v,part_distance(q,R,p,&al),q->melt);
      }else{
        if(m>band+q->melt)continue;
        v=-smin(-v,part_distance(q,R,p,&al),q->melt);
      }
    }
    out[i]=v;
  }
}
// distance to each part and the place along it (for skin weights)
void parts(const Part*P,int np,const Ring*R,const float*pts,long n,float*dist,float*along){
  #pragma omp parallel for schedule(dynamic,256)
  for(long i=0;i<n;i++)for(int k=0;k<np;k++)dist[i*np+k]=part_distance(P+k,R,pts+3*i,along+i*np+k);
}
