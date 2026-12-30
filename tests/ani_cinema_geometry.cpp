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
    assert(near(enhancementFactor(4,1280,720),1.5));
    assert(near(enhancementFactor(4,1920,1080),1));
    assert(near(enhancementFactor(4,3840,2160),.5));
    assert(near(enhancementFactor(4,0,0),1));
    auto streak=ani::cinema::cinematicSlowStreak(0,.031);
    assert(streak==1);
    assert(ani::cinema::cinematicSlowStreak(streak,0)==1);
    assert(ani::cinema::cinematicSlowStreak(streak,NAN)==1);
    assert(ani::cinema::cinematicSlowStreak(streak,.016)==0);
    for(int i=0;i<8;i++)streak=ani::cinema::cinematicSlowStreak(streak,.04);
    assert(streak==5);
    assert(ani::cinema::cinematicSlowStreak(3,.051,.055)==0);
    assert(ani::cinema::cinematicSlowStreak(3,.060,.055)==4);
    ani::cinema::SceneSignature a,b;a.valid=b.valid=true;a.luma.fill(100);b.luma.fill(100);
    assert(ani::cinema::sceneConfidence(a,b,.2)>.8f);
    assert(ani::cinema::sceneConfidence(a,b,.8)>0.f);
    assert(ani::cinema::sceneConfidence(a,b,1.51)==0.f);
    b.luma.fill(200);assert(ani::cinema::sceneConfidence(a,b,.02)==0.f);
    b.luma.fill(108);assert(ani::cinema::sceneConfidence(a,b,.2)>0.f);
    assert(ani::cinema::sceneConfidence(a,b,.50)==0.f);
    b.valid=false;assert(ani::cinema::sceneConfidence(a,b,0)==0.f);
    assert(near(ani::cinema::neuralInterval(.025),.12));
    assert(near(ani::cinema::neuralInterval(.15),.225));
    assert(near(ani::cinema::neuralInterval(1),.65));
}
