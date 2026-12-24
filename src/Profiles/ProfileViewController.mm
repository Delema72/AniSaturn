//
//  ProfileViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 28.08.2024.
//

#import <Foundation/Foundation.h>
#import "ProfileViewController.h"
#import "SettingsProfileViewController.h"
#import "AppColor.h"
#import "AniDesign.h"
#import "AniCommunityLinks.h"
#import "LoadableView.h"
#import "LibanixartApi.h"
#import "AppDataController.h"
#import "StringCvt.h"
#import "TimeCvt.h"
#import "ProfileListsView.h"
#import "DynamicTableView.h"
#import "ProfileFriendsViewController.h"
#import "ReleaseViewController.h"
#import "SharedRunningData.h"
#import "CommentsTableViewController.h"
#import "SegmentedPageViewController.h"
#import "CommentRepliesViewController.h"
#import "CollectionsCollectionViewController.h"
#import "ReleasesTableViewController.h"
#import "NamedSectionView.h"
#import "ReleasesHistoryTableViewController.h"
#import "PlayerViewController.h"
#import "CenteredCollectionViewFlowLayout.h"
#import "ReleasesVotesTableViewController.h"
#import "ReleasesViewController.h"
#import "ProfileListsPageViewController.h"
#import "NamedSectionsStackView.h"
#import "AniSocialLists.h"
#import "AniAccountParity.h"
#import "AniAccountRequests.h"
#import "AniShowcaseView.h"

@class ProfileStatsBlockView;
@class ProfileActionsView;

@protocol ProfileStatsBlockViewDelegate <NSObject>
-(void)didCommentsPressedForProfileStatsBlockView:(ProfileStatsBlockView*)profile_stats_block_view;
-(void)didVideosPressedForProfileStatsBlockView:(ProfileStatsBlockView*)profile_stats_block_view;
-(void)didCollectionsPressedForProfileStatsBlockView:(ProfileStatsBlockView*)profile_stats_block_view;
-(void)didFriendsPressedForProfileStatsBlockView:(ProfileStatsBlockView*)profile_stats_block_view;
@end

@protocol ProfileActionViewDelegate <NSObject>
-(void)didEditPressedForProfileActionsView:(ProfileActionsView*)profile_actions_view;
-(void)didMessagePressedForProfileActionsView:(ProfileActionsView*)profile_actions_view;
-(void)didAddToFriendsPressedForProfileActionsView:(ProfileActionsView*)profile_actions_view;
-(void)didRemoveFromFriendsPressedForProfileActionsView:(ProfileActionsView*)profile_actions_view;
-(void)didCancelFriendRequestPressedForProfileActionsView:(ProfileActionsView*)profile_actions_view;
-(void)didAcceptFriendRequestPressedForProfileActionsView:(ProfileActionsView*)profile_actions_view;
-(void)didRejectFriendRequestPressedForProfileActionsView:(ProfileActionsView*)profile_actions_view;
@end

@interface ProfileStatsButton : UIButton
@property(nonatomic, retain, readonly) NSString* name;
@property(nonatomic, readonly) NSInteger count;
@property(nonatomic, retain) UILabel* count_label;
@property(nonatomic, retain) UILabel* name_label;
@property(nonatomic, strong) UIImageView* metric_icon;

-(void)setMetricSymbol:(NSString*)symbol;
-(instancetype)initWithName:(NSString*)name count:(NSInteger)count;
-(void)setCount:(NSInteger)count;
@end

@interface ProfileStatsBlockView : UIView {
    anixart::Profile::Ptr _profile;
}
@property(nonatomic, weak) id<ProfileStatsBlockViewDelegate> delegate;
@property(nonatomic, retain) UIStackView* stats_stack_view;
@property(nonatomic, retain) ProfileStatsButton* comment_count_stat_button;
@property(nonatomic, retain) ProfileStatsButton* video_count_stat_button;
@property(nonatomic, retain) ProfileStatsButton* collection_count_stat_button;
@property(nonatomic, retain) ProfileStatsButton* friend_count_stat_button;

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile;

-(void)setProfile:(anixart::Profile::Ptr)profile;
@end

@interface ProfileRolesViewCollectionViewCell : UICollectionViewCell
@property(nonatomic, retain) UILabel* name_label;

+(NSString*)getIdentifier;

-(void)setColor:(UIColor*)color;
-(void)setName:(NSString*)name;

@end

@interface ProfileRolesView : UIView <UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout> {
    anixart::Profile::Ptr _profile;
}
@property(nonatomic, retain) UICollectionView* roles_collection_view;

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile;

-(void)setProfile:(anixart::Profile::Ptr)profile;

@end

@interface ProfileActionsView : UIView {
    anixart::Profile::Ptr _profile;
    bool _is_my_profile;
    anixart::Profile::FriendStatus _friend_status;
}
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, weak) id<ProfileActionViewDelegate> delegate;
@property(nonatomic, retain, readonly) NSArray<UIButton*>* action_buttons;
@property(nonatomic, retain) UIStackView* actions_stack_view;

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile isMyProfile:(BOOL)is_my_profile;

-(void)setProfile:(anixart::Profile::Ptr)profile isMyProfile:(BOOL)is_my_profile;
-(void)updateActions;
@end

@interface ReleasesVotesViewController : ReleasesViewController

@end

@interface ProfileWatchDynamicsViewCollectionViewCell : UICollectionViewCell
@property(nonatomic, retain) UILabel* count_label;
@property(nonatomic, retain) UIView* indicator_container_view;
@property(nonatomic, retain) UIView* indicator_wrapper_view;
@property(nonatomic, retain) UIView* indicator_view;
@property(nonatomic, retain) UILabel* time_label;
@property(nonatomic, retain) NSLayoutConstraint* indicator_height_constraint;

+(NSString*)getIdentifier;

-(void)setCount:(NSInteger)count totalCount:(NSInteger)total_count;
-(void)setTime:(NSString*)time;
@end

@interface ProfileWatchDynamicsView : UIView <UICollectionViewDataSource, UICollectionViewDelegate> {
    anixart::Profile::Ptr _profile;
    int64_t _max_dynamic_count;
}
@property(nonatomic, retain) UICollectionView* dynamics_collection_view;

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile;

-(void)setProfile:(anixart::Profile::Ptr)profile;
@end

@interface ProfileViewController () <ProfileStatsBlockViewDelegate, ProfileActionViewDelegate, CommentsTableViewControllerDelegate, LoadableViewDelegate> {
    anixart::ProfileID _profile_id;
    anixart::Profile::Ptr _profile;
    bool _is_my_profile;
}
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, strong) AppDataController* app_data_controller;
@property(nonatomic, retain) LoadableView* loading_view;
@property(nonatomic, retain) UIScrollView* scroll_view;
@property(nonatomic, retain) UIStackView* content_stack_view;
@property(nonatomic, retain) UIRefreshControl* refresh_control;
@property(nonatomic) BOOL is_ui_inited;

@property(nonatomic, retain) LoadableImageView* avatar_image_view;
@property(nonatomic, retain) UILabel* username_label;
@property(nonatomic, retain) UILabel* custom_status_label;
@property(nonatomic, retain) ProfileRolesView* roles_view;
@property(nonatomic, retain) UILabel* status_label;
@property(nonatomic,strong) UILabel* memberLabel;
@property(nonatomic,strong) UILabel* summaryLabel;
@property(nonatomic,strong) UIView* summaryCard;
@property(nonatomic,strong) UIStackView* summaryBar;
@property(nonatomic,strong) UIScrollView* showcaseTabs;
@property(nonatomic,strong) UIStackView* showcaseRow;
@property(nonatomic,strong) NSArray<UIButton*>* tabButtons;
@property(nonatomic,strong) UILabel* previewLabel;
@property(nonatomic,strong) UIButton* previewAction;
@property(nonatomic,strong) UIStackView* previewCard;
@property(nonatomic) NSInteger activeSection,lastPinned;
@property(nonatomic,strong) NSArray* sectionOrder;
@property(nonatomic,strong) NSDictionary* rawProfile;
@property(nonatomic,strong) AniShowcaseView* showcaseContent;
@property(nonatomic,strong) NSDictionary* badgePreview;
@property(nonatomic) BOOL loadingBadgePreview;
@property(nonatomic,strong) LoadableImageView* profileCover;
@property(nonatomic,strong) UIButton* friendsButton;
@property(nonatomic, retain) UIButton* action_button;

@property(nonatomic, retain) ProfileStatsBlockView* stats_view;
@property(nonatomic, retain) ProfileActionsView* actions_view;
@property(nonatomic, retain) ProfileListsView* lists_view;
@property(nonatomic, retain) RelativeNamedSectionView* lists_section_view;
@property(nonatomic, retain) ReleasesVotesTableViewController* votes_view_controller;
@property(nonatomic, retain) RelativeNamedSectionView* votes_section_view;
@property(nonatomic, retain) ProfileWatchDynamicsView* watch_dynamics_view;
@property(nonatomic, retain) RelativeNamedSectionView* watch_dynamics_section_view;
@property(nonatomic, retain) ReleasesHistoryTableViewController* history_view_controller;
@property(nonatomic) BOOL historyNeedsRefresh;
@property(nonatomic, retain) RelativeNamedSectionView* history_section_view;
@property(nonatomic, retain) NamedSectionsStackView* named_sections_view;


@end

@implementation ProfileStatsButton

