#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// The blast that tears the loser's card apart (`DuelBlastFire`; Art,
/// 2026-12-23: the sprite ring looked cheap, "make it wow", then "different
/// effects by class"). No sprites: a ball marched through 3D noise, white heart
/// to soot, with light shafts, a torn shock front and a lens streak.
/// `k` = the winner's element (`DuelElement`): 0 fire, 1 poison (gas that sags,
/// bubbles), 2 arcane (a vortex between two rune circles), 3 storm (dust,
/// forked lightning, a second front). Before the burst (`t` < 0) only the light
/// leaking out of the seams, `crack` 0…1 strong. `R` = the card's width;
/// colours come out premultiplied.

static float blastH31(float3 p){p=fract(p*float3(0.1031,0.1030,0.0973));p+=dot(p,p.yxz+33.33);return fract((p.x+p.y)*p.z);}
static float blastVn(float3 p){float3 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(mix(blastH31(i),blastH31(i+float3(1,0,0)),f.x),mix(blastH31(i+float3(0,1,0)),blastH31(i+float3(1,1,0)),f.x),f.y),
            mix(mix(blastH31(i+float3(0,0,1)),blastH31(i+float3(1,0,1)),f.x),mix(blastH31(i+float3(0,1,1)),blastH31(i+float3(1,1,1)),f.x),f.y),f.z);}
static float blastFbm3(float3 p){float v=0.0,a=0.5;for(int i=0;i<4;i++){v+=a*blastVn(p);p=p*2.03+float3(7.1,3.7,5.3);a*=0.5;}return v/0.9375;}
// four ramps, dark to white hot: 0 fire, 1 poison, 2 arcane, 3 storm
static float3 blastPick(float k,float3 a,float3 b,float3 c,float3 d){return k<0.5?a:(k<1.5?b:(k<2.5?c:d));}
static float3 blastHeatColor(float h,float k){
 float3 soot=blastPick(k,float3(0.035,0.028,0.03),float3(0.018,0.040,0.020),float3(0.030,0.018,0.070),float3(0.075,0.072,0.078));
 float3 deep=blastPick(k,float3(0.42,0.05,0.01),float3(0.04,0.17,0.03),float3(0.17,0.04,0.46),float3(0.22,0.22,0.26));
 float3 mid=blastPick(k,float3(1.0,0.34,0.05),float3(0.20,0.62,0.07),float3(0.36,0.24,1.0),float3(0.42,0.48,0.62));
 float3 hot=blastPick(k,float3(1.0,0.74,0.25),float3(0.66,1.0,0.22),float3(0.50,0.74,1.0),float3(0.66,0.84,1.0));
 float3 core=blastPick(k,float3(1.0,0.97,0.86),float3(0.95,1.0,0.74),float3(0.95,0.95,1.0),float3(0.96,0.98,1.0));
 float3 c=mix(soot,deep,smoothstep(0.04,0.24,h));
 c=mix(c,mid,smoothstep(0.20,0.46,h)); c=mix(c,hot,smoothstep(0.44,0.72,h));
 return mix(c,core,smoothstep(0.72,1.0,h));}
