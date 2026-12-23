//
//  CommentsTableView.m
//  AniAnglia
//
//  Created by Toilettrauma on 12.04.2025.
//

#import <Foundation/Foundation.h>
#import "CommentsTableViewController.h"
#import "LoadableView.h"
#import "AppColor.h"
#import "AniDesign.h"
#import "LibanixartApi.h"
#import "ProfileViewController.h"
#import "StringCvt.h"
#import "TimeCvt.h"
#import "ReleaseViewController.h"
#import "CommentRepliesViewController.h"
#import "CollectionViewController.h"
#import "AppDataController.h"
#include <cmath>

@interface CommentsTableViewCell ()
@property(nonatomic, retain) UIView* content_view;
@property(nonatomic, retain) UIButton* avatar_button;
@property(nonatomic, retain) LoadableImageView* avatar_image_view;
@property(nonatomic, retain) UILabel* username_label;
@property(nonatomic, retain) UILabel* origin_label;
@property(nonatomic, retain) UIImageView* edited_image_view;
@property(nonatomic, retain) UILabel* publish_date_label;
@property(nonatomic, retain) UILabel* origin_name_label;
@property(nonatomic, retain) UILabel* content_label;
@property(nonatomic, retain) UIView* content_container_view;
@property(nonatomic, retain) UIButton* reply_button;
@property(nonatomic, retain) UIButton* show_replies_button;
@property(nonatomic, retain) UIButton* upvote_button;
@property(nonatomic, retain) UIButton* downvote_button;
@property(nonatomic, retain) UILabel* vote_count_label;
@property(nonatomic, retain) UIStackView* origin_row;
@property(nonatomic) UIEdgeInsets normal_edge_insets;

@property(nonatomic, retain) UIVisualEffectView* blur_effect_view;
@property(nonatomic, retain) UIButton* spoiler_show_button;

-(void)highlightCell;
-(void)setAdditionalContentInsets:(UIEdgeInsets)insets;

@end

@interface CommentsTableViewController () <UITableViewDataSource, UITableViewDelegate, UITableViewDataSourcePrefetching, CommentsTableViewCellDelegate, LoadableViewDelegate>
@property(nonatomic) BOOL is_first_loading;
@property(nonatomic) UIEdgeInsets content_insets;
@property(nonatomic, retain) CommentsPageableDataProvider* data_provider;
@property(nonatomic) LibanixartApi* api_proxy;
@property(nonatomic, retain) NSLock* lock;
@property(nonatomic, retain) UITableView* table_view;
@property(nonatomic, retain) LoadableView* loadable_view;
@property(nonatomic) NSInteger highlight_cell_index;

-(void)setHeaderView:(UIView*)header_view;
@end

static UIFont* commentFont(CGFloat size,UIFontWeight weight,UIFontTextStyle style,UITraitCollection* traits) {
    return [[UIFontMetrics metricsForTextStyle:style] scaledFontForFont:[UIFont systemFontOfSize:size weight:weight] compatibleWithTraitCollection:traits];
}

@implementation CommentsTableViewCell

