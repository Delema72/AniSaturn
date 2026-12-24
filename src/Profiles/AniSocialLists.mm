#import "AniSocialLists.h"
#import "AppColor.h"
#import "StringCvt.h"
#import "TimeCvt.h"
#import "ProfileViewController.h"
@interface AniSocialLists () {
    AniSocialListKind _kind;
    anixart::ProfileID _profileID;
    anixart::ReleaseID _releaseID;
    NSInteger _page;
    BOOL _finished,_busy;
}
@property(nonatomic,strong) NSMutableArray<NSDictionary*>* rows;
@end
@implementation AniSocialLists
-(instancetype)initWithProfileID:(anixart::ProfileID)ident kind:(AniSocialListKind)kind {
    if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){_profileID=ident;_kind=kind;}
    return self;
}
-(instancetype)initWithReleaseID:(anixart::ReleaseID)ident {
    if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){_releaseID=ident;_kind=AniSocialListReleaseVideos;}
    return self;
}
-(void)viewDidLoad{
    [super viewDidLoad];
    self.title=_kind==AniSocialListLogins?@"История никнейма":_kind==AniSocialListBlocked?@"Блок-лист":@"Видео";
    self.tableView.backgroundColor=[AppColorProvider backgroundColor];
    self.rows=[NSMutableArray array];
    self.refreshControl=[UIRefreshControl new];
    [self.refreshControl addTarget:self action:@selector(reloadRows) forControlEvents:UIControlEventValueChanged];
    [self loadRows];
}
-(void)reloadRows{if(_busy){[self.refreshControl endRefreshing];return;} _page=0;_finished=NO;[self.rows removeAllObjects];[self.tableView reloadData];[self loadRows];}
-(void)loadRows{
    if(_busy||_finished)return;
    _busy=YES;
    NSInteger page=_page;
    __block NSMutableArray<NSDictionary*>* batch=[NSMutableArray array];
    __block BOOL done=NO;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){
        if(self->_kind==AniSocialListLogins){
            auto pages=api->profiles().get_profile_login_history(self->_profileID,(int32_t)page);
            auto items=pages->get();
            for(auto& item:items)if(item)[batch addObject:@{@"title":TO_NSSTRING(item->new_login),@"detail":[NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(item->date) dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle]}];
            done=items.empty()||pages->is_end();
        }else if(self->_kind==AniSocialListBlocked){
            auto pages=api->profiles().block_list((int32_t)page);auto items=pages->get();
            for(auto& item:items)if(item)[batch addObject:@{@"title":TO_NSSTRING(item->username),@"detail":@"Открыть профиль",@"id":@((long long)static_cast<int64_t>(item->id))}];
            done=items.empty()||pages->is_end();
        }else{
            std::vector<anixart::ReleaseVideo::Ptr> items;
            if(self->_kind==AniSocialListVideos){auto pages=api->releases().profile_release_videos(self->_profileID,(int32_t)page);items=pages->get();done=items.empty()||pages->is_end();}
            else{auto pages=api->releases().release_videos(self->_releaseID,(int32_t)page);items=pages->get();done=items.empty()||pages->is_end();}
            for(auto& item:items)if(item){
                NSString* detail=item->hosting?TO_NSSTRING(item->hosting->name):@"";
                [batch addObject:@{@"title":TO_NSSTRING(item->title),@"detail":detail,@"url":TO_NSSTRING(item->url)}];
            }
        }
        return NO;
    } completion:^(BOOL failed){
        self->_busy=NO;[self.refreshControl endRefreshing];
        if(!failed){self->_page++;self->_finished=done;[self.rows addObjectsFromArray:batch];}
        self.tableView.backgroundView=nil;
        if(!self.rows.count){UILabel* label=[UILabel new];label.numberOfLines=0;label.textAlignment=NSTextAlignmentCenter;label.textColor=[AppColorProvider textSecondaryColor];label.text=failed?@"Не удалось загрузить.\nПотяните вниз для повторной попытки.":@"Нет данных";self.tableView.backgroundView=label;}
        [self.tableView reloadData];
    }];
}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)section{return self.rows.count+(!_finished&&!_busy?1:0);}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    UITableViewCell* c=[t dequeueReusableCellWithIdentifier:@"social"];
    if(!c)c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"social"];
    c.backgroundColor=[AppColorProvider foregroundColor2];c.textLabel.textColor=[AppColorProvider textColor];c.detailTextLabel.textColor=[AppColorProvider textSecondaryColor];c.textLabel.numberOfLines=2;
    if(p.row>=self.rows.count){c.textLabel.text=@"Загрузить ещё";c.detailTextLabel.text=nil;c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;return c;}
    NSDictionary* d=self.rows[p.row];c.textLabel.text=d[@"title"];c.detailTextLabel.text=d[@"detail"];c.accessoryType=_kind==AniSocialListLogins?UITableViewCellAccessoryNone:UITableViewCellAccessoryDisclosureIndicator;
    return c;
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{
    [t deselectRowAtIndexPath:p animated:YES];
    if(p.row>=self.rows.count){[self loadRows];return;}
    NSDictionary* d=self.rows[p.row];
    if(_kind==AniSocialListBlocked){[self.navigationController pushViewController:[[ProfileViewController alloc] initWithProfileID:anixart::ProfileID([d[@"id"] longLongValue])] animated:YES];return;}
    if(_kind==AniSocialListLogins)return;
    NSURL* url=[NSURL URLWithString:d[@"url"]];
    if(![url.scheme.lowercaseString isEqualToString:@"https"]||!url.host.length){
        UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Источник недоступен" message:nil preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];return;
    }
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Открыть источник видео?" message:url.host preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Открыть" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];}]];
    [self presentViewController:a animated:YES completion:nil];
}
@end