static float blastSq(float x){return x*x;}
[[ stitchable ]] half4 duelExplosion(float2 position, half4 color, float2 center, float scale, float R, float t, float crack, float k) {
 // the layer is drawn small and scaled up: `scale` screen points in one of its own
 float2 pos=position*scale;
 float2 p=(pos-center)/R; p.y=-p.y; float d=length(p); float ang=atan2(p.y, p.x);
 float3 rgb=float3(0.0); float al=0.0;
 float3 tint=blastPick(k,float3(1.0,0.60,0.20),float3(0.50,0.95,0.18),float3(0.46,0.40,1.0),float3(0.62,0.78,1.0));
 bool poison=k>0.5&&k<1.5, arcane=k>1.5&&k<2.5, storm=k>2.5;
 // light leaking out of the seams, then the shafts of the blast
 float beams=pow(blastVn(float3(cos(ang)*3.2,sin(ang)*3.2,1.7+t*0.5)),3.0)*1.6+pow(blastVn(float3(cos(ang)*9.0,sin(ang)*9.0,4.0+t*0.8)),4.0)*1.4;
 float shaft=t<0.0?crack*0.9:exp(-t*3.2)*2.2;
 float reach=t<0.0?1.5:1.1;
 rgb+=tint*beams*shaft*exp(-d*reach)*smoothstep(0.1,0.5,d);
 if(t>=0.0){
  // the ball of fire
  float rad=0.30+1.00*(1.0-exp(-6.0*t))+0.20*t;
  float heat=(poison?1.12:(storm?1.05:1.30))*exp(-(poison?0.95:(storm?3.0:(arcane?1.5:1.8)))*t);
  float fade=1.0-smoothstep(poison?0.95:0.75,poison?1.9:1.55,t);
  // fire climbs, gas sags, the vortex turns
  float2 q=p-float2(0.0,(poison?-0.16:0.26)*t*t);
  if(arcane){float w0=2.6*exp(-length(q)*1.1)*(1.0-exp(-2.2*t))+t*1.2; q=float2x2(cos(w0),-sin(w0),sin(w0),cos(w0))*q;}
  float r2=length(q);
  if(r2<rad*1.45&&fade>0.0){
   float lim=sqrt(max(0.0,rad*rad*2.1-r2*r2)); float stepz=2.0*lim/22.0;
   float jit=blastH31(float3(pos,t*60.0));
   float3 sum=float3(0.0); float tr=1.0;
   for(int i=0;i<22;i++){
    float z=lim-(float(i)+jit)*stepz; float3 s=float3(q,z); float l=length(s)/rad;
    float3 u=s/rad; float3 dir=u/max(l,0.15);
    // billows roll outward: noise on the direction, sliding with the radius
    float3 c=u*(poison?2.9:2.3)+dir*(0.8-1.5*t)+float3(0.0,-t*0.9,t*0.5);
    float warp=blastVn(c*1.1+11.0);
    float n=blastFbm3(c*1.25+warp*1.1);
    float ridge=1.0-abs(2.0*n-1.0);
    float den=(1.02-l)+(n-0.5)*2.1-0.08-t*0.55;
    if(den>0.0){
     float body=min(den*5.0,1.0);
     // hot in the clefts between the billows and near the core, sooty on their crowns
     float h=heat*(0.30+0.62*(1.0-l)+0.95*(ridge-0.62)+0.35*(1.0-body));
     float3 e=blastHeatColor(clamp(h,0.0,1.0),k)*(0.75+2.6*smoothstep(0.50,1.0,h));
     float a=1.0-exp(-body*stepz/rad*10.0);
     sum+=tr*a*e; tr*=1.0-a; if(tr<0.02)break;}
   }
   tr=mix(1.0,tr,fade); rgb=rgb*tr+sum*fade; al=1.0-tr;
  }
  // the shock front, thin and torn
  float w=2.9*(1.0-exp(-3.4*t)); float tear=0.55+0.9*blastVn(float3(cos(ang)*4.0,sin(ang)*4.0,t*3.0));
  float sh=exp(-t*4.2); float th=0.012+0.05*t;
  float e1=(d-w)/th; rgb+=mix(tint,float3(1.0),0.45)*exp(-e1*e1)*sh*tear*1.3;
  rgb+=tint*sh*0.35*smoothstep(w-0.55,w,d)*(1.0-smoothstep(w,w+0.02,d));
  if(poison){
   // bubbles on the gas, wet rims, each pops in its turn
   float2 g=(p-float2(0.0,0.10*t))*4.6/(0.55+rad*0.62); float2 gi=floor(g); float rim=0.0,shine=0.0;
   for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){float2 cell=gi+float2(float(x),float(y));
    float r0=blastH31(float3(cell,3.0)),r1=blastH31(float3(cell,9.0)),r3=blastH31(float3(cell,17.0));
    float2 o=cell+float2(0.25+0.5*r0,0.25+0.5*r1); float life=clamp((t-0.10-r3*0.55)/0.45,0.0,1.0);
    float br=(0.12+0.34*r0)*sqrt(life); float dd=length(g-o); float on=step(0.001,life)*(1.0-step(1.0,life))*step(length(o/4.6*(0.55+rad*0.62)),rad*1.05);
    rim+=on*exp(-blastSq((dd-br)/0.045))*(1.0-life*0.5); shine+=on*exp(-dot(g-o-float2(-br*0.4,br*0.4),g-o-float2(-br*0.4,br*0.4))*160.0);}
   rgb+=float3(0.55,1.0,0.25)*rim*0.75+float3(0.95,1.0,0.8)*shine*0.9;
  }
  if(arcane){
   // two circles of runes turning against each other
   for(int i=0;i<2;i++){float s1=i==0?1.0:-1.0; float rr=(i==0?1.12:0.70)*(1.0-exp(-5.0*t))*(1.0+0.22*t); float a1=ang*1.0+s1*t*1.5;
    float on=smoothstep(0.0,0.10,t)*exp(-t*1.55)*1.5; float w1=0.010;
    float line=exp(-blastSq((d-rr)/w1))+exp(-blastSq((d-rr*1.17)/w1));
    float n0=i==0?18.0:12.0; float seg=a1/6.2831853*n0; float id=floor(seg),fx=fract(seg)-0.5; float v=(d-rr*1.085)/(rr*0.085);
    float r0=blastH31(float3(id,float(i),5.0)),r1=blastH31(float3(id,float(i),7.0));
    float glyph=0.0; if(abs(v)<0.72){float sx=fx*3.2; glyph=max(1.0-smoothstep(0.05,0.13,abs(sx-(r0-0.5)*0.5)),1.0-smoothstep(0.08,0.20,abs(v-(r1-0.5)-sx*(r0>0.5?1.3:-1.3)))); glyph*=1.0-smoothstep(0.45,0.6,abs(sx));}
    rgb+=mix(tint,float3(0.85,0.92,1.0),0.45)*(line+glyph*0.9)*on;}
  }
  if(storm){
   // forked lightning, a new set every twentieth of a second
   float tick=floor(t*20.0); float pow1=exp(-t*2.3)*(0.45+0.55*blastH31(float3(tick,2.0,8.0)));
   for(int i=0;i<6;i++){float fi=float(i); float a0=(fi+blastH31(float3(fi,floor(tick*0.5),1.0))*0.9)*1.0472;
    float off=(blastVn(float3(d*5.0,fi*7.0,tick*1.7))-0.5)*0.62+(blastVn(float3(d*17.0,fi*3.0,tick*2.3))-0.5)*0.20;
    float da=ang-a0-off; da=abs(atan2(sin(da), cos(da)))*max(d,0.05); float len1=1.0+1.3*blastH31(float3(fi,tick,4.0));
    float fork=da; float gl=0.017/(da+0.006)+0.16*exp(-da*13.0);
    rgb+=mix(tint,float3(1.0),0.45)*gl*pow1*(1.0-smoothstep(len1*0.7,len1,d))*smoothstep(0.02,0.12,d);}
   float w3=2.2*(1.0-exp(-2.2*max(0.0,t-0.09))); float e3=(d-w3)/(0.02+0.06*t); rgb+=tint*exp(-e3*e3)*exp(-t*3.6)*tear*step(0.09,t);
  }
  // white core and the lens streak
  rgb+=mix(float3(1.0),tint,0.12)*exp(-d*d*(5.0+60.0*t))*exp(-t*13.0)*2.6;
  rgb+=tint*exp(-abs(p.y)*(26.0+90.0*t))*exp(-abs(p.x)*0.7)*exp(-t*6.0)*1.5;
 }
 // filmic shoulder
 rgb=1.0-exp(-rgb*1.35);
 al=clamp(max(al,max(rgb.r,max(rgb.g,rgb.b))),0.0,1.0);
 return half4(float4(min(rgb,float3(al)),al));}
