#pragma once
#include <algorithm>
#include <cmath>
#include <array>
#include <cstdint>

namespace ani::cinema {
struct Placement {
    double scale=0,x=0,y=0;
};
inline Placement aspectPlacement(double sourceWidth,double sourceHeight,double outputWidth,double outputHeight,bool fill) {
    if(sourceWidth<=0||sourceHeight<=0||outputWidth<=0||outputHeight<=0||
       !std::isfinite(sourceWidth)||!std::isfinite(sourceHeight)||!std::isfinite(outputWidth)||!std::isfinite(outputHeight))
        return {};
    double sx=outputWidth/sourceWidth,sy=outputHeight/sourceHeight;
    double factor=fill?std::max(sx,sy):std::min(sx,sy);
    return {factor,(outputWidth-sourceWidth*factor)*.5,(outputHeight-sourceHeight*factor)*.5};
}
inline double enhancementFactor(int mode,double sourceWidth,double sourceHeight) {
    double dim=std::max(sourceWidth,sourceHeight);
    if(!(dim>0.)||!std::isfinite(dim))return 1.;
    // Cinematic uses a smaller processing budget than the high-resolution preset.
    // Even when the source is 4K, process at most 1920 px along its longer side.
    if(mode==4)return std::min(1.5,1920./dim);
    double desired=mode==1?1.25:mode==2?1.6:mode==3?2.:1.;
    return std::max(1.,std::min(desired,2560./dim));
}
struct SceneSignature {
    std::array<uint8_t,64> luma{};
    bool valid=false;
};
inline float sceneConfidence(const SceneSignature& current,const SceneSignature& previous,double age) {
    if(!current.valid||!previous.valid||!std::isfinite(age)||age<-.02||age>1.5)return 0.f;
    float difference=0.f;
    for(unsigned i=0;i<64;i++)difference+=std::abs(int(current.luma[i])-int(previous.luma[i]))/255.f;
    difference/=64.f;
    // Large discontinuities never reuse depth; modest changes fade illumination.
    if(difference>=.095f)return 0.f;
    float content=std::clamp(1.f-difference/.095f,0.f,1.f);
    // Near-identical static animation frames can safely keep a map longer.
    double grace=difference<.015f?1.50:.48;
    if(age>grace)return 0.f;
    float freshness=float(std::clamp((grace-age)/(grace*.75),0.,1.));
    return content*freshness;
}
inline double neuralInterval(double elapsed) {
    return std::isfinite(elapsed)&&elapsed>0?std::clamp(elapsed*1.5,.12,.65):.18;
}
inline unsigned cinematicSlowStreak(unsigned prior,double gpuSeconds,double budget=.030) {
    // Unavailable/zero GPU timestamps are not measurements. Leave the streak unchanged.
    if(!std::isfinite(gpuSeconds)||gpuSeconds<=0.)return prior;
    return gpuSeconds>budget ? std::min(prior+1,5u) : 0u;
}

struct AdaptiveSR {
    int selected=0, target=0;
    bool thermalPaused=false, budgetHeld=false, downgraded=false;
    double coolSince=-1.;
    void select(int mode) {selected=mode;target=mode;thermalPaused=false;budgetHeld=false;downgraded=false;coolSince=-1.;}
    int update(int thermal, double now) {
        if(selected<6)return 0;
        // NSProcessInfoThermalState values: nominal=0, fair=1, serious=2, critical=3.
        // Never start a CNN at serious/critical, even if the case feels cool.
        if(thermal>=2){thermalPaused=true;coolSince=-1.;return 0;}
        if(thermalPaused){
            if(coolSince<0.)coolSince=now;
            if(now-coolSince<10.)return 0;
            thermalPaused=false;coolSince=-1.;
        }
        return budgetHeld?0:target;
    }
    void fallback(bool animeAvailable) {
        if((target==6||target==8)&&animeAvailable){target=7;downgraded=true;return;}
        budgetHeld=true;downgraded=true;
    }
};
}