-(instancetype)initWithName:(NSString*)name {
    self = [super init];
    
    _name = name;
    [self setup];
    [self setupLayout];
    
    return self;
}

-(instancetype)initWithName:(NSString*)name count:(NSInteger)count {
    self = [self initWithName:name];
    
    [self setCount:count];
    
    return self;
}

-(void)setup {
    _count_label = [UILabel new];
    _count_label.text = [@(_count) stringValue];
    _count_label.textAlignment = NSTextAlignmentCenter;
    _count_label.userInteractionEnabled = NO;
    _name_label = [UILabel new];
    _name_label.text = _name;
    _name_label.textAlignment = NSTextAlignmentCenter;
    _name_label.userInteractionEnabled = NO;
    _name_label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    _name_label.adjustsFontForContentSizeCategory = YES;
    _name_label.adjustsFontSizeToFitWidth = YES;
    _name_label.minimumScaleFactor = .85;
    _name_label.numberOfLines = 2;
    _count_label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleTitle2]
        scaledFontForFont:[UIFont monospacedDigitSystemFontOfSize:22 weight:UIFontWeightSemibold]];
    _count_label.adjustsFontForContentSizeCategory = YES;
    _count_label.adjustsFontSizeToFitWidth = YES;
    _count_label.minimumScaleFactor = .75;
    _metric_icon = [UIImageView new];
    _metric_icon.contentMode = UIViewContentModeScaleAspectFit;
    _metric_icon.tintColor = [AppColorProvider primaryColor];
    _metric_icon.translatesAutoresizingMaskIntoConstraints = NO;
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = _name;
    self.accessibilityValue = [@(_count) stringValue];
    self.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(11, 6, 11, 6);
    [self addSubview:_metric_icon];
    [self addSubview:_count_label];
    [self addSubview:_name_label];
    
    _count_label.translatesAutoresizingMaskIntoConstraints = NO;
    _name_label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_metric_icon.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_metric_icon.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [_metric_icon.widthAnchor constraintEqualToConstant:18],
        [_metric_icon.heightAnchor constraintEqualToConstant:18],
        [_count_label.topAnchor constraintEqualToAnchor:_metric_icon.bottomAnchor constant:4],
        [_count_label.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_count_label.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        
        [_name_label.topAnchor constraintEqualToAnchor:_count_label.bottomAnchor constant:5],
        [_name_label.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_name_label.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_name_label.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}

-(void)setupLayout {
    AniStyleCard(self,20);
    _count_label.textColor = [AppColorProvider textColor];
    _name_label.textColor = [AppColorProvider textSecondaryColor];
}

-(void)setMetricSymbol:(NSString*)symbol {
    _metric_icon.image = [UIImage systemImageNamed:symbol];
}
-(void)setCount:(NSInteger)count {
    _count = count;
    _count_label.text = [@(count) stringValue];
    self.accessibilityValue = _count_label.text;
}

@end

@implementation ProfileStatsBlockView

-(instancetype)init {
    self = [super init];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile {
    self = [self init];
    
    [self setProfile:profile];
    
    return self;
}

-(void)setup {
    _stats_stack_view = [UIStackView new];
    _stats_stack_view.axis = UILayoutConstraintAxisVertical;
    _stats_stack_view.distribution = UIStackViewDistributionFill;
    _stats_stack_view.spacing=8;
    _stats_stack_view.alignment = UIStackViewAlignmentFill;
    
    _comment_count_stat_button = [[ProfileStatsButton alloc] initWithName:NSLocalizedString(@"app.profile.stats_block.comment_count.name", "")];
    [_comment_count_stat_button addTarget:self action:@selector(onCommentsStatButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _comment_count_stat_button.layer.cornerRadius = 15;
    
    _video_count_stat_button = [[ProfileStatsButton alloc] initWithName:NSLocalizedString(@"app.profile.stats_block.video_count.name", "")];
    [_video_count_stat_button addTarget:self action:@selector(onVideosStatButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _video_count_stat_button.layer.cornerRadius = 15;
    
    _collection_count_stat_button = [[ProfileStatsButton alloc] initWithName:NSLocalizedString(@"app.profile.stats_block.collection_count.name", "")];
    [_collection_count_stat_button addTarget:self action:@selector(onCollectionsStatButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _collection_count_stat_button.layer.cornerRadius = 15;
    
    _friend_count_stat_button = [[ProfileStatsButton alloc] initWithName:NSLocalizedString(@"app.profile.stats_block.friend_count.name", "")];
    [_friend_count_stat_button addTarget:self action:@selector(onFriendsStatButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _friend_count_stat_button.layer.cornerRadius = 15;
    
    [_comment_count_stat_button setMetricSymbol:@"bubble.left"];
    [_video_count_stat_button setMetricSymbol:@"play.rectangle"];
    [_collection_count_stat_button setMetricSymbol:@"square.stack"];
    [_friend_count_stat_button setMetricSymbol:@"person.2"];
    [self addSubview:_stats_stack_view];
    for(NSArray<ProfileStatsButton*>* items in @[
        @[_comment_count_stat_button,_video_count_stat_button],
        @[_collection_count_stat_button,_friend_count_stat_button]
    ]) {
        UIStackView* row=[[UIStackView alloc] initWithArrangedSubviews:items];
        row.axis=UILayoutConstraintAxisHorizontal;
        row.distribution=UIStackViewDistributionFillEqually;
        row.spacing=8;
        [_stats_stack_view addArrangedSubview:row];
    }
    
    _stats_stack_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_stats_stack_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_stats_stack_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_stats_stack_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_stats_stack_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor],
    ]];
}
-(void)setupLayout {

}

-(void)setProfile:(anixart::Profile::Ptr)profile {
    _profile = profile;
    
    [_comment_count_stat_button setCount:_profile->comment_count];
    [_video_count_stat_button setCount:_profile->video_count];
    [_collection_count_stat_button setCount:_profile->collection_count];
    [_friend_count_stat_button setCount:_profile->friend_count];
}

-(IBAction)onCommentsStatButtonPressed:(UIButton*)sender {
    [_delegate didCommentsPressedForProfileStatsBlockView:self];
}
-(IBAction)onVideosStatButtonPressed:(UIButton*)sender {
    [_delegate didVideosPressedForProfileStatsBlockView:self];
}
-(IBAction)onCollectionsStatButtonPressed:(UIButton*)sender {
    [_delegate didCollectionsPressedForProfileStatsBlockView:self];
}
-(IBAction)onFriendsStatButtonPressed:(UIButton*)sender {
    [_delegate didFriendsPressedForProfileStatsBlockView:self];
}
@end

@implementation ProfileRolesViewCollectionViewCell

+(NSString*)getIdentifier {
    return @"ProfileRolesViewCollectionViewCell";
}

-(instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    
    [self setup];
    [self setupLayout];
    
    return self;
}
-(void)setup {
    self.contentView.clipsToBounds = YES;
    self.contentView.layer.cornerRadius = 8;
    
    _name_label = [UILabel new];
    
    [self.contentView addSubview:_name_label];
    
    _name_label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_name_label.topAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.topAnchor],
        [_name_label.leadingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.leadingAnchor],
        [_name_label.trailingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.trailingAnchor],
        [_name_label.heightAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.heightAnchor],
        [_name_label.bottomAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.bottomAnchor]
    ]];
}
-(void)setupLayout {
    
}

-(void)setColor:(UIColor*)color {
    self.contentView.backgroundColor = color;
}
-(void)setName:(NSString*)name {
    _name_label.text = name;
}

-(UICollectionViewLayoutAttributes*)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)layout_attributes {
    UICollectionViewLayoutAttributes* attributes = [super preferredLayoutAttributesFittingAttributes:layout_attributes];
    return attributes;
}

@end

@implementation ProfileRolesView

-(instancetype)init {
    self = [super init];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile {
    self = [self init];
    
    [self setProfile:profile];
    
    return self;
}

-(void)setup {
    CenteredCollectionViewFlowLayout* layout = [CenteredCollectionViewFlowLayout new];
    layout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    layout.estimatedItemSize = UICollectionViewFlowLayoutAutomaticSize;
    _roles_collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    _roles_collection_view.backgroundColor = UIColor.clearColor;
    [_roles_collection_view registerClass:ProfileRolesViewCollectionViewCell.class forCellWithReuseIdentifier:[ProfileRolesViewCollectionViewCell getIdentifier]];
    _roles_collection_view.dataSource = self;
    _roles_collection_view.delegate = self;
    
    [self addSubview:_roles_collection_view];
    
    _roles_collection_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_roles_collection_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_roles_collection_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_roles_collection_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_roles_collection_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor],
    ]];
}
-(void)setupLayout {
    
}

-(UIColor*)getRoleColorFromHEX:(NSString*)hex_color_string {
    NSScanner* scanner = [NSScanner scannerWithString:hex_color_string];
    uint64_t hex_color;
    if (![scanner scanHexLongLong:&hex_color]) {
        return nil;
    }
    
    int red = (hex_color >> 16) & 0xFF;
    int green = (hex_color >> 8) & 0xFF;
    int blue = hex_color & 0xFF;
    return [UIColor colorWithRed:(red / 255.) green:(green / 255.) blue:(blue / 255.) alpha:1.0];
}

-(NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collection_view {
    return 1;
}
-(NSInteger)collectionView:(UICollectionView *)collection_view numberOfItemsInSection:(NSInteger)section {
    if (!_profile) {
        return 0;
    }
    return _profile->roles.size();
}

// this prevents warnings about cells size
-(CGSize)collectionView:(UICollectionView *)collection_view layout:(UICollectionViewLayout *)collection_view_layout sizeForItemAtIndexPath:(NSIndexPath *)index_path {
    return CGSizeMake(collection_view.bounds.size.width, collection_view.bounds.size.height);
}

-(UICollectionViewCell*)collectionView:(UICollectionView *)collection_view cellForItemAtIndexPath:(NSIndexPath *)index_path {
    ProfileRolesViewCollectionViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[ProfileRolesViewCollectionViewCell getIdentifier] forIndexPath:index_path];
    NSInteger index = index_path.row;
    anixart::Role::Ptr role = _profile->roles[index];
    
    [cell setColor:[self getRoleColorFromHEX:TO_NSSTRING(role->color)]];
    [cell setName:TO_NSSTRING(role->name)];
    
    return cell;
}

-(void)setProfile:(anixart::Profile::Ptr)profile {
    _profile = profile;
    [_roles_collection_view reloadData];
}

@end

@implementation ProfileActionsView

-(instancetype)init {
    self = [super init];
    
    _app_data_controller = [AppDataController sharedInstance];
    [self setup];
    [self setupLayout];
    
    return self;
}

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile isMyProfile:(BOOL)is_my_profile {
    self = [self init];
    
    [self setProfile:profile isMyProfile:is_my_profile];
    
    return self;
}

-(void)setup {
    _actions_stack_view = [UIStackView new];
    _actions_stack_view.axis = UILayoutConstraintAxisHorizontal;
    _actions_stack_view.distribution = UIStackViewDistributionFillEqually;
    _actions_stack_view.alignment = UIStackViewAlignmentFill;
    _actions_stack_view.spacing = 8;
    
    [self addSubview:_actions_stack_view];
    
    _actions_stack_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_actions_stack_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_actions_stack_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_actions_stack_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_actions_stack_view.heightAnchor constraintEqualToConstant:50],
        [_actions_stack_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}
-(void)setupLayout {
    [self setupActionsLayout];
}
-(void)setupActionsLayout {
    for (UIButton* button : _action_buttons) {
        button.backgroundColor = [AppColorProvider primaryColor];
    }
}

-(NSArray<UIButton*>*)makeActionButtons {
    if (_friend_status == anixart::Profile::FriendStatus::NotFriends) {
        UIButton* add_to_friends_button = [UIButton new];
        [add_to_friends_button setTitle:NSLocalizedString(@"app.profile.actions.add_to_friends_button.title", "") forState:UIControlStateNormal];
        [add_to_friends_button addTarget:self action:@selector(onAddToFriendsButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
        add_to_friends_button.layer.cornerRadius = 8.0;
        return @[add_to_friends_button];
    }
    else if (_friend_status == anixart::Profile::FriendStatus::Friends) {
        // TODO: add message button. Maybe useless button? ;)
        UIButton* remove_from_friends_button = [UIButton new];
        [remove_from_friends_button setTitle:NSLocalizedString(@"app.profile.actions.remove_from_friends.title", "") forState:UIControlStateNormal];
        [remove_from_friends_button addTarget:self action:@selector(onRemoveFromFriendsButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
        remove_from_friends_button.layer.cornerRadius = 8.0;
        return @[remove_from_friends_button];
    }
    else if (_friend_status == anixart::Profile::FriendStatus::SendedRequest) {
        UIButton* cancel_friend_request_button = [UIButton new];
        [cancel_friend_request_button setTitle:NSLocalizedString(@"app.profile.actions.cancel_friend_request_button.title", "") forState:UIControlStateNormal];
        [cancel_friend_request_button addTarget:self action:@selector(onCancelFriendRequestButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
        cancel_friend_request_button.layer.cornerRadius = 8.0;
        return @[cancel_friend_request_button];
    }
    else if (_friend_status == anixart::Profile::FriendStatus::RecievedRequest) {
        UIButton* accept_friend_request_button = [UIButton new];
        [accept_friend_request_button setTitle:NSLocalizedString(@"app.profile.actions.accept_friend_request_button.title", "") forState:UIControlStateNormal];
        [accept_friend_request_button addTarget:self action:@selector(onAcceptFriendRequestButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
        accept_friend_request_button.layer.cornerRadius = 8.0;
        UIButton* reject_friend_request_button = [UIButton new];
        [reject_friend_request_button setTitle:NSLocalizedString(@"app.profile.actions.reject_friend_request_button.title", "") forState:UIControlStateNormal];
        [reject_friend_request_button addTarget:self action:@selector(onRejectFriendRequestButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
        reject_friend_request_button.layer.cornerRadius = 8.0;
        return @[accept_friend_request_button, reject_friend_request_button];
    }
    return @[];
}

-(void)setProfile:(anixart::Profile::Ptr)profile isMyProfile:(BOOL)is_my_profile {
    _profile = profile;
    _is_my_profile = is_my_profile;
    [self setFriendStatus:_profile->get_friend_status_to([_app_data_controller getMyProfileID])];
}

-(void)setFriendStatus:(anixart::Profile::FriendStatus)friend_status {
    // TODO: just update buttons title and action
    _friend_status = friend_status;
    [self updateActions];
}

-(void)updateActions {
    if (_action_buttons) {
        for (UIButton* button : _action_buttons) {
            [button removeFromSuperview];
            [_actions_stack_view removeArrangedSubview:button];
        }
    }
    
    _action_buttons = [self makeActionButtons];
    for (UIButton* button : _action_buttons) {
        [_actions_stack_view addArrangedSubview:button];
    }
    [self setupActionsLayout];
}

-(IBAction)onEditButtonPressed:(UIButton*)sender {
    [_delegate didEditPressedForProfileActionsView:self];
}
-(IBAction)onAddToFriendsButtonPressed:(UIButton*)sender {
    [_delegate didAddToFriendsPressedForProfileActionsView:self];
}
-(IBAction)onRemoveFromFriendsButtonPressed:(UIButton*)sender {
    [_delegate didRemoveFromFriendsPressedForProfileActionsView:self];
}
-(IBAction)onCancelFriendRequestButtonPressed:(UIButton*)sender {
    [_delegate didCancelFriendRequestPressedForProfileActionsView:self];
}
-(IBAction)onAcceptFriendRequestButtonPressed:(UIButton*)sender {
    [_delegate didAcceptFriendRequestPressedForProfileActionsView:self];
}
-(IBAction)onRejectFriendRequestButtonPressed:(UIButton*)sender {
    [_delegate didRejectFriendRequestPressedForProfileActionsView:self];
}
@end

@implementation ReleasesVotesViewController

-(UIViewController<PageableDataProviderDelegate>*)getTableViewControllerWithDataProvider:(ReleasesPageableDataProvider*)data_provider {
    return [[ReleasesVotesTableViewController alloc] initWithTableView:[UITableView new] releasesPageableDataProvider:data_provider];
}

@end

@implementation ProfileWatchDynamicsViewCollectionViewCell

static const NSInteger PROFILE_WATCH_DYNAMICS_CELL_TIME_LABEL_HEIGHT = 30;
static const NSInteger PROFILE_WATCH_DYNAMICS_CELL_COUNT_LABEL_HEIGHT = 30;

+(NSString*)getIdentifier {
    return @"ProfileWatchDynamicsViewCollectionViewCell";
}
-(instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    
    [self setup];
    [self setupLayout];
    
    return self;
}
-(void)setup {
    self.backgroundColor = UIColor.clearColor;
    self.contentView.backgroundColor = UIColor.clearColor;
    _count_label = [UILabel new];
    _count_label.textAlignment = NSTextAlignmentCenter;
    
    _indicator_container_view = [UIView new];
    _indicator_container_view.clipsToBounds = YES;

    _indicator_view = [UIView new];
    _indicator_view.layer.cornerRadius = 8;
    _indicator_view.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    
    _time_label = [UILabel new];
    _time_label.font = [UIFont systemFontOfSize:12];
    _time_label.transform = CGAffineTransformMakeRotation(-70 * (M_PI / 180));
    
    [self addSubview:_indicator_container_view];
    [self addSubview:_time_label];
    [self addSubview:_count_label];
    [_indicator_container_view addSubview:_indicator_view];
    
    _count_label.translatesAutoresizingMaskIntoConstraints = NO;
    _indicator_container_view.translatesAutoresizingMaskIntoConstraints = NO;
    _indicator_wrapper_view.translatesAutoresizingMaskIntoConstraints = NO;
    _indicator_view.translatesAutoresizingMaskIntoConstraints = NO;
    _time_label.translatesAutoresizingMaskIntoConstraints = NO;
    _indicator_height_constraint = nil;
    [NSLayoutConstraint activateConstraints:@[
        [_indicator_container_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor constant:(PROFILE_WATCH_DYNAMICS_CELL_COUNT_LABEL_HEIGHT + 5)], // + offset
        [_indicator_container_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_indicator_container_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_indicator_container_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor constant:-(PROFILE_WATCH_DYNAMICS_CELL_COUNT_LABEL_HEIGHT + 10)], // + top and bottom offset
        
        [_count_label.topAnchor constraintGreaterThanOrEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_count_label.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_count_label.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_count_label.bottomAnchor constraintEqualToAnchor:_indicator_view.topAnchor constant:-5],
        
        [_indicator_view.topAnchor constraintGreaterThanOrEqualToAnchor:_indicator_container_view.topAnchor],
        [_indicator_view.leadingAnchor constraintEqualToAnchor:_indicator_container_view.leadingAnchor],
        [_indicator_view.trailingAnchor constraintEqualToAnchor:_indicator_container_view.trailingAnchor],
        [_indicator_view.bottomAnchor constraintEqualToAnchor:_indicator_container_view.bottomAnchor],
        
        [_time_label.topAnchor constraintEqualToAnchor:_indicator_container_view.bottomAnchor constant:5],
        [_time_label.heightAnchor constraintEqualToConstant:PROFILE_WATCH_DYNAMICS_CELL_TIME_LABEL_HEIGHT],
        [_time_label.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor constant:-5]
    ]];
}
-(void)setupLayout {
    _count_label.textColor = [AppColorProvider textColor];
    _indicator_view.backgroundColor = [AppColorProvider primaryColor];
    _time_label.textColor = [AppColorProvider textSecondaryColor];
}

-(void)setCount:(NSInteger)count totalCount:(NSInteger)total_count {
    if (_indicator_height_constraint) {
        _indicator_height_constraint.active = NO;
    }
    _indicator_height_constraint = [_indicator_view.heightAnchor constraintEqualToAnchor:_indicator_container_view.heightAnchor multiplier:(static_cast<double>(count) / MAX(total_count, 1))];
    _indicator_height_constraint.active = YES;
    
    _count_label.text = [@(count) stringValue];
}
-(void)setTime:(NSString*)time {
    _time_label.text = time;
    [_time_label sizeToFit];
}

@end

@implementation ProfileWatchDynamicsView

static size_t PROFILE_WATCH_DYNAMICS_COLLECTION_VIEW_HEIGHT = 200;

-(instancetype)init {
    self = [super init];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile {
    self = [self init];
    
    _profile = profile;
    [self calcMaxDynamicCount];
    
    return self;
}

-(void)setup {
    UICollectionViewFlowLayout* dynamics_collection_layout = [UICollectionViewFlowLayout new];
    dynamics_collection_layout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    _dynamics_collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:dynamics_collection_layout];
    // UIKit's opaque default would cover the selected palette of the section card.
    self.backgroundColor = UIColor.clearColor;
    _dynamics_collection_view.backgroundColor = UIColor.clearColor;
    [_dynamics_collection_view registerClass:ProfileWatchDynamicsViewCollectionViewCell.class forCellWithReuseIdentifier:[ProfileWatchDynamicsViewCollectionViewCell getIdentifier]];
    _dynamics_collection_view.dataSource = self;
    _dynamics_collection_view.delegate = self;
    _dynamics_collection_view.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    
    [self addSubview:_dynamics_collection_view];
    
    _dynamics_collection_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_dynamics_collection_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_dynamics_collection_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_dynamics_collection_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_dynamics_collection_view.heightAnchor constraintEqualToConstant:PROFILE_WATCH_DYNAMICS_COLLECTION_VIEW_HEIGHT],
        [_dynamics_collection_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}
-(void)setupLayout {
    
}

-(void)calcMaxDynamicCount {
    _max_dynamic_count = 0;
    for (anixart::ProfileWatchDynamic::Ptr watch_dynamic : _profile->watch_dynamics) {
        _max_dynamic_count = MAX(_max_dynamic_count, watch_dynamic->watched_count);
    }
}

-(void)setProfile:(anixart::Profile::Ptr)profile {
    _profile = profile;
    [self calcMaxDynamicCount];
    [_dynamics_collection_view reloadData];
}

-(NSInteger)collectionView:(UICollectionView *)collection_view numberOfItemsInSection:(NSInteger)section {
    if (!_profile) {
        return 0;
    }
    return _profile->watch_dynamics.size();
}
-(UIEdgeInsets)collectionView:(UICollectionView *)collection_view layout:(nonnull UICollectionViewLayout *)collectionViewLayout insetForSectionAtIndex:(NSInteger)section {
    return UIEdgeInsetsMake(0, 10, 0, 10);
}

-(UICollectionViewCell*)collectionView:(UICollectionView *)collection_view cellForItemAtIndexPath:(NSIndexPath *)index_path {
    ProfileWatchDynamicsViewCollectionViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[ProfileWatchDynamicsViewCollectionViewCell getIdentifier] forIndexPath:index_path];
    NSInteger index = _profile->watch_dynamics.size() - 1 - [index_path item]; // we want to get from end
    anixart::ProfileWatchDynamic::Ptr watch_dynamic = _profile->watch_dynamics[index];
    
    NSDateFormatter* date_formatter = [NSDateFormatter new];
    date_formatter.dateFormat = @"dd.MM";
    
    [cell setCount:watch_dynamic->watched_count totalCount:_max_dynamic_count];
    [cell setTime:[date_formatter stringFromDate:anix_time_point_to_nsdate(watch_dynamic->date)]];
    
    return cell;
}

-(CGSize)collectionView:(UICollectionView *)collection_view layout:(UICollectionViewLayout *)collection_view_layout sizeForItemAtIndexPath:(NSIndexPath *)index_path {
    return CGSizeMake(40, PROFILE_WATCH_DYNAMICS_COLLECTION_VIEW_HEIGHT);
}
@end

@implementation ProfileViewController

-(instancetype)initWithProfile:(anixart::Profile::Ptr)profile {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _app_data_controller = [AppDataController sharedInstance];
    _profile = profile;
    _profile_id = profile->id;
    _is_ui_inited = NO;
    
    return self;
}
-(instancetype)initWithProfileID:(anixart::ProfileID)profile_id {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _app_data_controller = [AppDataController sharedInstance];
    _profile_id = profile_id;
    _is_ui_inited = NO;
    
    return self;
}

-(instancetype)initWithMyProfile {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _app_data_controller = [AppDataController sharedInstance];
    _profile_id = [_app_data_controller getMyProfileID];
    _is_my_profile = YES;
    _is_ui_inited = NO;
    
    return self;
}

-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if(_is_my_profile)[[PlayerController sharedInstance] flushHistory];
    if(_is_ui_inited){_historyNeedsRefresh=NO;_badgePreview=nil;[self loadProfile];}
}
-(void)onWatchHistoryChanged:(NSNotification*)notification {
    if(_is_my_profile)_historyNeedsRefresh=YES;
}
-(void)viewDidLoad {
    [super viewDidLoad];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onWatchHistoryChanged:) name:AniHistoryDidChangeNotification object:nil];
    
    [self preSetup];
    [self preSetupLayout];
    
    if (_profile) {
        [self onProfileLoaded:NO];
    } else {
        [self loadProfile];
    }
}

-(void)preSetup {
    _loading_view = [LoadableView new];
    _loading_view.delegate = self;
    
    _scroll_view = [UIScrollView new];
    
    _refresh_control = [UIRefreshControl new];
    [_refresh_control addTarget:self action:@selector(onRefresh:) forControlEvents:UIControlEventValueChanged];
    
    [self.view addSubview:_scroll_view];
    [self.view addSubview:_loading_view];
    
    _scroll_view.translatesAutoresizingMaskIntoConstraints = NO;
    _loading_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_scroll_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_scroll_view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll_view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scroll_view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
            
        [_loading_view.centerXAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerXAnchor],
        [_loading_view.centerYAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerYAnchor],
    ]];
}
-(void)setup {
    __weak auto weak_self = self;
    
    _content_stack_view = [UIStackView new];
    _content_stack_view.axis = UILayoutConstraintAxisVertical;
    _content_stack_view.distribution = UIStackViewDistributionEqualSpacing;
    _content_stack_view.alignment = UIStackViewAlignmentCenter;
    _content_stack_view.spacing = 11;
    _content_stack_view.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(16, 14, 24, 14);
    _content_stack_view.layoutMarginsRelativeArrangement=YES;
    
    _avatar_image_view = [LoadableImageView new];
    _avatar_image_view.clipsToBounds = YES;
    _avatar_image_view.layer.cornerRadius = 43;
    _avatar_image_view.layer.borderWidth = 2;
    
    _username_label = [UILabel new];
    _username_label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleTitle1]
        scaledFontForFont:[UIFont systemFontOfSize:25 weight:UIFontWeightBold]];
    _username_label.adjustsFontForContentSizeCategory = YES;
    _username_label.textAlignment = NSTextAlignmentCenter;
    _username_label.numberOfLines = 0;
    _username_label.accessibilityTraits |= UIAccessibilityTraitHeader;
    
    _custom_status_label = [UILabel new];
    _custom_status_label.numberOfLines = 0;
    _custom_status_label.textAlignment = NSTextAlignmentCenter;
    _custom_status_label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    _custom_status_label.adjustsFontForContentSizeCategory = YES;
    
    NSMutableArray<NSLayoutConstraint*>* optional_constraints = [NSMutableArray arrayWithCapacity:3];
    
    _status_label = [UILabel new];
    _status_label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    _status_label.adjustsFontForContentSizeCategory = YES;
    _status_label.textAlignment = NSTextAlignmentCenter;
    _status_label.numberOfLines = 0;
    
    _memberLabel=[UILabel new];
    _memberLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    _memberLabel.textColor=[AppColorProvider textSecondaryColor];
    _memberLabel.textAlignment=NSTextAlignmentCenter;
    _memberLabel.numberOfLines=0;
    _stats_view = [ProfileStatsBlockView new];
    _stats_view.delegate = self;
    
    _roles_view = [ProfileRolesView new];
    
    if (!_is_my_profile) {
        _actions_view = [ProfileActionsView new];
        _actions_view.delegate = self;
        [optional_constraints addObject:[_actions_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor]];
    }
    
    _lists_view = [ProfileListsView new];
    
    _lists_section_view = [[RelativeNamedSectionView alloc] initWithName:NSLocalizedString(@"app.profile.lists", "") view:_lists_view];
    [_lists_section_view setShowAllButtonEnabled:!_is_my_profile];
    [_lists_section_view setShowAllHandler:^{
        [weak_self onListsShowAllPressed];
    }];
    _lists_section_view.relative_index = 1;
    _lists_section_view.layoutMargins = UIEdgeInsetsMake(13, 0, 13, 0);AniStyleCard(_lists_section_view,25);
    
    _watch_dynamics_view = [ProfileWatchDynamicsView new];
    _watch_dynamics_view.layoutMargins = UIEdgeInsetsZero;
    
    _watch_dynamics_section_view = [[RelativeNamedSectionView alloc] initWithName:NSLocalizedString(@"app.profile.watch_dynamics", "") view:_watch_dynamics_view];
    _watch_dynamics_section_view.relative_index = 3;
    _watch_dynamics_section_view.layoutMargins = UIEdgeInsetsMake(13, 0, 13, 0);
    AniStyleCard(_watch_dynamics_section_view,25);
    
    _named_sections_view = [NamedSectionsStackView new];
    _named_sections_view.axis = UILayoutConstraintAxisVertical;
    _named_sections_view.distribution = UIStackViewDistributionEqualSpacing;
    _named_sections_view.alignment = UIStackViewAlignmentFill;
    _named_sections_view.spacing = 10;
    _named_sections_view.layoutMargins = UIEdgeInsetsMake(0, 0, 0, 0);
    
    [_scroll_view addSubview:_content_stack_view];
    UIView* hero=[UIView new];
    hero.translatesAutoresizingMaskIntoConstraints=NO;
    hero.backgroundColor=[AppColorProvider foregroundColor2];
    hero.layer.cornerRadius=28;
    hero.layer.cornerCurve=kCACornerCurveContinuous;
    hero.clipsToBounds=YES;
    AniSnowView* ambient=[[AniSnowView alloc] initWithFrame:CGRectZero];
    ambient.translatesAutoresizingMaskIntoConstraints=NO;
    _profileCover=[LoadableImageView new];_profileCover.contentMode=UIViewContentModeScaleAspectFill;_profileCover.clipsToBounds=YES;_profileCover.hidden=YES;_profileCover.translatesAutoresizingMaskIntoConstraints=NO;[hero addSubview:_profileCover];[NSLayoutConstraint activateConstraints:@[[_profileCover.topAnchor constraintEqualToAnchor:hero.topAnchor],[_profileCover.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor],[_profileCover.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor],[_profileCover.bottomAnchor constraintEqualToAnchor:hero.bottomAnchor]]];
    [hero addSubview:ambient];
    AniGlassView* material=[[AniGlassView alloc] initWithInteractive:NO];
    material.translatesAutoresizingMaskIntoConstraints=NO;
    material.layer.cornerRadius=28;
    material.userInteractionEnabled=NO;
    [hero addSubview:material];
    UIStackView* identity=[[UIStackView alloc] initWithArrangedSubviews:@[
        _avatar_image_view,_username_label,_status_label,_memberLabel,_custom_status_label,_roles_view
    ]];
    identity.axis=UILayoutConstraintAxisVertical;
    identity.alignment=UIStackViewAlignmentCenter;
    identity.spacing=7;
    identity.translatesAutoresizingMaskIntoConstraints=NO;
    [hero addSubview:identity];
    if(_is_my_profile){
        UIButton* edit=[UIButton buttonWithType:UIButtonTypeSystem];
        [edit setImage:[UIImage systemImageNamed:@"pencil"] forState:UIControlStateNormal];
        edit.accessibilityLabel=NSLocalizedString(@"app.profile.actions.edit_button.title", "");
        if([edit.accessibilityLabel isEqualToString:@"app.profile.actions.edit_button.title"]) edit.accessibilityLabel=@"Редактировать профиль";
        edit.tintColor=[AppColorProvider primaryColor];
        AniStyleCard(edit,20);
        edit.translatesAutoresizingMaskIntoConstraints=NO;
        [edit addTarget:self action:@selector(openProfileEditor:) forControlEvents:UIControlEventTouchUpInside];
        [hero addSubview:edit];
        [NSLayoutConstraint activateConstraints:@[
            [edit.topAnchor constraintEqualToAnchor:hero.topAnchor constant:10],
            [edit.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor constant:-12],
            [edit.widthAnchor constraintEqualToConstant:44],
            [edit.heightAnchor constraintEqualToConstant:44]
        ]];
    }
    UIButton* profileOptions=[UIButton buttonWithType:UIButtonTypeSystem];[profileOptions setImage:[UIImage systemImageNamed:@"ellipsis"] forState:UIControlStateNormal];profileOptions.accessibilityLabel=@"Действия профиля";AniStyleCard(profileOptions,20);profileOptions.translatesAutoresizingMaskIntoConstraints=NO;[profileOptions addTarget:self action:@selector(profileMenuFromHero:) forControlEvents:UIControlEventTouchUpInside];[hero addSubview:profileOptions];[NSLayoutConstraint activateConstraints:@[[profileOptions.topAnchor constraintEqualToAnchor:hero.topAnchor constant:10],[profileOptions.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:12],[profileOptions.widthAnchor constraintEqualToConstant:44],[profileOptions.heightAnchor constraintEqualToConstant:44]]];
    [_content_stack_view addArrangedSubview:hero];
    [NSLayoutConstraint activateConstraints:@[
        [hero.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [ambient.topAnchor constraintEqualToAnchor:hero.topAnchor],
        [ambient.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor],
        [ambient.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor],
        [ambient.bottomAnchor constraintEqualToAnchor:hero.bottomAnchor],
        [material.topAnchor constraintEqualToAnchor:hero.topAnchor],
        [material.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor],
        [material.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor],
        [material.bottomAnchor constraintEqualToAnchor:hero.bottomAnchor],
        [identity.topAnchor constraintEqualToAnchor:hero.topAnchor constant:18],
        [identity.leadingAnchor constraintEqualToAnchor:hero.leadingAnchor constant:20],
        [identity.trailingAnchor constraintEqualToAnchor:hero.trailingAnchor constant:-20],
        [identity.bottomAnchor constraintEqualToAnchor:hero.bottomAnchor constant:-18]
    ]];
    [_content_stack_view addArrangedSubview:_stats_view];_stats_view.hidden=YES;
    _friendsButton=[UIButton buttonWithType:UIButtonTypeSystem];[_friendsButton setImage:[UIImage systemImageNamed:@"person.2"] forState:UIControlStateNormal];[_friendsButton setTitle:@"Друзья" forState:UIControlStateNormal];_friendsButton.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];[_friendsButton addTarget:self action:@selector(openFriendsFromHero:) forControlEvents:UIControlEventTouchUpInside];AniStyleCard(_friendsButton,18);_friendsButton.translatesAutoresizingMaskIntoConstraints=NO;[_content_stack_view addArrangedSubview:_friendsButton];[NSLayoutConstraint activateConstraints:@[[_friendsButton.heightAnchor constraintGreaterThanOrEqualToConstant:44],[_friendsButton.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor]]];
    _lastPinned=-1;_activeSection=0;_sectionOrder=@[@0,@1,@2,@3,@4,@5];
    _showcaseTabs=[UIScrollView new];_showcaseTabs.showsHorizontalScrollIndicator=NO;_showcaseTabs.translatesAutoresizingMaskIntoConstraints=NO;
    UIStackView* tabRow=[UIStackView new];_showcaseRow=tabRow;tabRow.axis=UILayoutConstraintAxisHorizontal;tabRow.spacing=8;tabRow.translatesAutoresizingMaskIntoConstraints=NO;[_showcaseTabs addSubview:tabRow];
    NSMutableArray* buttons=[NSMutableArray array];NSArray* names=@[@"Статистика",@"Оценки",@"Коллекции",@"Комментарии",@"Видео",@"Значки"];
    for(NSInteger i=0;i<names.count;i++){UIButton* button=[UIButton buttonWithType:UIButtonTypeSystem];[button setTitle:names[i] forState:UIControlStateNormal];button.tag=i;button.contentEdgeInsets=UIEdgeInsetsMake(9,12,9,12);button.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];AniStyleCard(button,17);[button addTarget:self action:@selector(selectSection:) forControlEvents:UIControlEventTouchUpInside];[buttons addObject:button];[tabRow addArrangedSubview:button];}
    _tabButtons=buttons;
    [_content_stack_view addArrangedSubview:_showcaseTabs];
    [NSLayoutConstraint activateConstraints:@[
        [_showcaseTabs.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_showcaseTabs.heightAnchor constraintEqualToConstant:48],
        [tabRow.leadingAnchor constraintEqualToAnchor:_showcaseTabs.contentLayoutGuide.leadingAnchor],
        [tabRow.trailingAnchor constraintEqualToAnchor:_showcaseTabs.contentLayoutGuide.trailingAnchor],
        [tabRow.topAnchor constraintEqualToAnchor:_showcaseTabs.contentLayoutGuide.topAnchor],
        [tabRow.bottomAnchor constraintEqualToAnchor:_showcaseTabs.contentLayoutGuide.bottomAnchor],
        [tabRow.heightAnchor constraintEqualToAnchor:_showcaseTabs.frameLayoutGuide.heightAnchor]
    ]];
    _showcaseContent=[AniShowcaseView new];_showcaseContent.translatesAutoresizingMaskIntoConstraints=NO;[_content_stack_view addArrangedSubview:_showcaseContent];[_showcaseContent.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor].active=YES;
    if(_is_my_profile){UIButton* config=[UIButton buttonWithType:UIButtonTypeSystem];[config setTitle:@"Настройки витрины" forState:UIControlStateNormal];[config addTarget:self action:@selector(openShowcaseSettings:) forControlEvents:UIControlEventTouchUpInside];[_content_stack_view addArrangedSubview:config];}
    _summaryCard=[UIView new]; AniStyleCard(_summaryCard,24);
    _summaryLabel=[UILabel new]; _summaryLabel.numberOfLines=0;
    _summaryLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _summaryLabel.textColor=[AppColorProvider textColor];
    _summaryLabel.translatesAutoresizingMaskIntoConstraints=NO;
    _summaryCard.translatesAutoresizingMaskIntoConstraints=NO;
    _summaryBar=[UIStackView new];_summaryBar.axis=UILayoutConstraintAxisHorizontal;_summaryBar.spacing=3;_summaryBar.translatesAutoresizingMaskIntoConstraints=NO;_summaryBar.clipsToBounds=YES;_summaryBar.layer.cornerRadius=5;
    [_summaryCard addSubview:_summaryBar];
    [_summaryCard addSubview:_summaryLabel];
    [_content_stack_view addArrangedSubview:_summaryCard];
    [NSLayoutConstraint activateConstraints:@[
        [_summaryCard.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_summaryBar.topAnchor constraintEqualToAnchor:_summaryCard.topAnchor constant:16],
        [_summaryBar.leadingAnchor constraintEqualToAnchor:_summaryCard.leadingAnchor constant:16],
        [_summaryBar.trailingAnchor constraintEqualToAnchor:_summaryCard.trailingAnchor constant:-16],
        [_summaryBar.heightAnchor constraintEqualToConstant:10],
        [_summaryLabel.topAnchor constraintEqualToAnchor:_summaryBar.bottomAnchor constant:13],
        [_summaryLabel.bottomAnchor constraintEqualToAnchor:_summaryCard.bottomAnchor constant:-16],
        [_summaryLabel.leadingAnchor constraintEqualToAnchor:_summaryCard.leadingAnchor constant:16],
        [_summaryLabel.trailingAnchor constraintEqualToAnchor:_summaryCard.trailingAnchor constant:-16]
    ]];
    if(_is_my_profile){
        UIButton* telegram=AniTelegramChannelButton();
        telegram.translatesAutoresizingMaskIntoConstraints=NO;
        [_content_stack_view addArrangedSubview:telegram];
        [optional_constraints addObject:[telegram.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor]];
        [optional_constraints addObject:[telegram.heightAnchor constraintGreaterThanOrEqualToConstant:44]];
    }
    if(_actions_view)[_content_stack_view addArrangedSubview:_actions_view];
    [_content_stack_view addArrangedSubview:_named_sections_view];
    [_named_sections_view addRelativeNamedSection:_lists_section_view];
    [_named_sections_view addRelativeNamedSection:_watch_dynamics_section_view];
    
    _content_stack_view.translatesAutoresizingMaskIntoConstraints = NO;
    _avatar_image_view.translatesAutoresizingMaskIntoConstraints = NO;
    _username_label.translatesAutoresizingMaskIntoConstraints = NO;
    _custom_status_label.translatesAutoresizingMaskIntoConstraints = NO;
    _status_label.translatesAutoresizingMaskIntoConstraints = NO;
    _stats_view.translatesAutoresizingMaskIntoConstraints = NO;
    _actions_view.translatesAutoresizingMaskIntoConstraints = NO;
    _named_sections_view.translatesAutoresizingMaskIntoConstraints = NO;
    _roles_view.translatesAutoresizingMaskIntoConstraints = NO;
    NSLayoutConstraint* profileRolesHeight=[_roles_view.heightAnchor constraintEqualToConstant:42];
    profileRolesHeight.priority=UILayoutPriorityRequired-1;
    [NSLayoutConstraint activateConstraints:@[
        [_content_stack_view.topAnchor constraintEqualToAnchor:_scroll_view.topAnchor],
        [_content_stack_view.leadingAnchor constraintEqualToAnchor:_scroll_view.leadingAnchor],
        [_content_stack_view.trailingAnchor constraintEqualToAnchor:_scroll_view.trailingAnchor],
        [_content_stack_view.widthAnchor constraintEqualToAnchor:_scroll_view.widthAnchor],
        [_content_stack_view.bottomAnchor constraintEqualToAnchor:_scroll_view.bottomAnchor],
        
        [_avatar_image_view.heightAnchor constraintEqualToConstant:86],
        [_avatar_image_view.widthAnchor constraintEqualToConstant:86],
        
        profileRolesHeight,
        [_roles_view.widthAnchor constraintEqualToAnchor:identity.widthAnchor],
        [_username_label.widthAnchor constraintLessThanOrEqualToAnchor:identity.widthAnchor],
        [_custom_status_label.widthAnchor constraintLessThanOrEqualToAnchor:identity.widthAnchor],
        [_status_label.widthAnchor constraintLessThanOrEqualToAnchor:identity.widthAnchor],
        [_stats_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_named_sections_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
    ]];
    [NSLayoutConstraint activateConstraints:optional_constraints];
    
    NSURL* avatar_url = [NSURL URLWithString:TO_NSSTRING(_profile->avatar_url)];
    [_avatar_image_view tryLoadImageWithURL:avatar_url];
    
    for(UIView* v in @[_showcaseContent]){v.userInteractionEnabled=YES;for(NSNumber* d in @[@(UISwipeGestureRecognizerDirectionLeft),@(UISwipeGestureRecognizerDirectionRight)]){UISwipeGestureRecognizer* g=[[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swipeSection:)];g.direction=(UISwipeGestureRecognizerDirection)d.integerValue;[v addGestureRecognizer:g];}}
    _is_ui_inited = YES;
}

-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    _avatar_image_view.layer.borderColor = [[[AppColorProvider primaryColor] resolvedColorWithTraitCollection:self.traitCollection] colorWithAlphaComponent:.72].CGColor;
}

-(void)openProfileEditor:(UIButton*)sender {
    [self didEditPressedForProfileActionsView:_actions_view];
}

-(void)preSetupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
}

-(void)setupLayout {
    _avatar_image_view.backgroundColor = [AppColorProvider foregroundColor1];
    _username_label.textColor = [AppColorProvider textColor];
    _custom_status_label.textColor = [AppColorProvider textColor];
    _status_label.textColor = [AppColorProvider textSecondaryColor];
}

-(void)refresh {
    __weak auto weak_self = self;
    
    self.navigationItem.title = [NSString stringWithFormat:@"%@ %@", NSLocalizedString(@"app.profile.title", ""), TO_NSSTRING(_profile->username)];
    
    NSURL* avatar_url = [NSURL URLWithString:TO_NSSTRING(_profile->avatar_url)];
    [_avatar_image_view tryLoadImageWithURL:avatar_url];
    _username_label.text = [NSString stringWithFormat:@"%@%@",TO_NSSTRING(_profile->username),_profile->is_verified?@"  ✓":@""];
    NSDate* registered=anix_time_point_to_nsdate(_profile->register_date);
    _memberLabel.text=registered.timeIntervalSince1970>0?[NSString stringWithFormat:@"На проекте с %@",[NSDateFormatter localizedStringFromDate:registered dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterNoStyle]]:@"";
    NSString* badge=TO_NSSTRING(_profile->badge.name);
    if(badge.length)_memberLabel.text=[_memberLabel.text stringByAppendingFormat:@"\n%@",badge];
    _memberLabel.hidden=_memberLabel.text.length==0;
    BOOL statsHidden=!_is_my_profile&&_profile->is_stats_hidden;
    BOOL countsHidden=!_is_my_profile&&_profile->is_counts_hidden;
    _stats_view.hidden=YES;[_friendsButton setTitle:countsHidden?@"Друзья":[NSString stringWithFormat:@"Друзья · %d",_profile->friend_count] forState:UIControlStateNormal];
    _lists_section_view.hidden=statsHidden||countsHidden;
    _watch_dynamics_section_view.hidden=statsHidden;
    _summaryCard.hidden=statsHidden;
    long long m=MAX(0,(long long)_profile->watched_time.count());
    _summaryLabel.text=[NSString stringWithFormat:@"Статистика просмотра\n\n%d серий просмотрено\n%lld дн. %lld ч. %lld мин.",_profile->watched_episode_count,m/1440,(m%1440)/60,m%60];
    for(UIView* v in _summaryBar.arrangedSubviews){[_summaryBar removeArrangedSubview:v];[v removeFromSuperview];}
    long long total=(long long)_profile->watching_count+_profile->plan_count+_profile->watched_count+_profile->hold_on_count+_profile->dropped_count;
    if(!countsHidden){
        _summaryLabel.text=[_summaryLabel.text stringByAppendingFormat:@"\n\nВ списках: %lld\nСмотрю %d · В планах %d\nПросмотрено %d · Отложено %d\nБрошено %d",total,_profile->watching_count,_profile->plan_count,_profile->watched_count,_profile->hold_on_count,_profile->dropped_count];
        NSArray* nums=@[@(_profile->watching_count),@(_profile->plan_count),@(_profile->watched_count),@(_profile->hold_on_count),@(_profile->dropped_count)];
        NSArray* colors=@[[AppColorProvider primaryColor],UIColor.systemBlueColor,UIColor.systemGreenColor,UIColor.systemOrangeColor,UIColor.systemRedColor];
        for(NSUInteger i=0;i<nums.count;i++){if([nums[i] doubleValue]<=0)continue;UIView* segment=[UIView new];segment.backgroundColor=colors[i];segment.translatesAutoresizingMaskIntoConstraints=NO;[_summaryBar addArrangedSubview:segment];}
        UIView* first=_summaryBar.arrangedSubviews.firstObject;NSUInteger j=0;double base=0;
        for(NSUInteger i=0;i<nums.count;i++){double n=[nums[i] doubleValue];if(n<=0)continue;if(j==0)base=n;else [_summaryBar.arrangedSubviews[j].widthAnchor constraintEqualToAnchor:first.widthAnchor multiplier:n/base].active=YES;j++;}
    }
    _summaryBar.backgroundColor=[AppColorProvider foregroundColor1];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] style:UIBarButtonItemStylePlain target:self action:@selector(profileMenu:)];
    _custom_status_label.text = TO_NSSTRING(_profile->status);
    _custom_status_label.hidden = _custom_status_label.text.length == 0;
    if (_profile->is_online) {
        _status_label.textColor = [AppColorProvider successColor];
        _status_label.text = NSLocalizedString(@"app.profile.status.online.name", "");
    } else {
        _status_label.textColor = [AppColorProvider textSecondaryColor];
        _status_label.text = [NSString stringWithFormat:@"%@: %@", NSLocalizedString(@"app.profile.status.offline.start", ""), [NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(_profile->last_activity_time) dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle]];
    }
    [_stats_view setProfile:_profile];
    
    if (!_profile->roles.empty()) {
        _roles_view.hidden = NO;
        [_roles_view setProfile:_profile];
    } else {
        _roles_view.hidden = YES;
    }
    
    [_actions_view setProfile:_profile isMyProfile:_is_my_profile];
    [_lists_view setFromProfile:_profile];
    [_watch_dynamics_view setProfile:_profile];
    
    if (!statsHidden && !_profile->votes.empty()) {
        if (!_votes_view_controller) {
            _votes_view_controller = [[ReleasesVotesTableViewController alloc] initWithTableView:[DynamicTableView new]];
            _votes_view_controller.is_container_view_controller = YES;
            [self addChildViewController:_votes_view_controller];
            
            _votes_section_view = [[RelativeNamedSectionView alloc] initWithName:NSLocalizedString(@"app.profile.votes", "") view:_votes_view_controller.view];
            _votes_section_view.relative_index = 2;
            _votes_section_view.layoutMargins = UIEdgeInsetsMake(13, 0, 8, 0);
            AniStyleCard(_votes_section_view,25);
            [_votes_section_view setShowAllButtonEnabled:YES];
            [_votes_section_view setShowAllHandler:^{
                [weak_self onVotesShowAllPressed];
            }];
        }
        ReleasesPageableDataProvider* data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:nullptr initialReleases:_profile->votes];
        [_votes_view_controller setReleasesPageableDataProvider:data_provider];
        
        if (!_votes_section_view.superview) {
            [_named_sections_view addRelativeNamedSection:_votes_section_view];
        }
    } else {
        if (_votes_section_view.superview) {
            [_votes_section_view removeFromSuperview];
        }
    }
    
    if (!statsHidden && !_profile->history.empty()) {
        if (!_history_view_controller) {
            _history_view_controller = [[ReleasesHistoryTableViewController alloc] initWithTableView:[DynamicTableView new]];
            [self addChildViewController:_history_view_controller];
            
            _history_section_view = [[RelativeNamedSectionView alloc] initWithName:NSLocalizedString(@"app.profile.history", "") view:_history_view_controller.view];
            _history_section_view.relative_index = 4;
            _history_section_view.layoutMargins = UIEdgeInsetsMake(0, 0, 0, 0);
        }
        ReleasesPageableDataProvider* data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:nullptr initialReleases:_profile->history];
        [_history_view_controller setReleasesPageableDataProvider:data_provider];
        
        if (!_history_section_view.superview) {
            [_named_sections_view addRelativeNamedSection:_history_section_view];
        }
    } else {
        if (_history_section_view.superview) {
            [_history_section_view removeFromSuperview];
        }
    }
    [self applyShowcase];
    long long ident=static_cast<int64_t>(_profile->id);
    AniAccountRequest([NSString stringWithFormat:@"/profile/%lld",ident],nil,^(NSDictionary* d){NSDictionary* p=AniDict(d[@"profile"]);if(![p[@"id"] isKindOfClass:NSNumber.class]||[p[@"id"] longLongValue]!=ident||!self->_profile||static_cast<int64_t>(self->_profile->id)!=ident)return;self.rawProfile=p;NSString* cover=AniText(p[@"theme_background_url"]);NSURL* coverURL=[NSURL URLWithString:cover];self.profileCover.hidden=![coverURL.scheme.lowercaseString isEqual:@"https"]||!coverURL.host.length;if(!self.profileCover.hidden)[self.profileCover tryLoadImageWithURL:coverURL];NSInteger pinned=[p[@"pinned_section_id"] isKindOfClass:NSNumber.class]?[p[@"pinned_section_id"] integerValue]:0;if(pinned<0||pinned>5)pinned=0;if(self.lastPinned!=pinned){self.lastPinned=pinned;self.activeSection=pinned;NSMutableArray* order=[NSMutableArray arrayWithObject:@(pinned)];for(NSInteger i=0;i<6;i++)if(i!=pinned)[order addObject:@(i)];self.sectionOrder=order;UIStackView* row=self.showcaseRow;for(UIButton* button in self.tabButtons){[row removeArrangedSubview:button];[button removeFromSuperview];}for(NSNumber* i in order)[row addArrangedSubview:self.tabButtons[i.integerValue]];}[self applyShowcase];});
}

