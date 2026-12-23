#include "AniOpeningTiming.hpp"
#include <cassert>
#include <limits>
using namespace ani_opening;
int main() {
    Interval early{36,121}, late{80,169};
    // Mid-intro lands at actual end, not +90 seconds.
    assert(contains(early,57,1440)&&early.end==121);
    assert(contains(late,140,1435)&&late.end==169);
    assert(contains(early,36,1440)&&!contains(early,35.9,1440));
    assert(!contains(early,121,1440)&&!contains(early,140,1440));
    assert(!valid({0,0},1440)&&!valid({20,19},1440));
    assert(!valid({10,1500},1440)&&!valid({-2,80},1440));
    assert(!valid({20,std::numeric_limits<double>::quiet_NaN()},1440));
    assert(databaseMatches(early,1440.1,1440));
    assert(!databaseMatches(early,1442,1440));
    assert(!databaseMatches(early,0,1440));
    assert(!databaseMatches({10,400},1440,1440));
    assert(!databaseMatches({5,8},1440,1440));
    assert(!databaseMatches({1350,1440},1440,1440));
}
