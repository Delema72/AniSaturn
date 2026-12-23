//
//  MainTabBarControllermm.m
//  iOSAnixart
//
//  Created by Toilettrauma on 28.08.2024.
//

#import <Foundation/Foundation.h>
#import "MainTabBarController.h"
#import "MainViewController.h"
#import "DiscoverViewController.h"
#import "ProfileListsPageViewController.h"
#import "ProfileViewController.h"
#import "AppColor.h"
#import "SearchViewController.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "AppDataController.h"
#import "FilterViewController.h"
#import "ProfileViewController.h"
#import "SettingsViewController.h"
#import "ReleasesViewController.h"
#import "ReleaseViewController.h"
#import <QuartzCore/QuartzCore.h>
#include <cmath>
#include "AniGlassMenuGeometry.hpp"
#import "ProfilesTableViewController.h"
#import "AniFeedViewController.h"
#import "AniDesign.h"
#import "AniBrandLogo.h"
#import "AniContinueBanner.h"
#import "AniCommunityLinks.h"
#import "LoadableView.h"
#import "ProfileFriendsViewController.h"
#import "SettingsProfileViewController.h"
#import "SegmentedPageViewController.h"
#import "CollectionsCollectionViewController.h"

@interface ReleasesSearchController : UIViewController <SearchViewControllerDataSource, SearchViewControllerDelegate, ReleasesSearchHistoryTableViewControllerDelegate>
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) SearchViewController* search_view_controller;
@property(nonatomic, retain) ReleasesViewController* view_controller;

-(instancetype)initWithQuery:(NSString*)query;

-(void)setQuery:(NSString*)query;
@end

@interface ProfilesSearchController : NSObject <SearchViewControllerDataSource, SearchViewControllerDelegate>
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) SearchViewController* search_view_controller;
@property(nonatomic, retain) ProfilesTableViewController* view_controller;

-(instancetype)initWithQuery:(NSString*)query;

-(void)setQuery:(NSString*)query;
@end

// Keep the capsule on browsing details; playback and editors keep the
// existing full-screen / isolated navigation behavior.
@interface AniRootNavigationController : UINavigationController
@end
@implementation AniRootNavigationController
-(void)notifyMenuLayout {
    [self.tabBarController.view setNeedsLayout];
    id<UIViewControllerTransitionCoordinator> transition=self.transitionCoordinator;
    __weak UINavigationController* weakSelf=self;
    if(transition)[transition animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context){
        [weakSelf.tabBarController.view setNeedsLayout];
    }];
}
-(void)pushViewController:(UIViewController*)vc animated:(BOOL)animated{
    if(self.viewControllers.count){
        BOOL browsing=[vc isKindOfClass:ReleaseViewController.class]||[vc isKindOfClass:ProfileViewController.class]||[vc isKindOfClass:SettingsViewController.class];
        if([vc isKindOfClass:SearchViewController.class]){
            UIViewController* content=((SearchViewController*)vc).content_view_controller;
            browsing=[content isKindOfClass:ProfileViewController.class];
        }
        vc.hidesBottomBarWhenPushed=!browsing;
    }
    [super pushViewController:vc animated:animated];[self notifyMenuLayout];
}
-(UIViewController*)popViewControllerAnimated:(BOOL)animated{
    UIViewController* popped=[super popViewControllerAnimated:animated];[self notifyMenuLayout];return popped;
}
-(NSArray<UIViewController*>*)popToRootViewControllerAnimated:(BOOL)animated{
    NSArray<UIViewController*>* popped=[super popToRootViewControllerAnimated:animated];[self notifyMenuLayout];return popped;
}
@end

// Own the visuals and touch regions instead of trying to resize UIKit's
// private tab-bar buttons. UIKit still owns child-controller lifecycle and selection.
@interface AniFloatingMenuHost : UIView
@end
@implementation AniFloatingMenuHost
-(BOOL)pointInside:(CGPoint)point withEvent:(UIEvent*)event{
    for(UIView* sub in self.subviews)if(!sub.hidden&&sub.userInteractionEnabled&&CGRectContainsPoint(sub.frame,point))return YES;
    return NO;
}
@end
@interface AniMenuButton : UIButton
@property(nonatomic,strong) UIImageView* glyph;
@property(nonatomic,strong) UILabel* caption;
@end
@implementation AniMenuButton
-(instancetype)init{
    if((self=[super init])){
        self.clipsToBounds=YES;self.isAccessibilityElement=YES;
        _glyph=[UIImageView new];_glyph.contentMode=UIViewContentModeScaleAspectFit;
        _glyph.userInteractionEnabled=NO;[self addSubview:_glyph];
        _caption=[UILabel new];_caption.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        _caption.adjustsFontSizeToFitWidth=YES;_caption.minimumScaleFactor=.8;_caption.userInteractionEnabled=NO;
        [self addSubview:_caption];
    }return self;
}
@end
@interface MainTabBarController () <UITabBarControllerDelegate>
@property(nonatomic,strong) SearchViewController* feedSearch;
@property(nonatomic,strong) AniFeedViewController* feedController;
@property(nonatomic,strong) UIViewController* searchAction;
@property(nonatomic,strong) UIView* floatingMenu;
@property(nonatomic,strong) AniContinueBanner* continueBanner;
@property(nonatomic,strong) NSMutableArray<LoadableImageView*>* profileAvatars;
@property(nonatomic,strong) NSURL* lastAvatarURL;
@property(nonatomic) NSTimeInterval avatarFetchTime;
@property(nonatomic) BOOL avatarFetchInFlight;
@property(nonatomic,strong) AniGlassView* menuBackground;
@property(nonatomic,strong) AniGlassView* searchBackground;
@property(nonatomic,strong) UIImageView* menuSnowmark;
@property(nonatomic,strong) CAGradientLayer* frostEdge;
@property(nonatomic) BOOL menuVisible;
@property(nonatomic,strong) UIView* activePill;
@property(nonatomic,strong) NSArray<AniMenuButton*>* menuButtons;
@property(nonatomic,strong) UIButton* floatingSearch;
@property(nonatomic) NSInteger visualSelection;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, retain) SearchViewController* main_search_view_controller;
@property(nonatomic, retain) SearchViewController* discover_search_view_controller;
@property(nonatomic, retain) SearchViewController* bookmarks_search_view_controller;
@property(nonatomic, retain) SearchViewController* profile_search_view_controller;
@property(nonatomic, retain) UIBarButtonItem* main_filter_bar_button;
@property(nonatomic, retain) UIBarButtonItem* discover_filter_bar_button;
@property(nonatomic, weak) UINavigationController* current_history_responder_nav_controller;
@property(nonatomic, weak) SearchViewController* current_history_responder_search_view_controller;