-(void)loadProfile {
    if (!_refresh_control.refreshing) {
        [_loading_view startLoading];
    }
//    if (_is_my_profile) {
//        [self loadAsyncMyProfile];
//        return;
//    }
    
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        auto [profile, is_my_profile] = api->profiles().get_profile(self->_profile_id);
        self->_profile = std::move(profile);
        self->_is_my_profile = is_my_profile;
        return NO;
    } completion:^(BOOL errored) {
        [self onProfileLoaded:errored];
    }];
}

-(void)loadAsyncMyProfile {
    [[SharedRunningData sharedInstance] asyncGetMyProfile:^(anixart::Profile::Ptr profile) {
        self->_profile = profile;
        [self onProfileLoaded:!profile];
    }];
}

-(void)onProfileLoaded:(BOOL)errored {
    errored=errored||!_profile;
    [_loading_view endLoadingWithErrored:errored];
    if (_refresh_control.refreshing) {
        [_refresh_control endRefreshing];
    }
    
    if (_is_ui_inited) {
        _scroll_view.hidden = errored;
    }
    if (errored) {
        _scroll_view.refreshControl = nil;
        return;
    }
    
    _scroll_view.refreshControl = _refresh_control;
    if (!_is_ui_inited) {
        [self setup];
        [self setupLayout];
    }
    [self refresh];
}