+(NSString*)getIdentifier {
    return @"CommentsTableViewCell";
}

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier {
    self = [super initWithStyle:style reuseIdentifier:reuse_identifier];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    self.backgroundColor=UIColor.clearColor;
    self.contentView.backgroundColor=UIColor.clearColor;
    UIView* selected=[UIView new];selected.backgroundColor=UIColor.clearColor;self.selectedBackgroundView=selected;
    _content_view=[UIView new];
    _content_view.layoutMargins=_normal_edge_insets=UIEdgeInsetsMake(10,12,10,12);

    _avatar_button=[UIButton buttonWithType:UIButtonTypeSystem];
    [_avatar_button addTarget:self action:@selector(onAvatarPressed:) forControlEvents:UIControlEventTouchUpInside];
    _avatar_button.accessibilityLabel=@"Профиль автора";
    _avatar_image_view=[LoadableImageView new];_avatar_image_view.clipsToBounds=YES;_avatar_image_view.layer.cornerRadius=18;
    _avatar_image_view.userInteractionEnabled=NO;_avatar_image_view.translatesAutoresizingMaskIntoConstraints=NO;
    [_avatar_button addSubview:_avatar_image_view];
    [NSLayoutConstraint activateConstraints:@[
        [_avatar_button.widthAnchor constraintEqualToConstant:36],[_avatar_button.heightAnchor constraintEqualToConstant:36],
        [_avatar_image_view.topAnchor constraintEqualToAnchor:_avatar_button.topAnchor],[_avatar_image_view.bottomAnchor constraintEqualToAnchor:_avatar_button.bottomAnchor],[_avatar_image_view.leadingAnchor constraintEqualToAnchor:_avatar_button.leadingAnchor],[_avatar_image_view.trailingAnchor constraintEqualToAnchor:_avatar_button.trailingAnchor]
    ]];

    _username_label=[UILabel new];_username_label.numberOfLines=1;_username_label.lineBreakMode=NSLineBreakByTruncatingTail;
    _origin_label=[UILabel new];_publish_date_label=[UILabel new];_origin_name_label=[UILabel new];
    _origin_name_label.numberOfLines=1;_origin_name_label.lineBreakMode=NSLineBreakByTruncatingTail;
    _edited_image_view=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"pencil"]];_edited_image_view.contentMode=UIViewContentModeScaleAspectFit;_edited_image_view.hidden=YES;
    _edited_image_view.accessibilityLabel=@"Изменено";_edited_image_view.isAccessibilityElement=YES;
    NSLayoutConstraint* editWidth=[_edited_image_view.widthAnchor constraintEqualToConstant:12];editWidth.priority=999;editWidth.active=YES;
    [_edited_image_view.heightAnchor constraintEqualToConstant:12].active=YES;
    [_username_label setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_publish_date_label setContentCompressionResistancePriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    [_origin_label setContentCompressionResistancePriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    [_origin_name_label setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView* authorLine=[[UIStackView alloc] initWithArrangedSubviews:@[_username_label,_edited_image_view]];
    authorLine.axis=UILayoutConstraintAxisHorizontal;authorLine.alignment=UIStackViewAlignmentCenter;authorLine.spacing=5;
    UIStackView* author=[[UIStackView alloc] initWithArrangedSubviews:@[authorLine,_publish_date_label]];
    author.axis=UILayoutConstraintAxisVertical;author.spacing=2;author.alignment=UIStackViewAlignmentFill;
    UIStackView* header=[[UIStackView alloc] initWithArrangedSubviews:@[_avatar_button,author]];
    header.axis=UILayoutConstraintAxisHorizontal;header.alignment=UIStackViewAlignmentCenter;header.spacing=9;
    _origin_row=[[UIStackView alloc] initWithArrangedSubviews:@[_origin_label,_origin_name_label]];
    _origin_row.axis=UILayoutConstraintAxisHorizontal;_origin_row.alignment=UIStackViewAlignmentCenter;_origin_row.spacing=5;_origin_row.hidden=YES;

    _content_container_view=[UIView new];_content_container_view.clipsToBounds=YES;
    _content_label=[UILabel new];_content_label.numberOfLines=0;_content_label.lineBreakMode=NSLineBreakByWordWrapping;
    _content_label.translatesAutoresizingMaskIntoConstraints=NO;
    [_content_container_view addSubview:_content_label];
    [NSLayoutConstraint activateConstraints:@[
        [_content_label.topAnchor constraintEqualToAnchor:_content_container_view.topAnchor constant:1],
        [_content_label.leadingAnchor constraintEqualToAnchor:_content_container_view.leadingAnchor],
        [_content_label.trailingAnchor constraintEqualToAnchor:_content_container_view.trailingAnchor],
        [_content_label.bottomAnchor constraintEqualToAnchor:_content_container_view.bottomAnchor constant:-1]
    ]];

    _reply_button=[UIButton buttonWithType:UIButtonTypeSystem];
    [_reply_button setTitle:NSLocalizedString(@"app.comments.reply_button.title",@"") forState:UIControlStateNormal];
    [_reply_button addTarget:self action:@selector(onReplyButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [_reply_button setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    _reply_button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;

    _upvote_button=[UIButton buttonWithType:UIButtonTypeSystem];
    [_upvote_button setImage:[UIImage systemImageNamed:@"heart" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    [_upvote_button addTarget:self action:@selector(onUpvoteButtonPressed:) forControlEvents:UIControlEventTouchUpInside];_upvote_button.accessibilityLabel=@"Нравится";
    _downvote_button=[UIButton buttonWithType:UIButtonTypeSystem];
    [_downvote_button setImage:[UIImage systemImageNamed:@"hand.thumbsdown" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    [_downvote_button addTarget:self action:@selector(onDownvoteButtonPressed:) forControlEvents:UIControlEventTouchUpInside];_downvote_button.accessibilityLabel=@"Не нравится";
    for(UIButton* button in @[_upvote_button,_downvote_button]){
        [button.widthAnchor constraintEqualToConstant:36].active=YES;[button.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;
        button.layer.cornerRadius=13;button.layer.cornerCurve=kCACornerCurveContinuous;
    }
    _vote_count_label=[UILabel new];_vote_count_label.textAlignment=NSTextAlignmentCenter;[_vote_count_label.widthAnchor constraintGreaterThanOrEqualToConstant:23].active=YES;
    [_vote_count_label setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIView* spacer=[UIView new];[spacer setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView* actions=[[UIStackView alloc] initWithArrangedSubviews:@[_reply_button,spacer,_upvote_button,_vote_count_label,_downvote_button]];
    actions.axis=UILayoutConstraintAxisHorizontal;actions.alignment=UIStackViewAlignmentCenter;actions.spacing=5;
    [_reply_button.heightAnchor constraintGreaterThanOrEqualToConstant:36].active=YES;

    _show_replies_button=[UIButton buttonWithType:UIButtonTypeSystem];_show_replies_button.hidden=YES;
    [_show_replies_button setImage:[UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    [_show_replies_button addTarget:self action:@selector(onShowRepliesButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _show_replies_button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;
    _show_replies_button.contentEdgeInsets=UIEdgeInsetsMake(6,9,6,9);
    _show_replies_button.layer.cornerRadius=12;_show_replies_button.layer.cornerCurve=kCACornerCurveContinuous;
    NSLayoutConstraint* repliesHeight=[_show_replies_button.heightAnchor constraintGreaterThanOrEqualToConstant:32];repliesHeight.priority=999;repliesHeight.active=YES;

    _blur_effect_view=[[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    _blur_effect_view.layer.cornerRadius=10;_blur_effect_view.clipsToBounds=YES;_blur_effect_view.translatesAutoresizingMaskIntoConstraints=NO;
    _spoiler_show_button=[UIButton buttonWithType:UIButtonTypeSystem];
    [_spoiler_show_button setTitle:NSLocalizedString(@"app.comments.spoiler.show",@"") forState:UIControlStateNormal];
    [_spoiler_show_button addTarget:self action:@selector(onSpoilerShowButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _spoiler_show_button.translatesAutoresizingMaskIntoConstraints=NO;

    UIStackView* stack=[[UIStackView alloc] initWithArrangedSubviews:@[header,_origin_row,_content_container_view,actions,_show_replies_button]];
    stack.axis=UILayoutConstraintAxisVertical;stack.alignment=UIStackViewAlignmentFill;stack.spacing=6;
    stack.translatesAutoresizingMaskIntoConstraints=NO;_content_view.translatesAutoresizingMaskIntoConstraints=NO;
    [self.contentView addSubview:_content_view];[_content_view addSubview:stack];
    // Insets belong outside the rounded card; all subviews form a stable,
    // vertically self-sizing chain for weekly comments and full lists.
    [NSLayoutConstraint activateConstraints:@[
        [_content_view.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:4],
        [_content_view.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4],
        [_content_view.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:10],
        [_content_view.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-10],
        [stack.topAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.topAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.trailingAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.bottomAnchor]
    ]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(onCommentDesignChanged:) name:@"AnideluxDesignChanged" object:nil];
}
-(void)setupLayout {
    if(!_content_view)return;
    self.backgroundColor=UIColor.clearColor;self.contentView.backgroundColor=UIColor.clearColor;
    AniStyleCard(_content_view,20);
    UITraitCollection* traits=self.traitCollection;
    _username_label.font=commentFont(13,UIFontWeightSemibold,UIFontTextStyleSubheadline,traits);
    _publish_date_label.font=commentFont(11,UIFontWeightRegular,UIFontTextStyleCaption2,traits);
    _origin_label.font=commentFont(11,UIFontWeightRegular,UIFontTextStyleCaption2,traits);
    _origin_name_label.font=commentFont(12,UIFontWeightMedium,UIFontTextStyleCaption1,traits);
    _content_label.font=commentFont(14,UIFontWeightRegular,UIFontTextStyleBody,traits);
    _vote_count_label.font=commentFont(12,UIFontWeightMedium,UIFontTextStyleCaption1,traits);
    for(UILabel* label in @[_username_label,_publish_date_label,_origin_label,_origin_name_label,_content_label,_vote_count_label])label.adjustsFontForContentSizeCategory=YES;
    for(UIButton* button in @[_reply_button,_show_replies_button,_spoiler_show_button]){
        button.titleLabel.font=commentFont(12,UIFontWeightSemibold,UIFontTextStyleFootnote,traits);
        button.titleLabel.adjustsFontForContentSizeCategory=YES;
        button.titleLabel.adjustsFontSizeToFitWidth=YES;button.titleLabel.minimumScaleFactor=.78;
        [button setTitleColor:[AppColorProvider primaryColor] forState:UIControlStateNormal];button.tintColor=[AppColorProvider primaryColor];
    }
    _avatar_image_view.backgroundColor=[AppColorProvider foregroundColor2];
    _username_label.textColor=[AppColorProvider textColor];
    _publish_date_label.textColor=[AppColorProvider textSecondaryColor];
    _origin_label.textColor=[AppColorProvider textSecondaryColor];_origin_name_label.textColor=[AppColorProvider primaryColor];
    _content_label.textColor=[AppColorProvider textColor];_vote_count_label.textColor=[AppColorProvider textSecondaryColor];
    _edited_image_view.tintColor=[AppColorProvider textSecondaryColor];
    _show_replies_button.backgroundColor=AniGlassSelectionColor();
    _upvote_button.tintColor=[AppColorProvider primaryColor];_downvote_button.tintColor=[AppColorProvider primaryColor];
    _upvote_button.backgroundColor=AniGlassSelectionColor();_downvote_button.backgroundColor=AniGlassSelectionColor();
    _blur_effect_view.contentView.backgroundColor=[AppColorProvider foregroundColor2];
}
-(void)onCommentDesignChanged:(NSNotification*)note{[self setupLayout];}
-(void)traitCollectionDidChange:(UITraitCollection*)previous{
    [super traitCollectionDidChange:previous];[self setupLayout];
}
-(void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    [super setHighlighted:highlighted animated:animated];
    if(!_content_view)return;
    if(highlighted)_content_view.backgroundColor=AniGlassSelectionColor();else AniStyleCard(_content_view,20);
}
-(void)prepareForReuse {
    [super prepareForReuse];[self setOrigin:nil name:nil];[self setRepliesCount:0];[self setIsSpoiler:NO];[self setIsEdited:NO];[self setupLayout];
}

-(void)setBlurred:(BOOL)blurred {
    _content_label.alpha=blurred?0:1;_content_label.accessibilityElementsHidden=blurred;_content_label.isAccessibilityElement=!blurred;
    if (blurred) {
        if(_blur_effect_view.superview)return;
        [_content_container_view addSubview:_blur_effect_view];
        [_content_container_view addSubview:_spoiler_show_button];
        
        [NSLayoutConstraint activateConstraints:@[
            [_blur_effect_view.topAnchor constraintEqualToAnchor:_content_container_view.topAnchor],
            [_blur_effect_view.leadingAnchor constraintEqualToAnchor:_content_container_view.leadingAnchor],
            [_blur_effect_view.trailingAnchor constraintEqualToAnchor:_content_container_view.trailingAnchor],
            [_blur_effect_view.bottomAnchor constraintEqualToAnchor:_content_container_view.bottomAnchor],
            
            [_spoiler_show_button.topAnchor constraintEqualToAnchor:_content_container_view.topAnchor],
            [_spoiler_show_button.leadingAnchor constraintEqualToAnchor:_content_container_view.leadingAnchor],
            [_spoiler_show_button.trailingAnchor constraintEqualToAnchor:_content_container_view.trailingAnchor],
            [_spoiler_show_button.bottomAnchor constraintEqualToAnchor:_content_container_view.bottomAnchor],
        ]];
    } else {
        [_blur_effect_view removeFromSuperview];
        [_spoiler_show_button removeFromSuperview];
    }
}

-(void)setAdditionalContentInsets:(UIEdgeInsets)insets {
    _content_view.layoutMargins = UIEdgeInsetsMake(_normal_edge_insets.top + insets.top, _normal_edge_insets.left + insets.left, _normal_edge_insets.bottom + insets.bottom, _normal_edge_insets.right + insets.right);
}
-(void)setContentInsets:(UIEdgeInsets)insets {
    _content_view.layoutMargins = _normal_edge_insets = insets;
}

-(void)setAvatarUrl:(NSURL*)url {
    [_avatar_image_view tryLoadImageWithURL:url];
}
-(void)setUsername:(NSString*)username {
    _username_label.text = username;
}
-(void)setPublishDate:(NSString*)publish_date {
    _publish_date_label.text = publish_date;
}
-(void)setContent:(NSString*)content {
    _content_label.text = content;
//    [_content_label sizeToFit];
}
-(void)setVoteCount:(NSInteger)vote_count {
    _vote_count_label.text = [@(vote_count) stringValue];
}

-(void)setOrigin:(NSString*)origin name:(NSString*)name {
    _origin_label.text = origin;
    _origin_name_label.text = name;
    _origin_label.hidden=origin.length==0;_origin_name_label.hidden=name.length==0;
    _origin_row.hidden=origin.length==0&&name.length==0;
}
-(void)setRepliesCount:(NSInteger)replies_count {
    _show_replies_button.hidden=replies_count<=0;
    NSString* base=NSLocalizedString(@"app.comments.show_replies_button.title",@"");
    [_show_replies_button setTitle:[NSString stringWithFormat:@"  %@ · %ld",base,(long)MAX(0,replies_count)] forState:UIControlStateNormal];
    _show_replies_button.accessibilityLabel=[NSString stringWithFormat:@"%@: %ld",base,(long)MAX(0,replies_count)];
}
-(void)setIsSpoiler:(BOOL)is_spoiler {
    [self setBlurred:is_spoiler];
}
-(void)setIsEdited:(BOOL)is_edited {
    _edited_image_view.hidden = !is_edited;
}

-(void)highlightCell {
    if(!AniAnimationsEnabled()){[self setHighlighted:NO animated:NO];return;}
    [self setHighlighted:YES animated:YES];
    [UIView animateWithDuration:1.0 animations:^{AniStyleCard(self->_content_view,20);} completion:^(BOOL done){[self setHighlighted:NO animated:NO];}];
}

-(IBAction)onAvatarPressed:(UIButton*)sender {
    [_delegate didAvatarPressedCommentForTableViewCell:self];
}
-(IBAction)onReplyButtonPressed:(UIButton*)sender {
    [_delegate didReplyPressedCommentForTableViewCell:self];
}
-(IBAction)onShowRepliesButtonPressed:(UIButton*)sender {
    [_delegate didShowRepliesPressedForCommentTableViewCell:self];
}
-(IBAction)onUpvoteButtonPressed:(UIButton*)sender {
    [_delegate didUpvotePressedForCommentTableViewCell:self];
}
-(IBAction)onDownvoteButtonPressed:(UIButton*)sender {
    [_delegate didDownvotePressedForCommentTableViewCell:self];
}

-(IBAction)onSpoilerShowButtonPressed:(UIButton*)sender {
    [self setBlurred:NO];
}


@end

@implementation CommentsTableViewController
@synthesize is_container_view_controller=_is_container_view_controller;

-(instancetype)initWithTableView:(UITableView*)table_view pages:(anixart::Pageable<anixart::Comment>::UPtr)pages {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _lock = [NSLock new];
    _table_view = table_view;
    _data_provider = [[CommentsPageableDataProvider alloc] initWithPages:std::move(pages)];
    _data_provider.delegate = self;
    _enable_origin_reference = NO;
    _is_first_loading = YES;
    _content_insets = UIEdgeInsetsZero;
    _highlight_cell_index = -1;
    
    __weak auto weak_self = self;
    
    [_data_provider setEditHandler:^(anixart::Comment::Ptr comment) {
        [weak_self onEditSelectedForComment:comment];
    }];
    [_data_provider setReportHandler:^(anixart::Comment::Ptr comment) {
        [weak_self onReportSelectedForComment:comment];
    }];
    [_data_provider loadCurrentPage];
    
    return self;
}

-(instancetype)initWithTableView:(UITableView*)table_view dataProvider:(CommentsPageableDataProvider*)data_provider {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _lock = [NSLock new];
    _table_view = table_view;
    _data_provider = data_provider;
    _data_provider.delegate = self;
    _enable_origin_reference = NO;
    _is_first_loading = NO;
    _content_insets = UIEdgeInsetsZero;
    _highlight_cell_index = -1;
    
    return self;
}

-(void)loadView {
    [super loadView];
    
    if (!_table_view) {
        _table_view = [UITableView new];
    }
    _table_view.dataSource = self;
    _table_view.delegate = self;
    _table_view.prefetchDataSource = self;
    _table_view.contentInsetAdjustmentBehavior = _is_container_view_controller ? UIScrollViewContentInsetAdjustmentNever : UIScrollViewContentInsetAdjustmentAutomatic;
    self.view = _table_view;
    self.tableView = _table_view;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupLayout];
    [_table_view reloadData];
}

-(void)setup {
    [_table_view registerClass:CommentsTableViewCell.class forCellReuseIdentifier:[CommentsTableViewCell getIdentifier]];
    _table_view.rowHeight = UITableViewAutomaticDimension;
    _table_view.estimatedRowHeight=125;
    _table_view.separatorStyle=UITableViewCellSeparatorStyleNone;
    _table_view.scrollEnabled=!_is_container_view_controller;
    _table_view.backgroundView=nil;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(onCommentDesignChanged:) name:@"AnideluxDesignChanged" object:nil];
    
    _loadable_view = [LoadableView new];
    _loadable_view.delegate = self;
    
    [self.view addSubview:_loadable_view];
    
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_loadable_view.centerXAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerXAnchor],
        [_loadable_view.centerYAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerYAnchor]
    ]];
    if (_is_first_loading) {
        [_loadable_view startLoading];
    }
}

-(void)setupLayout {
    UIColor* background=_is_container_view_controller?UIColor.clearColor:[AppColorProvider backgroundColor];
    self.view.backgroundColor=background;
    _table_view.backgroundColor=background;
}
-(void)onCommentDesignChanged:(NSNotification*)note{[self setupLayout];[_table_view reloadData];[self resizeHeaderIfNeeded];}
-(void)traitCollectionDidChange:(UITraitCollection*)previous{[super traitCollectionDidChange:previous];[self setupLayout];}
-(void)setIs_container_view_controller:(BOOL)embedded {
    _is_container_view_controller=embedded;
    if(self.isViewLoaded){_table_view.contentInsetAdjustmentBehavior=embedded?UIScrollViewContentInsetAdjustmentNever:UIScrollViewContentInsetAdjustmentAutomatic;_table_view.scrollEnabled=!embedded;[self setupLayout];}
}
-(void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];[self resizeHeaderIfNeeded];}

-(CGFloat)tableView:(UITableView *)table_view heightForRowAtIndexPath:(NSIndexPath *)index_path {
    return UITableViewAutomaticDimension;
}

-(void)setPages:(anixart::Pageable<anixart::Comment>::UPtr)pages {
    [_data_provider setPages:std::move(pages)];
}

-(void)setDataProvider:(CommentsPageableDataProvider*)data_provider {
    _data_provider = data_provider;
    if (_data_provider) {
        _data_provider.delegate = self;
        // TODO: if needed
        [_data_provider loadCurrentPage];
    }
}

-(void)clear {
    [_data_provider clear];
}

-(void)refresh {
    [_data_provider refresh];
}

-(void)reload {
    [_data_provider reload];
}

-(void)setHeaderView:(UIView*)header_view {
    header_view.translatesAutoresizingMaskIntoConstraints=YES;
    _table_view.tableHeaderView=header_view;[self resizeHeaderIfNeeded];
}
-(void)resizeHeaderIfNeeded {
    UIView* header=_table_view.tableHeaderView;CGFloat width=CGRectGetWidth(_table_view.bounds);
    if(!header||width<1)return;
    UIView* fitting=[header isKindOfClass:UITableViewCell.class]?((UITableViewCell*)header).contentView:header;
    CGSize size=[fitting systemLayoutSizeFittingSize:CGSizeMake(width,UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    CGFloat height=ceil(size.height);if(height<1)return;
    if(fabs(CGRectGetWidth(header.frame)-width)<.5&&fabs(CGRectGetHeight(header.frame)-height)<.5)return;
    header.frame=CGRectMake(0,0,width,height);_table_view.tableHeaderView=header;
}

-(void)setContentInsets:(UIEdgeInsets)insets {
    _content_insets = insets;
}

-(CGPoint)getContentOffset {
    return _table_view.contentOffset;
}

-(void)setContentOffset:(CGPoint)point {
    [_table_view setContentOffset:point animated:NO];
}

-(void)setKeyboardDismissMode:(UIScrollViewKeyboardDismissMode)dismiss_mode {
    _table_view.keyboardDismissMode = dismiss_mode;
}

-(NSInteger)getCommentIndex:(anixart::CommentID)comment_id {
    return [_data_provider getCommentIndex:comment_id];
}

-(void)scrollToCommentAtIndex:(NSInteger)comment_index {
    if (comment_index >= [_data_provider getItemsCount]) {
        return;
    }
    NSIndexPath* index_path = [NSIndexPath indexPathForRow:comment_index inSection:0];
    [_table_view scrollToRowAtIndexPath:index_path atScrollPosition:UITableViewScrollPositionBottom animated:YES];
    
    _highlight_cell_index = comment_index;
}

-(void)callDelegateDidGotPageAtIndex:(NSInteger)page_index {
    if ([_delegate respondsToSelector:@selector(commentsTableView:didGotPageAtIndex:)]) {
        [_delegate commentsTableView:_table_view didGotPageAtIndex:page_index];
    }
}
-(void)callDelegateDidFailedPageAtIndex:(NSInteger)page_index {
    if ([_delegate respondsToSelector:@selector(commentsTableView:didFailedPageAtIndex:)]) {
        [_delegate commentsTableView:_table_view didFailedPageAtIndex:page_index];
    }
}

-(NSInteger)tableView:(UITableView*)table_view numberOfRowsInSection:(NSInteger)section {
    return [_data_provider getItemsCount];
}

-(void)tableView:(UITableView*)table_view willDisplayCell:(UITableViewCell*)cell forRowAtIndexPath:(NSIndexPath*)index_path {
    if (_highlight_cell_index < 0) {
        return;
    }
    NSInteger index = index_path.row;
    if (index != _highlight_cell_index) {
        return;
    }
    _highlight_cell_index = -1;
    
    if([cell isKindOfClass:CommentsTableViewCell.class])[(CommentsTableViewCell*)cell highlightCell];
}

-(UITableViewCell*)tableView:(UITableView*)table_view cellForRowAtIndexPath:(NSIndexPath*)index_path {
    CommentsTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[CommentsTableViewCell getIdentifier] forIndexPath:index_path];
    NSInteger index = index_path.row;
    anixart::Comment::Ptr comment = [_data_provider getCommentAtIndex:index];
    NSURL* avatar_url = [NSURL URLWithString:TO_NSSTRING(comment->author->avatar_url)];
    
    cell.selectionStyle = _enable_origin_reference ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    cell.delegate = self;
    [cell setAvatarUrl:avatar_url];
    [cell setUsername:TO_NSSTRING(comment->author->username)];
    [cell setPublishDate:[NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(comment->date) dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle]];
    [cell setContent:TO_NSSTRING(comment->message)];
    [cell setRepliesCount:comment->reply_count];
    [cell setVoteCount:comment->vote_count];
    [cell setIsSpoiler:comment->is_spoiler];
    [cell setIsEdited:comment->is_edited];
    [cell setOrigin:nil name:nil];
    if (_enable_origin_reference) {
        if (comment->collection) {
            [cell setOrigin:NSLocalizedString(@"app.comments.origin.collection", "") name:TO_NSSTRING(comment->collection->title)];
        }
        else if (comment->release) {
            [cell setOrigin:NSLocalizedString(@"app.comments.origin.release", "") name:TO_NSSTRING(comment->release->title_ru)];
        }
        else {
            [cell setOrigin:nil name:nil];
        }
    }
    [cell setAdditionalContentInsets:_content_insets];
    
    return cell;
}

-(UIContextMenuConfiguration *)tableView:(UITableView *)table_view contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)index_path point:(CGPoint)point {
    NSInteger index = index_path.row;
    return [_data_provider getContextMenuConfigurationForItemAtIndex:index];
}

-(void)tableView:(UITableView*)table_view
prefetchRowsAtIndexPaths:(NSArray<NSIndexPath*>*)index_paths {
    if (!_data_provider || [_data_provider isEnd]) {
        return;
    }
    NSUInteger item_count = [_table_view numberOfRowsInSection:0];
    for (NSIndexPath* index_path in index_paths) {
        if ([index_path row] >= item_count - 1) {
            [_data_provider loadNextPage];
            return;
        }
    }
}

-(void)tableView:(UITableView*)table_view didSelectRowAtIndexPath:(NSIndexPath*)index_path {
    [table_view deselectRowAtIndexPath:index_path animated:YES];
    
    if (_enable_origin_reference) {
        NSInteger index = index_path.row;
        anixart::Comment::Ptr comment = [_data_provider getCommentAtIndex:index];
        if (comment->collection) {
            [self.navigationController pushViewController:[[CollectionViewController alloc] initWithCollectionID:comment->collection->id] animated:YES];
        }
        else if (comment->release) {
            [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:comment->release->id] animated:YES];
        }
    }
}

-(void)didShowRepliesPressedForCommentTableViewCell:(CommentsTableViewCell*)comment_table_view_cell {
    NSIndexPath* index_path = [_table_view indexPathForCell:comment_table_view_cell];
    NSInteger index = index_path.row;
    anixart::Comment::Ptr comment = [_data_provider getCommentAtIndex:index];
    
    [self.navigationController pushViewController:[[CommentRepliesViewController alloc] initWithComment:comment] animated:YES];
}
-(void)didUpvotePressedForCommentTableViewCell:(CommentsTableViewCell*)comment_table_view_cell {
    NSIndexPath* index_path = [_table_view indexPathForCell:comment_table_view_cell];
    NSInteger index = index_path.row;
    anixart::Comment::Ptr comment = [_data_provider getCommentAtIndex:index];
    BOOL is_release_comment = comment->release ? YES : NO;
    
    // TODO: add UI response
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        if (is_release_comment) {
            api->releases().vote_release_comment(comment->id, anixart::Comment::Sign::Positive);
        } else {
            api->collections().vote_collection_comment(comment->id, anixart::Comment::Sign::Positive);
        }
        return YES;
    } withUICompletion:^{
        
    }];
}
-(void)didDownvotePressedForCommentTableViewCell:(CommentsTableViewCell*)comment_table_view_cell {
    NSIndexPath* index_path = [_table_view indexPathForCell:comment_table_view_cell];
    NSInteger index = index_path.row;
    anixart::Comment::Ptr comment = [_data_provider getCommentAtIndex:index];
    BOOL is_release_comment = comment->release ? YES : NO;
    
    // TODO: add UI response
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        if (is_release_comment) {
            api->releases().vote_release_comment(comment->id, anixart::Comment::Sign::Negative);
        } else {
            api->collections().vote_collection_comment(comment->id, anixart::Comment::Sign::Negative);
        }
        return YES;
    } withUICompletion:^{
        
    }];
}
-(void)didReplyPressedCommentForTableViewCell:(CommentsTableViewCell*)comment_table_view_cell {
    NSIndexPath* index_path = [_table_view indexPathForCell:comment_table_view_cell];
    NSInteger index = index_path.row;
    anixart::Comment::Ptr comment = [_data_provider getCommentAtIndex:index];
    
    [_delegate didReplyPressedForCommentsTableView:_table_view comment:comment];
}
-(void)didAvatarPressedCommentForTableViewCell:(CommentsTableViewCell*)comment_table_view_cell {
    NSIndexPath* index_path = [_table_view indexPathForCell:comment_table_view_cell];
    NSInteger index = index_path.row;
    anixart::Comment::Ptr comment = [_data_provider getCommentAtIndex:index];
    
    [self.navigationController pushViewController:[[ProfileViewController alloc] initWithProfileID:comment->author->id] animated:YES];
}

-(void)onEditSelectedForComment:(anixart::Comment::Ptr)comment {
    if ([_delegate respondsToSelector:@selector(commentsTableView:didEditContextMenuSelected:)]) {
        [_delegate commentsTableView:_table_view didEditContextMenuSelected:comment];
    }
}

-(void)onReportSelectedForComment:(anixart::Comment::Ptr)comment {
    // TODO
}

-(void)didUpdateDataForPageableDataProvider:(PageableDataProvider*)pageable_data_provider {
    [_table_view reloadData];
}

-(void)didReloadForLoadableView:(LoadableView*)loadable_view {
    [_loadable_view startLoading];
    [_data_provider loadCurrentPage];
}

-(void)pageableDataProvider:(PageableDataProvider*)pageable_data_provider didLoadPageAtIndex:(NSInteger)page_index {
    if (_is_first_loading) {
        _is_first_loading = NO;
        [_loadable_view endLoading];
    }
    [_table_view reloadData];
    [self callDelegateDidGotPageAtIndex:page_index];
}

-(void)pageableDataProvider:(PageableDataProvider*)pageable_data_provider didFailPageAtIndex:(NSInteger)page_index {
    if (_is_first_loading) {
        [_loadable_view endLoadingWithErrored:YES];
    } else {
        [_table_view reloadData];
    }
    [self callDelegateDidFailedPageAtIndex:page_index];
}

@end
