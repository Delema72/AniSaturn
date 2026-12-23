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
    for(double system:{0.,21.,34.}) {
        // Hidden iOS 18+ system bar: only home indicator remains.
        const auto extra=ani_glass::additionalBottomInset(system,system,0.);
        assert(extra==78.);
        // Re-running layout after the system inset settles is idempotent.
        assert(ani_glass::additionalBottomInset(system,system+extra,extra)==extra);
        // Legacy bar may still reserve 49 points. Avoid double reservations.
        const auto legacy=ani_glass::additionalBottomInset(system,system+49.,0.);
        assert(legacy==29.);
        assert(ani_glass::additionalBottomInset(system,system+49.+legacy,legacy)==legacy);
        const double screen=852.,barTop=screen-system-56.-14.;
        const double contentEnd=screen-system-extra;
        assert(contentEnd<=barTop-8.);
    }
    // Central continuation card adds exactly its height plus inter-card gap.
    assert(ani_glass::additionalBottomInset(34.,34.,0.,56.+74.+8.)==160.);
    assert(ani_glass::additionalBottomInset(34.,194.,160.,56.+74.+8.)==160.);
    assert(ani_glass::additionalBottomInset(34.,194.,160.)==78.);
    // The fixed track only scrolls by legal offsets. Middle selections center;
    // outer selections retain adjacent items without exposing empty rails.
    assert(ani_glass::categoryCenterOffset(40.,350.,700.)==0.);
    assert(ani_glass::categoryCenterOffset(350.,350.,700.)==175.);
    assert(ani_glass::categoryCenterOffset(670.,350.,700.)==350.);
    assert(ani_glass::categoryCenterOffset(100.,400.,300.)==0.);
    auto compact=ani_glass::widths(300,true);
    assert(!compact.showCaption&&compact.selected==compact.idle);
}