-(void)didCollectionsPressedForProfileStatsBlockView:(ProfileStatsBlockView *)profile_stats_block_view {
    [self.navigationController pushViewController:[[CollectionsCollectionViewController alloc] initWithPages:_api_proxy.api->collections().profile_collections(_profile->id, 0) axis:UICollectionViewScrollDirectionVertical] animated:YES];
}

-(void)didCommentsPressedForProfileStatsBlockView:(ProfileStatsBlockView *)profile_stats_block_view {
    CommentsTableViewController* release_comments_view_controller = [[CommentsTableViewController alloc] initWithTableView:[UITableView new] pages:_api_proxy.api->profiles().get_profile_release_comments(_profile->id, 0, anixart::Comment::Sort::Newest)];
    release_comments_view_controller.enable_origin_reference = YES;
    release_comments_view_controller.delegate = self;
    
    CommentsTableViewController* collection_comments_view_controller = [[CommentsTableViewController alloc] initWithTableView:[UITableView new] pages:_api_proxy.api->profiles().get_profile_collection_comments(_profile->id, 0, anixart::Comment::Sort::Newest)];
    collection_comments_view_controller.enable_origin_reference = YES;
    collection_comments_view_controller.delegate = self;
    
    SegmentedPageViewController* page_view_controller = [SegmentedPageViewController new];
    [page_view_controller setPageViewControllers:@[
        release_comments_view_controller,
        collection_comments_view_controller
    ]];
    [page_view_controller setSegmentTitles:@[
        NSLocalizedString(@"app.profile.comments.release.segment", ""),
        NSLocalizedString(@"app.profile.comments.collection.segment", ""),
    ]];
    page_view_controller.title=@"Комментарии";[self.navigationController pushViewController:page_view_controller animated:YES];
    

}