@property(nonatomic, retain) ReleasesSearchController* main_releases_search_controller;
@property(nonatomic, retain) ReleasesSearchController* discover_releases_search_controller;
@property(nonatomic, retain) ProfilesSearchController* profiles_search_controller;
@end

@implementation ReleasesSearchController

-(instancetype)initWithQuery:(NSString*)query {
    self = [super init];
    
    _app_data_controller = [AppDataController sharedInstance];
    _api_proxy = [LibanixartApi sharedInstance];
    [self setQuery:query];
    
    return self;
}

-(void)setQuery:(NSString *)query {
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);
    anixart::ReleaseSearchPages::UPtr pages = _api_proxy.api->search().release_search(request, 0);
    
    _view_controller = [[ReleasesViewController alloc] initWithPages:std::move(pages)];
    
    _search_view_controller = [[SearchViewController alloc] initWithContentViewController:_view_controller];
    _search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.release.search.placeholder", "");
    [_search_view_controller setSearchText:query];
    _search_view_controller.data_source = self;
    _search_view_controller.delegate = self;
}

-(UIViewController*)inlineViewControllerForSearchViewController:(SearchViewController*)search_view_controller {
    ReleasesSearchHistoryTableViewController* view_controller = [ReleasesSearchHistoryTableViewController new];
    view_controller.delegate = self;
    return view_controller;
}
-(void)searchViewController:(SearchViewController*)search_view_controller didSearchWithQuery:(NSString*)query {
    [_app_data_controller addSearchHistoryItem:query];
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);
    anixart::ReleaseSearchPages::UPtr pages = _api_proxy.api->search().release_search(request, 0);
        
    [_view_controller setPages:std::move(pages)];
}
-(void)releasesSearchHistoryTableViewController:(ReleasesHistoryTableViewController*)history_table_view_controller didSelectHistoryItem:(NSString*)item_name {
    [_search_view_controller setSearchText:item_name];
    [_search_view_controller endSearching];
    
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(item_name);
    anixart::ReleaseSearchPages::UPtr pages = _api_proxy.api->search().release_search(request, 0);
    
    [_view_controller setPages:std::move(pages)];
}

@end

@implementation ProfilesSearchController

-(instancetype)initWithQuery:(NSString*)query {
    self = [super init];
    
    _app_data_controller = [AppDataController sharedInstance];
    _api_proxy = [LibanixartApi sharedInstance];
    [self setQuery:query];
    
    return self;
}

-(void)setQuery:(NSString *)query {
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);
    anixart::ProfileSearchPages::UPtr pages = _api_proxy.api->search().profile_search(request, 0);
    
    _view_controller = [[ProfilesTableViewController alloc] initWithTableView:[UITableView new] pages:std::move(pages)];
    
    _search_view_controller = [[SearchViewController alloc] initWithContentViewController:_view_controller];
    _search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.profile.search.placeholder", "");
    [_search_view_controller setSearchText:query];
    _search_view_controller.data_source = self;
    _search_view_controller.delegate = self;
}

-(UIViewController*)inlineViewControllerForSearchViewController:(SearchViewController*)search_view_controller {
    return nil;
}
-(void)searchViewController:(SearchViewController*)search_view_controller didSearchWithQuery:(NSString*)query {
    anixart::requests::SearchRequest request;
    request.query = TO_STDSTRING(query);

    [_view_controller setPages:_api_proxy.api->search().profile_search(request, 0)];
}

@end

@implementation MainTabBarController

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _app_data_controller = [AppDataController sharedInstance];
    
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    
    if (@available(iOS 18.0, *)) {
        if ([UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad) {
            self.traitOverrides.horizontalSizeClass = UIUserInterfaceSizeClassCompact;
        }
    }
    
    [self setup];
    [self setupTabs];
    [self setupLayout];
    self.delegate=self;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onDesignChanged:) name:@"AnideluxDesignChanged" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onDesignChanged:) name:UIAccessibilityReduceTransparencyStatusDidChangeNotification object:nil];
}

