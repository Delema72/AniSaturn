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

    // Repeated pictures in a later episode can be shifted by arbitrary timings.
    auto synthetic=[](uint64_t n){n+=0x9e3779b97f4a7c15ull;n=(n^(n>>30))*0xbf58476d1ce4e5b9ull;n=(n^(n>>27))*0x94d049bb133111ebull;return n^(n>>31);};
    std::vector<Sample> intro;
    for(int i=0;i<120;++i)intro.push_back({40+i*.5,{synthetic(i),synthetic(i+1000),110}});
    auto ref=learn(1,{40,100},1400,intro);
    assert(validTemplate(ref));
    auto partial=intro;partial.erase(partial.begin()+10,partial.end());
    assert(!validTemplate(learn(1,{40,100},1400,partial)));
    std::vector<Sample> recent;
    for(int i=13;i<30;++i)recent.push_back({87+i*.5,intro[i].frame});
    auto matched=match(recent,ref,1400);
    assert(valid(matched,1400)&&std::abs(matched.start-87)<.1&&std::abs(matched.end-147)<.1);
    // Same sequence with slight sampling jitter and one noisy frame.
    for(auto& x:recent)x.time+=.12;
    recent[2].frame.horizontal^=0xcccc;
    matched=match(recent,ref,1400);
    assert(valid(matched,1400)&&std::abs(matched.end-147.12)<.5);
    for(auto& x:recent)x.frame={123,456,110};
    assert(!valid(match(recent,ref,1400),1400));
    uint8_t blank[81]={};Frame f{};
    assert(!fingerprint(blank,f));
}
