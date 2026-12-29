// Draw a coronal radiance field in the plane of the eyepiece. Each of the
// helmet streamers has two legs which converge with height. They are drawn
// in solar radii, separately from the moving limb, weather and contact beads.
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
#include <cmath>
#include <cstdint>
#include <vector>
#include <algorithm>
using namespace std;

namespace {
constexpr int sizePx = 1600;
constexpr double radius = 200;
constexpr double turn = 6.283185307179586;
double sq(double n) { return n*n; }
double bell(double n) { return exp(-sq(n)); }
double sat(double n) { return clamp(n,0.,1.); }
double delta(double x) { return x - turn * round(x/turn); }
struct Loop { double axis, width, height, bend, power; };
constexpr Loop fields[] = {
  {-2.87,.31,1.07,-.21,.72}, {-2.48,.10,.64,-.03,.41}, {-1.92,.19,.78,.18,.5},
  {-1.20,.11,.93,-.12,.66}, {-.70,.32,1.62,.22,1.05}, {-.28,.106,1.2,-.11,.45},
  { .10,.18,.74,.16,.34}, {.69,.13,.82,-.09,.52}, {1.12,.26,.94,.11,.55},
  {1.77,.16,.9,.14,.38}, {2.42,.35,1.82,.08,1.11}, {2.88,.21,1.02,-.16,.43}
};
// Coherent fine structure along each ray, with a second, braided set of filaments.
double threads(double a, double height){
  double f=a+.006*sin(35*a+height*4)+.0023*sin(16*a-height*7);
  return .62+.14*sin(198*f+.4*sin(274*a))+.14*cos(387*f)+.1*sin(522*f+height*2);
}
void pixel(uint8_t *p, double x, double y) {
  double h=hypot(x,y)-1, a=atan2(y,x);
  if (h>=2.99) return;
  double grain = (sin(93*x+82*y)*sin(731*y-723*x)+cos(645*y+917*x))*.5;
  double lum=0, warm=0;
  if(h>=0) {
    double f=threads(a+.043*sin(2*a)*h,h);
    lum = .95*exp(-h*4.8)*(.64+.50*f) + .30*exp(-h*2.4)*f;
    for (auto loop:fields) {
      double t=h/loop.height;
      double beta=delta(a-loop.axis-loop.bend*(1-exp(-2.3*t)));
      double spread=loop.width*(.8*exp(-4*t)+.16+.20*t);
      if(abs(beta)>spread*3.8) continue;
      double ray=abs(beta)/spread;
      double line=threads(beta*(1+1.4*t),h);
      double wisps=.10*bell(ray*.41)+.46*bell(ray*.85)+.26*bell((ray-.98)*6);
      double crown=.38*bell((ray-.65)*4)*bell((t-.19)*7);
      lum+=loop.power*exp(-t*1.57)*(wisps*(.36+line)+crown);
    }
    // The raspberry-coloured prominences live on one side of the limb.
    for(auto arch:{Loop{-.94,.121,.095,.01,1},Loop{2.89,.048,.055,.014,.87},Loop{.34,.061,.037,0,.80}}) {
      double u=delta(a-arch.axis-arch.bend*h*10)/arch.width;
      if(abs(u)>1.5) continue;
      double v=h/arch.height;
      double b=sqrt(sq(u)+sq(v));
      warm+=arch.power*(.70*bell((b-.80)*9)+.35*bell(b*1.2)+.53*bell(v*5)*bell(u))*(.83+.23*sin(25*u+v));
    }
    lum+=.63*exp(-h*36);
    lum=lum*sat((2.99-h)/.92)+.026*grain*exp(-h*1.2);
  }
  double rim=.83*bell(h*135);
  double alpha=h<0 ? 1 : sat(.17*exp(-h*1.2)+lum*1.67+warm+rim);
  double soft = h<0 ? .032*pow(h+1,6) : 0;
  double k=h<0 ? 0 : lum+rim;
  double red=.013+soft+1-exp(-.95*pow(max(k,0.),1.62))+.78*warm+rim;
  double green=.030+soft+1-exp(-1.03*pow(max(k,0.),1.29))-.40*warm+rim;
  double blue=.062+soft+1-exp(-1.26*k)-.17*warm+rim;
  p[0]=lround(sat(red)*alpha*255);p[1]=lround(sat(green)*alpha*255);
  p[2]=lround(sat(blue)*alpha*255);p[3]=lround(alpha*255);
}
}
int main(){
  vector<uint8_t> pixels(sizePx*sizePx*4);
  for(int y=0;y<sizePx;y++) for(int x=0;x<sizePx;x++)
    pixel(&pixels[4*(y*sizePx+x)],(x+.5-sizePx*.5)/radius,(y+.5-sizePx*.5)/radius);
  auto space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
  auto context=CGBitmapContextCreate(pixels.data(),sizePx,sizePx,8,sizePx*4,space,kCGImageAlphaPremultipliedLast);
  auto image=CGBitmapContextCreateImage(context);
  const char file[]="v3/campaign/corona.png";
  auto url=CFURLCreateFromFileSystemRepresentation(nullptr,(const UInt8*)file,sizeof(file)-1,false);
  auto dst=CGImageDestinationCreateWithURL(url,CFSTR("public.png"),1,nullptr);
  CGImageDestinationAddImage(dst,image,nullptr);
  bool ok=CGImageDestinationFinalize(dst);
  CFRelease(dst);CFRelease(url);CGImageRelease(image);CGContextRelease(context);CGColorSpaceRelease(space);
  return ok ? 0 : 1;
}
