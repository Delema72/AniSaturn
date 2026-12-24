#import "AniAccountParity.h"
#import "AniAccountRequests.h"
#import "AppColor.h"
#import "AppDataController.h"
#import "ReleaseViewController.h"
#import "ProfileFriendsViewController.h"
#import "ProfileViewController.h"
#import "AniUpdatesViewController.h"
static void AniError(UIViewController* owner,NSString* title){
    if(!owner.view.window||owner.presentedViewController)return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:title message:@"Сервис не подтвердил запрос. Повторите позже." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[owner presentViewController:a animated:YES completion:nil];
}
static UITableViewCell* AniCell(UITableView* t,NSString* title,NSString* detail, BOOL action){
    UITableViewCell* cell=[t dequeueReusableCellWithIdentifier:@"parity"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"parity"];
    cell.textLabel.text=title;cell.detailTextLabel.text=detail;cell.textLabel.numberOfLines=0;cell.detailTextLabel.numberOfLines=0;cell.backgroundColor=[AppColorProvider foregroundColor2];cell.textLabel.textColor=[AppColorProvider textColor];cell.detailTextLabel.textColor=[AppColorProvider textSecondaryColor];cell.accessoryType=action?UITableViewCellAccessoryDisclosureIndicator:UITableViewCellAccessoryNone;cell.accessoryView=nil;cell.selectionStyle=action?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;return cell;
}
static NSString* AniDate(id value){if(![value isKindOfClass:NSNumber.class]||[value doubleValue]<=0)return @"";return [NSDateFormatter localizedStringFromDate:[NSDate dateWithTimeIntervalSince1970:([value doubleValue]>100000000000.0?[value doubleValue]/1000.0:[value doubleValue])] dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle];}
static long long AniID(id v){return [v isKindOfClass:NSNumber.class]?[v longLongValue]:0;}
static NSString* AniTitle(NSDictionary* d){NSString* s=AniText(d[@"title_ru"]);return s.length?s:AniText(d[@"title"]);}
static NSArray* AniNoticeFilters(){return @[@[@"Все",@"all"],@[@"Серии",@"episodes"],@[@"Друзья",@"friends"],@[@"Комментарии",@"releaseComments"],@[@"Коллекции",@"collectionComments"],@[@"Связанные",@"related/release"],@[@"Статьи",@"articles"],@[@"Обсуждения статей",@"article/comments"]];}
@interface AniNotificationHistory ()
@property(nonatomic,strong) NSMutableArray<NSDictionary*>* records;
@property(nonatomic,strong) NSMutableSet<NSNumber*>* seen;
@property(nonatomic) NSInteger page,raw,filter;
@property(nonatomic) BOOL busy,ended;
@property(nonatomic,strong) NSString* countCaption;
@end
@implementation AniNotificationHistory
-(void)viewDidLoad{
    [super viewDidLoad];self.title=@"Уведомления";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=100;
    self.records=[NSMutableArray array];self.seen=[NSMutableSet set];
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] style:UIBarButtonItemStylePlain target:self action:@selector(menu:)];[self refresh];
}
-(void)refresh{if(_busy){[self.refreshControl endRefreshing];return;}_page=0;_raw=0;_ended=NO;[self.records removeAllObjects];[self.seen removeAllObjects];[self.tableView reloadData];AniAccountRequest(@"/notification/count",nil,^(NSDictionary* d){self.countCaption=[d[@"count"] isKindOfClass:NSNumber.class]?[NSString stringWithFormat:@"Непрочитанных: %@",d[@"count"]]:@"История аккаунта";[self.tableView reloadData];});[self loadNext];}
-(void)loadNext{
    if(_busy||_ended)return;_busy=YES;NSInteger page=_page;
    NSString* path=[NSString stringWithFormat:@"/notification/%@/%ld",AniNoticeFilters()[_filter][1],(long)page];
    AniAccountRequest(path,nil,^(NSDictionary* d){
        self->_busy=NO;[self.refreshControl endRefreshing];
        if(!d||![d[@"content"] isKindOfClass:NSArray.class]||(d[@"current_page"]&&AniID(d[@"current_page"])!=page)){AniError(self,@"Не удалось загрузить уведомления");[self.tableView reloadData];return;}
        NSArray* rows=d[@"content"];for(id row in rows){NSDictionary* r=AniDict(row);long long ident=AniID(r[@"id"]);if(!ident)ident=AniID(r[@"@id"]);if(ident>0&&![self.seen containsObject:@(ident)]){[self.seen addObject:@(ident)];[self.records addObject:r];}}
        self->_raw+=rows.count;self->_page++;
        self->_ended=!rows.count||([d[@"total_count"] isKindOfClass:NSNumber.class]&&self->_raw>=AniID(d[@"total_count"]))||([d[@"total_page_count"] isKindOfClass:NSNumber.class]&&self->_page>=AniID(d[@"total_page_count"]));
        [self.tableView reloadData];
    });
}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 2;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)section{return section==0?1:self.records.count+(!_ended?1:0);}
-(NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)section{return section==0?self.countCaption:(_ended&&!self.records.count?@"Нет уведомлений":@"События Anixart");}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    if(p.section==0)return AniCell(t,AniNoticeFilters()[_filter][0],@"Фильтр уведомлений",YES);
    if(p.row>=self.records.count)return AniCell(t,_busy?@"Загрузка…":@"Загрузить ещё",nil,!_busy);
    NSDictionary* r=self.records[p.row],*ep=AniDict(r[@"episode"]),*comment=AniDict(r[@"comment"]),*release=AniDict(r[@"release"]);
    if(!release.count)release=AniDict(ep[@"release"]);if(!release.count)release=AniDict(comment[@"release"]);
    NSDictionary* user=AniDict(r[@"by_profile"]);if(!user.count)user=AniDict(r[@"profile"]);if(!user.count)user=AniDict(comment[@"profile"]);
    NSString* type=AniText(r[@"type"]),*title=AniTitle(release),*detail=@"";
    if([type isEqual:@"episode"]){NSDictionary* source=AniDict(ep[@"source"]);detail=[NSString stringWithFormat:@"%@ · %@ · %@",AniText(ep[@"name"]),AniText(AniDict(source[@"type"])[@"name"]),AniText(source[@"name"])];if(!title.length)title=@"Новая серия";}
    else if([type isEqual:@"friend"]){title=AniText(user[@"login"]);if(!title.length)title=@"Событие дружбы";NSString* state=AniText(r[@"status"]);detail=[state isEqual:@"REQUEST"]?@"Заявка в друзья":[state isEqual:@"ACCEPT"]?@"Заявка принята":@"Изменение статуса";}
    else if(comment.count){if(!title.length)title=@"Комментарий";NSString* b=AniText(comment[@"message"]);BOOL spoiler=[comment[@"is_spoiler"] respondsToSelector:@selector(boolValue)]&&[comment[@"is_spoiler"] boolValue];BOOL deleted=[comment[@"is_deleted"] respondsToSelector:@selector(boolValue)]&&[comment[@"is_deleted"] boolValue];detail=deleted?@"Комментарий удалён":spoiler||[b rangeOfString:@"[spoiler" options:NSCaseInsensitiveSearch].location!=NSNotFound?@"Комментарий содержит спойлер":[b stringByReplacingOccurrencesOfString:@"<[^>]+>" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0,b.length)];}
    else if([type isEqual:@"article"]){title=AniTitle(AniDict(r[@"article"]));if(!title.length)title=@"Статья";}
    if(!title.length)title=@"Уведомление Anixart";
    NSString* date=AniDate(r[@"timestamp"]);if(date.length)detail=detail.length?[detail stringByAppendingFormat:@"\n%@",date]:date;
    if(AniBool(r[@"is_new"])&&[r[@"is_new"] boolValue])title=[@"● " stringByAppendingString:title];
    return AniCell(t,title,detail,AniID(release[@"id"])>0||([type isEqual:@"friend"]&&AniID(user[@"id"])>0));
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{
    [t deselectRowAtIndexPath:p animated:YES];if(_busy)return;
    if(p.section==0){UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Фильтр" message:nil preferredStyle:UIAlertControllerStyleActionSheet];[AniNoticeFilters() enumerateObjectsUsingBlock:^(NSArray* row,NSUInteger i,BOOL* stop){[a addAction:[UIAlertAction actionWithTitle:row[0] style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){self.filter=i;[self refresh];}]];}];[a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];a.popoverPresentationController.sourceView=t;a.popoverPresentationController.sourceRect=[t rectForRowAtIndexPath:p];[self presentViewController:a animated:YES completion:nil];return;}
    if(p.row>=self.records.count){[self loadNext];return;}
    NSDictionary* r=self.records[p.row],*release=AniDict(r[@"release"]);if(!release.count)release=AniDict(AniDict(r[@"episode"])[@"release"]);if(!release.count)release=AniDict(AniDict(r[@"comment"])[@"release"]);
    long long rid=AniID(release[@"id"]);if(rid>0){[self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:anixart::ReleaseID(rid)] animated:YES];return;}
    NSDictionary* user=AniDict(r[@"by_profile"]);if(!user.count)user=AniDict(r[@"profile"]);long long uid=AniID(user[@"id"]);if([AniText(r[@"type"]) isEqual:@"friend"]&&uid>0)[self.navigationController pushViewController:[[ProfileViewController alloc] initWithProfileID:anixart::ProfileID(uid)] animated:YES];
}
-(void)menu:(UIBarButtonItem*)sender{
    if(_busy)return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Уведомления" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Настройки уведомлений" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self.navigationController pushViewController:[AniNotificationSettings new] animated:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Заявки и друзья" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self.navigationController pushViewController:[[ProfileFriendsViewController alloc] initWithProfileID:[[AppDataController sharedInstance] getMyProfileID] isMyProfile:YES] animated:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Последние обновления списков" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self.navigationController pushViewController:[AniUpdatesViewController new] animated:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отметить все прочитанными" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){
        UIAlertController* c=[UIAlertController alertControllerWithTitle:@"Отметить все?" message:@"Будут прочитаны все уведомления Anixart, включая другие вкладки." preferredStyle:UIAlertControllerStyleAlert];[c addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];[c addAction:[UIAlertAction actionWithTitle:@"Отметить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* y){
            self.busy=YES;AniAccountRequest(@"/notification/read",nil,^(NSDictionary* d){self.busy=NO;if(!d)AniError(self,@"Не удалось подтвердить прочтение");[self refresh];});
        }]];[self presentViewController:c animated:YES completion:nil];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];a.popoverPresentationController.barButtonItem=sender;[self presentViewController:a animated:YES completion:nil];
}
@end

