#pragma once
#include <atomic>
#include <cstdint>
#include <functional>
#include <memory>
#include <mutex>
#include <vector>

namespace ani::recommendation {
enum class Source { Loading, Personal, Filtered, Popular, Unavailable };

// Keep the catalogue's real pagination. Authenticate and query the preferred
// source first; on an empty/error response use the provided catalogue fallback.
// Explicit interests mean no personalized/unfiltered substitute is allowed.
template <typename Page>
class Pages final : public Page {
    using Items=std::vector<typename Page::ValueType>;
    using Ptr=std::unique_ptr<Page>;
    Ptr primary_,catalogue_;
    Page* selected_=nullptr;
    Source catalogueSource_,source_=Source::Loading;
    std::function<void(Source,bool)> report_;
    mutable std::mutex requestMutex_;
    std::atomic<int32_t> current_{0};
    std::atomic<int64_t> total_{0};
    std::atomic<bool> ended_{true};

    void update(Page& p) {
        current_.store(p.get_current_page());
        total_.store(p.get_total_count());
        ended_.store(p.is_end());
    }
    void report(Source source,bool hasItems) {
        source_=source;
        if(report_)report_(source,hasItems);
    }
    Items start(bool reset) {
        selected_=nullptr;
        if(primary_) {
            try {
                auto items=reset&&primary_->get_current_page()!=0?primary_->go(0):primary_->get();
                if(!items.empty()) {
                    selected_=primary_.get();update(*selected_);report(Source::Personal,true);
                    return items;
                }
            } catch(...) {} // real catalogue fallback handles first-page failure
        }
        try {
            auto items=reset&&catalogue_->get_current_page()!=0?catalogue_->go(0):catalogue_->get();
            selected_=catalogue_.get();update(*selected_);
            if(items.empty())ended_.store(true);
            report(catalogueSource_,!items.empty());
            return items;
        } catch(...) {
            current_.store(0);total_.store(0);ended_.store(true);
            report(Source::Unavailable,false);
            return {};
        }
    }
    template<class Work> Items continueWith(Work work) {
        if(!selected_)return {};
        try {
            auto items=work(*selected_);update(*selected_);
            if(items.empty())ended_.store(true);
            return items;
        } catch(...) {
            // Do not change the already displayed results or their provenance.
            ended_.store(true);
            return {};
        }
    }
public:
    Pages(Ptr primary,Ptr catalogue,Source catalogueSource,std::function<void(Source,bool)> report)
        :primary_(std::move(primary)),catalogue_(std::move(catalogue)),catalogueSource_(catalogueSource),report_(std::move(report)){}
    Items get() override {
        std::lock_guard lock(requestMutex_);
        if(!selected_)return start(false);
        return continueWith([](Page& page){return page.get();});
    }
    Items next() override {
        std::lock_guard lock(requestMutex_);
        if(ended_.load())return {};
        return continueWith([](Page& page){return page.next();});
    }
    Items prev() override {
        std::lock_guard lock(requestMutex_);
        return continueWith([](Page& page){return page.prev();});
    }
    Items go(int32_t page) override {
        std::lock_guard lock(requestMutex_);
        if(page==0)return start(true);
        if(page<0)return {};
        return continueWith([page](Page& value){return value.go(page);});
    }
    int32_t get_current_page()const override{return current_.load();}
    int64_t get_total_count()const override{return total_.load();}
    bool is_end()const override{return ended_.load();}
protected:
    Items parse_request() override{return get();}
};
}
