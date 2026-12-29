// Stand-alone original relief prints for the correspondence. macOS SDK only.
// Coordinates are in half-size printer's points, with the origin at top left.
// See README.md here for a repeatable build. No input bitmaps or network.
#include <CoreGraphics/CoreGraphics.h>
#include <CoreText/CoreText.h>
#include <ImageIO/ImageIO.h>
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
using namespace std;
using Ink = int;
using Pt = CGPoint;
constexpr Ink black=0x101f2b, navy=0x183245, dusk=0x29485b, blue=0x426979,
  pool=0x619097, mint=0x94b6ae, sky=0xc2cfb9, white=0xf9edce,
  paper=0xeadab5, ochre=0xe7ac58, sun=0xfccb73, fire=0xd95132, rust=0x994332, red=0xb63627;
constexpr int W=1600,H=1106;
CGContextRef c;
uint32_t seed;
double roll(double v=1) {
  seed ^= seed<<13; seed ^= seed>>17; seed ^= seed<<5;
  return v*seed/4294967296.;
}
double between(double a,double b) { return a+roll(b-a); }
void color(Ink k,double opacity=1) {
  double r=(k>>16)/255.,g=((k>>8)&255)/255.,b=(k&255)/255.;
  CGContextSetRGBFillColor(c,r,g,b,opacity); CGContextSetRGBStrokeColor(c,r,g,b,opacity);
}
void push(double x=0,double y=0,double scale=1,double rot=0){
  CGContextSaveGState(c); CGContextTranslateCTM(c,x,y); CGContextScaleCTM(c,scale,scale); CGContextRotateCTM(c,rot);
}
void pop(){CGContextRestoreGState(c);}
void box(Ink k,double x,double y,double w,double h,double a=1){
  color(k,a); CGContextFillRect(c,CGRectMake(x,y,w,h));
}
void bg(Ink k){box(k,-4,-4,810,564);}
void line(Ink k,double x,double y,double u,double v,double w=1,double a=1){
  color(k,a);CGContextSetLineWidth(c,w);
  CGContextMoveToPoint(c,x,y);CGContextAddLineToPoint(c,u,v);CGContextStrokePath(c);
}
void disc(Ink k,double x,double y,double r,double ry=0,double a=1){
  color(k,a); if(ry<=0)ry=r;
  CGContextFillEllipseInRect(c,CGRectMake(x-r,y-ry,2*r,2*ry));
}
void arc(Ink k,double x,double y,double r,double w,double start=0,double end=2*M_PI,double opacity=1){
  color(k,opacity);CGContextSetLineWidth(c,w);
  CGContextAddArc(c,x,y,r,start,end,false);CGContextStrokePath(c);
}
void clip(double x,double y,double w,double h) {CGContextClipToRect(c,CGRectMake(x,y,w,h));}
void shape(Ink k,initializer_list<Pt> pts,double w=0,double a=1) {
  color(k,a);CGContextAddLines(c,pts.begin(),pts.size());
  if(w>0){CGContextSetLineWidth(c,w);CGContextStrokePath(c);}else CGContextFillPath(c);
}
void label(string txt,Ink k,double x,double y,double size,bool roman=false) {
  push(x,y); CGContextScaleCTM(c,1,-1);color(k);
  CTFontRef font=CTFontCreateWithName(roman?CFSTR("Baskerville-Italic"):CFSTR("Courier-Bold"),size,nullptr);
  vector<UniChar> letters(txt.begin(),txt.end());vector<CGGlyph> glyphs(txt.size());
  CTFontGetGlyphsForCharacters(font,letters.data(),glyphs.data(),txt.size());
  vector<CGSize> widths(txt.size());CTFontGetAdvancesForGlyphs(font,kCTFontOrientationHorizontal,glyphs.data(),widths.data(),txt.size());
  vector<Pt> points(txt.size());double at=0;
  for(size_t i=0;i<txt.size();i++){points[i]={at,0};at+=widths[i].width;}
  CGContextSetTextMatrix(c,CGAffineTransformIdentity);
  CTFontDrawGlyphs(font,glyphs.data(),points.data(),txt.size(),c); CFRelease(font);pop();
}
void cuts(Ink k,double x,double y,double w,double h,int count,double length,double alpha=.52) {
  for(int j=0;j<count;j++){
    double a=x+roll(w),b=y+roll(h),l=between(2,length);
    shape(k,{{a,b},{a+l,b+between(-.7,.7)},{a+l*.3,b+between(.35,2.1)}},0,alpha);
  }
}
void stars(int count,double y,double h,Ink k=white) {
  for(int i=0;i<count;i++){
    double x=roll(800),b=y+roll(h),r=.4+pow(roll(),4)*1.8;
    disc(k,x,b,r);if(r>2){line(k,x-6,b,x+6,b,.8);line(k,x,b-7,x,b+7,.8);}
  }
}
void skyBands(Ink a,Ink b,Ink d,int low) {
  bg(a);box(b,0,low*.51,800,low*.49);box(d,0,low*.80,800,low*.2);
  for(int i=0;i<110;i++){
    double y=low*.51+between(-22,55);line(a,0,y,800,y,between(.3,2.1),.55);
    y=low*.80+between(-45,12);line(d,0,y,800,y,between(.3,2.2),.5);
  }
}
void ridge(double horizon,double height,Ink k,double offset) {
  color(k);CGContextMoveToPoint(c,-5,575);
  double wobble=0;
  for(int x=-5;x<=805;x+=4) {
    wobble=.85*wobble+between(-2,2);
    double ridge=.4+.18*cos(x*.011+offset)+.18*sin(x*.023+offset)+.05*cos(x*.062)+.08*sin(x*.041+4*offset);
    CGContextAddLineToPoint(c,x,horizon-height*ridge+wobble);
  }
  CGContextAddLineToPoint(c,805,575);CGContextFillPath(c);
}
void sea(double y,double reflectedX,Ink water=blue) {
  box(water,-2,y,805,555-y);cuts(mint,0,y,800,553-y,650,50,.66);
  for(int i=0;i<167;i++){
    double v=between(0,553-y),x=reflectedX+between(-1,1)*(29+v*.34);
    line(i%4?paper:ochre,x,y+v,x+roll(54),y+v,between(.9,3),.86);
  }
  for(int j=0;j<20;j++){
    double t=y+roll(553-y);cuts(navy,roll(800),t,120,12,12,170,.68);
  }
}
void corona(double x,double y,double r) {
  push(x,y,r/120.);
  for(int i=0;i<1100;i++){
    double q=roll(2*M_PI),u=cos(q),v=sin(q),len=(14+90*pow(abs(cos(q-.27)),8)+27*pow(sin(3*q),2))*between(.3,1.4);
    double a=between(.25,2.3),b=120+len;
    shape(i%6?white:mint,{{114*u-a*v,114*v+a*u},{b*u+v*len*.1,b*v-u*len*.1},{120*u+a*v,120*v-a*u}},0,between(.5,1));
  }
  disc(white,0,0,125);disc(black,0,0,119);
  arc(fire,0,0,120,3,.72,.91);arc(fire,0,0,121,4,4.04,4.16);
  disc(sun,79,-90,6);pop();
}
void compass(double x,double y,double r,Ink k) {
  for(double d:{.46,.76,.88,1.})arc(k,x,y,r*d,d==1?2:1);
  for(int i=0;i<120;i++){
    push(x,y,1,i*M_PI/60);line(k,0,-r,0,-r+(i%5==0?13:6),i%10==0?2:1);
    if(i%15==0){
      double h=(i%30==0?.88:.6)*r;
      shape(k,{{0,-h},{-13,0},{0,0}});shape(k,{{0,-h},{13,0},{0,0}},1);
    }pop();
  }
}
void gull(double x,double y,double s,Ink k=black){
  push(x,y,s);shape(k,{{-29,-15},{-9,-10},{0,-3},{14,-8},{33,-7},{12,-4},{1,3},{-9,-5}});pop();
}
void person(double x,double y,double scale,Ink coat=navy,bool hat=true) {
  push(x,y,scale);disc(black,1,-76,8,10);box(black,-5,-70,11,12);
  if(hat){box(black,-9,-90,16,9);line(black,-16,-81,17,-84,4);line(ochre,-8,-85,6,-86,1.5);}
  shape(black,{{-11,-44},{11,-43},{12,-21},{18,-3},{24,-1},{12,0},{0,-29},{-6,-2},{-15,-1},{-11,-5},{-9,-23}});
  shape(coat,{{-17,-39},{-12,-63},{1,-69},{12,-65},{20,-45},{12,-41},{9,-30},{-13,-32}});
  shape(ochre,{{-14,-43},{-11,-64},{-3,-66},{-8,-63}});line(black,11,-60,13,-42,3);line(black,-9,-55,-12,-38,2);pop();
}
void crate(double x,double y,double s,Ink face=ochre) {
  push(x,y,s);
  shape(black,{{0,0},{-3,-54},{25,-65},{97,-58},{96,-9},{76,6}});
  shape(face,{{2,-2},{2,-49},{72,-44},{72,2}});
  shape(paper,{{3,-52},{24,-62},{92,-56},{73,-47}});
  shape(rust,{{77,-44},{93,-54},{92,-11},{77,2}});
  for(double x:{8.,59.}){line(navy,x,-48,x,2,4);line(navy,x,-50,x+19,-60,3);}
  line(black,12,-42,54,-6,4);line(black,56,-40,12,-6,3);box(paper,22,-34,24,16);box(red,30,-31,8,10);pop();
}
void tree(double x,double y,double r,double t,int depth) {
  if(depth==0)return;
  double a=x+r*sin(t),b=y-r*cos(t);
  shape(black,{{x-r*.066,y},{x+r*.067,y},{a+r*.022,b},{a-r*.024,b}});
  if(depth>=4)line(pool,x+r*.041,y,a,b,1.5);
  tree(a,b,r*between(.57,.83),t+between(-.35,.28),depth-1);
  for(int j:{-1,1}) tree(a-(a-x)*.24,b-(b-y)*.24,r*between(.45,.68),t+j*between(.35,.85),depth-1);
}
void dome(double x,double y,double size) {
  push(x,y,size);
  disc(black,0,0,133); arc(navy,0,0,125,9,M_PI,2*M_PI);
  for(double w:{105.,74.,43.}){
    push();CGContextScaleCTM(c,w/130.,1);arc(blue,0,0,130,2,M_PI,2*M_PI);pop();
  }
  arc(ochre,0,0,134,3,4.86,6.27);
  shape(pool,{{-92,0},{-79,-81},{-46,-126},{-21,-131},{-39,-49},{-43,0}});
  shape(black,{{-118,-25},{-207,-139},{-171,-168},{-57,-37}});
  line(mint,-201,-140,-108,-30,4);line(black,-211,-136,-168,-170,11);
  box(black,-151,-6,302,16);box(blue,-148,-4,247,4);
  box(dusk,-132,10,264,135);box(black,-132,10,97,135);box(navy,110,10,22,135);
  for(int i=-3;i<=3;i++){
    double a=i*37;box(black,a-10,30,22,64);box((i==-1||i==0)?sun:blue,a-7,32,16,52);
    line(navy,a,32,a,84,2);line(navy,a-8,55,a+9,55,3);
  }
  box(black,-144,105,288,13);pop();
}
void cambridge(){
  skyBands(dusk,pool,ochre,393);stars(90,0,198);disc(white,201,163,85);
  cuts(mint,0,216,800,109,150,142);ridge(410,77,blue,1);
  box(navy,0,347,760,94);
  for(int i=0;i<10;i++){double x=21+33*i;box(i%4?blue:sun,x,369,16,32);line(navy,x,384,x+17,384,2);}
  shape(black,{{-8,359},{85,293},{319,293},{410,359}});
  dome(493,328,1.18);ridge(484,79,black,1.25);
  shape(blue,{{208,558},{396,462},{473,446},{444,472},{569,562}});
  cuts(white,277,490,127,69,30,65);
  tree(20,535,235,-.19,7);tree(763,496,180,-.2,6);
  person(379,499,.82,fire);person(427,486,.66,black);
  for(int i=0;i<50;i++){double x=roll(790);if(x<215||x>553)line(navy,x,557,x+roll(30),between(487,548),between(2,6));}
}
void ship(double x,double y,double s) {
  push(x,y,s);
  for(int j=0;j<49;j++){
    double u=roll(490);disc(j%3?dusk:blue,-25-u,-162-u*.19+between(-13,7),12+roll(25)+.07*u,between(10,22)+.05*u,.73);
  }
  for(double t:{-145.,156.}) {
    line(black,t,-188,t,-36,5);
    line(black,t-37,-143,t+37,-143,4);
    for(double k:{-100.,100.})line(black,t,-169,t+k,-40,2);
    line(black,t,-141,0,-65,1.2);
  }
  shape(fire,{{156,-187},{197,-181},{156,-171}});
  shape(black,{{-55,-148},{-15,-148},{-6,-62},{-46,-62}});
  shape(fire,{{-53,-131},{-14,-131},{-8,-73},{-48,-73}});
  line(rust,-41,-128,-36,-73,9);
  box(paper,-102,-78,211,56);box(black,-105,-85,220,8);
  box(white,48,-102,55,22);box(navy,43,-105,66,6);
  for(int i=0;i<14;i++)box(black,-95+i*15,-71,9,16);
  box(navy,-141,-50,295,7);
  for(int j=0;j<32;j++)line(black,j*15-235,-48,j*15-235,-24,2);
  line(black,-235,-47,232,-47,2);
  shape(black,{{-274,-49},{182,-42},{264,-66},{242,-2},{-202,0},{-257,-23}});
  shape(rust,{{-230,-16},{245,-23},{241,1},{-200,1}});
  for(int j=0;j<24;j++)disc(ochre,j*18-210,-32,2.4);
  cuts(white,-278,-6,542,14,99,47,.92);pop();
}
void steamer() {
  skyBands(ochre,sun,paper,362);disc(white,562,188,132);cuts(white,10,93,778,191,159,177);
  ridge(371,84,rust,3);ridge(365,41,navy,4);sea(355,562,dusk);
  ship(402,384,1.22);gull(173,75,1.2);gull(241,107,.76);gull(699,111,.67);
  shape(black,{{0,396},{166,526},{274,559},{0,559}});
  box(black,47,376,54,153);disc(black,74,374,35,8);
  line(black,80,389,-52,498,15);line(blue,80,383,-52,492,2.7);
}
void port(){
  skyBands(mint,sky,white,329);disc(fire,221,163,88);cuts(white,4,179,746,41,59,154);
  ridge(340,239,pool,3.5);ridge(356,183,blue,2);ridge(362,100,dusk,5);
  for(int i=0;i<128;i++){
    double x=roll(790),y=316+(i-128)*.57+57*cos((x-218)*.006)+roll(21);
    double w=between(15,48);
    box(i%4?paper:pool,x,y,w,33);shape(i%3?rust:fire,{{x-4,y},{x+5,y-11},{x+w-5,y-10},{x+w+2,y}});
    for(double t=3;t<w-4;t+=9)box(black,x+t,y+5,5,12);
  }
  sea(354,242);ship(264,400,.46);
  shape(black,{{611,414},{641,195},{700,195},{739,457}});
  shape(white,{{625,418},{646,191},{678,191},{691,438}});
  box(black,626,183,95,18);box(red,640,172,64,10);box(navy,644,113,54,58);box(sun,652,123,30,39);
  for(int i=0;i<3;i++)box(black,657+i*13,122,3,43);
  shape(black,{{635,119},{664,94},{677,94},{707,119}});line(black,667,97,667,72,4);
  for(int j=0;j<3;j++)box(navy,650,228+j*61,13,30);
  shape(black,{{244,560},{521,437},{643,400},{690,411},{747,353},{805,358},{805,560}});
  gull(292,110,1.17);gull(384,92,.81);gull(323,147,.58);
}
void palm(double x,double y,double s,double angle){
  push(x,y,s,angle);
  shape(black,{{-20,0},{-8,-121},{-1,-221},{-10,-310},{0,-341},{11,-308},{16,-199},{10,-122},{17,0}});
  for(int j=0;j<23;j++)line(pool,-11+j*.36,-11-13*j,7,-17-13*j,1.4);
  for(int j=-6;j<=6;j++){
    push(0,-323,between(.75,1.12),j*.35+.02*roll());
    double bend=between(.001,.006);
    for(int i=1;i<176;i+=4){
      double w=22*sin(i*.018);
      double a=bend*i*i;
      line(black,0,0,0,-15,4);
      line(black,a,-i,bend*(i+5)*(i+5),-i-5,3.3);
      for(double v:{-1.,1.})shape(j%4?black:navy,{{a,-double(i)},{a-v*w,-i+between(9,28)},{a,-i+6.}});
    } pop();
  }
  pop();
}
void landing(){
  skyBands(pool,sky,white,310);disc(sun,515,124,84);cuts(white,210,79,560,109,106,99);
  ridge(331,222,blue,1.6);ridge(328,145,navy,1.5);sea(302,542,pool);ship(595,322,.32);
  push(142,402,.94);
  shape(black,{{-56,-43},{38,-26},{312,-28},{369,-51},{301,5},{1,7}});line(fire,9,-10,312,-13,6);
  crate(77,-29,.72);crate(162,-26,.55,paper);person(42,-21,.99,fire);
  line(black,23,-61,-65,29,5);pop();
  person(461,463,1.34,navy);person(605,466,1.27,rust);crate(472,424,1.26);
  for(int i=0;i<22;i++)line(white,between(349,637),between(460,478),between(473,711),between(461,473),1.3,.65);
  shape(black,{{0,419},{262,504},{702,526},{815,464},{814,564},{0,561}});
  palm(-19,440,1.06,.32);palm(808,473,.72,-.16);crate(142,522,1.41);
}
void camp(bool rain,bool shelter) {
  skyBands(rain?navy:pool,rain?blue:sky,rain?mint:paper,387);
  if(rain){corona(500,134,60);cuts(blue,240,85,562,106,280,217,.85);}
  else disc(sun,311,158,100);
  ridge(436,184,rain?dusk:blue,2.8);ridge(451,93,navy,2);
  box(rain?dusk:pool,0,382,800,173);
  shape(navy,{{0,521},{484,373},{774,389},{800,547},{800,553},{0,562}});
  if(!rain && !shelter) {
    box(paper,243,227,475,163);box(dusk,262,253,445,103);
    shape(black,{{176,251},{242,165},{660,165},{776,251}});
    for(int j=0;j<13;j++)line(blue,226-j*4,186+j*5,682+j*7,186+j*5,2);
    for(int j=0;j<7;j++){box(white,258+71*j,252,11,128);box(black,279+71*j,273,37,78);}
    for(int j=0;j<4;j++)box(mint,406-10*j,372+9*j,127+20*j,6);
    person(306,451,1.06,black);person(380,462,1.04,fire,false);crate(319,425,.57);
    person(498,416,.79,paper,false);
  }else{
    shape(black,{{96,413},{192,236},{466,235},{575,423}});
    shape(paper,{{100,411},{193,236},{295,413}});
    shape(rain?pool:ochre,{{195,235},{469,235},{575,414},{295,414}});
    shape(black,{{193,255},{232,413},{135,411}});
    for(double a:{198.,324.,458.})line(navy,a,232,a+116,417,3);
    for(double a:{212.,429.})line(white,a,236,a-161,433,2);
    box(black,353,362,311,59);box(sun,407,393,33,11);
    for(double x:{363.,640.})box(black,x,409,13,58);
    push(565,359,1,-.38);box(black,-155,-39,286,41);box(mint,-149,-33,269,5);
    for(double x:{-148.,-36.,100.})box(rust,x,-46,13,51);pop();
    person(690,458,1.42,rain?ochre:fire);
    if(shelter){for(int j=0;j<4;j++)box(paper,376+j*47,341,37,25);}
  }
  cuts(mint,0,419,780,131,170,135);palm(41,467,.94,.24);palm(750,424,.82,.12);
  shape(black,{{0,480},{187,502},{272,483},{532,542},{801,498},{803,560},{0,560}});
  crate(138,509,1.27);crate(260,523,.98,paper);
  if(rain)for(int j=0;j<565;j++){
    double x=roll(850),y=roll(560);line(sky,x,y,x-15,y+between(25,56),between(.4,1.65),.56);
  }
}
// On the table. Geometry is shared across letters, like recurring pieces of type.
void table(Ink k=navy) {
  bg(k);for(int i=1;i<12;i++)line(black,-6,i*48,810,i*48-17,2,.48);
  cuts(blue,-15,0,790,550,925,172,.48);
}
void pencil(double x,double y,double rot,Ink k=fire,double s=1) {
  push(x,y,s,rot);
  shape(black,{{-5,5},{27,-7},{294,-8},{295,21},{25,20}});
  shape(paper,{{0,0},{32,-12},{34,12}});shape(black,{{0,0},{10,-4},{10,4}});
  box(k,30,-12,263,24);box(rust,30,4,263,8);box(sun,30,-11,258,3);
  box(ochre,256,-12,21,24);line(navy,269,-11,269,12,2);pop();
}
void seal(double x,double y,Ink k,const char* title) {
  arc(k,x,y,54,2.4);arc(k,x,y,48,1.2);
  for(double v:{-12.,12.})line(k,x-52,y+v,x+52,y+v,1.8);
  label(title,k,x-35,y+5,14);
  label("1 9 1 9",k,x-27,y+32,13);
  for(int i=0;i<3;i++)line(k,x-23+i*18,y-28,x-13+i*18,y-28,3);
}
void envelope(bool late){
  table(late?dusk:navy);
  push(32,119,1,-.23);box(black,7,13,451,296);box(mint,0,0,451,296);
  compass(119,135,111,navy);label("CAMBRIDGE",navy,256,53,22);pop();
  push(117,105,1,.043);
  box(black,8,13,565,343);box(paper,0,0,565,343);
  shape(white,{{0,0},{565,0},{565,343},{0,343}});
  shape(paper,{{0,343},{283,157},{565,343}});shape(sky,{{0,0},{283,200},{566,0}});
  shape(paper,{{0,0},{283,189},{565,0}});line(mint,0,0,283,192,2);line(mint,283,192,565,0,2);
  seal(484,74,late?rust:navy,late?"06  NOV.":"JANUARY");
  label("0.87''",navy,49,146,79,true);label("A.",navy,191,178,34,true);
  line(rust,61,267,487,267,1.5);line(rust,61,317,487,317,1.5);
  pop();
  pencil(517,345,-.51,late?navy:fire,1.14);
  push(90,488,1,.06);disc(black,0,0,72);arc(ochre,0,0,63,8);
  arc(sun,0,0,57,1);compass(0,0,51,paper);pop();
}
void notebook(double x,double y,double rot,double scale){
  push(x,y,scale,rot);
  box(black,-7,5,546,386);box(rust,-11,-9,544,383);
  box(paper,0,0,520,358);box(white,264,0,256,358);box(mint,254,0,6,358);
  box(sky,260,0,9,358);
  for(double a:{17.,282.}){
    for(int i=0;i<15;i++)line(pool,a,65+i*19,a+220,65+i*19,.9);
    line(rust,a+33,61,a+33,339,1.5);
    label(a<20?"R.A.     DEC.":"MAG.     G.M.T.",navy,a+2,39,20);
  }
  for(int j=0;j<14;j++){
    double u=79+19*j;label(to_string(12+j),navy,21,u,14);
    for(int k=0;k<3;k++)label(to_string(11+int(roll(69)))+"."+to_string(int(roll(10))),navy,63+61*k,u,14,true);
    if(j%5!=2)disc(rust,409+68*cos(.91*j),u-7,5);
    if(j%5!=2&&j%5!=3)line(rust,409+68*cos(.91*j),u-7,409+68*cos(.91*(j-1)),u-26,2);
  }
  box(fire,244,-3,10,394);pop();
}
void kit(bool later){
  table();push(418,0,1,.16);box(ochre,0,-80,409,570);
  for(int i=0;i<20;i++){line(black,0,i*22,15,i*22,2);line(black,20,i*22,389,i*22,.8,.45);}
  pop();
  if(!later){
    notebook(64,141,-.16,.93);
    push(462,61,.64,.19);box(black,0,0,457,468);stars(86,9,442);
    compass(222,236,205,pool);
    shape(white,{{76,227},{162,288},{228,222},{316,195},{340,121}},2);
    for(Pt p:vector<Pt>{{76,227},{162,288},{228,222},{316,195},{340,121}})disc(white,p.x,p.y,6);
    pop();pencil(398,445,.15,fire,1.25);
  }else{
    notebook(166,38,.1,1.09);pencil(417,335,.68,red,1.19);
    for(int i=0;i<3;i++){push(21+9*i,34+158*i,1,-.13);box(black,0,0,171,140);
      clip(0,0,170,138);stars(137,0,150);disc(sun,87,58,5+abs(i-1)*8);
      arc(white,87,58,21,1);label("N.0"+to_string(i+1),paper,14,128,17);pop();}
  }
}
void gear(double x,double y,double r,Ink k,int teeth) {
  push(x,y,r*.01);
  for(int j=0;j<teeth;j++){push(0,0,1,j*2*M_PI/teeth);box(k,-5,-108,10,12);pop();}
  arc(k,0,0,89,18);arc(black,0,0,88,2);
  for(int i=0;i<6;i++){push(0,0,1,i*M_PI/3);box(k,-6,0,12,84);pop();}
  disc(k,0,0,24);disc(black,0,0,13);disc(paper,0,0,6);pop();
}
void clockwork(){
  table();push(307,272,1,-.41);
  disc(black,0,0,232);arc(rust,0,0,219,17);arc(sun,0,0,209,6);
  disc(white,0,0,199);disc(black,0,-7,155);
  for(int j=0;j<120;j++){push(0,0,1,j*M_PI/60);line(black,0,-198,0,j%5?-188:-173,j%5?2:4);pop();}
  gear(-59,-51,82,ochre,32);gear(57,36,58,fire,25);gear(83,-74,46,paper,18);
  gear(-46,70,41,mint,20);line(white,0,0,11,-142,6);line(fire,-19,10,165,-33,3);disc(sun,0,0,10);pop();
  push(518,421,1,-.96);box(black,0,7,462,60);box(ochre,0,0,462,52);
  for(int i=0;i<46;i++)line(navy,5+i*10,0,5+i*10,i%5?14:31,2);
  for(int i=0;i<9;i++)label(to_string(i),black,9+i*50,41,19);pop();
  gear(647,410,68,ochre,23);gear(545,463,38,paper,13);
}
void plate(double x,double y,double s,double r,bool blank=false){
  push(x,y,s,r);
  box(black,13,19,342,344);box(mint,-5,-5,350,350);box(white,0,0,340,340);box(navy,10,10,320,320);
  if(!blank){push();clip(10,10,320,320);stars(122,10,320);corona(169,170,65);pop();}
  for(double a:{5.,335.})for(double b:{5.,335.})disc(black,a,b,3);
  pop();
}
void loupe(double x,double y,double scale,double rot) {
  push(x,y,scale,rot);
  box(black,-19,104,38,244);box(ochre,-12,123,24,63);box(rust,-16,162,32,171);
  box(ochre,-10,164,4,164);box(black,-17,311,34,15);
  disc(pool,0,0,104,104,.21);arc(black,0,0,110,19);arc(sun,0,0,112,7);
  arc(white,0,0,92,9,3.45,4.75);arc(white,0,0,84,2,3.48,4.85);pop();
}
void parcel(){
  table();push(-77,138,1,-.23);
  box(rust,0,0,688,364);box(ochre,17,13,656,331);cuts(rust,33,23,531,318,418,119);
  for(int j=0;j<4;j++){box(black,44+j*162,59,99,232);box(paper,49+j*162,76,89,193);label("N"+to_string(j+1),navy,72+j*162,112,26);}
  line(paper,0,145,702,145,9);line(paper,0,210,690,210,8);pop();
  plate(423,72,.99,.16);loupe(489,319,.99,-.84);
}
void bench(){
  table(0x54272a);push(34,-85,1,.08);box(black,0,0,461,601);box(rust,13,17,432,559);
  for(int i=0;i<31;i++){double y=roll(552);line(red,15,y+25,441,y+19,3);}
  plate(76,177,.94,-.12);pop();loupe(346,277,1.38,-.9);
  push(627,172,1,.1);box(black,-88,-222,176,77);box(black,-65,-165,130,105);
  disc(black,0,0,115);disc(fire,0,0,101);disc(sun,0,0,82);disc(white,0,0,62);
  for(int j=0;j<8;j++)line(rust,-100,-67+j*19,100,-68+j*19,3);pop();
}
void press(){
  table(black);push(52,-35,.95,-.11);box(ochre,0,0,395,678);
  for(int j=0;j<14;j++){
    double y=155+j*32;box(black,18,y,365,28);
    for(int i=0;i<14;i++)label(string(1,char('A'+int(roll(26)))),paper,27+25*i,y+21,23);
  }pop();
  push(384,17,1,.17);box(white,0,0,419,613);
  label("THE TIMES",black,24,65,54);label("7 NOVEMBER   1919",black,90,93,18);
  line(black,16,108,398,108,5);line(black,16,116,398,116,2);
  for(int i=0;i<2;i++)for(int j=0;j<48;j++)box(black,16+196*i,142+9*j,between(85,183),3);
  box(navy,19,146,181,181);corona(109,234,48);pop();pencil(440,376,.41,fire,1.5);
}
void brazil(){
  table(dusk);box(paper,41,29,715,491);
  label("S O B R A L",navy,85,92,38);label("29 MAY   1919",rust,523,90,22);
  for(double x:{82.,428.}){
    box(black,x,119,294,287);
    for(int i=0;i<7;i++)for(int j=0;j<6;j++){
      double a=x+29+39*i+13*sin(17*i+11*j),b=145+44*j+17*cos(5*i+13*j),radius=2.6+1.8*sin(i+j*32);
      if(x<150)disc(white,a,b,radius);else{disc(mint,a,b,radius+5,0,.48);arc(white,a,b,radius+3,2.8);}
    }
    label(x<150?"I   /   4 in.":"II   /   13 in.",black,x+51,451,24);
  }
  push(68,455,.88,-.31);seal(0,0,rust,"BRAZIL");pop();pencil(544,487,.09,navy);
}
void london(){
  skyBands(blue,mint,paper,310);disc(white,325,128,82);cuts(sky,0,85,790,105,184,120);
  box(navy,0,192,800,236);box(dusk,30,227,750,163);
  for(int j=0;j<18;j++){
    double x=j*48-14;box(black,x,254,26,79);box(j%3?ochre:blue,x+3,257,20,57);
    line(navy,x,271,x+27,271,3);line(navy,x+12,254,x+12,315,3);
  }
  shape(black,{{158,214},{390,116},{621,214}});
  shape(blue,{{189,202},{390,124},{584,202}});shape(navy,{{222,197},{391,133},{555,197}});
  box(black,163,206,447,177);box(ochre,328,251,117,136);
  for(int j=0;j<4;j++)box(black,339+j*27,252,5,126);
  for(double x:{202.,261.,314.,462.,516.,571.}){
    box(blue,x-11,227,24,156);box(mint,x-11,227,8,156);
    box(paper,x-15,232,32,6);box(blue,x-17,366,36,13);
  }
  box(mint,163,210,452,6);
  for(int j=0;j<7;j++)box(j%2?blue:navy,171-j*7,379+j*6,438+j*15,6);
  box(dusk,0,421,800,132);
  shape(ochre,{{353,421},{420,421},{552,557},{252,557}});cuts(navy,0,421,800,133,532,96,.84);
  for(int j=0;j<16;j++)person(between(91,710),between(422,464),between(.48,.8),j%3?black:navy);
  for(double x:{124.,667.}){
    box(black,x-5,171,10,328);box(black,x-13,441,26,71);disc(black,x,162,39);
    disc(sun,x,162,31);box(black,x-4,114,8,85);box(black,x-36,184,72,6);disc(black,x,111,8);
  }
  person(244,539,1.68,black);person(492,511,1.31,fire,false);person(571,526,1.67,black);
  push(440,428,1,-.21);box(paper,0,0,75,49);label("TIMES",black,6,16,19);
  for(int i=0;i<4;i++)line(dusk,6,21+i*6,67,21+i*6,2);pop();
}
void home(){
  bg(black);box(dusk,278,21,471,328);stars(106,21,298);
  disc(white,595,112,63);disc(dusk,614,96,60);ridge(355,99,navy,2);dome(609,304,.54);
  for(double x:{6.,250.,470.,728.})box(black,x,0,24,359);
  box(black,235,178,525,15);box(black,0,327,800,27);box(black,0,0,254,357);
  box(rust,0,352,800,201);cuts(ochre,0,352,786,199,451,117);
  shape(ochre,{{145,260},{20,490},{685,466},{198,252}});
  disc(black,177,434,87,24);disc(ochre,178,427,70,13);box(black,165,239,24,188);
  disc(sun,176,229,66);disc(white,177,227,38);
  shape(navy,{{39,223},{98,123},{233,123},{313,223}});line(black,36,223,314,223,13);box(ochre,125,108,84,15);
  push(288,380,1,-.047);CGContextScaleCTM(c,.67,.37);notebook(0,0,0,1);pop();pencil(422,471,.17,navy,.65);
  push(712,321,1,.08);box(black,-42,-61,149,64);box(navy,-34,-51,138,29);
  for(int i=0;i<5;i++)box(black,-38+i*31,-10,13,292);pop();
}
void astronomical(){
  bg(navy);stars(230,0,553);compass(384,267,343,pool);
  arc(mint,384,267,274,1);arc(mint,384,267,268,1);
  for(int j=0;j<15;j++){
    double x=between(55,752),y=between(34,528);
    double angle=atan2(y-267,x-384);if(hypot(x-384,y-267)<200)continue;
    line(sky,x,y,x+cos(angle)*17,y+sin(angle)*17,1);
    disc(white,x,y,5);arc(ochre,x+cos(angle)*17,y+sin(angle)*17,7,2);
  }
  corona(384,267,144);
  label("29.V.1919",white,575,502,29);
}
// A small amount of relief, misregistration and uneven inking. All ornament
// is laid down at build time. Pixels inside solid sky use the same paper grain.
void impression(vector<uint8_t>& pixels){
  auto src=pixels;
  for(int y=0;y<H;y++){
    double band=between(-1.8,1.8);
    for(int x=0;x<W;x++){
      int i=(y*W+x)*4;
      int dx=int(round(sin(x*.17+y*.27)*.37+between(-.7,.7)));
      int dy=int(round(sin(y*.018-x*.04)*.45+between(-.6,.6)));
      int a=4*(clamp(y+dy,0,H-1)*W+clamp(x+dx,0,W-1));
      int b=4*(clamp(y+dy+1,0,H-1)*W+clamp(x+dx-2,0,W-1));
      double noise=(roll()+roll()+roll()-1.5)*18+band+sin(y*.88+x*.24)*1.6;
      double gap=roll()<.014?between(.15,.6):0;
      for(int t=0;t<3;t++){
        double v=src[a+t];
        if(t==0)v=.69*v+.31*src[b+t];
        pixels[i+t]=uint8_t(clamp(v+noise+(231-v)*gap,0.,255.));
      }
    }
  }
}
void print(const string& name,int id,void (*draw)()){
  seed=7731u+id*181u;
  vector<uint8_t> pixels(W*H*4);
  auto space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  c=CGBitmapContextCreate(pixels.data(),W,H,8,4*W,space,kCGImageAlphaPremultipliedLast);
  CGColorSpaceRelease(space);
  CGContextTranslateCTM(c,0,H);CGContextScaleCTM(c,2,-2);
  CGContextSetLineCap(c,kCGLineCapRound);CGContextSetLineJoin(c,kCGLineJoinRound);
  draw();CGContextFlush(c);impression(pixels);
  auto image=CGBitmapContextCreateImage(c);
  auto path="v3/campaign/prints/"+name+".jpg";
  auto url=CFURLCreateFromFileSystemRepresentation(nullptr,(const UInt8*)path.data(),path.size(),false);
  auto dest=CGImageDestinationCreateWithURL(url,CFSTR("public.jpeg"),1,nullptr);
  double quality=.91;
  auto amount=CFNumberCreate(nullptr,kCFNumberDoubleType,&quality);
  auto settings=CFDictionaryCreateMutable(nullptr,1,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
  CFDictionarySetValue(settings,kCGImageDestinationLossyCompressionQuality,amount);
  CGImageDestinationAddImage(dest,image,settings);
  if(!CGImageDestinationFinalize(dest)){fprintf(stderr,"Write failed %s\n",path.c_str());exit(1);}
  CFRelease(settings);CFRelease(amount);CFRelease(dest);CFRelease(url);CGImageRelease(image);CGContextRelease(c);
  printf("%s\n",path.c_str());
}
int main(){
  print("college",1,cambridge);print("eclipse",2,astronomical);print("january",3,[]{envelope(false);});
  print("catalogue",4,[]{kit(false);});print("steamer",5,steamer);print("port",6,port);
  print("shore",7,landing);print("sundy",8,[]{camp(false,false);});print("clockwork",9,clockwork);
  print("return",10,[]{camp(true,false);});print("glass",11,parcel);print("shelter",12,[]{camp(false,true);});
  print("bench",13,bench);print("interval",14,[]{kit(true);});print("brazil",15,brazil);print("paper",16,press);
  print("hall",17,london);print("november",18,[]{envelope(true);});print("lamp",19,home);
}