static NSArray* AniNFlags(){return @[
 @[@"Новые серии",@"is_episode_notifications_enabled",@"episode"],@[@"Первые серии",@"is_first_episode_notification_enabled",@"episode/first"],@[@"Связанные релизы",@"is_related_release_notifications_enabled",@"related/release"],@[@"Ответы на комментарии",@"is_comment_notifications_enabled",@"comment"],@[@"Комментарии к моим коллекциям",@"is_my_collection_comment_notifications_enabled",@"my/collection/comment"],@[@"Статьи",@"is_article_notifications_enabled",@"article"],@[@"Комментарии к моим статьям",@"is_my_article_comment_notifications_enabled",@"my/article/comment"],@[@"Результаты жалоб",@"is_report_process_notifications_enabled",@"report/process"]];}
@interface AniVoicePrefs : UITableViewController
@property(nonatomic,strong) NSMutableSet<NSNumber*>* selected;
@property(nonatomic,strong) NSArray* voices;
@property(nonatomic) BOOL busy;
@end
@implementation AniVoicePrefs
-(void)viewDidLoad{[super viewDidLoad];self.title=@"Озвучки";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Сохранить" style:UIBarButtonItemStyleDone target:self action:@selector(save)];self.navigationItem.rightBarButtonItem.enabled=NO;AniAccountRequest(@"/type/all",nil,^(NSDictionary* d){if(![d[@"types"] isKindOfClass:NSArray.class]){AniError(self,@"Озвучки недоступны");return;}NSMutableArray* list=[NSMutableArray array];NSMutableSet* seen=[NSMutableSet set];for(id r in d[@"types"]){NSDictionary* row=AniDict(r);long long i=AniID(row[@"id"]);if(i>0&&![seen containsObject:@(i)]){[seen addObject:@(i)];[list addObject:row];}}if(![self.selected isSubsetOfSet:seen]){AniError(self,@"Список озвучек неполный");return;}self.voices=list;self.navigationItem.rightBarButtonItem.enabled=YES;[self.tableView reloadData];});}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.voices.count;}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{NSDictionary* row=self.voices[p.row];UITableViewCell* c=AniCell(t,AniText(row[@"name"]),nil,YES);c.accessoryType=[self.selected containsObject:@(AniID(row[@"id"]))]?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;return c;}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];if(_busy)return;NSNumber* i=@(AniID(self.voices[p.row][@"id"]));if([self.selected containsObject:i])[self.selected removeObject:i];else[self.selected addObject:i];[t reloadRowsAtIndexPaths:@[p] withRowAnimation:UITableViewRowAnimationNone];}
-(void)save{if(_busy)return;_busy=YES;self.navigationItem.rightBarButtonItem.enabled=NO;NSArray* ids=[[self.selected allObjects] sortedArrayUsingSelector:@selector(compare:)];AniAccountRequest(@"/profile/preference/notification/type/edit",@{@"profileTypeNotificationPreferences":ids},^(NSDictionary* d){self.busy=NO;self.navigationItem.rightBarButtonItem.enabled=YES;if(!d){AniError(self,@"Не удалось сохранить озвучки");return;}[self.navigationController popViewControllerAnimated:YES];});}
@end
@interface AniNotificationSettings ()
@property(nonatomic,strong) NSDictionary* settings;
@property(nonatomic,strong) NSArray* flags;
@property(nonatomic) BOOL busy;
@end
@implementation AniNotificationSettings
-(void)viewDidLoad{[super viewDidLoad];self.title=@"Уведомления";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(load) forControlEvents:UIControlEventValueChanged];}
-(void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];[self load];}
-(void)load{if(_busy){[self.refreshControl endRefreshing];return;}_busy=YES;AniAccountRequest(@"/profile/preference/notification/my",nil,^(NSDictionary* d){self.busy=NO;[self.refreshControl endRefreshing];self.settings=d;NSMutableArray* flags=[NSMutableArray array];for(NSArray* f in AniNFlags())if(AniBool(d[f[1]]))[flags addObject:f];self.flags=flags;[self.tableView reloadData];if(!d)AniError(self,@"Настройки недоступны");});}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 2;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return s==0?self.flags.count:([self.settings[@"profileTypeNotificationPreferences"] isKindOfClass:NSArray.class]?1:0);}
-(NSString*)tableView:(UITableView*)t titleForFooterInSection:(NSInteger)s{return s==0?@"Серверные настройки аккаунта. Системные push в Anidelux пока не подключены.":nil;}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    if(p.section==1)return AniCell(t,@"Озвучки",nil,YES);
    NSArray* f=self.flags[p.row];UITableViewCell* c=AniCell(t,f[0],nil,NO);UISwitch* toggle=[UISwitch new];toggle.on=[self.settings[f[1]] boolValue];toggle.tag=p.row;toggle.enabled=!_busy;toggle.onTintColor=[AppColorProvider primaryColor];[toggle addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];c.accessoryView=toggle;return c;
}
-(void)toggle:(UISwitch*)sender{if(_busy||sender.tag>=self.flags.count)return;NSArray* f=self.flags[sender.tag];BOOL desired=sender.on;_busy=YES;self.tableView.userInteractionEnabled=NO;
    // Endpoint toggles rather than assigning. Read latest state first.
    AniAccountRequest(@"/profile/preference/notification/my",nil,^(NSDictionary* d){
        void(^verify)(void)=^{self.busy=NO;self.tableView.userInteractionEnabled=YES;[self load];};
        if(!AniBool(d[f[1]])){AniError(self,@"Настройка недоступна");verify();return;}
        if([d[f[1]] boolValue]==desired){verify();return;}
        AniAccountRequest([NSString stringWithFormat:@"/profile/preference/notification/%@/edit",f[2]],nil,^(NSDictionary* changed){if(!changed)AniError(self,@"Не удалось сохранить настройку");verify();});
    });
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];if(p.section!=1||_busy)return;NSMutableSet* ids=[NSMutableSet set];for(id row in AniArray(self.settings[@"profileTypeNotificationPreferences"])){long long i=AniID(AniDict(AniDict(row)[@"type"])[@"id"]);if(i<=0){AniError(self,@"Список озвучек неполный");return;}[ids addObject:@(i)];}AniVoicePrefs* vc=[[AniVoicePrefs alloc] initWithStyle:UITableViewStyleInsetGrouped];vc.selected=ids;[self.navigationController pushViewController:vc animated:YES];}
@end

