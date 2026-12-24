#import "AniRecommendations.h"
#import "FilterViewController.h"
#import "AppColor.h"
#import "AppDataController.h"
#import "StringCvt.h"
#include <algorithm>

NSNotificationName const AniRecommendationPreferencesChanged=@"AniRecommendationPreferencesChanged";
static NSString* preferencesKey(void) {
    auto idValue=[[AppDataController sharedInstance] getMyProfileID];
    return [NSString stringWithFormat:@"ani.recommendation.filters.v1.%lld",(long long)static_cast<int64_t>(idValue)];
}
static NSInteger validEnum(NSDictionary* data,NSString* name) {
    id value=data[name];
    NSInteger n=[value isKindOfClass:NSNumber.class]?[value integerValue]:0;
    return n>=1&&n<=3?n:0;
}
anixart::requests::FilterRequest AniLoadRecommendationPreferences(void) {
    using namespace anixart;
    requests::FilterRequest request;request.sort=requests::FilterRequest::Sort::Popular;
    NSDictionary* data=[NSUserDefaults.standardUserDefaults dictionaryForKey:preferencesKey()];
    NSInteger status=validEnum(data,@"status"), category=validEnum(data,@"category");
    if(status)request.status=static_cast<Release::Status>(status);
    if(category)request.category=static_cast<Release::Category>(category);
    NSString* country=data[@"country"];
    if([country isKindOfClass:NSString.class]&&[@[@"Япония",@"Китай"] containsObject:country])request.country=TO_STDSTRING(country);
    NSArray* known=[[LibanixartApi sharedInstance] getGenresArray];
    NSArray* genres=data[@"genres"];
    if([genres isKindOfClass:NSArray.class])for(id entry in genres){
        if(![entry isKindOfClass:NSString.class]||![known containsObject:entry])continue;
        std::string genre=TO_STDSTRING(entry);
        if(std::find(request.genres.begin(),request.genres.end(),genre)==request.genres.end())request.genres.push_back(std::move(genre));
    }
    request.is_genres_exclude_mode=!request.genres.empty()&&[data[@"exclude"] boolValue];
    return request;
}
BOOL AniHasRecommendationFilters(const anixart::requests::FilterRequest& request) {
    return request.status.has_value()||request.category.has_value()||request.country.has_value()||!request.genres.empty();
}
void AniSaveRecommendationPreferences(const anixart::requests::FilterRequest& request) {
    NSMutableDictionary* data=[NSMutableDictionary dictionary];
    if(request.status)data[@"status"]=@((int)*request.status);
    if(request.category)data[@"category"]=@((int)*request.category);
    if(request.country)data[@"country"]=[NSString stringWithUTF8String:request.country->c_str()]?:@"";
    NSMutableArray* genres=[NSMutableArray array];
    for(const auto& genre:request.genres){NSString* value=[NSString stringWithUTF8String:genre.c_str()];if(value)[genres addObject:value];}
    data[@"genres"]=genres;data[@"exclude"]=@(request.is_genres_exclude_mode);
    [NSUserDefaults.standardUserDefaults setObject:data forKey:preferencesKey()];
    [NSNotificationCenter.defaultCenter postNotificationName:AniRecommendationPreferencesChanged object:nil];
}
NSString* AniRecommendationPreferenceSummary(void) {
    auto p=AniLoadRecommendationPreferences();
    NSMutableArray* parts=[NSMutableArray array];
    if(p.status)[parts addObject:[ReleasesPageableDataProvider getStatusNameFor:*p.status]];
    if(p.category)[parts addObject:[ReleasesPageableDataProvider getCategoryNameFor:*p.category]];
    if(p.country)[parts addObject:TO_NSSTRING(*p.country)];
    if(!p.genres.empty())[parts addObject:[NSString stringWithFormat:@"%@ жанров: %lu",p.is_genres_exclude_mode?@"без":@"выбрано",(unsigned long)p.genres.size()]];
    return parts.count?[parts componentsJoinedByString:@" · "]:@"Настрой свою подборку";
}
NSString* AniRecommendationSourceText(ani::recommendation::Source source,BOOL hasItems) {
    using ani::recommendation::Source;
    switch(source) {
        case Source::Personal:return @"Рекомендации сервера";
        case Source::Filtered:return hasItems?@"По твоим фильтрам":@"По фильтрам ничего не найдено";
        case Source::Popular:return hasItems?@"Популярное в каталоге":@"Каталог пока пуст";
        case Source::Unavailable:return @"Не удалось загрузить";
        default:return @"Загружаем подборку…";
    }
}
anixart::Pageable<anixart::Release>::UPtr AniMakeRecommendationPages(anixart::Api* api,void(^sourceChanged)(ani::recommendation::Source,BOOL)) {
    using namespace ani::recommendation;
    using Page=anixart::Pageable<anixart::Release>;
    auto request=AniLoadRecommendationPreferences();
    BOOL filtered=AniHasRecommendationFilters(request);
    Page::UPtr primary;
    if(!filtered)primary=api->search().recomendations(0);
    Page::UPtr catalogue=api->search().filter_search(request,false,0);
    void (^callback)(Source,BOOL)=[sourceChanged copy];
    return std::make_unique<Pages<Page>>(std::move(primary),std::move(catalogue),filtered?Source::Filtered:Source::Popular,[callback](Source source,bool hasItems){
        void (^deliver)(Source,BOOL)=callback;
        if(deliver)dispatch_async(dispatch_get_main_queue(),^{deliver(source,hasItems);});
    });
}

