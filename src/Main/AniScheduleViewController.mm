#import "AniScheduleViewController.h"
#import "LibanixartApi.h"
#import "ReleaseViewController.h"
#import "ReleaseTableViewCell.h"
#import "AppColor.h"
#import "StringCvt.h"
#include <array>
#include <set>
@interface AniScheduleViewController (){
    std::array<std::vector<anixart::Release::Ptr>,8> _days;
    std::set<int64_t> _seen;
    int32_t _page;
    BOOL _loading;
    BOOL _ended;
    NSInteger _today;
}
@property(nonatomic,strong) UIButton* more;
@end
@implementation AniScheduleViewController
-(instancetype)init{return [super initWithStyle:UITableViewStyleGrouped];}
-(void)viewDidLoad{
    [super viewDidLoad];self.title=@"Расписание";
    _today=[[NSCalendar currentCalendar] component:NSCalendarUnitWeekday fromDate:NSDate.date]-1;
    self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;self.tableView.rowHeight=175;
    [self.tableView registerClass:ReleaseTableViewCell.class forCellReuseIdentifier:[ReleaseTableViewCell getIdentifier]];
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    UILabel* note=[[UILabel alloc] initWithFrame:CGRectMake(0,0,self.view.bounds.size.width,60)];note.autoresizingMask=UIViewAutoresizingFlexibleWidth;note.text=@"График выхода онгоингов по дням недели.\nПеревод может появиться позже.";note.textAlignment=NSTextAlignmentCenter;note.numberOfLines=2;note.font=[UIFont systemFontOfSize:13];note.textColor=[AppColorProvider textSecondaryColor];self.tableView.tableHeaderView=note;
    _more=[UIButton buttonWithType:UIButtonTypeSystem];_more.frame=CGRectMake(0,0,self.view.bounds.size.width,56);[_more addTarget:self action:@selector(loadMore) forControlEvents:UIControlEventTouchUpInside];self.tableView.tableFooterView=_more;
    [self.refreshControl beginRefreshing];[self refresh];
}
-(void)refresh{if(_loading){[self.refreshControl endRefreshing];return;}for(auto& items:_days)items.clear();_seen.clear();_page=0;_ended=NO;[self.tableView reloadData];[self loadMore];}
-(void)loadMore{
 if(_loading||_ended)return;_loading=YES;[_more setTitle:@"Загрузка…" forState:UIControlStateNormal];_more.enabled=NO;
 int32_t start=_page;__block int32_t next=start;__block BOOL ended=NO;__block std::vector<anixart::Release::Ptr> results;
 [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){
     // Use the catalogue's already supported ongoing filter and its broadcast weekday.
     // Bounded batches avoid requesting the entire catalogue in one burst.
     anixart::requests::FilterRequest request;request.status=anixart::Release::Status::Ongoing;
     auto pages=api->search().filter_search(request,true,start);
     for(int i=0;i<4;i++){auto values=i==0?pages->get():pages->next();results.insert(results.end(),values.begin(),values.end());next=pages->get_current_page()+1;if(values.empty()||pages->is_end()){ended=YES;break;}}
     return NO;
 } completion:^(BOOL failed){
     self->_loading=NO;[self.refreshControl endRefreshing];self.more.enabled=YES;
     if(!failed){
       for(auto& r:results){if(!r||!self->_seen.insert(static_cast<int64_t>(r->id)).second)continue;unsigned day=r->broadcast.ok()?r->broadcast.c_encoding():7;self->_days[day].push_back(r);}
       self->_page=next;self->_ended=ended;
       [self.more setTitle:ended?@"Расписание загружено":@"Загрузить ещё" forState:UIControlStateNormal];self.more.enabled=!ended;[self.tableView reloadData];
     }else [self.more setTitle:@"Не удалось загрузить. Повторить" forState:UIControlStateNormal];
 }];
}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 8;}
-(NSInteger)dayForSection:(NSInteger)section{return section==7?7:(_today+section)%7;}
-(NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)section{
 if(section==7)return @"День пока неизвестен";
 NSArray* names=@[@"Воскресенье",@"Понедельник",@"Вторник",@"Среда",@"Четверг",@"Пятница",@"Суббота"];NSString* name=names[[self dayForSection:section]];
 if(section==0)return [@"Сегодня • " stringByAppendingString:name];
 if(section==1)return [@"Завтра • " stringByAppendingString:name];
 return name;
}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return _days[[self dayForSection:s]].size();}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
 auto release=_days[[self dayForSection:p.section]][p.row];
 ReleaseTableViewCell* cell=[t dequeueReusableCellWithIdentifier:[ReleaseTableViewCell getIdentifier] forIndexPath:p];[cell setTitle:TO_NSSTRING(release->title_ru)];[cell setEpCount:release->episodes_released totalEpCount:release->episodes_total];[cell setDescription:TO_NSSTRING(release->release_date)];[cell setImageUrl:[NSURL URLWithString:TO_NSSTRING(release->image_url)]];[cell setRating:release->grade];return cell;
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];[self.navigationController pushViewController:[[ReleaseViewController alloc] initWithRelease:_days[[self dayForSection:p.section]][p.row]] animated:YES];}
@end
