#pragma once
#include <algorithm>
namespace ani_glass {
struct MenuWidths { double selected, idle; bool showCaption; };
inline MenuWidths widths(double inner,bool compact) {
    inner=std::max(0.0,inner);
    const bool expanded=!compact&&inner>=190.0;
    const double active=expanded?std::min(139.0,std::max(inner/4.0,inner-3*43.0)):inner/4.0;
    return {active,(inner-active)/3.0,expanded};
}
}
