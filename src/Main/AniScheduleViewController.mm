#import "AniScheduleViewController.h"
#import "LibanixartApi.h"
#import "ReleaseViewController.h"
#import "ReleaseTableViewCell.h"
#import "AppColor.h"
#import "AniDesign.h"
#import "StringCvt.h"
#include <array>
#include <set>

@class AniScheduleDayViewController;
@interface AniScheduleViewController (){
    std::array<std::vector<anixart::Release::Ptr>,8> _days;
    std::set<int64_t> _seen;
    int32_t _page;
    BOOL _loading,_ended,_failed;
    NSInteger _today;
}
@property(nonatomic,strong) NSArray<AniScheduleDayViewController*>* dayPages;
-(void)refresh;
-(void)loadMore;
-(NSInteger)countForDay:(NSInteger)day;
-(anixart::Release::Ptr)releaseForDay:(NSInteger)day row:(NSInteger)row;
-(NSString*)footerTitle;
-(BOOL)canLoadMore;
-(void)openRelease:(anixart::Release::Ptr)release;
@end

@interface AniScheduleDayViewController : UITableViewController
@property(nonatomic,weak) AniScheduleViewController* owner;
@property(nonatomic) NSInteger weekday;
@property(nonatomic,copy) NSString* dayTitle;
@property(nonatomic,strong) UIButton* more;
@property(nonatomic,strong) UILabel* note;
@property(nonatomic,strong) UILabel* emptyLabel;
-(instancetype)initWithOwner:(AniScheduleViewController*)owner weekday:(NSInteger)weekday title:(NSString*)title;
-(void)renderDay;
@end

@implementation AniScheduleDayViewController
-(instancetype)initWithOwner:(AniScheduleViewController*)owner weekday:(NSInteger)weekday title:(NSString*)title{
    self=[super initWithStyle:UITableViewStylePlain];
    if(self){_owner=owner;_weekday=weekday;_dayTitle=[title copy];}return self;
}
-(void)viewDidLoad{
    [super viewDidLoad];
    self.tableView.backgroundColor=[AppColorProvider backgroundColor];
    self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight=175;
    self.tableView.alwaysBounceVertical=YES;
    self.tableView.directionalLockEnabled=YES;
    [self.tableView registerClass:ReleaseTableViewCell.class forCellReuseIdentifier:[ReleaseTableViewCell getIdentifier]];
    self.refreshControl=[UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(refreshDay) forControlEvents:UIControlEventValueChanged];

    UIView* header=[[UIView alloc] initWithFrame:CGRectMake(0,0,self.view.bounds.size.width,84)];
    _note=[[UILabel alloc] initWithFrame:CGRectInset(header.bounds,16,6)];
    _note.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    _note.textColor=[AppColorProvider textColor];_note.numberOfLines=3;
    _note.textAlignment=NSTextAlignmentCenter;_note.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    _note.adjustsFontForContentSizeCategory=YES;
    [header addSubview:_note];self.tableView.tableHeaderView=header;

    UIView* footer=[[UIView alloc] initWithFrame:CGRectMake(0,0,self.view.bounds.size.width,72)];
    _more=[UIButton buttonWithType:UIButtonTypeSystem];_more.frame=CGRectInset(footer.bounds,16,12);
    _more.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    AniStyleCard(_more,22);
    [_more setTitleColor:[AppColorProvider primaryColor] forState:UIControlStateNormal];
    _more.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    [_more addTarget:self action:@selector(loadMore) forControlEvents:UIControlEventTouchUpInside];
    [footer addSubview:_more];self.tableView.tableFooterView=footer;

    _emptyLabel=[UILabel new];_emptyLabel.numberOfLines=0;_emptyLabel.textAlignment=NSTextAlignmentCenter;
    _emptyLabel.textColor=[AppColorProvider textSecondaryColor];
    _emptyLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _emptyLabel.adjustsFontForContentSizeCategory=YES;
    [self renderDay];
}
-(void)refreshDay{[_owner refresh];}
-(void)loadMore{[_owner loadMore];}
-(void)renderDay{
    if(!self.isViewLoaded)return;
    NSInteger count=[_owner countForDay:_weekday];
    _note.text=[NSString stringWithFormat:@"%@ · %ld\nЛистайте влево или вправо для смены дня.\nПеревод может появиться позже.",_dayTitle,(long)count];
    NSString* footer=[_owner footerTitle];
    [_more setTitle:footer forState:UIControlStateNormal];_more.enabled=[_owner canLoadMore];
    if(count==0){
        _emptyLabel.text=[footer isEqualToString:@"Расписание загружено"]?@"На этот день пока нет релизов.":([footer isEqualToString:@"Загрузка…"]?@"Загружаем расписание…":@"Пока ничего не найдено. Загрузите ещё.");
        self.tableView.backgroundView=_emptyLabel;
    }else self.tableView.backgroundView=nil;
    [self.tableView reloadData];
    if(![footer isEqualToString:@"Загрузка…"])[self.refreshControl endRefreshing];
}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)section{return [_owner countForDay:_weekday];}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    ReleaseTableViewCell* cell=[t dequeueReusableCellWithIdentifier:[ReleaseTableViewCell getIdentifier] forIndexPath:p];
    auto release=[_owner releaseForDay:_weekday row:p.row];if(!release)return cell;
    [cell setTitle:TO_NSSTRING(release->title_ru)];[cell setEpCount:release->episodes_released totalEpCount:release->episodes_total];
    [cell setDescription:TO_NSSTRING(release->release_date)];
    [cell setImageUrl:[NSURL URLWithString:TO_NSSTRING(release->image_url)]];
    [cell setRating:release->grade];return cell;
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{
    [t deselectRowAtIndexPath:p animated:YES];auto release=[_owner releaseForDay:_weekday row:p.row];if(release)[_owner openRelease:release];
}
@end

