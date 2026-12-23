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
struct MenuWidths { double selected, idle; bool showCaption; };
inline MenuWidths widths(double inner,bool compact) {
    inner=std::max(0.0,inner);
    const bool expanded=!compact&&inner>=190.0;
    const double active=expanded?std::min(139.0,std::max(inner/4.0,inner-3*43.0)):inner/4.0;
    return {active,(inner-active)/3.0,expanded};
}
}
