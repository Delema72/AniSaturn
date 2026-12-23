#pragma once
#include <cmath>

namespace ani_opening {
    struct Interval { double start = 0, end = 0; };
    inline bool valid(Interval i, double duration) {
        return std::isfinite(duration) && duration > 0 &&
            std::isfinite(i.start) && std::isfinite(i.end) &&
            i.start >= 0 && i.end > i.start && i.end <= duration && i.end-i.start >= 1.0;
    }
    inline bool contains(Interval i, double t, double duration) {
        return valid(i,duration) && std::isfinite(t) && t >= i.start && t < i.end;
    }
    // A public timestamp from another cut may not be usable for the selected video.
    inline bool databaseMatches(Interval i, double referenceDuration, double actualDuration) {
        return valid(i,actualDuration) && std::isfinite(referenceDuration) &&
            referenceDuration > 0 && std::fabs(referenceDuration-actualDuration) <= 1.0 &&
            i.end-i.start >= 10.0 && i.end-i.start <= 240.0 && i.end <= actualDuration-1.0;
    }
}
