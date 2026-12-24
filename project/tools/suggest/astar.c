#include <math.h>
#include <stdlib.h>
#include <string.h>
typedef struct{float f;int i;}N;
static const int DX[16]={1,-1,0,0,1,1,-1,-1,2,2,-2,-2,1,1,-1,-1},DY[16]={0,0,1,-1,1,-1,1,-1,1,-1,1,-1,2,-2,2,-2};
/* h heights, c cost factor (>=1, >=1e6 closed), n x n cells of S metres. want..most: grade liked, grade never passed. flat: extra price of flat ground, steep: price above want */
int route(const float*h,const float*c,int n,float S,int a,int b,int x0,int y0,int x1,int y1,float want,float most,float flat,float side,int*out,int max){
 int w=x1-x0,H=y1-y0,m=w*H,k,r=-1;float*g=malloc(m*4);int*p=malloc(m*4);char*d=calloc(m,1);int cap=m*4+16,q=0;N*Q=malloc(sizeof(N)*cap);
 for(k=0;k<m;k++)g[k]=1e30f;int ax=a%n-x0,ay=a/n-y0,bx=b%n-x0,by=b/n-y0;int s=ay*w+ax,t=by*w+bx;g[s]=0;p[s]=-1;Q[q++]=(N){0,s};
 while(q){N u=Q[0],v=Q[--q];int i=0;for(;;){int j=2*i+1;if(j>=q)break;if(j+1<q&&Q[j+1].f<Q[j].f)j++;if(Q[j].f>=v.f)break;Q[i]=Q[j];i=j;}Q[i]=v;int e=u.i;if(d[e])continue;d[e]=1;if(e==t){r=0;break;}
  int x=e%w,y=e/w;int G=(y+y0)*n+x+x0;for(k=0;k<16;k++){int X=x+DX[k],Y=y+DY[k];if(X<1||Y<1||X>=w-1||Y>=H-1)continue;int f=Y*w+X;if(d[f])continue;int F=(Y+y0)*n+X+x0;if(c[F]>=1e6f)continue;
   float L=S*sqrtf(DX[k]*DX[k]+DY[k]*DY[k]),gr=fabsf(h[F]-h[G])/L;if(gr>most)continue;
   float sx=(h[F+1]-h[F-1])/(2*S),sy=(h[F+n]-h[F-n])/(2*S),cr=fabsf(sx*DY[k]-sy*DX[k])*S/L;if(cr>side)continue;
   float z=1+(gr<want?flat*(1-gr/want):6*(gr-want)/(most-want+.01f))+3*(cr/side)*(cr/side);float cc=g[e]+L*z*(c[F]+c[G])*.5f;
   if(cc<g[f]){g[f]=cc;p[f]=e;if(q>=cap-1){cap*=2;Q=realloc(Q,sizeof(N)*cap);}float hh=S*sqrtf((X-bx)*(X-bx)+(Y-by)*(Y-by));int z2=q++;N nn={cc+hh,f};while(z2&&Q[(z2-1)/2].f>nn.f){Q[z2]=Q[(z2-1)/2];z2=(z2-1)/2;}Q[z2]=nn;}}}
 if(!r){int e=t,l=0;while(e>=0&&l<max){out[l++]=(e/w+y0)*n+e%w+x0;e=p[e];}r=l;}
 free(g);free(p);free(d);free(Q);return r;}
