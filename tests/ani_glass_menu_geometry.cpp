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
    using namespace ani_glass;
    // Physical page offsets to signed adjacent progress, preserving reversal
    // and cancellation. The first/last page cannot move past an edge.
    assert(pageSwipeProgress(375.,375.,375.,2,7)==0.);
    assert(pageSwipeProgress(468.75,375.,375.,2,7)==.25);
    assert(pageSwipeProgress(187.5,375.,375.,2,7)==-.5);
    assert(pageSwipeProgress(750.,375.,375.,2,7)==1.);
    assert(pageSwipeProgress(0.,375.,375.,2,7)==-1.);
    assert(pageSwipeProgress(100.,375.,375.,0,7)==0.);
    assert(pageSwipeProgress(700.,375.,375.,6,7)==0.);
    assert(pageSwipeProgress(0.,0.,0.,0,0)==0.);
    CategoryFrame left{4.,90.},mid{97.,130.},right{230.,150.};
    auto blend=blendCategories(mid,right,.5,20.,300.,600.);
    assert(blend.capsule.x==163.5&&blend.capsule.width==140.);
    assert(blend.railOffset==87.5);
    auto reverse=blendCategories(mid,left,.5,20.,300.,600.);
    assert(reverse.capsule.x==50.5&&reverse.capsule.width==110.);
    assert(reverse.railOffset==10.);
    auto cancelled=blendCategories(mid,right,0.,20.,300.,600.);
    assert(cancelled.capsule.x==mid.x&&cancelled.capsule.width==mid.width&&cancelled.railOffset==20.);
    auto committed=blendCategories(mid,right,1.,20.,300.,600.);
    assert(committed.capsule.x==right.x&&committed.capsule.width==right.width&&committed.railOffset==155.);
    // The delegate still makes the definitive completion/cancellation decision.
    assert(settledSwipeProgress(.95,0.,false)==.95);
    assert(settledSwipeProgress(-.95,0.,false)==-.95);
    assert(settledSwipeProgress(.95,0.,true)==0.);
    assert(settledSwipeProgress(.45,0.,false)==0.);
    assert(settledSwipeProgress(.95,-.5,true)==-.5);
    auto compact=ani_glass::widths(300,true);
    assert(!compact.showCaption&&compact.selected==compact.idle);
}
