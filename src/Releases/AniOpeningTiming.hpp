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

#include <algorithm>
#include <bit>
#include <cstdint>
#include <vector>

namespace ani_opening {
    // Two spatial gradients and average luminance: a tiny descriptor, never raw video.
    struct Frame {
        uint64_t horizontal=0, vertical=0;
        uint8_t luminance=0;
    };
    struct Sample { double time=0; Frame frame{}; };
    struct Template {
        long episode=-1;
        double length=0;
        std::vector<Sample> samples; // times relative to known opening start
    };
    inline bool similar(Frame a, Frame b, int limit=16) {
        return std::abs(int(a.luminance)-int(b.luminance))<=28
            && std::popcount(a.horizontal^b.horizontal)+std::popcount(a.vertical^b.vertical)<=limit;
    }
    inline bool distinct(Frame a, Frame b) {
        return std::popcount(a.horizontal^b.horizontal)+std::popcount(a.vertical^b.vertical)>24;
    }
    // Input is a 9x9 grid of local average luma. Reject nearly uniform/static blank frames.
    inline bool fingerprint(const uint8_t luma[81], Frame& out) {
        uint8_t lo=255,hi=0; unsigned sum=0;
        for(int i=0;i<81;++i){lo=std::min(lo,luma[i]);hi=std::max(hi,luma[i]);sum+=luma[i];}
        if(int(hi)-int(lo)<25)return false;
        out={};
        out.luminance=uint8_t(sum/81);
        for(int y=0;y<8;++y)for(int x=0;x<8;++x){
            unsigned bit=y*8+x;
            if(luma[y*9+x+1]>luma[y*9+x])out.horizontal|=uint64_t(1)<<bit;
            if(luma[(y+1)*9+x]>luma[y*9+x])out.vertical|=uint64_t(1)<<bit;
        }
        // Blank ramps can look deceptively alike; require mixed gradients.
        const int h=std::popcount(out.horizontal),v=std::popcount(out.vertical);
        return (h>=6&&h<=58)||(v>=6&&v<=58);
    }
    inline bool validTemplate(const Template& t) {
        if(!std::isfinite(t.length)||t.length<12||t.length>240||t.samples.size()<18||t.samples.size()>600)return false;
        double prev=-1;unsigned diversity=0; Frame last{};
        for(const auto& s:t.samples){
            if(!std::isfinite(s.time)||s.time<0||s.time>t.length||s.time<=prev)return false;
            if(prev<0||distinct(s.frame,last)){++diversity;last=s.frame;}
            prev=s.time;
        }
        // Require samples near both ends, regular coverage and diverse frames: a skipped or
        // partially observed intro cannot teach a reference or produce a guessed end.
        return t.samples.front().time<=3.0&&t.samples.back().time>=t.length-3.0
            && t.samples.size()>=size_t(t.length*.8)&&diversity>=10
            && std::adjacent_find(t.samples.begin(),t.samples.end(),[](auto& a,auto& b){return b.time-a.time>3.0;})==t.samples.end();
    }
    inline Template learn(long ep, Interval known, double duration, const std::vector<Sample>& observed) {
        Template result;result.episode=ep;
        if(!valid(known,duration)||known.end-known.start<12||known.end-known.start>240)return {};
        result.length=known.end-known.start;
        for(const auto& s:observed)if(s.time>=known.start&&s.time<known.end){
            if(result.samples.empty()||s.time-known.start>result.samples.back().time+.25)
                result.samples.push_back({s.time-known.start,s.frame});
        }
        return validTemplate(result)?result:Template{};
    }
    // Examine only recent, consecutive decoded samples (no seeks or arbitrary jumps).
    // Many time-consistent, varied matches predict an opening when its shift is unique.
    inline Interval match(const std::vector<Sample>& recent, const Template& t, double duration) {
        if(!validTemplate(t)||recent.size()<10||!std::isfinite(duration))return {};
        const auto& newest=recent.back();
        if(newest.time-recent.front().time<6)return {};
        struct Candidate {double shift=0; int matches=0; int variety=0; double span=0;};
        std::vector<Candidate> candidates;
        auto evaluate=[&](double shift)->Candidate{
            Candidate c;c.shift=shift; double first=-1,last=-1;Frame previous{};
            double lastRef=-1;
            for(const auto& obs:recent){
                double wanted=obs.time-shift;
                if(wanted<0||wanted>t.length)continue;
                auto it=std::lower_bound(t.samples.begin(),t.samples.end(),wanted-.48,[](const Sample& a,double b){return a.time<b;});
                const Sample* best=nullptr;double bestTime=10;
                for(;it!=t.samples.end()&&it->time<=wanted+.48;++it){
                    double dist=std::abs(it->time-wanted);
                    if(it->time>lastRef&&dist<bestTime&&similar(obs.frame,it->frame)){best=&*it;bestTime=dist;}
                }
                if(!best)continue;
                if(first<0)first=obs.time;
                last=obs.time;lastRef=best->time;
                if(c.matches==0||distinct(best->frame,previous)){++c.variety;previous=best->frame;}
                ++c.matches;
            }
            c.span=last-first;return c;
        };
        // Temporal offset from each matching reference frame. Offset may shift each episode.
        for(const auto& ref:t.samples){
            if(!similar(newest.frame,ref.frame,13))continue;
            double shift=newest.time-ref.time;
            if(shift<0||shift>600||shift+t.length>duration-1||newest.time>=shift+t.length-2.0)continue;
            if(std::any_of(candidates.begin(),candidates.end(),[&](auto& c){return std::abs(c.shift-shift)<.25;}))continue;
            Candidate c=evaluate(shift);
            if(c.matches>=10&&c.variety>=7&&c.span>=6.0&&c.matches>=int(recent.size()*.75))candidates.push_back(c);
        }
        if(candidates.empty())return {};
        auto best=std::max_element(candidates.begin(),candidates.end(),[](auto& a,auto& b){return a.matches<b.matches;});
        // Static/repeated shots or different offsets are ambiguous. Refuse rather than guess.
        for(const auto& c:candidates)if(std::abs(c.shift-best->shift)>.9&&c.matches>=best->matches-1)return {};
        Interval result{best->shift,best->shift+t.length};
        return contains(result,newest.time,duration)?result:Interval{};
    }
}