@interface AniBadgeSettings ()
@property(nonatomic) long long profileID;
@property(nonatomic) BOOL own,busy;
@property(nonatomic,strong) NSArray* pinned;
@property(nonatomic,strong) NSArray* badges;
@property(nonatomic,strong) NSMutableSet<NSNumber*>* owned;
@end
@implementation AniBadgeSettings
-(instancetype)initWithProfileID:(long long)profileID own:(BOOL)own{if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){_profileID=profileID;_own=own;}return self;}
-(void)viewDidLoad{[super viewDidLoad];self.title=@"Значки";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(load) forControlEvents:UIControlEventValueChanged];[self load];}
-(void)load{if(_busy){[self.refreshControl endRefreshing];return;}_busy=YES;AniAccountRequest([NSString stringWithFormat:@"/profile/%lld/badge/list",_profileID],nil,^(NSDictionary* d){
    self.busy=NO;[self.refreshControl endRefreshing];if(!d){AniError(self,@"Значки недоступны");return;}
    NSMutableArray* pinned=[NSMutableArray array],*all=[NSMutableArray array];NSMutableSet* seen=[NSMutableSet set];self.owned=[NSMutableSet set];
    for(id item in AniArray(d[@"showcased"])){NSDictionary* row=AniDict(item);long long i=AniID(row[@"id"]);if(i>0&&pinned.count<3){[pinned addObject:row];[self.owned addObject:@(i)];}}
    NSMutableArray* raw=[NSMutableArray arrayWithArray:AniArray(d[@"recent"])];for(id row in raw){long long i=AniID(AniDict(row)[@"id"]);if(i>0)[self.owned addObject:@(i)];}
    for(id section in AniArray(d[@"sections"]))[raw addObjectsFromArray:AniArray(AniDict(section)[@"content"])];
    for(id item in raw){NSDictionary* row=AniDict(item);long long i=AniID(row[@"id"]);if(i>0&&![seen containsObject:@(i)]){[seen addObject:@(i)];[all addObject:row];if(AniBool(row[@"is_owned"])&&[row[@"is_owned"] boolValue])[self.owned addObject:@(i)];}}
    self.pinned=pinned;self.badges=all;[self.tableView reloadData];
});}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 2;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return s==0?self.pinned.count:self.badges.count;}
-(NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)s{return s==0?@"Закреплённые · до 3":@"Значки";}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{NSDictionary* d=(p.section==0?self.pinned:self.badges)[p.row];BOOL editable=_own&&[self.owned containsObject:@(AniID(d[@"id"]))];return AniCell(t,AniText(d[@"name"]),AniText(d[@"description"]),editable);}
-(void)change:(NSString*)path body:(NSDictionary*)body{if(_busy)return;_busy=YES;AniAccountRequest(path,body,^(NSDictionary* d){self.busy=NO;if(!d)AniError(self,@"Не удалось изменить значок");[self load];});}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];if(!_own||_busy)return;NSDictionary* d=(p.section==0?self.pinned:self.badges)[p.row];long long i=AniID(d[@"id"]);if(![self.owned containsObject:@(i)])return;UIAlertController* a=[UIAlertController alertControllerWithTitle:AniText(d[@"name"]) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    if(p.section==0){[a addAction:[UIAlertAction actionWithTitle:@"Убрать с витрины" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self change:[NSString stringWithFormat:@"/profile/preference/badge/showcase/unpin/%lld",i] body:@{}];}]];
        if(p.row>0)[a addAction:[UIAlertAction actionWithTitle:@"Переместить выше" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){NSMutableArray* ids=[NSMutableArray array];for(NSDictionary* row in self.pinned)[ids addObject:@(AniID(row[@"id"]))];[ids exchangeObjectAtIndex:p.row withObjectAtIndex:p.row-1];[self change:@"/profile/preference/badge/showcase/reorder" body:@{@"ids":ids}];}]];
    }else{
        if(!(AniBool(d[@"is_selected"])&&[d[@"is_selected"] boolValue]))[a addAction:[UIAlertAction actionWithTitle:@"Надеть" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self change:[NSString stringWithFormat:@"/profile/preference/badge/edit/%lld",i] body:nil];}]];
        BOOL pinned=NO;for(NSDictionary* r in self.pinned)if(AniID(r[@"id"])==i)pinned=YES;
        if(!pinned&&self.pinned.count<3)[a addAction:[UIAlertAction actionWithTitle:@"Закрепить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self change:[NSString stringWithFormat:@"/profile/preference/badge/showcase/pin/%lld",i] body:@{}];}]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];a.popoverPresentationController.sourceView=t;a.popoverPresentationController.sourceRect=[t rectForRowAtIndexPath:p];[self presentViewController:a animated:YES completion:nil];
}
@end

static NSArray* AniShowcaseNames(){return @[@"Статистика",@"Оценки",@"Коллекции",@"Комментарии",@"Видео",@"Значки"];}
@interface AniShowcaseSettings ()
@property(nonatomic,strong) NSDictionary* settings;
@property(nonatomic,strong) NSArray* themes;
@property(nonatomic) BOOL busy;
@end
@implementation AniShowcaseSettings
-(void)viewDidLoad{[super viewDidLoad];self.title=@"Настройки витрины";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(load) forControlEvents:UIControlEventValueChanged];[self load];}
-(void)load{if(_busy){[self.refreshControl endRefreshing];return;}_busy=YES;AniAccountRequest(@"/profile/preference/my",nil,^(NSDictionary* d){self.busy=NO;[self.refreshControl endRefreshing];self.settings=d;self.themes=AniArray(d[@"available_themes"]);[self.tableView reloadData];if(!d)AniError(self,@"Настройки витрины недоступны");});}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 3;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return s==0?([self.settings[@"pinned_section_id"] isKindOfClass:NSNumber.class]?6:0):s==1?self.themes.count:1;}
-(NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)s{return s==0?@"Закреплённая секция":s==1?@"Доступные темы":@"Значки";}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    if(p.section==2)return AniCell(t,@"Управлять значками",nil,YES);
    NSDictionary* theme=p.section==1?AniDict(self.themes[p.row]):@{};
    UITableViewCell* c=AniCell(t,p.section==0?AniShowcaseNames()[p.row]:AniText(theme[@"name"]),nil,YES);
    BOOL selected=p.section==0?AniID(self.settings[@"pinned_section_id"])==p.row:[self.settings[@"selected_theme_id"] isKindOfClass:NSNumber.class]&&AniID(theme[@"id"])==AniID(self.settings[@"selected_theme_id"]);c.accessoryType=selected?UITableViewCellAccessoryCheckmark:UITableViewCellAccessoryNone;return c;
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];if(_busy)return;
    if(p.section==2){[self.navigationController pushViewController:[[AniBadgeSettings alloc] initWithProfileID:static_cast<int64_t>([[AppDataController sharedInstance] getMyProfileID]) own:YES] animated:YES];return;}
    NSString* path=p.section==0?@"/profile/preference/section/edit":@"/profile/preference/themes/edit";id ident=p.section==0?@(p.row):AniDict(self.themes[p.row])[@"id"];if(![ident isKindOfClass:NSNumber.class]||[ident integerValue]<0)return;
    _busy=YES;AniAccountRequest(path,@{@"id":ident},^(NSDictionary* d){self.busy=NO;if(!d)AniError(self,@"Не удалось изменить витрину");[self load];});
}
@end
@interface AniEnforcementList : UITableViewController
@property(nonatomic,strong) NSString* kind;
@property(nonatomic,strong) NSMutableArray* rows;
@property(nonatomic) NSInteger page;
@property(nonatomic) BOOL busy,ended;
@end
@implementation AniEnforcementList
-(void)viewDidLoad{[super viewDidLoad];self.title=[self.kind isEqual:@"account"]?@"Модерация аккаунта":@"Модерация контента";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.rows=[NSMutableArray array];[self next];}
-(void)next{if(_busy||_ended)return;_busy=YES;AniAccountRequest([NSString stringWithFormat:@"/profile/health/enforcement/%@/all/%ld",self.kind,(long)_page],nil,^(NSDictionary* d){self.busy=NO;if(![d[@"content"] isKindOfClass:NSArray.class]){AniError(self,@"История модерации недоступна");return;}NSArray* a=d[@"content"];for(id r in a)if([r isKindOfClass:NSDictionary.class])[self.rows addObject:r];self.page++;self.ended=!a.count||([d[@"total_count"] isKindOfClass:NSNumber.class]&&self.rows.count>=AniID(d[@"total_count"]));[self.tableView reloadData];});}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return self.rows.count+(!_ended?1:0);}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{if(p.row>=self.rows.count)return AniCell(t,@"Загрузить ещё",nil,YES);NSDictionary* d=self.rows[p.row];NSString* label=AniText(d[@"type"]);NSString* detail=[NSString stringWithFormat:@"%@\n%@",AniText(d[@"reason"]),AniDate(d[@"creation_timestamp"])];if(AniBool(d[@"is_revoked"])&&[d[@"is_revoked"] boolValue])detail=[detail stringByAppendingString:@"\nОтменено"];return AniCell(t,label.length?label:@"Ограничение",detail,NO);}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];if(p.row>=self.rows.count)[self next];}
@end
@interface AniAccountHealth ()
@property(nonatomic,strong) NSDictionary* health;
@end
@implementation AniAccountHealth
-(void)viewDidLoad{[super viewDidLoad];self.title=@"Здоровье аккаунта";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(load) forControlEvents:UIControlEventValueChanged];[self load];}
-(void)load{AniAccountRequest(@"/profile/health/status",nil,^(NSDictionary* d){self.health=d;[self.refreshControl endRefreshing];[self.tableView reloadData];if(!d)AniError(self,@"Данные о здоровье аккаунта недоступны");});}
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 2;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return s==0?(self.health?4:0):2;}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    if(p.section==1)return AniCell(t,p.row==0?@"Модерация аккаунта":@"Модерация контента",nil,YES);
    NSArray* labels=@[@"Блокировок",@"За три месяца",@"Последняя блокировка",@"До"];NSArray* keys=@[@"ban_count",@"ban_for_3_month_count",@"last_ban_timestamp",@"last_ban_expires"];id val=self.health[keys[p.row]];NSString* detail=p.row<2&&[val isKindOfClass:NSNumber.class]?[val stringValue]:p.row>=2?AniDate(val):@"";return AniCell(t,labels[p.row],detail.length?detail:@"—",NO);
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];if(p.section!=1)return;AniEnforcementList* vc=[[AniEnforcementList alloc] initWithStyle:UITableViewStyleInsetGrouped];vc.kind=p.row==0?@"account":@"content";[self.navigationController pushViewController:vc animated:YES];}
@end
