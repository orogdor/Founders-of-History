// Ray against triangles: farthest hit, or the first within a limit. Grid-free but tight.
#include <math.h>
#include <string.h>
void cast(int n,const double*o,const double*d,int m,const double*T,double lim,int first,double*out){
 for(int i=0;i<n;i++){const double*O=o+3*i,*D=d+3*i;double best=0;
  for(int k=0;k<m;k++){const double*t=T+13*k; // a e1 e2 centre radius^2
   double cx=t[9]-O[0],cy=t[10]-O[1],cz=t[11]-O[2],p=cx*D[0]+cy*D[1]+cz*D[2],q=cx*cx+cy*cy+cz*cz-p*p;if(q>t[12])continue;
   double px=D[1]*t[8]-D[2]*t[7],py=D[2]*t[6]-D[0]*t[8],pz=D[0]*t[7]-D[1]*t[6],det=t[3]*px+t[4]*py+t[5]*pz;if(fabs(det)<1e-14)continue;
   double sx=O[0]-t[0],sy=O[1]-t[1],sz=O[2]-t[2],u=(sx*px+sy*py+sz*pz)/det;if(u<-1e-4||u>1.0001)continue;
   double qx=sy*t[5]-sz*t[4],qy=sz*t[3]-sx*t[5],qz=sx*t[4]-sy*t[3],v=(D[0]*qx+D[1]*qy+D[2]*qz)/det;if(v<-1e-4||u+v>1.0001)continue;
   double h=(t[6]*qx+t[7]*qy+t[8]*qz)/det;if(h<=1e-5||h>lim)continue;
   if(h>best)best=h;if(first)break;}
  out[i]=best;}
}