-(void)didFriendsPressedForProfileStatsBlockView:(ProfileStatsBlockView *)profile_stats_block_view {
    [self.navigationController pushViewController:[[ProfileFriendsViewController alloc] initWithProfileID:_profile->id isMyProfile:_is_my_profile] animated:YES];
}

-(void)didVideosPressedForProfileStatsBlockView:(ProfileStatsBlockView *)profile_stats_block_view {
    [self.navigationController pushViewController:[[AniSocialLists alloc] initWithProfileID:_profile->id kind:AniSocialListVideos] animated:YES];
}

-(void)didAcceptFriendRequestPressedForProfileActionsView:(ProfileActionsView *)profile_actions_view {
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        api->profiles().send_friend_request(self->_profile->id);
        return YES;
    } withUICompletion:^{
        [self loadProfile];
    }];
}

-(void)didAddToFriendsPressedForProfileActionsView:(ProfileActionsView *)profile_actions_view {
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        api->profiles().send_friend_request(self->_profile->id);
        return YES;
    } withUICompletion:^{
        [self loadProfile];
    }];
}

-(void)didCancelFriendRequestPressedForProfileActionsView:(ProfileActionsView *)profile_actions_view {
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        api->profiles().remove_friend_request(self->_profile->id);
        return YES;
    } withUICompletion:^{
        [self loadProfile];
    }];
}

 -(void)didEditPressedForProfileActionsView:(ProfileActionsView *)profile_actions_view {
    [self.navigationController pushViewController:[SettingsProfileViewController new] animated:AniAnimationsEnabled()];
}