-(void)setup {
    _main_filter_bar_button = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:@"slider.horizontal.3"] identifier:nil handler:^(UIAction* action) {
        [self onMainFilterBarButtonPressed];
    }]];
    _discover_filter_bar_button = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:@"slider.horizontal.3"] identifier:nil handler:^(UIAction* action) {
        [self onDiscoverFilterBarButtonPressed];
    }]];
}
-(void)setupTabs {
    _main_search_view_controller = [[SearchViewController alloc] initWithContentViewController:[MainViewController new]];
    _main_search_view_controller.data_source = self;
    _main_search_view_controller.delegate = self;
    _main_search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.release.search.placeholder", "");
    _main_search_view_controller.right_bar_button = _main_filter_bar_button;
    
    _discover_search_view_controller = [[SearchViewController alloc] initWithContentViewController:[DiscoverViewController new]];
    _discover_search_view_controller.data_source = self;
    _discover_search_view_controller.delegate = self;
    _discover_search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.release.search.placeholder", "");
    _discover_search_view_controller.right_bar_button = _discover_filter_bar_button;
    
    _bookmarks_search_view_controller = [[SearchViewController alloc] initWithContentViewController:[[ProfileListsPageViewController alloc] initWithMyProfileID]];
    _bookmarks_search_view_controller.data_source = self;
    _bookmarks_search_view_controller.delegate = self;
    _bookmarks_search_view_controller.search_bar_placeholder = NSLocalizedString(@"app.bookmarks.search_bar.placeholder", "");
    

    
    _main_nav_controller = [[AniRootNavigationController alloc] initWithRootViewController:_main_search_view_controller];
    _discover_nav_controller = [[AniRootNavigationController alloc] initWithRootViewController:_discover_search_view_controller];
    _bookmarks_nav_controller = [[AniRootNavigationController alloc] initWithRootViewController:_bookmarks_search_view_controller];

    
    _main_nav_controller.tabBarItem.title = NSLocalizedString(@"app.main_tab_bar.main_tab.title", "");
    _main_nav_controller.tabBarItem.image = [UIImage systemImageNamed:@"house"];
    _main_nav_controller.tabBarItem.selectedImage = [UIImage systemImageNamed:@"house.fill"];
    _discover_nav_controller.tabBarItem.title = NSLocalizedString(@"app.main_tab_bar.discover_tab.title", "");
    _discover_nav_controller.tabBarItem.image = [UIImage systemImageNamed:@"safari"];
    _discover_nav_controller.tabBarItem.selectedImage = [UIImage systemImageNamed:@"safari.fill"];
    _bookmarks_nav_controller.tabBarItem.title = NSLocalizedString(@"app.main_tab_bar.bookmarks_tab.title", "");
    _bookmarks_nav_controller.tabBarItem.image = [UIImage systemImageNamed:@"bookmark"];
    _bookmarks_nav_controller.tabBarItem.selectedImage = [UIImage systemImageNamed:@"bookmark.fill"];


    _feedController=[AniFeedViewController new];
    _feedSearch=[[SearchViewController alloc] initWithContentViewController:_feedController];_feedSearch.data_source=self;_feedSearch.delegate=self;_feedSearch.search_bar_placeholder=@"Поиск загруженных публикаций";
    UINavigationController* feed=[[AniRootNavigationController alloc] initWithRootViewController:_feedSearch];
    feed.tabBarItem=[[UITabBarItem alloc] initWithTitle:@"Лента" image:[UIImage systemImageNamed:@"newspaper"] selectedImage:[UIImage systemImageNamed:@"newspaper.fill"]];
    _searchAction=[UIViewController new];_searchAction.tabBarItem=[[UITabBarItem alloc] initWithTitle:@"Поиск" image:[UIImage systemImageNamed:@"magnifyingglass.circle.fill"] tag:4];
    _profileAvatars=[NSMutableArray arrayWithCapacity:4];
    for(SearchViewController* root in @[_main_search_view_controller,_discover_search_view_controller,_bookmarks_search_view_controller,_feedSearch])[self configureHeader:root];
    [self setViewControllers:@[_main_nav_controller,_discover_nav_controller,_bookmarks_nav_controller,feed,_searchAction]];
    [self applyCompactMenu];
    [self refreshProfileAvatars];
}
-(void)configureHeader:(SearchViewController*)root {
    root.rootBrand=@"Anidelux";
    // iOS 26 can replace independently sized navigation items with an
    // overflow ellipsis when the branded title and filter compete for space.
    // Keep profile/settings/notifications together as ONE compact item.
    UIButton* gear=[UIButton buttonWithType:UIButtonTypeSystem];
    [gear setImage:[UIImage systemImageNamed:@"gearshape"] forState:UIControlStateNormal];
    gear.accessibilityLabel=@"Настройки";
    [gear addTarget:self action:@selector(onSettingsBarButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    UIButton* bell=[UIButton buttonWithType:UIButtonTypeSystem];
    [bell setImage:[UIImage systemImageNamed:@"bell"] forState:UIControlStateNormal];
    bell.accessibilityLabel=@"Уведомления и заявки";
    [bell addTarget:self action:@selector(openRequests) forControlEvents:UIControlEventTouchUpInside];
    UIButton* avatar=[UIButton buttonWithType:UIButtonTypeCustom];
    UIImageView* image=[[UIImageView alloc] initWithImage:AniBrandLogo()?:[UIImage systemImageNamed:@"person.crop.circle"]];
    image.contentMode=UIViewContentModeScaleAspectFill;image.clipsToBounds=YES;image.layer.cornerRadius=17;
    image.userInteractionEnabled=NO;image.translatesAutoresizingMaskIntoConstraints=NO;
    [avatar addSubview:image];
    LoadableImageView* actual=[LoadableImageView new];
    actual.translatesAutoresizingMaskIntoConstraints=NO;actual.contentMode=UIViewContentModeScaleAspectFill;
    actual.clipsToBounds=YES;actual.layer.cornerRadius=17;actual.userInteractionEnabled=NO;
    actual.backgroundColor=UIColor.clearColor;
    [avatar addSubview:actual];[_profileAvatars addObject:actual];
    [NSLayoutConstraint activateConstraints:@[
        [image.widthAnchor constraintEqualToConstant:34],[image.heightAnchor constraintEqualToConstant:34],
        [image.centerXAnchor constraintEqualToAnchor:avatar.centerXAnchor],[image.centerYAnchor constraintEqualToAnchor:avatar.centerYAnchor],
        [actual.widthAnchor constraintEqualToAnchor:image.widthAnchor],[actual.heightAnchor constraintEqualToAnchor:image.heightAnchor],
        [actual.centerXAnchor constraintEqualToAnchor:image.centerXAnchor],[actual.centerYAnchor constraintEqualToAnchor:image.centerYAnchor]
    ]];
    avatar.accessibilityLabel=@"Мой профиль";avatar.accessibilityHint=@"Нажми для открытия профиля; удерживай для дополнительных действий";
    [avatar addTarget:self action:@selector(openProfile) forControlEvents:UIControlEventTouchUpInside];
    [avatar addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(profileMenu:)]];
    UIStackView* actions=[[UIStackView alloc] initWithArrangedSubviews:@[gear,bell,avatar]];
    actions.axis=UILayoutConstraintAxisHorizontal;actions.distribution=UIStackViewDistributionFillEqually;
    actions.spacing=0;actions.frame=CGRectMake(0,0,132,44);
    [actions.widthAnchor constraintEqualToConstant:132].active=YES;
    [actions.heightAnchor constraintEqualToConstant:44].active=YES;
    root.navigationItem.rightBarButtonItems=@[[[UIBarButtonItem alloc] initWithCustomView:actions]];
    if(root==_main_search_view_controller||root==_discover_search_view_controller)root.navigationItem.leftBarButtonItem=root.right_bar_button;
}
-(void)refreshProfileAvatars {
    NSTimeInterval now=NSDate.date.timeIntervalSince1970;
    if(_avatarFetchInFlight||now-_avatarFetchTime<30||!_profileAvatars.count)return;
    _avatarFetchTime=now;_avatarFetchInFlight=YES;
    const auto account=[_app_data_controller getMyProfileID];
    __block NSURL* url=nil;
    __weak MainTabBarController* weakSelf=self;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api){
        auto [profile,isMine]=api->profiles().get_profile(account);
        if(!profile||!isMine)return YES;
        NSString* raw=TO_NSSTRING(profile->avatar_url);url=raw.length?[NSURL URLWithString:raw]:nil;
        return NO;
    } completion:^(BOOL failed){
        MainTabBarController* owner=weakSelf;if(!owner)return;
        owner.avatarFetchInFlight=NO;
        if(failed||account!=[owner.app_data_controller getMyProfileID])return;
        if(!url.host.length||!([url.scheme isEqualToString:@"https"]||[url.scheme isEqualToString:@"http"]))url=nil;
        if(url&&[url isEqual:owner.lastAvatarURL])return;
        owner.lastAvatarURL=url;
        for(LoadableImageView* image in owner.profileAvatars)[image tryLoadImageWithURL:url];
    }];
}
-(void)openCommunityChannel { AniOpenTelegramChannel(); }
-(void)openProfile {
    _profile_search_view_controller=[[SearchViewController alloc] initWithContentViewController:[[ProfileViewController alloc] initWithMyProfile]];
    _profile_search_view_controller.data_source=self;_profile_search_view_controller.delegate=self;_profile_search_view_controller.search_bar_placeholder=@"Поиск пользователей";
    _profile_search_view_controller.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"gearshape"] style:UIBarButtonItemStylePlain target:self action:@selector(onSettingsBarButtonPressed:)];
    [(UINavigationController*)self.selectedViewController pushViewController:_profile_search_view_controller animated:AniAnimationsEnabled()];
}
-(void)clearFeedFilter{[_feedController setFilterQuery:@""];_feedSearch.navigationItem.leftBarButtonItem=nil;}
-(void)openRequests {
    auto id_=[_app_data_controller getMyProfileID];
    ProfilesTableViewController* vc=[[ProfilesTableViewController alloc] initWithTableView:[UITableView new] pages:_api_proxy.api->profiles().friend_requests_in(0)];vc.title=@"Заявки в друзья";
    [(UINavigationController*)self.selectedViewController pushViewController:vc animated:AniAnimationsEnabled()];
}
-(void)profileMenu:(UILongPressGestureRecognizer*)g {
    if(g.state!=UIGestureRecognizerStateBegan)return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Мой профиль" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Открыть профиль" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self openProfile];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Мои друзья" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[(UINavigationController*)self.selectedViewController pushViewController:[[ProfileFriendsViewController alloc] initWithProfileID:[self.app_data_controller getMyProfileID] isMyProfile:YES] animated:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Редактировать" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[(UINavigationController*)self.selectedViewController pushViewController:[SettingsProfileViewController new] animated:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Наш Telegram" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self openCommunityChannel];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:AniAnimationsEnabled() completion:nil];
}
-(UIColor*)pillTint {
    return AniGlassSelectionColor();
}
-(void)setupFloatingMenu {
    if(_floatingMenu)return;
    _floatingMenu=[AniFloatingMenuHost new];_floatingMenu.backgroundColor=UIColor.clearColor;
    _floatingMenu.accessibilityViewIsModal=NO;_floatingMenu.isAccessibilityElement=NO;
    // A real overlay anchored to the viewport, not a reskinned 49-point tabBar.
    _continueBanner=[[AniContinueBanner alloc] initWithHost:nil];[self.view addSubview:_continueBanner];
    [self.view addSubview:_floatingMenu];
    _menuBackground=[[AniGlassView alloc] initWithInteractive:YES];
    [_floatingMenu addSubview:_menuBackground];
    _activePill=[UIView new];_activePill.backgroundColor=[self pillTint];_activePill.layer.cornerCurve=kCACornerCurveContinuous;
    _activePill.userInteractionEnabled=NO;_activePill.isAccessibilityElement=NO;_activePill.clipsToBounds=YES;
    [_menuBackground.contentView addSubview:_activePill];
    // A lightweight frost gradient on the selected highlight is smooth while springing.
    _frostEdge=[CAGradientLayer layer];_frostEdge.colors=@[(id)[UIColor colorWithWhite:1 alpha:.29].CGColor,(id)[UIColor colorWithWhite:1 alpha:.06].CGColor,(id)UIColor.clearColor.CGColor];_frostEdge.locations=@[@0,@.35,@1];
    [_activePill.layer insertSublayer:_frostEdge atIndex:0];
    NSArray<NSString*>* labels=@[@"Главная",@"Обзор",@"Закладки",@"Лента"];
    NSMutableArray<AniMenuButton*>* buttons=[NSMutableArray arrayWithCapacity:4];
    for(NSInteger n=0;n<4;n++){
        AniMenuButton* b=[AniMenuButton new];b.tag=n;b.caption.text=labels[n];b.accessibilityLabel=labels[n];
        b.accessibilityTraits=UIAccessibilityTraitButton;[b addTarget:self action:@selector(floatingTabTapped:) forControlEvents:UIControlEventTouchUpInside];
        [_menuBackground.contentView addSubview:b];[buttons addObject:b];
    }
    _menuButtons=[buttons copy];
    _searchBackground=[[AniGlassView alloc] initWithInteractive:YES];
    [_floatingMenu addSubview:_searchBackground];
    _floatingSearch=[UIButton buttonWithType:UIButtonTypeSystem];
    [_floatingSearch setImage:[UIImage systemImageNamed:@"magnifyingglass" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    _floatingSearch.accessibilityLabel=@"Поиск";[_floatingSearch addTarget:self action:@selector(floatingSearchTapped:) forControlEvents:UIControlEventTouchUpInside];
    [_searchBackground.contentView addSubview:_floatingSearch];
    _menuSnowmark=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"snowflake" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightMedium]]];
    _menuSnowmark.tintColor=[UIColor colorWithRed:.85 green:.93 blue:1 alpha:.9];_menuSnowmark.contentMode=UIViewContentModeScaleAspectFit;
    _menuSnowmark.userInteractionEnabled=NO;_menuSnowmark.isAccessibilityElement=NO;[_menuBackground.contentView addSubview:_menuSnowmark];
    _floatingMenu.accessibilityElements=[_menuButtons arrayByAddingObject:_floatingSearch];
    self.tabBar.accessibilityElementsHidden=YES;self.tabBar.userInteractionEnabled=NO;self.tabBar.alpha=0;
    _visualSelection=-1;
}
-(void)setupLayout {
    self.view.backgroundColor=[AppColorProvider backgroundColor];
    // All five system tab-bar items are invisible under the app-owned menu.
    // The controller remains for native navigation; its bar must not reserve a strip.
    self.tabBar.tintColor=UIColor.clearColor;self.tabBar.unselectedItemTintColor=UIColor.clearColor;
    UITabBarAppearance* appearance=[UITabBarAppearance new];[appearance configureWithTransparentBackground];
    appearance.backgroundColor=UIColor.clearColor;appearance.shadowColor=UIColor.clearColor;appearance.selectionIndicatorTintColor=UIColor.clearColor;
    for(UITabBarItemAppearance* item in @[appearance.stackedLayoutAppearance,appearance.inlineLayoutAppearance,appearance.compactInlineLayoutAppearance]){
        item.normal.iconColor=UIColor.clearColor;
        item.selected.iconColor=UIColor.clearColor;
        item.normal.titleTextAttributes=@{NSForegroundColorAttributeName:UIColor.clearColor};
        item.selected.titleTextAttributes=@{NSForegroundColorAttributeName:UIColor.clearColor};
    }
    self.tabBar.standardAppearance=appearance;if(@available(iOS 15.0,*))self.tabBar.scrollEdgeAppearance=appearance;
    self.tabBar.backgroundColor=UIColor.clearColor;self.tabBar.translucent=YES;
    [self setupFloatingMenu];
    [_menuBackground refreshGlass];[_searchBackground refreshGlass];
    _activePill.backgroundColor=[self pillTint];_floatingSearch.tintColor=[AppColorProvider textColor];
    self.tabBar.accessibilityElementsHidden=YES;self.tabBar.userInteractionEnabled=NO;self.tabBar.alpha=0;
    for(id nav in @[_main_nav_controller,_discover_nav_controller,_bookmarks_nav_controller,self.viewControllers[3]]){
        UINavigationBarAppearance* bar=[UINavigationBarAppearance new];
        BOOL native= AniNativeGlassAvailable()&&!AniReduceTransparency();
        if(AniReduceTransparency()){[bar configureWithOpaqueBackground];bar.backgroundColor=[AppColorProvider backgroundColor];}
        else if(native){[bar configureWithDefaultBackground];}
        else{
            [bar configureWithTransparentBackground];
            bar.backgroundEffect=[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial];
            bar.backgroundColor=[[AppColorProvider backgroundColor] colorWithAlphaComponent:.42];
        }
        bar.shadowColor=UIColor.clearColor;bar.titleTextAttributes=@{NSForegroundColorAttributeName:[AppColorProvider textColor],NSFontAttributeName:[UIFont systemFontOfSize:17 weight:UIFontWeightSemibold]};
        UINavigationBar* navbar=((UINavigationController*)nav).navigationBar;
        navbar.translucent=!AniReduceTransparency();navbar.standardAppearance=bar;
        // The iOS 26 SDK can supply its native scroll-edge glass grouping.
        navbar.scrollEdgeAppearance=native?nil:bar;navbar.compactAppearance=native?nil:bar;
        navbar.tintColor=[AppColorProvider primaryColor];
    }
}
-(void)hideSystemTabBar {
    // Alpha zero alone leaves UIKit's content layout guide shortened by the
    // system bar. Hide it at the controller level so cards can draw to the edge.
    if(@available(iOS 18.0,*)){
        if(!self.isTabBarHidden)[self setTabBarHidden:YES animated:NO];
    }else{
        self.tabBar.hidden=YES;
    }
    self.tabBar.alpha=0;self.tabBar.userInteractionEnabled=NO;
}
-(void)layoutFloatingMenuAnimated:(BOOL)animated {
    if(!_floatingMenu||!_menuButtons.count)return;
    [self hideSystemTabBar];
    CGRect bounds=self.view.bounds;UIEdgeInsets safe=self.view.safeAreaInsets;
    if(self.view.window)safe.bottom=self.view.window.safeAreaInsets.bottom;
    CGFloat w=CGRectGetWidth(bounds),height=CGRectGetHeight(bounds);if(w<1||height<1)return;
    UINavigationController* nav=(UINavigationController*)self.selectedViewController;
    BOOL visible=nav&&nav.topViewController&&(nav.viewControllers.count<=1||!nav.topViewController.hidesBottomBarWhenPushed);
    if(!visible){
        _floatingMenu.hidden=YES;_continueBanner.hidden=YES;_menuVisible=NO;
        if(nav&&nav.additionalSafeAreaInsets.bottom>0){UIEdgeInsets i=nav.additionalSafeAreaInsets;i.bottom=0;nav.additionalSafeAreaInsets=i;}
        return;
    }
    _floatingMenu.hidden=NO;_menuVisible=YES;
    BOOL search=nav.viewControllers.count==1&&[nav.topViewController isKindOfClass:SearchViewController.class];
    CGFloat available=MAX(0.0,w-safe.left-safe.right-20.0);
    CGFloat h=56.0;CGFloat gap=10.0,side=search?h:0.0;
    CGFloat total=MIN(available,search?426.0:344.0);
    CGFloat menuW=MAX(0.0,total-(search?side+gap:0));
    CGFloat x=safe.left+10+MAX(0.0,(available-total)/2.0);
    // Keep the curved glass islands genuinely floating above the home indicator.
    _floatingMenu.frame=CGRectMake(0,MAX(0,height-safe.bottom-h-14),w,h);
    // One continue card on all four root tabs. Only the card and capsule
    // reserve scroll clearance; videos/details retain their existing layouts.
    CGFloat bannerHeight=search?_continueBanner.preferredHeight:0;
    _continueBanner.hidden=bannerHeight<=0;
    _continueBanner.host=nav.topViewController;
    if(bannerHeight>0){
        CGFloat bannerWidth=MIN(MAX(0,w-safe.left-safe.right-24),426);
        CGFloat bannerX=safe.left+MAX(0,(w-safe.left-safe.right-bannerWidth)/2);
        _continueBanner.frame=CGRectMake(bannerX,MAX(0,CGRectGetMinY(_floatingMenu.frame)-bannerHeight-8),bannerWidth,bannerHeight);
        [self.view bringSubviewToFront:_continueBanner];
    }
    if(search)[self refreshProfileAvatars];
    _menuBackground.frame=CGRectMake(x,0,menuW,h);_menuBackground.layer.cornerRadius=h/2.0;
    _searchBackground.frame=CGRectMake(x+menuW+gap,0,side,h);_searchBackground.layer.cornerRadius=h/2.0;_searchBackground.hidden=!search;
    _floatingSearch.frame=_searchBackground.contentView.bounds;_floatingSearch.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    _menuSnowmark.hidden=!AniWinterEnabled()||AniReduceTransparency();_frostEdge.hidden=AniReduceTransparency();
    _menuSnowmark.frame=CGRectMake(menuW-13,1,11,11);
    [_menuBackground.contentView bringSubviewToFront:_menuSnowmark];
    _floatingMenu.accessibilityElements=search?[_menuButtons arrayByAddingObject:_floatingSearch]:_menuButtons;
    // Reserve scroll content/indicator clearance, not a shortened viewport.
    // On older UIKit, account for any residual safe-area reservation rather
    // than doubling it. Native iOS 18+ normally reserves only the system inset.
    UIEdgeInsets extra=nav.additionalSafeAreaInsets;
    CGFloat required=ani_glass::additionalBottomInset(safe.bottom,nav.view.safeAreaInsets.bottom,extra.bottom,h+(bannerHeight>0?bannerHeight+8:0));
    if(fabs(extra.bottom-required)>0.5){extra.bottom=required;nav.additionalSafeAreaInsets=extra;}
    NSInteger selected=(NSInteger)self.selectedIndex;if(selected<0||selected>3)selected=0;
    CGFloat inset=4,inner=MAX(0.0,menuW-2*inset),bh=h-2*inset;
    // Keep the expanded selected caption visible even on narrow screens.
    // The new explicit preference defaults to labeled selection instead of
    // inheriting an old compact preset from earlier releases.
    auto widths=ani_glass::widths(inner,[NSUserDefaults.standardUserDefaults boolForKey:@"ani.design.compact.v2"]);
    BOOL compact=!widths.showCaption;CGFloat target=widths.selected,rest=widths.idle;
    NSArray* normal=@[@"house",@"safari",@"bookmark",@"newspaper"];
    NSArray* filled=@[@"house.fill",@"safari.fill",@"bookmark.fill",@"newspaper.fill"];
    CGRect pill=CGRectZero;
    NSMutableArray<NSValue*>* frames=[NSMutableArray arrayWithCapacity:4];
    CGFloat pos=inset;
    for(NSInteger n=0;n<4;n++){
        CGFloat width=n==selected?target:rest;
        CGRect frame=CGRectMake(pos,inset,width,bh);pos+=width;
        [frames addObject:[NSValue valueWithCGRect:frame]];
        if(n==selected)pill=frame;
        AniMenuButton* button=_menuButtons[n];
        button.glyph.image=[UIImage systemImageNamed:(n==selected?filled[n]:normal[n]) withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:20 weight:n==selected?UIImageSymbolWeightSemibold:UIImageSymbolWeightMedium]];
        button.glyph.tintColor=n==selected?[AppColorProvider textColor]:[AppColorProvider textSecondaryColor];
        button.caption.textColor=[AppColorProvider textColor];
        button.accessibilityTraits=UIAccessibilityTraitButton|(n==selected?UIAccessibilityTraitSelected:0);
    }
    void(^updates)(void)=^{
        self.activePill.frame=pill;self.activePill.layer.cornerRadius=bh/2.0;
        self.frostEdge.frame=CGRectMake(0,0,pill.size.width,bh*.65);
        for(NSInteger n=0;n<4;n++){
            AniMenuButton* button=self.menuButtons[n];CGRect f=[frames[n] CGRectValue];
            // The highlight sits inset, but the touch region spans the whole bar.
            button.frame=CGRectMake(f.origin.x,0,f.size.width,h);
            BOOL expanded=n==selected&&!compact;CGFloat icon=21.0;
            CGFloat labelW=expanded?MIN(MAX(0.0,f.size.width-icon-18.0),ceil([button.caption.text sizeWithAttributes:@{NSFontAttributeName:button.caption.font}].width)+1):0;
            CGFloat start=expanded?MAX(6.0,(f.size.width-icon-6-labelW)/2.0):(f.size.width-icon)/2.0;
            button.glyph.frame=CGRectMake(start,(h-icon)/2.0,icon,icon);
            button.caption.frame=CGRectMake(start+icon+6,0,labelW,h);
            button.caption.hidden=!expanded;button.caption.alpha=expanded?1:0;
            if(expanded){button.caption.numberOfLines=1;button.caption.lineBreakMode=NSLineBreakByClipping;}
            [button bringSubviewToFront:button.caption];
        }
    };
    BOOL doAnimate=animated&&_visualSelection>=0&&AniAnimationsEnabled();
    _visualSelection=selected;
    if(doAnimate)[UIView animateWithDuration:AniMotionDuration(.4) delay:0 usingSpringWithDamping:.78 initialSpringVelocity:.2 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:updates completion:nil];
    else if(!_activePill.layer.animationKeys.count)updates();
    [self.view bringSubviewToFront:_floatingMenu];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];[self layoutFloatingMenuAnimated:NO];
}
-(void)viewDidAppear:(BOOL)animated{
    [super viewDidAppear:animated];[self layoutFloatingMenuAnimated:NO];
}
-(void)floatingTabTapped:(AniMenuButton*)button {
    NSInteger index=button.tag;if(index<0||index>=4||index>=self.viewControllers.count)return;
    UIViewController* vc=self.viewControllers[index];BOOL same=vc==self.selectedViewController;
    if(![self tabBarController:self shouldSelectViewController:vc])return;
    if(same)return;
    // Capture current model frames before changing selected controllers.
    NSMutableArray<NSValue*>* oldFrames=[NSMutableArray array];
    NSMutableArray<NSValue*>* oldGlyphs=[NSMutableArray array];
    NSMutableArray<NSValue*>* oldCaptions=[NSMutableArray array];
    NSMutableArray<NSNumber*>* oldAlphas=[NSMutableArray array];
    for(AniMenuButton* b in _menuButtons){[oldFrames addObject:[NSValue valueWithCGRect:b.frame]];[oldGlyphs addObject:[NSValue valueWithCGRect:b.glyph.frame]];[oldCaptions addObject:[NSValue valueWithCGRect:b.caption.frame]];[oldAlphas addObject:@(b.caption.alpha)];}
    CGRect oldPill=_activePill.frame;NSInteger oldSelection=_visualSelection;
    self.selectedIndex=index;
    if(AniAnimationsEnabled()&&oldSelection>=0&&oldSelection!=index){
        // UIKit can synchronously perform layout on selectedIndex changes.
        // Restore the old positions before starting the visible spring.
        _activePill.frame=oldPill;
        for(NSUInteger i=0;i<oldFrames.count;i++){
            AniMenuButton* b=_menuButtons[i];b.frame=[oldFrames[i] CGRectValue];b.glyph.frame=[oldGlyphs[i] CGRectValue];b.caption.frame=[oldCaptions[i] CGRectValue];b.caption.alpha=oldAlphas[i].doubleValue;
        }
        _visualSelection=oldSelection;
    }
    [self layoutFloatingMenuAnimated:YES];
    [self tabBarController:self didSelectViewController:vc];
}
-(void)floatingSearchTapped:(UIButton*)button {
    [self tabBarController:self shouldSelectViewController:_searchAction];
}
-(void)applyCompactMenu {
    NSArray* labels=@[@"Главная",@"Обзор",@"Закладки",@"Лента",@"Поиск"];
    for(NSUInteger i=0;i<self.viewControllers.count&&i<labels.count;i++){UITabBarItem* item=self.viewControllers[i].tabBarItem;item.title=labels[i];item.accessibilityLabel=labels[i];}
    [self layoutFloatingMenuAnimated:NO];
}
-(void)onDesignChanged:(NSNotification*)n{[self applyCompactMenu];[self setupLayout];[self.view setNeedsLayout];}
-(BOOL)tabBarController:(UITabBarController*)tab shouldSelectViewController:(UIViewController*)vc{
    if(vc==_searchAction){
        UINavigationController* nav=(UINavigationController*)self.selectedViewController;
        if([nav.topViewController isKindOfClass:SearchViewController.class])[(SearchViewController*)nav.topViewController beginSearching];
        return NO;
    }
    if(vc==self.selectedViewController){UINavigationController* nav=(UINavigationController*)vc;if(nav.viewControllers.count>1){[nav popToRootViewControllerAnimated:AniAnimationsEnabled()];return NO;}[self scrollToTop:nav.topViewController.view];}
    return YES;
}
-(void)scrollToTop:(UIView*)view{
    if([view isKindOfClass:UIScrollView.class]){UIScrollView* sv=(UIScrollView*)view;if(sv.contentSize.height>sv.bounds.size.height)[sv setContentOffset:CGPointMake(sv.contentOffset.x,-sv.adjustedContentInset.top) animated:AniAnimationsEnabled()];}
    for(UIView* sub in view.subviews)[self scrollToTop:sub];
}
-(void)tabBarController:(UITabBarController*)tab didSelectViewController:(UIViewController*)vc{
    if(_visualSelection!=(NSInteger)self.selectedIndex)[self layoutFloatingMenuAnimated:YES];
    if(AniAnimationsEnabled()){UISelectionFeedbackGenerator* feedback=[UISelectionFeedbackGenerator new];[feedback selectionChanged];UIView* v=vc.view;v.alpha=.92;[UIView animateWithDuration:AniMotionDuration(.20) animations:^{v.alpha=1;}];}
}