@interface AniRecommendationHeader ()
@property(nonatomic,strong) UILabel* statusLabel;
@property(nonatomic,strong) UILabel* preferencesLabel;
@end
@implementation AniRecommendationHeader
-(instancetype)initWithSettingsHandler:(void(^)(void))handler {
    self=[super initWithInteractive:NO];if(!self)return nil;
    self.layer.cornerRadius=24;self.layer.cornerCurve=kCACornerCurveContinuous;self.clipsToBounds=YES;
    _statusLabel=[UILabel new];_statusLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];_statusLabel.adjustsFontForContentSizeCategory=YES;_statusLabel.textColor=[AppColorProvider textColor];_statusLabel.numberOfLines=1;_statusLabel.adjustsFontSizeToFitWidth=YES;_statusLabel.minimumScaleFactor=.72;
    _preferencesLabel=[UILabel new];_preferencesLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];_preferencesLabel.adjustsFontForContentSizeCategory=YES;_preferencesLabel.textColor=[AppColorProvider textSecondaryColor];_preferencesLabel.numberOfLines=1;_preferencesLabel.adjustsFontSizeToFitWidth=YES;_preferencesLabel.minimumScaleFactor=.72;
    UIStackView* text=[[UIStackView alloc] initWithArrangedSubviews:@[_statusLabel,_preferencesLabel]];text.axis=UILayoutConstraintAxisVertical;text.spacing=2;text.translatesAutoresizingMaskIntoConstraints=NO;
    UIButton* gear=[UIButton buttonWithType:UIButtonTypeSystem];[gear setImage:[UIImage systemImageNamed:@"gearshape.fill"] forState:UIControlStateNormal];gear.tintColor=[AppColorProvider textColor];gear.backgroundColor=AniGlassSelectionColor();gear.layer.cornerRadius=20;gear.accessibilityLabel=@"Настроить рекомендации";gear.accessibilityHint=@"Выбрать статус, тип, жанры и страну";
    gear.translatesAutoresizingMaskIntoConstraints=NO;[gear addAction:[UIAction actionWithHandler:^(__kindof UIAction* a){if(handler)handler();}] forControlEvents:UIControlEventTouchUpInside];
    [self.contentView addSubview:text];[self.contentView addSubview:gear];
    [NSLayoutConstraint activateConstraints:@[
        [text.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:13],
        [text.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [text.trailingAnchor constraintLessThanOrEqualToAnchor:gear.leadingAnchor constant:-10],
        [gear.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8],
        [gear.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [gear.widthAnchor constraintEqualToConstant:44],[gear.heightAnchor constraintEqualToConstant:44],
        [self.heightAnchor constraintEqualToConstant:62]
    ]];
    [self updatePreferences];return self;
}
-(void)updatePreferences{_preferencesLabel.text=AniRecommendationPreferenceSummary();[self updateSource:ani::recommendation::Source::Loading hasItems:NO];}
-(void)updateSource:(ani::recommendation::Source)source hasItems:(BOOL)hasItems{_statusLabel.text=AniRecommendationSourceText(source,hasItems);}
@end

@interface AniRecommendationsViewController ()
@property(nonatomic,strong) AniRecommendationHeader* header;
@property(nonatomic,strong) ReleasesViewController* results;
@property(nonatomic) NSUInteger generation;
@end
@implementation AniRecommendationsViewController
-(void)viewDidLoad {
    [super viewDidLoad];self.title=NSLocalizedString(@"app.discover.recomended",@"");self.view.backgroundColor=[AppColorProvider backgroundColor];
    __weak AniRecommendationsViewController* weakSelf=self;
    _header=[[AniRecommendationHeader alloc] initWithSettingsHandler:^{
        [weakSelf.navigationController pushViewController:[[FilterViewController alloc] initWithRecommendationPreferences] animated:YES];
    }];
    _header.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:_header];
    [NSLayoutConstraint activateConstraints:@[[_header.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:4],[_header.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:12],[_header.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-12]]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(preferencesChanged:) name:AniRecommendationPreferencesChanged object:nil];[self refreshRecommendations];
}
-(void)preferencesChanged:(NSNotification*)note{[self refreshRecommendations];}
-(void)refreshRecommendations {
    [_header updatePreferences];NSUInteger generation=++_generation;
    if(_results){[_results willMoveToParentViewController:nil];[_results.view removeFromSuperview];[_results removeFromParentViewController];}
    __weak AniRecommendationsViewController* weakSelf=self;
    auto pages=AniMakeRecommendationPages([LibanixartApi sharedInstance].api,^(ani::recommendation::Source source,BOOL hasItems){AniRecommendationsViewController* owner=weakSelf;if(owner&&owner.generation==generation)[owner.header updateSource:source hasItems:hasItems];});
    _results=[[ReleasesViewController alloc] initWithPages:std::move(pages)];[self addChildViewController:_results];
    [self.view insertSubview:_results.view belowSubview:_header];_results.view.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        // The list occupies the entire page, like the neighbouring floating categories.
        // Its safe area keeps the first result below the settings header at rest, while
        // subsequent results can scroll underneath the actual glass material.
        [_results.view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_results.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_results.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_results.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    // 4 pt above the header + its 62 pt height + 4 pt below it. A child safe-area
    // inset, rather than a clipped viewport or contentInset, supports both the
    // table and poster-grid display styles and preserves the pager/menu insets.
    UIEdgeInsets resultsInsets=_results.additionalSafeAreaInsets;
    resultsInsets.top=70;
    _results.additionalSafeAreaInsets=resultsInsets;
    [_results didMoveToParentViewController:self];
}
@end