-(void)didMessagePressedForProfileActionsView:(ProfileActionsView *)profile_actions_view {
    // TODO
}

-(void)didRejectFriendRequestPressedForProfileActionsView:(ProfileActionsView *)profile_actions_view {
    // TODO: check
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        api->profiles().remove_friend_request(self->_profile->id);
        return YES;
    } withUICompletion:^{
        [self loadProfile];
    }];
}

-(void)didRemoveFromFriendsPressedForProfileActionsView:(ProfileActionsView *)profile_actions_view {
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        api->profiles().remove_friend_request(self->_profile->id);
        return YES;
    } withUICompletion:^{
        [self loadProfile];
    }];
}

-(void)didReplyPressedForCommentsTableView:(UITableView *)table_view comment:(anixart::Comment::Ptr)comment {
    [self.navigationController pushViewController:[[CommentRepliesViewController alloc] initWithReplyToComment:comment] animated:YES];
}

-(void)openFriendsFromHero:(UIButton*)sender{[self didFriendsPressedForProfileStatsBlockView:nil];}
-(void)selectSection:(UIButton*)sender{_activeSection=sender.tag;[self applyShowcase];}
-(void)swipeSection:(UISwipeGestureRecognizer*)g{NSInteger index=[_sectionOrder indexOfObject:@(_activeSection)];if(index==NSNotFound)return;NSInteger next=index+(g.direction==UISwipeGestureRecognizerDirectionLeft?1:-1);if(next>=0&&next<_sectionOrder.count){_activeSection=[_sectionOrder[next] integerValue];[self applyShowcase];}}
-(void)openShowcaseSettings:(UIButton*)sender{[self.navigationController pushViewController:[[AniShowcaseSettings alloc] initWithStyle:UITableViewStyleInsetGrouped] animated:YES];}
-(void)applyShowcase {
    if(!_profile||!_tabButtons.count)return;
    for(UIButton* b in _tabButtons){b.backgroundColor=b.tag==_activeSection?[AppColorProvider foregroundColor1]:[AppColorProvider foregroundColor2];[b setTitleColor:b.tag==_activeSection?[AppColorProvider primaryColor]:[AppColorProvider textColor] forState:UIControlStateNormal];b.accessibilityTraits=b.tag==_activeSection?UIAccessibilityTraitSelected|UIAccessibilityTraitButton:UIAccessibilityTraitButton;}
    UIButton* current=_tabButtons[_activeSection];[_showcaseTabs layoutIfNeeded];[_showcaseTabs scrollRectToVisible:[current convertRect:current.bounds toView:_showcaseTabs] animated:AniAnimationsEnabled()];
    _summaryCard.hidden=YES;_named_sections_view.hidden=YES;
    __weak typeof(self) weakSelf=self;
    [_showcaseContent showProfile:_profile raw:_rawProfile badges:_badgePreview section:_activeSection own:_is_my_profile openRelease:^(anixart::Release::Ptr r){[weakSelf.navigationController pushViewController:[[ReleaseViewController alloc] initWithRelease:r] animated:YES];} openAll:^{[weakSelf openSelectedSection:nil];}];
    if(_activeSection==5&&!_badgePreview&&!_loadingBadgePreview){_loadingBadgePreview=YES;long long ident=static_cast<int64_t>(_profile->id);AniAccountRequest([NSString stringWithFormat:@"/profile/%lld/badge/list",ident],nil,^(NSDictionary* d){self.loadingBadgePreview=NO;if(d&&self->_profile&&static_cast<int64_t>(self->_profile->id)==ident){self.badgePreview=d;if(self.activeSection==5)[self applyShowcase];}});}

}
-(void)openSelectedSection:(UIButton*)sender{
    if(_activeSection==1)[self onVotesShowAllPressed];
    else if(_activeSection==2)[self didCollectionsPressedForProfileStatsBlockView:nil];
    else if(_activeSection==3)[self didCommentsPressedForProfileStatsBlockView:nil];
    else if(_activeSection==4)[self didVideosPressedForProfileStatsBlockView:nil];
    else if(_activeSection==5)[self.navigationController pushViewController:[[AniBadgeSettings alloc] initWithProfileID:static_cast<int64_t>(_profile->id) own:_is_my_profile] animated:YES];
}
-(void)profileMenuFromHero:(UIButton*)sender{[self showProfileMenuFrom:sender bar:nil];}
-(void)profileMenu:(UIBarButtonItem*)sender{[self showProfileMenuFrom:nil bar:sender];}
-(void)showProfileMenuFrom:(UIView*)source bar:(UIBarButtonItem*)sender {
    UIAlertController* a=[UIAlertController alertControllerWithTitle:TO_NSSTRING(_profile->username) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSString* link=[NSString stringWithFormat:@"https://anixart-app.com/profile/%lld",(long long)static_cast<int64_t>(_profile->id)];
    [a addAction:[UIAlertAction actionWithTitle:@"Поделиться" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){UIActivityViewController* share=[[UIActivityViewController alloc] initWithActivityItems:@[link] applicationActivities:nil];if(sender)share.popoverPresentationController.barButtonItem=sender;else{share.popoverPresentationController.sourceView=source;share.popoverPresentationController.sourceRect=source.bounds;}[self presentViewController:share animated:YES completion:nil];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Копировать ссылку" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){UIPasteboard.generalPasteboard.string=link;}]];
    [a addAction:[UIAlertAction actionWithTitle:@"История никнейма" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[self.navigationController pushViewController:[[AniSocialLists alloc] initWithProfileID:self->_profile->id kind:AniSocialListLogins] animated:YES];}]];
    if(!_is_my_profile){
        BOOL blocked=_profile->is_blocked;
        [a addAction:[UIAlertAction actionWithTitle:blocked?@"Разблокировать":@"Заблокировать" style:UIAlertActionStyleDestructive handler:^(UIAlertAction* x){
            UIAlertController* confirm=[UIAlertController alertControllerWithTitle:blocked?@"Разблокировать профиль?":@"Заблокировать профиль?" message:nil preferredStyle:UIAlertControllerStyleAlert];
            [confirm addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
            [confirm addAction:[UIAlertAction actionWithTitle:@"Подтвердить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction* y){
                [self->_api_proxy asyncCall:^BOOL(anixart::Api* api){if(blocked)api->profiles().remove_from_block_list(self->_profile->id);else api->profiles().add_to_block_list(self->_profile->id);return NO;} completion:^(BOOL failed){if(!failed)[self loadProfile];else {UIAlertController* err=[UIAlertController alertControllerWithTitle:@"Не удалось изменить блокировку" message:@"Повторите позже." preferredStyle:UIAlertControllerStyleAlert];[err addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:err animated:YES completion:nil];}}];
            }]];
            [self presentViewController:confirm animated:YES completion:nil];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    if(sender)a.popoverPresentationController.barButtonItem=sender;else{a.popoverPresentationController.sourceView=source;a.popoverPresentationController.sourceRect=source.bounds;}
    [self presentViewController:a animated:YES completion:nil];
}
-(void)onVotesShowAllPressed {
    [self.navigationController pushViewController:[[ReleasesVotesViewController alloc] initWithPages:_api_proxy.api->releases().profile_voted_releases(_profile->id, anixart::Release::ByVoteSort::Descending, 0)] animated:YES];
}

-(void)onListsShowAllPressed {
    ProfileListsPageViewController* view_controller = [[ProfileListsPageViewController alloc] initWithProfileID:_profile->id];
    view_controller.title = [NSString stringWithFormat:@"%@ %@", NSLocalizedString(@"app.profile.lists_pages", ""), TO_NSSTRING(_profile->username)];
    [self.navigationController pushViewController:view_controller animated:YES];
}

-(void)didReloadForLoadableView:(LoadableView*)loadable_view {
    [self loadProfile];
}

-(IBAction)onRefresh:(UIRefreshControl*)refresh_control {
    [self loadProfile];
}

@end