-(UIViewController*)inlineViewControllerForSearchViewController:(SearchViewController*)search_view_controller {
    if (search_view_controller == _main_search_view_controller) {
        _current_history_responder_nav_controller = _main_nav_controller;
        _current_history_responder_search_view_controller = _main_search_view_controller;
        ReleasesSearchHistoryTableViewController* view_controller = [ReleasesSearchHistoryTableViewController new];
        view_controller.delegate = self;
        return view_controller;
    }
    if (search_view_controller == _discover_search_view_controller) {
        _current_history_responder_nav_controller = _discover_nav_controller;
        _current_history_responder_search_view_controller = _discover_search_view_controller;
        ReleasesSearchHistoryTableViewController* view_controller = [ReleasesSearchHistoryTableViewController new];
        view_controller.delegate = self;
        return view_controller;
    }
    if (search_view_controller == _bookmarks_search_view_controller) {
        return nil;
    }
    if (search_view_controller == _profile_search_view_controller) {
        return nil;
    }
    return nil;
}
-(void)searchViewController:(SearchViewController*)search_view_controller didSearchWithQuery:(NSString*)query {
    [search_view_controller setSearchText:@""];
    if(search_view_controller==_feedSearch){[_feedController setFilterQuery:query];_feedSearch.navigationItem.leftBarButtonItem=query.length?[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"xmark.circle"] style:UIBarButtonItemStylePlain target:self action:@selector(clearFeedFilter)]:nil;return;}
    if (search_view_controller == _main_search_view_controller) {
        [_app_data_controller addSearchHistoryItem:query];
        
        // TODO: change
        if (!_main_releases_search_controller) {
            _main_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:query];
        } else {
            [_main_releases_search_controller setQuery:query];
        }
        [search_view_controller.navigationController pushViewController:_main_releases_search_controller.search_view_controller animated:YES];
        return;
    }
    if (search_view_controller == _discover_search_view_controller) {
        [_app_data_controller addSearchHistoryItem:query];
        
        if (!_discover_releases_search_controller) {
            _discover_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:query];
        } else {
            [_discover_releases_search_controller setQuery:query];
        }
        [search_view_controller.navigationController pushViewController:_discover_releases_search_controller.search_view_controller animated:YES];
        return;
    }
    if (search_view_controller == _bookmarks_search_view_controller) {
        if(!query.length)return;
        anixart::requests::SearchRequest request;request.query=TO_STDSTRING(query);
        auto& api=_api_proxy.api->search();
        SegmentedPageViewController* results=[SegmentedPageViewController new];
        [results setPageViewControllers:@[
            [[ReleasesViewController alloc] initWithPages:api.favorite_search(request,0)],
            [[ReleasesViewController alloc] initWithPages:api.history_search(request,0)],
            [[ReleasesViewController alloc] initWithPages:api.profile_list_search(anixart::Profile::ListStatus::Watching,request,0)],
            [[ReleasesViewController alloc] initWithPages:api.profile_list_search(anixart::Profile::ListStatus::Plan,request,0)],
            [[ReleasesViewController alloc] initWithPages:api.profile_list_search(anixart::Profile::ListStatus::Watched,request,0)],
            [[ReleasesViewController alloc] initWithPages:api.profile_list_search(anixart::Profile::ListStatus::HoldOn,request,0)],
            [[ReleasesViewController alloc] initWithPages:api.profile_list_search(anixart::Profile::ListStatus::Dropped,request,0)],
            [[CollectionsCollectionViewController alloc] initWithPages:api.favorite_collection_search(request,0) axis:UICollectionViewScrollDirectionVertical]
        ]];
        [results setSegmentTitles:@[@"Избранное",@"История",@"Смотрю",@"В планах",@"Просмотрено",@"Отложено",@"Брошено",@"Коллекции"]];
        results.title=query;
        [search_view_controller.navigationController pushViewController:results animated:YES];
        return;
    }
    if (search_view_controller == _profile_search_view_controller) {
        if (!_profiles_search_controller) {
            _profiles_search_controller = [[ProfilesSearchController alloc] initWithQuery:query];
        } else {
            [_profiles_search_controller setQuery:query];
        }
        [search_view_controller.navigationController pushViewController:_profiles_search_controller.search_view_controller animated:YES];
        return;
    }
}
-(void)releasesSearchHistoryTableViewController:(ReleasesSearchHistoryTableViewController*)search_history_table_view_controller didSelectHistoryItem:(NSString*)item_name {
    [_current_history_responder_search_view_controller setSearchText:@""];
    [_current_history_responder_search_view_controller endSearching];
    
    if (_current_history_responder_search_view_controller == _main_search_view_controller) {
        // TODO: change
        if (!_main_releases_search_controller) {
            _main_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:item_name];
        } else {
            [_main_releases_search_controller setQuery:item_name];
        }
        [_current_history_responder_search_view_controller.navigationController pushViewController:_main_releases_search_controller.search_view_controller animated:YES];
        return;
    }
    if (_current_history_responder_search_view_controller == _discover_search_view_controller) {
        // TODO: change
        if (!_discover_releases_search_controller) {
            _discover_releases_search_controller = [[ReleasesSearchController alloc] initWithQuery:item_name];
        } else {
            [_discover_releases_search_controller setQuery:item_name];
        }
        [_current_history_responder_search_view_controller.navigationController pushViewController:_discover_releases_search_controller.search_view_controller animated:YES];
        return;
    }
}
-(void)onMainFilterBarButtonPressed {
    [_main_search_view_controller endSearching];
    MainViewController* home=(MainViewController*)_main_search_view_controller.content_view_controller;
    UIViewController* filters=[home isShowingRecommendations]?[[FilterViewController alloc] initWithRecommendationPreferences]:[FilterViewController new];
    [_main_nav_controller pushViewController:filters animated:YES];
}
-(void)onDiscoverFilterBarButtonPressed {
    [_discover_search_view_controller endSearching];
    [_discover_nav_controller pushViewController:[FilterViewController new] animated:YES];
}
-(IBAction)onSettingsBarButtonPressed:(id)sender {
    UINavigationController* nav_controller = self.selectedViewController;
    [nav_controller pushViewController:[SettingsViewController new] animated:YES];
}

@end
