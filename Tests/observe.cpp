#include "Bridge.h"
#include <cstdio>
#include <unistd.h>
#include <cmath>
#include <algorithm>
int main(){
 Lamp lamps[512]; RGB prev[512]{}, read[512]{};
 int n=0;
 if(keyboardOpen())return 2;
 for(int k=0;k<30;k++){usleep(100000);n=keyboardScan(lamps);if(n>0)break;}
 if(n<1) return 3;
 printf("LEDs: %d\n",n);
 for(int k=0;k<16;++k){
 int good=0,diff=0,min=999,max=0,lo=0,hi=0,top=0;
 for(int j=0;j<15;j++){
 usleep(32300);
 if(keyboardRead(read)) continue;
 ++good;
 int sum=0,delta=0;
 for(int i=0;i<n;i++){
   int v=std::max({read[i].r,read[i].g,read[i].b});
   sum+=v;
   if(lamps[i].x<130) lo+=v; else if(lamps[i].x>300) hi+=v;
   if(lamps[i].y<45) top+=v;
   delta+=abs(read[i].r-prev[i].r)+abs(read[i].g-prev[i].g)+abs(read[i].b-prev[i].b);
   prev[i]=read[i];
 }
 min=std::min(min,sum/n);max=std::max(max,sum/n);
 if(delta>180)diff++;
 }
 printf("t=%4.1f good=%d changed=%2d avgBrightness=%d..%d bass=%d treble=%d top=%d\n",k*.5,good,diff,min,max,lo/600,hi/600,top/350);
 }
 keyboardClose();
}
