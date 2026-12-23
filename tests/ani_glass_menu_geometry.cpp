#include "AniGlassMenuGeometry.hpp"
#include <cassert>
#include <cmath>
int main() {
    for(double width:{320.,375.,390.,393.,414.,430.,440.,650.}) {
        const double inner=std::min(426.,width-20.)-66.-8.;
        const auto w=ani_glass::widths(inner,false);
        assert(w.showCaption);
        assert(w.selected>=w.idle);
        assert(std::fabs(w.selected+3*w.idle-inner)<.001);
        assert(w.idle>=42.99);
        if(width>=375)assert(w.selected>=100);
    }
    auto compact=ani_glass::widths(300,true);
    assert(!compact.showCaption&&compact.selected==compact.idle);
}
