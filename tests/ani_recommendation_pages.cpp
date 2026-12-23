#include "AniRecommendationPages.hpp"
#include <cassert>
#include <stdexcept>
using ani::recommendation::Pages;
using ani::recommendation::Source;
struct Page {
    using ValueType=int;
    virtual ~Page()=default;
    virtual std::vector<int> get()=0;
    virtual std::vector<int> next()=0;
    virtual std::vector<int> prev()=0;
    virtual std::vector<int> go(int32_t)=0;
    virtual int32_t get_current_page()const=0;
    virtual int64_t get_total_count()const=0;
    virtual bool is_end()const=0;
protected:virtual std::vector<int> parse_request()=0;
};
struct Fake final:Page{
    int* calls;
    int32_t index=0;
    std::vector<std::vector<int>> items;
    bool fail=false;
    Fake(int* count,std::vector<std::vector<int>> values,bool throws=false):calls(count),items(std::move(values)),fail(throws){}
    std::vector<int> get() override{++*calls;if(fail)throw std::runtime_error("unavailable");return index<(int)items.size()?items[index]:std::vector<int>{};}
    std::vector<int> next()override{++index;return get();}
    std::vector<int> prev()override{if(index)index--;return get();}
    std::vector<int> go(int32_t n)override{index=n;return get();}
    int32_t get_current_page()const override{return index;}
    int64_t get_total_count()const override{return items.size();}
    bool is_end()const override{return index+1>=(int)items.size();}
protected:std::vector<int> parse_request()override{return get();}
};
int main(){
    using P=Pages<Page>;
    int primary=0,fallback=0;Source source=Source::Loading;bool has=false;
    auto report=[&](Source s,bool items){source=s;has=items;};
    {
        P pages(std::make_unique<Fake>(&primary,std::vector<std::vector<int>>{{11},{12}}),
            std::make_unique<Fake>(&fallback,std::vector<std::vector<int>>{{21}}),Source::Popular,report);
        assert(pages.is_end());assert(pages.get()==std::vector{11});assert(source==Source::Personal&&has&&fallback==0);
        assert(pages.next()==std::vector{12});assert(pages.is_end());assert(pages.get_current_page()==1);
        assert(pages.go(0)==std::vector{11});assert(!pages.is_end());
    }
    {
        primary=fallback=0;
        P pages(std::make_unique<Fake>(&primary,std::vector<std::vector<int>>{}),
            std::make_unique<Fake>(&fallback,std::vector<std::vector<int>>{{21,22},{23}}),Source::Popular,report);
        assert(pages.get()==std::vector({21,22}));assert(source==Source::Popular&&has&&primary==1&&fallback==1);
        assert(pages.next()==std::vector{23});assert(pages.go(0)==std::vector({21,22}));assert(primary==2);
    }
    {
        primary=fallback=0;
        P pages(std::make_unique<Fake>(&primary,std::vector<std::vector<int>>{},true),
            std::make_unique<Fake>(&fallback,std::vector<std::vector<int>>{{31}}),Source::Popular,report);
        assert(pages.get()==std::vector{31});assert(source==Source::Popular&&has);
    }
    {
        primary=fallback=0;
        P pages(nullptr,std::make_unique<Fake>(&fallback,std::vector<std::vector<int>>{}),Source::Filtered,report);
        assert(pages.get().empty());assert(source==Source::Filtered&&!has&&primary==0&&fallback==1);assert(pages.is_end());
    }
    {
        P pages(nullptr,std::make_unique<Fake>(&fallback,std::vector<std::vector<int>>{},true),Source::Filtered,report);
        assert(pages.get().empty());assert(source==Source::Unavailable&&!has&&pages.is_end());
    }
}
