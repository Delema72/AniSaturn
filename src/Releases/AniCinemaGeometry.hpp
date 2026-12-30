#pragma once
#include <algorithm>
#include <cmath>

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
inline unsigned cinematicSlowStreak(unsigned prior,double gpuSeconds,double budget=.030) {
    // Unavailable/zero GPU timestamps are not measurements. Leave the streak unchanged.
    if(!std::isfinite(gpuSeconds)||gpuSeconds<=0.)return prior;
    return gpuSeconds>budget ? std::min(prior+1,5u) : 0u;
}
}