@implementation AniScheduleViewController
-(void)viewDidLoad{
    self.title=@"Расписание";
    _today=[[NSCalendar currentCalendar] component:NSCalendarUnitWeekday fromDate:NSDate.date]-1;
    if(_today<0||_today>6)_today=0;
    NSArray* full=@[@"Воскресенье",@"Понедельник",@"Вторник",@"Среда",@"Четверг",@"Пятница",@"Суббота"];
    NSArray* shortNames=@[@"Вс",@"Пн",@"Вт",@"Ср",@"Чт",@"Пт",@"Сб"];
    NSMutableArray* pages=[NSMutableArray array];NSMutableArray* titles=[NSMutableArray array];
    // Order pages from today through the next six weekdays, keeping unknown at the end.
    for(NSInteger offset=0;offset<8;offset++){
        NSInteger day=offset==7?7:(_today+offset)%7;
        NSString* label=offset==7?@"Без даты":offset==0?@"Сегодня":offset==1?@"Завтра":shortNames[day];
        NSString* heading=offset==7?@"День пока неизвестен":offset==0?[NSString stringWithFormat:@"Сегодня • %@",full[day]]:offset==1?[NSString stringWithFormat:@"Завтра • %@",full[day]]:full[day];
        [titles addObject:label];
        [pages addObject:[[AniScheduleDayViewController alloc] initWithOwner:self weekday:day title:heading]];
    }
    self.dayPages=[pages copy];
    [self setSegmentTitles:titles];[self setPageViewControllers:pages];
    [super viewDidLoad];
    [self refresh];
}
-(void)renderPages{for(AniScheduleDayViewController* page in self.dayPages)[page renderDay];}
-(NSInteger)countForDay:(NSInteger)day{return day>=0&&day<8?(NSInteger)_days[day].size():0;}
-(anixart::Release::Ptr)releaseForDay:(NSInteger)day row:(NSInteger)row{
    if(day<0||day>=8||row<0||(size_t)row>=_days[day].size())return nullptr;
    return _days[day][row];
}
-(NSString*)footerTitle{return _loading?@"Загрузка…":_failed?@"Не удалось загрузить. Повторить":_ended?@"Расписание загружено":@"Загрузить ещё";}
-(BOOL)canLoadMore{return !_loading&&!_ended;}
-(void)openRelease:(anixart::Release::Ptr)release{[self.navigationController pushViewController:[[ReleaseViewController alloc] initWithRelease:release] animated:YES];}
-(void)refresh{
    if(_loading){[self renderPages];return;}
    for(auto& items:_days)items.clear();_seen.clear();_page=0;_ended=NO;_failed=NO;
    [self loadMore];
}
-(void)loadMore{
    if(_loading||_ended)return;_loading=YES;_failed=NO;[self renderPages];
    int32_t start=_page;__block int32_t next=start;__block BOOL ended=NO;__block std::vector<anixart::Release::Ptr> results;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){
        anixart::requests::FilterRequest request;request.status=anixart::Release::Status::Ongoing;
        auto pages=api->search().filter_search(request,true,start);
        for(int i=0;i<4;i++){auto values=i==0?pages->get():pages->next();results.insert(results.end(),values.begin(),values.end());next=pages->get_current_page()+1;if(values.empty()||pages->is_end()){ended=YES;break;}}
        return NO;
    } completion:^(BOOL failed){
        self->_loading=NO;self->_failed=failed;
        if(!failed){
            for(auto& r:results){
                if(!r||!self->_seen.insert(static_cast<int64_t>(r->id)).second)continue;
                unsigned day=r->broadcast.ok()?r->broadcast.c_encoding():7;
                self->_days[day<7?day:7].push_back(r);
            }
            self->_page=next;self->_ended=ended;
        }
        [self renderPages];
    }];
}
@end
