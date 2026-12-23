#import "AniYearRecapViewController.h"
#import "AniDesign.h"
#import "AppColor.h"
#import "LibanixartApi.h"
#import "AppDataController.h"
#import "StringCvt.h"
#import "TimeCvt.h"
#import "ReleaseViewController.h"
#import "LoadableView.h"
#include <set>
#include <map>
#include <algorithm>
#include <array>

static constexpr NSInteger kRecapYear=2026;
static constexpr NSInteger kRecapBatch=20;

static UILabel* recapLabel(NSString* text,UIFontTextStyle style,UIColor* tint) {
    UILabel* l=[UILabel new];l.text=text;l.font=[UIFont preferredFontForTextStyle:style];l.adjustsFontForContentSizeCategory=YES;l.textColor=tint;l.numberOfLines=0;return l;
}
static UIStackView* recapStack(NSArray<UIView*>* views,UILayoutConstraintAxis axis,CGFloat spacing) {
    UIStackView* v=[[UIStackView alloc] initWithArrangedSubviews:views];v.axis=axis;v.spacing=spacing;return v;
}
static AniGlassView* recapCard(NSArray<UIView*>* views) {
    AniGlassView* card=[[AniGlassView alloc] initWithInteractive:NO];card.layer.cornerRadius=26;
    UIStackView* content=recapStack(views,UILayoutConstraintAxisVertical,9);content.translatesAutoresizingMaskIntoConstraints=NO;[card.contentView addSubview:content];
    [NSLayoutConstraint activateConstraints:@[[content.topAnchor constraintEqualToAnchor:card.contentView.topAnchor constant:17],[content.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor constant:-17],[content.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor constant:17],[content.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor constant:-17]]];
    return card;
}
static UIButton* recapButton(NSString* title) {
    UIButton* b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:[AppColorProvider textColor] forState:UIControlStateNormal];b.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];b.titleLabel.adjustsFontForContentSizeCategory=YES;b.titleLabel.numberOfLines=0;b.titleLabel.textAlignment=NSTextAlignmentCenter;b.contentEdgeInsets=UIEdgeInsetsMake(12,14,12,14);AniStyleCard(b,18);return b;
}
static NSCalendar* recapCalendar(void) {
    NSCalendar* c=[[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];c.timeZone=[NSTimeZone localTimeZone];return c;
}
static NSInteger recapMonth(NSDate* date,NSCalendar* calendar) {
    if(!date)return 0;NSDateComponents* c=[calendar components:NSCalendarUnitYear|NSCalendarUnitMonth fromDate:date];return c.year==kRecapYear&&c.month>=1&&c.month<=12?c.month:0;
}
static NSString* recapDate(NSDate* date) {
    return [NSDateFormatter localizedStringFromDate:date dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterNoStyle];
}
@interface AniYearRecapViewController () {
    std::map<anixart::ReleaseID,anixart::Release::Ptr> _yearTitles;
    std::set<anixart::ReleaseID> _seen;
    std::set<int64_t> _activeDays;
    anixart::ProfileID _account;
    int32_t _page;
    NSUInteger _generation;
    NSInteger _remaining;
    BOOL _loading,_ended,_failed,_profileLoading,_profileFailed,_profileAvailable,_repeatedPage;
}
@property(nonatomic,strong) UIScrollView* scroll;
@property(nonatomic,strong) UIStackView* stack;
@property(nonatomic,copy) NSString* username;
@property(nonatomic,strong) NSDate* firstActivity;
@property(nonatomic,strong) NSDate* lastActivity;
@end
@implementation AniYearRecapViewController
-(void)viewDidLoad {
    [super viewDidLoad];self.title=@"Итоги года";self.view.backgroundColor=[AppColorProvider backgroundColor];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.clockwise"] style:UIBarButtonItemStylePlain target:self action:@selector(reload)];
    self.navigationItem.rightBarButtonItem.accessibilityLabel=@"Обновить итоги";
    _scroll=[UIScrollView new];_scroll.translatesAutoresizingMaskIntoConstraints=NO;_scroll.alwaysBounceVertical=YES;_scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentAlways;
    [self.view addSubview:_scroll];
    _stack=recapStack(@[],UILayoutConstraintAxisVertical,14);_stack.translatesAutoresizingMaskIntoConstraints=NO;[_scroll addSubview:_stack];
    [NSLayoutConstraint activateConstraints:@[[_scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[_scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[_stack.topAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.topAnchor constant:14],[_stack.bottomAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.bottomAnchor constant:-22],[_stack.leadingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.leadingAnchor constant:16],[_stack.trailingAnchor constraintEqualToAnchor:_scroll.contentLayoutGuide.trailingAnchor constant:-16],[_stack.widthAnchor constraintEqualToAnchor:_scroll.frameLayoutGuide.widthAnchor constant:-32]]];
    [self reload];
}
-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if(_account!=[[AppDataController sharedInstance] getMyProfileID])[self reload];
}
-(void)reload {
    ++_generation;_account=[[AppDataController sharedInstance] getMyProfileID];_yearTitles.clear();_seen.clear();_activeDays.clear();_page=0;_remaining=kRecapBatch;_loading=NO;_ended=NO;_failed=NO;_profileLoading=NO;_profileFailed=NO;_profileAvailable=NO;_repeatedPage=NO;self.username=nil;self.firstActivity=nil;self.lastActivity=nil;
    [self render];
    if(static_cast<int64_t>(_account)<=0)return;
    [self loadProfile];[self nextPage];
}
-(BOOL)valid:(NSUInteger)generation {
    return generation==_generation&&_account==[[AppDataController sharedInstance] getMyProfileID];
}
-(void)loadProfile {
    _profileLoading=YES;const auto account=_account;NSUInteger generation=_generation;
    __block anixart::Profile::Ptr profile;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){auto pair=api->profiles().get_profile(account);profile=pair.first;return !profile||!pair.second;} completion:^(BOOL failed){
        if(![self valid:generation])return;self->_profileLoading=NO;self->_profileFailed=failed;
        if(!failed&&profile){
            self.username=TO_NSSTRING(profile->username);NSCalendar* cal=recapCalendar();self->_profileAvailable=YES;
            for(auto& d:profile->watch_dynamics){
                if(!d)continue;NSDate* date=anix_time_point_to_nsdate(d->date);if(!recapMonth(date,cal))continue;
                if(!self.firstActivity||[date compare:self.firstActivity]==NSOrderedAscending)self.firstActivity=date;
                if(!self.lastActivity||[date compare:self.lastActivity]==NSOrderedDescending)self.lastActivity=date;
                if(d->watched_count>0){NSDate* day=[cal startOfDayForDate:date];self->_activeDays.insert((int64_t)day.timeIntervalSince1970);}
            }
        }
        [self render];
    }];
}
-(void)nextPage {
    if(_loading||_ended||_remaining<=0||static_cast<int64_t>(_account)<=0)return;
    _loading=YES;_failed=NO;--_remaining;[self render];
    const int32_t page=_page;const NSUInteger generation=_generation;
    __block std::vector<anixart::Release::Ptr> rows;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){rows=api->releases().get_history(page)->get();return NO;} completion:^(BOOL failed){
        if(![self valid:generation])return;self->_loading=NO;self->_failed=failed;
        if(!failed){
            NSCalendar* cal=recapCalendar();size_t newCount=0;
            for(const auto& release:rows){
                if(!release)continue;
                if(self->_seen.insert(release->id).second)++newCount;
                if(release->is_deleted||!recapMonth(anix_time_point_to_nsdate(release->last_view_date),cal))continue;
                auto it=self->_yearTitles.find(release->id);
                if(it==self->_yearTitles.end()||release->last_view_date>it->second->last_view_date)self->_yearTitles[release->id]=release;
            }
            self->_page=page+1;self->_ended=rows.empty()||newCount==0;self->_repeatedPage=!rows.empty()&&newCount==0;
        }
        [self render];
        if(!failed&&!self->_ended&&self->_remaining>0){
            __weak typeof(self) weakSelf=self;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.12*NSEC_PER_SEC)),dispatch_get_main_queue(),^{AniYearRecapViewController* owner=weakSelf;if(owner&&[owner valid:generation]&&owner.viewIfLoaded.window)[owner nextPage];});
        }
    }];
}
-(void)more { _remaining=kRecapBatch;[self nextPage]; }
-(void)render {
    if(!self.isViewLoaded)return;
    for(UIView* v in _stack.arrangedSubviews){[_stack removeArrangedSubview:v];[v removeFromSuperview];}
    UIColor* primary=[AppColorProvider primaryColor],*normal=[AppColorProvider textColor],*secondary=[AppColorProvider textSecondaryColor];
    UILabel* year=recapLabel(@"2026",UIFontTextStyleLargeTitle,primary);year.font=[UIFont systemFontOfSize:58 weight:UIFontWeightHeavy];
    UILabel* title=recapLabel(self.username.length?[NSString stringWithFormat:@"%@, твой год в аниме",self.username]:@"Твой год в аниме",UIFontTextStyleTitle1,normal);
    [_stack addArrangedSubview:recapCard(@[year,title,recapLabel(@"Только записи, которые доступны в истории аккаунта за 2026 год.",UIFontTextStyleSubheadline,secondary)])];
    if(static_cast<int64_t>(_account)<=0){[_stack addArrangedSubview:recapCard(@[recapLabel(@"Войди в аккаунт",UIFontTextStyleHeadline,normal),recapLabel(@"Итоги доступны после входа. Затем обнови эту страницу.",UIFontTextStyleBody,secondary)])];return;}
    std::vector<anixart::Release::Ptr> titles;std::array<NSInteger,12> months{};NSCalendar* cal=recapCalendar();
    for(auto& pair:_yearTitles){
        titles.push_back(pair.second);NSInteger month=recapMonth(anix_time_point_to_nsdate(pair.second->last_view_date),cal);if(month)months[month-1]++;
    }
    std::sort(titles.begin(),titles.end(),[](const auto& a,const auto& b){return a->last_view_date>b->last_view_date;});
    NSString* total=_loading&&titles.empty()?@"…":[NSString stringWithFormat:@"%lu",(unsigned long)titles.size()];
    UILabel* number=recapLabel(total,UIFontTextStyleLargeTitle,primary);number.font=[UIFont systemFontOfSize:44 weight:UIFontWeightBold];
    [_stack addArrangedSubview:recapCard(@[number,recapLabel(@"Тайтлов с последним просмотром в 2026",UIFontTextStyleHeadline,normal),recapLabel(@"Уникальные тайтлы из доступной истории, не количество серий и не все просмотры.",UIFontTextStyleCaption1,secondary)])];
    if(_profileAvailable&&self.firstActivity&&self.lastActivity){
        UILabel* count=recapLabel([NSString stringWithFormat:@"%lu",(unsigned long)_activeDays.size()],UIFontTextStyleLargeTitle,primary);
        [_stack addArrangedSubview:recapCard(@[count,recapLabel(@"Дней с отмеченной активностью",UIFontTextStyleHeadline,normal),recapLabel([NSString stringWithFormat:@"Данные графика профиля: %@ — %@. Только предоставленные сервером дни с ненулевой активностью.",recapDate(self.firstActivity),recapDate(self.lastActivity)],UIFontTextStyleCaption1,secondary)])];
    }
    if(!titles.empty()){
        NSMutableArray<UIView*>* bars=[NSMutableArray arrayWithObjects:recapLabel(@"Когда смотрел",UIFontTextStyleTitle2,normal),recapLabel(@"Месяц последнего просмотра каждого тайтла",UIFontTextStyleCaption1,secondary),nil];
        NSArray<NSString*>* names=@[@"Янв",@"Фев",@"Мар",@"Апр",@"Май",@"Июн",@"Июл",@"Авг",@"Сен",@"Окт",@"Ноя",@"Дек"];
        NSInteger maxMonth=*std::max_element(months.begin(),months.end());
        for(NSInteger i=0;i<12;i++){
            UILabel* month=recapLabel(names[i],UIFontTextStyleCaption1,secondary);[month.widthAnchor constraintEqualToConstant:34].active=YES;
            UIProgressView* bar=[[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];bar.progressTintColor=primary;bar.trackTintColor=[AppColorProvider foregroundColor2];bar.progress=maxMonth?(float)months[i]/maxMonth:0;
            bar.accessibilityLabel=[NSString stringWithFormat:@"%@ · %ld тайтлов",names[i],(long)months[i]];
            UILabel* value=recapLabel([NSString stringWithFormat:@"%ld",(long)months[i]],UIFontTextStyleCaption1,normal);[value setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
            UIStackView* row=recapStack(@[month,bar,value],UILayoutConstraintAxisHorizontal,8);row.alignment=UIStackViewAlignmentCenter;[bars addObject:row];
        }
        [_stack addArrangedSubview:recapCard(bars)];
        NSMutableArray<UIView*>* latest=[NSMutableArray arrayWithObject:recapLabel(@"Последние тайтлы года",UIFontTextStyleTitle2,normal)];
        for(size_t i=0;i<std::min<size_t>(titles.size(),8);i++){
            auto release=titles[i];NSString* name=TO_NSSTRING(release->title_ru);if(!name.length)name=TO_NSSTRING(release->title_original);if(!name.length)name=@"Аниме";
            LoadableImageView* poster=[LoadableImageView new];poster.contentMode=UIViewContentModeScaleAspectFill;poster.clipsToBounds=YES;poster.layer.cornerRadius=10;poster.backgroundColor=[AppColorProvider foregroundColor2];[poster.widthAnchor constraintEqualToConstant:48].active=YES;[poster.heightAnchor constraintEqualToConstant:68].active=YES;
            NSString* urlText=TO_NSSTRING(release->image_url);NSURL* url=urlText.length?[NSURL URLWithString:urlText]:nil;if(!_loading&&(_ended||_remaining==0||_failed)&&[url.scheme.lowercaseString isEqualToString:@"https"])[poster tryLoadImageWithURL:url];
            UIButton* button=recapButton(name);button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;button.titleLabel.textAlignment=NSTextAlignmentLeft;button.accessibilityHint=@"Открыть страницу аниме";__weak typeof(self) weakSelf=self;[button addAction:[UIAction actionWithHandler:^(__kindof UIAction* a){[weakSelf.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:release->id] animated:YES];}] forControlEvents:UIControlEventTouchUpInside];
            UIStackView* text=recapStack(@[button,recapLabel(recapDate(anix_time_point_to_nsdate(release->last_view_date)),UIFontTextStyleCaption1,secondary)],UILayoutConstraintAxisVertical,2);
            [text setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];UIStackView* row=recapStack(@[poster,text],UILayoutConstraintAxisHorizontal,10);row.alignment=UIStackViewAlignmentCenter;[latest addObject:row];
        }
        [_stack addArrangedSubview:recapCard(latest)];
    }
    NSString* coverage=_loading?@"Собираем историю…":(_failed?@"Историю не удалось загрузить полностью.":(_repeatedPage?@"Сервер повторил страницу; данные могут быть неполными.":(_ended?@"Доступная история загружена.":@"Загружена часть истории. Можно проверить ещё.")));
    NSMutableArray<UIView*>* footer=[NSMutableArray arrayWithObjects:recapLabel(coverage,UIFontTextStyleHeadline,normal),recapLabel([NSString stringWithFormat:@"Проверено записей (все даты): %lu. Учитывается лишь последняя дата тайтла. История может удаляться, а график не покрывать весь год.",(unsigned long)_seen.size()],UIFontTextStyleCaption1,secondary),nil];
    if(_profileLoading)[footer addObject:recapLabel(@"Получаем график профиля…",UIFontTextStyleCaption1,secondary)];
    else if(_profileFailed)[footer addObject:recapLabel(@"График профиля недоступен. Дни активности не подсчитаны.",UIFontTextStyleCaption1,secondary)];
    else if(!_profileAvailable||!self.firstActivity)[footer addObject:recapLabel(@"В предоставленном графике нет дат 2026 года; это не доказывает отсутствие просмотров.",UIFontTextStyleCaption1,secondary)];
    [footer addObject:recapLabel(@"Годовые минуты и число серий не показаны: сервер не предоставляет полную годовую статистику.",UIFontTextStyleCaption1,secondary)];
    if(!_ended&&!_loading){UIButton* b=recapButton(_failed?@"Повторить загрузку":@"Проверить ещё записи");[b addTarget:self action:@selector(more) forControlEvents:UIControlEventTouchUpInside];[footer addObject:b];}
    [_stack addArrangedSubview:recapCard(footer)];
}
@end
