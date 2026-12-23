#pragma once
#include <algorithm>
namespace ani_glass {
// Only extra clearance is reserved; the scroll view continues behind the
// overlay. Handles existing native safe-area reservation (legacy iOS).
inline double additionalBottomInset(double windowInset,double currentSafeInset,double previousExtra,double overlayHeight=56.0,double gap=14.0,double breathingRoom=8.0) {
    const double base=std::max(0.0,currentSafeInset-previousExtra);
    return std::max(0.0,windowInset+overlayHeight+gap+breathingRoom-base);
}
inline double categoryCenterOffset(double mid,double viewport,double content) {
    return std::max(0.0,std::min(mid-viewport/2.0,std::max(0.0,content-viewport)));
}
// Signed horizontal progress between the current page and a neighbor.
inline double pageSwipeProgress(double offset,double originOffset,double pageWidth,long selected,long count) {
    if(pageWidth<=0||count<=0||selected<0||selected>=count)return 0;
    const double progress=std::clamp((offset-originOffset)/pageWidth,-1.0,1.0);
    if((progress<0&&selected==0)||(progress>0&&selected==count-1))return 0;
    return progress;
}
inline double interpolate(double from,double to,double fraction) {
    return from+(to-from)*std::clamp(fraction,0.0,1.0);
}
struct CategoryFrame {double x,width;};
struct CategoryBlend {CategoryFrame capsule; double railOffset;};
inline CategoryBlend blendCategories(CategoryFrame from,CategoryFrame to,double progress,double originRailOffset,double viewport,double content) {
    const double fraction=std::clamp(progress,0.0,1.0);
    const double destinationRail=categoryCenterOffset(to.x+to.width/2.0,viewport,content);
    return {{interpolate(from.x,to.x,fraction),interpolate(from.width,to.width,fraction)},
            std::clamp(interpolate(originRailOffset,destinationRail,fraction),0.0,std::max(0.0,content-viewport))};
}
// UIKit recenters its internal scroll view just before delivering the page
// delegate completion. Suppress that reset (not a user's reversal) to avoid a
// one-frame visual jump back to the source during a successful page turn.
inline double settledSwipeProgress(double previous,double candidate,bool fingerDown) {
    if(!fingerDown&&(previous>=.8||previous<=-.8)&&candidate>-.12&&candidate<.12)return previous;
    return candidate;
}
struct MenuWidths { double selected, idle; bool showCaption; };
inline MenuWidths widths(double inner,bool compact) {
    inner=std::max(0.0,inner);
    const bool expanded=!compact&&inner>=190.0;
    const double active=expanded?std::min(139.0,std::max(inner/4.0,inner-3*43.0)):inner/4.0;
    return {active,(inner-active)/3.0,expanded};
}
}
