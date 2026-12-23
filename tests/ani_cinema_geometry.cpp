#include "AniCinemaGeometry.hpp"
#include <cassert>
#include <cmath>
using ani::cinema::aspectPlacement;
using ani::cinema::enhancementFactor;
static bool near(double a,double b){return std::fabs(a-b)<.00001;}
int main() {
    // Landscape source portrait iPhone viewport.
    auto fit=aspectPlacement(1920,1080,1179,2556,false);
    assert(near(fit.scale,1179./1920.));
    assert(near(fit.x,0));assert(fit.y>0);
    auto fill=aspectPlacement(1920,1080,1179,2556,true);
    assert(near(fill.scale,2556./1080.));assert(fill.x<0);assert(near(fill.y,0));
    // Landscape iPhone 14 Pro Max: fill covers the whole wide display,
    // preserving aspect ratio and cropping the top and bottom equally.
    auto wideFill=aspectPlacement(1920,1080,2796,1290,true);
    assert(near(wideFill.scale,2796./1920.));
    assert(near(wideFill.x,0)&&wideFill.y<0);
    auto wideFit=aspectPlacement(1920,1080,2796,1290,false);
    assert(wideFit.x>0&&near(wideFit.y,0));
    // Letterbox is zero for same ratio (4:3 or 16:9).
    auto exact=aspectPlacement(640,480,1280,960,false);
    assert(near(exact.scale,2));assert(near(exact.x,0)&&near(exact.y,0));
    auto portrait=aspectPlacement(720,1280,1920,1080,false);
    assert(portrait.x>0&&near(portrait.y,0));
    assert(aspectPlacement(0,480,1280,960,false).scale==0);
    assert(aspectPlacement(NAN,480,1280,960,false).scale==0);
    // Actual processing preset scales and budget.
    assert(near(enhancementFactor(1,1280,720),1.25));
    assert(near(enhancementFactor(2,1280,720),1.6));
    assert(near(enhancementFactor(3,1280,720),2));
    assert(near(enhancementFactor(3,1920,1080),2560./1920.));
    assert(near(enhancementFactor(3,3840,2160),1));
    assert(near(enhancementFactor(0,1280,720),1));
}
