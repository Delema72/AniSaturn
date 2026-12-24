#import "AniUpdatesViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "TimeCvt.h"
#import "StringCvt.h"
#import "LoadableView.h"
#import "ReleaseViewController.h"
#import "ProfileFriendsViewController.h"
#import "AppDataController.h"
#include <algorithm>
#include <set>
@interface AniUpdatesViewController () <UISearchBarDelegate>{
    std::vector<anixart::Release::Ptr> _items,_visible;
    NSInteger _page,_filter;
    BOOL _busy,_ended;
    std::set<anixart::Profile::ListStatus> _finishedStatuses;
}
@property(nonatomic,strong) UISearchBar* search;
@property(nonatomic,strong) UISegmentedControl* filters;
@end
@implementation AniUpdatesViewController
-(void)viewDidLoad{
    [super viewDidLoad];self.title=@"Обновления";
    self.tableView.backgroundColor=[AppColorProvider backgroundColor];
    self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=102;
    _filters=[[UISegmentedControl alloc] initWithItems:@[@"Смотрю",@"В планах",@"Все списки"]];
    _filters.selectedSegmentIndex=0;[_filters addTarget:self action:@selector(changeFilter) forControlEvents:UIControlEventValueChanged];
    _search=[UISearchBar new];_search.searchBarStyle=UISearchBarStyleMinimal;_search.placeholder=@"Название или озвучка";_search.delegate=self;
    UILabel* note=[UILabel new];note.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];note.textColor=[AppColorProvider textSecondaryColor];note.numberOfLines=0;note.text=@"Последнее обновление каждого релиза из списка. Это не журнал push-уведомлений.";
    UIStackView* panel=[[UIStackView alloc] initWithArrangedSubviews:@[_filters,_search,note]];panel.axis=UILayoutConstraintAxisVertical;panel.spacing=6;
    UIView* header=[[UIView alloc] initWithFrame:CGRectMake(0,0,self.tableView.bounds.size.width,140)];panel.translatesAutoresizingMaskIntoConstraints=NO;[header addSubview:panel];
    [NSLayoutConstraint activateConstraints:@[[panel.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16],[panel.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16],[panel.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],[panel.bottomAnchor constraintLessThanOrEqualToAnchor:header.bottomAnchor constant:-8]]];self.tableView.tableHeaderView=header;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"person.badge.plus"] style:UIBarButtonItemStylePlain target:self action:@selector(friends)];self.navigationItem.rightBarButtonItem.accessibilityLabel=@"Заявки и друзья";
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];[self refresh];
}
-(void)friends{[self.navigationController pushViewController:[[ProfileFriendsViewController alloc] initWithProfileID:[[AppDataController sharedInstance] getMyProfileID] isMyProfile:YES] animated:YES];}
-(void)changeFilter{if(_busy){_filters.selectedSegmentIndex=_filter;return;}_filter=_filters.selectedSegmentIndex;[self refresh];}
-(void)refresh{if(_busy){[self.refreshControl endRefreshing];return;}_page=0;_ended=NO;_items.clear();_finishedStatuses.clear();[self filterRows];[self loadPage];}
-(void)loadPage{
    if(_busy||_ended)return;_busy=YES;_filters.enabled=NO;
    NSInteger page=_page,filter=_filter;
    __block std::vector<anixart::Release::Ptr> incoming;
    __block BOOL done=YES;
    auto finished=_finishedStatuses;
    __block std::set<anixart::Profile::ListStatus> newlyFinished;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){
        std::vector<anixart::Profile::ListStatus> statuses;
        if(filter==0)statuses={anixart::Profile::ListStatus::Watching};
        else if(filter==1)statuses={anixart::Profile::ListStatus::Plan};
        else statuses={anixart::Profile::ListStatus::Watching,anixart::Profile::ListStatus::Plan,anixart::Profile::ListStatus::Watched,anixart::Profile::ListStatus::HoldOn,anixart::Profile::ListStatus::Dropped};
        for(auto status:statuses){
            if(finished.count(status))continue;
            auto pages=api->releases().my_profile_list(status,anixart::Profile::ListSort::ReleaseDescending,(int32_t)page);
            auto result=pages->get();if(!result.empty()&&!pages->is_end())done=NO;else newlyFinished.insert(status);
            for(auto& r:result)if(r&&r->episode_last_update)incoming.push_back(r);
        }return NO;
    } completion:^(BOOL failed){
        self->_busy=NO;self->_filters.enabled=YES;[self.refreshControl endRefreshing];
        if(!failed){self->_page++;self->_ended=done;self->_finishedStatuses.insert(newlyFinished.begin(),newlyFinished.end());std::set<anixart::ReleaseID> seen;for(auto& x:self->_items)seen.insert(x->id);for(auto& x:incoming)if(seen.insert(x->id).second)self->_items.push_back(x);std::sort(self->_items.begin(),self->_items.end(),[](auto& a,auto& b){return a->episode_last_update->last_episode_update_date>b->episode_last_update->last_episode_update_date;});[self filterRows];}
        UIButton* footer=[UIButton buttonWithType:UIButtonTypeSystem];footer.frame=CGRectMake(0,0,self.tableView.bounds.size.width,52);[footer setTitle:failed?@"Повторить загрузку":self->_ended?@"Все доступные обновления":@"Загрузить ещё" forState:UIControlStateNormal];footer.enabled=failed||!self->_ended;[footer addTarget:self action:@selector(loadPage) forControlEvents:UIControlEventTouchUpInside];self.tableView.tableFooterView=footer;
    }];
}
-(void)filterRows{
    _visible.clear();NSString* query=_search.text;
    for(auto& r:_items){auto u=r->episode_last_update;NSString* hay=[NSString stringWithFormat:@"%@ %@ %@",TO_NSSTRING(r->title_ru),TO_NSSTRING(u->last_episode_type_update_name),TO_NSSTRING(u->last_episode_source_update_name)];if(!query.length||[hay localizedCaseInsensitiveContainsString:query])_visible.push_back(r);}
    [self.tableView reloadData];
}
-(void)searchBar:(UISearchBar*)bar textDidChange:(NSString*)t{[self filterRows];}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)section{return _visible.size();}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    UITableViewCell* cell=[t dequeueReusableCellWithIdentifier:@"update"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"update"];
    auto r=_visible[p.row];auto u=r->episode_last_update;
    cell.backgroundColor=[AppColorProvider foregroundColor2];cell.textLabel.textColor=[AppColorProvider textColor];cell.detailTextLabel.textColor=[AppColorProvider textSecondaryColor];cell.textLabel.numberOfLines=0;cell.detailTextLabel.numberOfLines=0;
    cell.textLabel.text=TO_NSSTRING(r->title_ru);
    cell.detailTextLabel.text=[NSString stringWithFormat:@"%@ · %@\n%@\n%@",TO_NSSTRING(u->last_episode_update_name),TO_NSSTRING(u->last_episode_type_update_name),TO_NSSTRING(u->last_episode_source_update_name),[NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(u->last_episode_update_date) dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle]];
    cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;return cell;
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{
    [t deselectRowAtIndexPath:p animated:YES];[self.navigationController pushViewController:[[ReleaseViewController alloc] initWithRelease:_visible[p.row]] animated:YES];
}
@end
