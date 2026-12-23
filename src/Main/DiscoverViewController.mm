//
//  DiscoverViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 28.08.2024.
//"

#import <Foundation/Foundation.h>
#import "DiscoverViewController.h"
#import "AniScheduleViewController.h"
#import "AniYearRecapViewController.h"
#import "ReleaseViewController.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "AppColor.h"
#import "AniDesign.h"
#import "AniCommunityLinks.h"
#import "ReleasesViewController.h"
#import "AniRecommendations.h"
#import "LoadableView.h"
#import "FilterViewController.h"
#import "CollectionsCollectionViewController.h"
#import "ReleasesCollectionViewController.h"
#import "CommentsTableViewController.h"
#import "DynamicTableView.h"
#import "CommentRepliesViewController.h"
#import "ReleasesTableViewController.h"
#import "SegmentedPageViewController.h"
#import "NamedSectionView.h"
#import "ReleasesPopularPageViewController.h"

// Recap is an entry to actual account history, not promotional sample statistics.
static UIButton* AniDiscoverYearBanner(id target, SEL action){
    UIButton* button=[UIButton buttonWithType:UIButtonTypeCustom];
    button.accessibilityLabel=@"Твои итоги 2026";button.accessibilityHint=@"Открыть статистику аниме за год";
    button.layer.cornerRadius=25;button.layer.cornerCurve=kCACornerCurveContinuous;button.clipsToBounds=YES;
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:NO];glass.userInteractionEnabled=NO;glass.translatesAutoresizingMaskIntoConstraints=NO;glass.clipsToBounds=YES;glass.layer.cornerRadius=25;
    UIView* pad=[UIView new];pad.backgroundColor=[[AppColorProvider primaryColor] colorWithAlphaComponent:.15];pad.layer.cornerRadius=17;pad.translatesAutoresizingMaskIntoConstraints=NO;pad.userInteractionEnabled=NO;
    UIImageView* symbol=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"sparkles" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:25 weight:UIImageSymbolWeightMedium]]];symbol.contentMode=UIViewContentModeCenter;symbol.tintColor=[AppColorProvider primaryColor];symbol.translatesAutoresizingMaskIntoConstraints=NO;
    UILabel* title=[UILabel new];title.text=@"Твои итоги 2026";title.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];title.adjustsFontForContentSizeCategory=YES;title.textColor=[AppColorProvider textColor];title.numberOfLines=1;
    UILabel* detail=[UILabel new];detail.text=@"Твой год в аниме";detail.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];detail.adjustsFontForContentSizeCategory=YES;detail.textColor=[AppColorProvider textSecondaryColor];detail.numberOfLines=2;
    UIStackView* labels=[[UIStackView alloc] initWithArrangedSubviews:@[title,detail]];labels.axis=UILayoutConstraintAxisVertical;labels.spacing=4;labels.translatesAutoresizingMaskIntoConstraints=NO;labels.userInteractionEnabled=NO;
    UIImageView* arrow=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightSemibold]]];arrow.tintColor=[AppColorProvider primaryColor];arrow.contentMode=UIViewContentModeCenter;arrow.translatesAutoresizingMaskIntoConstraints=NO;arrow.userInteractionEnabled=NO;
    [button addSubview:glass];[button addSubview:pad];[pad addSubview:symbol];[button addSubview:labels];[button addSubview:arrow];
    [NSLayoutConstraint activateConstraints:@[
        [glass.topAnchor constraintEqualToAnchor:button.topAnchor],[glass.bottomAnchor constraintEqualToAnchor:button.bottomAnchor],[glass.leadingAnchor constraintEqualToAnchor:button.leadingAnchor],[glass.trailingAnchor constraintEqualToAnchor:button.trailingAnchor],
        [pad.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:14],[pad.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],[pad.widthAnchor constraintEqualToConstant:48],[pad.heightAnchor constraintEqualToConstant:48],
        [symbol.centerXAnchor constraintEqualToAnchor:pad.centerXAnchor],[symbol.centerYAnchor constraintEqualToAnchor:pad.centerYAnchor],
        [arrow.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],[arrow.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-16],[arrow.widthAnchor constraintEqualToConstant:20],[arrow.heightAnchor constraintEqualToConstant:20],
        [labels.leadingAnchor constraintEqualToAnchor:pad.trailingAnchor constant:12],[labels.trailingAnchor constraintEqualToAnchor:arrow.leadingAnchor constant:-8],[labels.topAnchor constraintGreaterThanOrEqualToAnchor:button.topAnchor constant:12],[labels.bottomAnchor constraintLessThanOrEqualToAnchor:button.bottomAnchor constant:-12],[labels.centerYAnchor constraintEqualToAnchor:button.centerYAnchor]
    ]];
    [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];return button;
}

@class DiscoverInterestingView;
@class DiscoverOptionsView;

@protocol DiscoverInterestingViewDelegate <NSObject>
-(void)discoverInterestingView:(DiscoverInterestingView*)interesting_view didSelectInteresting:(anixart::Interesting::Ptr)interesting;
@end

@protocol DiscoverOptionsViewDelegate
-(void)didPopularPressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
-(void)didSchedulePressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
-(void)didCollectionsPressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
-(void)didRandomPressedForDiscoverOptionsView:(DiscoverOptionsView*)discover_options_view;
@end

@interface DiscoverInterestingViewCell : UICollectionViewCell
@property(nonatomic, retain) UILabel* title_label;
@property(nonatomic, retain) UILabel* description_label;
@property(nonatomic, retain) LoadableImageView* image_view;
@property(nonatomic, retain) CAGradientLayer* gradient_layer;

+(NSString*)getIdentifier;
-(instancetype)initWithFrame:(CGRect)frame;

-(void)setImageUrl:(NSURL*)image_url;
-(void)setTitle:(NSString*)title;
-(void)setDescription:(NSString*)description;
@end

@interface DiscoverInterestingView : UIView <UICollectionViewDelegate, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout> {
    std::vector<anixart::Interesting::Ptr> _interesting_arr;
}
@property(nonatomic, weak) id<DiscoverInterestingViewDelegate> delegate;
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) LoadableView* loadable_view;
@property(nonatomic, retain) UICollectionView* collection_view;

-(instancetype)init;

-(void)refresh;

@end

@interface DiscoverOptionsCollectionViewCell : UICollectionViewCell
@property(nonatomic, retain) UILabel* name_label;
@property(nonatomic, retain) UIImageView* image_view;
@property(nonatomic,strong) AniGlassView* tileGlass;
@property(nonatomic,strong) UIView* symbolPad;
@property(nonatomic,strong) UILabel* detailLabel;
@property(nonatomic,strong) UIImageView* chevron;
+(NSString*)getIdentifier;
-(void)setDetail:(NSString*)detail;
-(void)setName:(NSString*)name;
-(void)setImage:(UIImage *)image;
@end

@interface DiscoverOptionsView : UIView <UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout>
@property(nonatomic, weak) id<DiscoverOptionsViewDelegate> delegate;
@property(nonatomic, retain) UICollectionView* options_collection_view;
@property(nonatomic, retain) NSLayoutConstraint* height_constraint;

-(instancetype)init;
@end

@interface DiscoverViewController () <DiscoverInterestingViewDelegate, DiscoverOptionsViewDelegate, CommentsTableViewControllerDelegate>
@property(nonatomic) LibanixartApi* api_proxy;
@property(nonatomic, retain) UIScrollView* scroll_view;
@property(nonatomic, retain) UIStackView* content_stack_view;

@property(nonatomic, retain) DiscoverInterestingView* interesting_view;
@property(nonatomic, retain) DiscoverOptionsView* options_view;
@property(nonatomic, retain) ReleasesCollectionViewController* recomended_view_controller;
@property(nonatomic, retain) NamedSectionView* recomended_section_view;
@property(nonatomic,strong) AniRecommendationHeader* recommendationHeader;
@property(nonatomic) NSUInteger recommendationGeneration;
-(void)refreshRecommendations;
@property(nonatomic, retain) ReleasesCollectionViewController* discussing_view_controller;
@property(nonatomic, retain) NamedSectionView* discussing_section_view;
@property(nonatomic, retain) ReleasesCollectionViewController* watching_view_controller;
@property(nonatomic, retain) NamedSectionView* watching_section_view;
@property(nonatomic, retain) CollectionsCollectionViewController* collections_view_controller;
@property(nonatomic, retain) NamedSectionView* collections_section_view;
@property(nonatomic, retain) CommentsTableViewController* comments_view_controller;
@property(nonatomic, retain) NamedSectionView* comments_section_view;
-(void)showRecommendations;
@end

@implementation DiscoverInterestingViewCell

+(NSString*)getIdentifier {
    return @"DiscoverInterestingViewCell";
}

-(instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];

    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    self.layer.cornerRadius = 26.0;self.layer.cornerCurve=kCACornerCurveContinuous;
    self.layer.masksToBounds = YES;
    
    _gradient_layer = [CAGradientLayer layer];
    _gradient_layer.startPoint = CGPointMake(0, 0.3);
    _gradient_layer.endPoint = CGPointMake(0, 1);
    
    _image_view = [LoadableImageView new];

    _title_label = [UILabel new];
    [_title_label setFont:[UIFont boldSystemFontOfSize:_title_label.font.pointSize]];
    
    _description_label = [UILabel new];
    _description_label.numberOfLines = 2;
    
    [self.layer addSublayer:_gradient_layer];
    [self setBackgroundView:_image_view];
    [self addSubview:_title_label];
    [self addSubview:_description_label];
    
    _title_label.translatesAutoresizingMaskIntoConstraints = NO;
    _description_label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_title_label.topAnchor constraintGreaterThanOrEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_title_label.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_title_label.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],

        [_description_label.topAnchor constraintEqualToAnchor:_title_label.bottomAnchor constant:5],
        [_description_label.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_description_label.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_description_label.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}
-(void)setupLayout {
    self.backgroundColor = [AppColorProvider foregroundColor1];
    _gradient_layer.colors = @[(id)[UIColor clearColor].CGColor,(id)[UIColor colorWithWhite:.025 alpha:.96].CGColor];
    _image_view.backgroundColor = [UIColor clearColor];
    _title_label.textColor = UIColor.whiteColor;
    _description_label.textColor = [UIColor colorWithWhite:.9 alpha:1];
}
-(void)layoutSubviews {
    [super layoutSubviews];
    _gradient_layer.frame = self.bounds;
}

-(void)traitCollectionDidChange:(UITraitCollection *)previous_trait_collection {
    [super traitCollectionDidChange:previous_trait_collection];
    [self setupLayout];
}

-(void)setImageUrl:(NSURL*)image_url {
    [_image_view tryLoadImageWithURL:image_url];
}
-(void)setTitle:(NSString*)title {
    _title_label.text = title;
    [_title_label sizeToFit];
}
-(void)setDescription:(NSString*)description {
    _description_label.text = description;
    [_description_label sizeToFit];
}

@end

@implementation DiscoverInterestingView

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    
    [self setup];
    [self setupLayout];
    [self refresh];
    
    return self;
}
-(void)setup {
    _loadable_view = [LoadableView new];
    
    UICollectionViewFlowLayout* layout = [UICollectionViewFlowLayout new];
    layout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    _collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    [_collection_view registerClass:DiscoverInterestingViewCell.class forCellWithReuseIdentifier:[DiscoverInterestingViewCell getIdentifier]];
    _collection_view.dataSource = self;
    _collection_view.delegate = self;
    _collection_view.showsHorizontalScrollIndicator = NO;

    [self addSubview:_loadable_view];
    [self addSubview:_collection_view];
    
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    _collection_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_collection_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_collection_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_collection_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_collection_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor],
        
        [_loadable_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_loadable_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_loadable_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_loadable_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}

-(void)setupLayout {
    self.backgroundColor = [AppColorProvider backgroundColor];
}

-(void)refresh {
    [_loadable_view startLoading];
    
    __block std::vector<anixart::Interesting::Ptr> new_items;
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        new_items = api->search().interesting()->get();
        return YES;
    } withUICompletion:^{
        self->_interesting_arr = std::move(new_items);
        [self->_loadable_view endLoading];
        [self->_collection_view reloadData];
    }];
}

-(NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return _interesting_arr.size();
}

-(UICollectionViewCell*)collectionView:(UICollectionView *)collection_view cellForItemAtIndexPath:(NSIndexPath *)index_path {
    DiscoverInterestingViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[DiscoverInterestingViewCell getIdentifier] forIndexPath:index_path];
    NSInteger index = [index_path item];
    anixart::Interesting::Ptr& interesting = _interesting_arr[index];
    NSURL* image_url = [NSURL URLWithString:TO_NSSTRING(interesting->image_url)];
    
    [cell setImageUrl:image_url];
    [cell setTitle:TO_NSSTRING(interesting->title)];
    [cell setDescription:TO_NSSTRING(interesting->description)];
    return cell;
}

-(CGSize)collectionView:(UICollectionView *)collection_view layout:(UICollectionViewLayout *)collection_view_layout sizeForItemAtIndexPath:(NSIndexPath *)index_path {
    return CGSizeMake(collection_view.frame.size.height * (16. / 9), collection_view.frame.size.height);
}

-(void)collectionView:(UICollectionView *)collection_view didSelectItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    anixart::Interesting::Ptr& interesting = _interesting_arr[index];
    
    [_delegate discoverInterestingView:self didSelectInteresting:interesting];
}

@end

@implementation DiscoverOptionsCollectionViewCell
+(NSString*)getIdentifier{return @"DiscoverOptionsCollectionViewCell";}
-(instancetype)initWithFrame:(CGRect)frame{
    self=[super initWithFrame:frame];if(!self)return nil;
    self.layer.cornerRadius=24;self.layer.cornerCurve=kCACornerCurveContinuous;self.clipsToBounds=YES;
    self.contentView.clipsToBounds=YES;
    self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitButton;
    _tileGlass=[[AniGlassView alloc] initWithInteractive:NO];_tileGlass.userInteractionEnabled=NO;
    _tileGlass.clipsToBounds=YES;_tileGlass.layer.cornerRadius=24;_tileGlass.layer.cornerCurve=kCACornerCurveContinuous;
    _symbolPad=[UIView new];_symbolPad.clipsToBounds=YES;_symbolPad.layer.cornerRadius=14;_symbolPad.layer.cornerCurve=kCACornerCurveContinuous;
    _image_view=[UIImageView new];_image_view.contentMode=UIViewContentModeScaleAspectFit;
    _chevron=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold]]];
    _chevron.contentMode=UIViewContentModeCenter;
    _name_label=[UILabel new];_name_label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];_name_label.adjustsFontForContentSizeCategory=YES;_name_label.numberOfLines=1;_name_label.adjustsFontSizeToFitWidth=YES;_name_label.minimumScaleFactor=.8;
    _detailLabel=[UILabel new];_detailLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];_detailLabel.adjustsFontForContentSizeCategory=YES;_detailLabel.numberOfLines=1;_detailLabel.adjustsFontSizeToFitWidth=YES;_detailLabel.minimumScaleFactor=.8;
    for(UIView* v in @[_tileGlass,_symbolPad,_image_view,_chevron,_name_label,_detailLabel]){v.translatesAutoresizingMaskIntoConstraints=NO;[self.contentView addSubview:v];}
    [NSLayoutConstraint activateConstraints:@[
        [_tileGlass.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],[_tileGlass.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],[_tileGlass.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],[_tileGlass.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor],
        [_symbolPad.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:11],[_symbolPad.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:12],[_symbolPad.widthAnchor constraintEqualToConstant:34],[_symbolPad.heightAnchor constraintEqualToConstant:34],
        [_image_view.centerXAnchor constraintEqualToAnchor:_symbolPad.centerXAnchor],[_image_view.centerYAnchor constraintEqualToAnchor:_symbolPad.centerYAnchor],[_image_view.widthAnchor constraintEqualToConstant:21],[_image_view.heightAnchor constraintEqualToConstant:21],
        [_chevron.centerYAnchor constraintEqualToAnchor:_symbolPad.centerYAnchor],[_chevron.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-12],[_chevron.widthAnchor constraintEqualToConstant:18],[_chevron.heightAnchor constraintEqualToConstant:18],
        [_name_label.topAnchor constraintEqualToAnchor:_symbolPad.bottomAnchor constant:7],[_name_label.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:12],[_name_label.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-12],
        [_detailLabel.topAnchor constraintEqualToAnchor:_name_label.bottomAnchor constant:2],[_detailLabel.leadingAnchor constraintEqualToAnchor:_name_label.leadingAnchor],[_detailLabel.trailingAnchor constraintEqualToAnchor:_name_label.trailingAnchor],[_detailLabel.bottomAnchor constraintLessThanOrEqualToAnchor:self.contentView.bottomAnchor constant:-9]
    ]];
    [self applyTilePalette];
    return self;
}
-(void)applyTilePalette{
    self.backgroundColor=UIColor.clearColor;
    _symbolPad.backgroundColor=[[AppColorProvider primaryColor] colorWithAlphaComponent:.15];
    _image_view.tintColor=[AppColorProvider primaryColor];_chevron.tintColor=[AppColorProvider textSecondaryColor];
    _name_label.textColor=[AppColorProvider textColor];_detailLabel.textColor=[AppColorProvider textSecondaryColor];
    [_tileGlass refreshGlass];
}
-(void)traitCollectionDidChange:(UITraitCollection*)previous{[super traitCollectionDidChange:previous];[self applyTilePalette];}
-(void)setHighlighted:(BOOL)highlighted{
    [super setHighlighted:highlighted];
    void(^changes)(void)=^{self.contentView.transform=highlighted?CGAffineTransformMakeScale(.97,.97):CGAffineTransformIdentity;self.contentView.alpha=highlighted?.86:1;};
    if(AniAnimationsEnabled())[UIView animateWithDuration:AniMotionDuration(.16) delay:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:changes completion:nil];else changes();
}
-(void)prepareForReuse{[super prepareForReuse];self.contentView.transform=CGAffineTransformIdentity;self.contentView.alpha=1;[self applyTilePalette];}
-(void)setName:(NSString*)name{_name_label.text=name;self.accessibilityLabel=name;}
-(void)setDetail:(NSString*)detail{_detailLabel.text=detail;self.accessibilityHint=detail;}
-(void)setImage:(UIImage*)image{_image_view.image=image;}
@end

@implementation DiscoverOptionsView

-(instancetype)init {
    self = [super init];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    UICollectionViewFlowLayout* layout = [UICollectionViewFlowLayout new];
    layout.scrollDirection = UICollectionViewScrollDirectionVertical;
    layout.sectionInset = UIEdgeInsetsMake(5, 1, 5, 1);
    layout.minimumLineSpacing = 9;
    layout.minimumInteritemSpacing = 9;
    _options_collection_view = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];;
    [_options_collection_view registerClass:DiscoverOptionsCollectionViewCell.class forCellWithReuseIdentifier:[DiscoverOptionsCollectionViewCell getIdentifier]];;
    _options_collection_view.dataSource = self;
    _options_collection_view.delegate = self;
    _options_collection_view.scrollEnabled=NO;
    _options_collection_view.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    [self addSubview:_options_collection_view];
    
    _options_collection_view.translatesAutoresizingMaskIntoConstraints = NO;
    _height_constraint = [_options_collection_view.heightAnchor constraintEqualToConstant:219];
    [NSLayoutConstraint activateConstraints:@[
        [_options_collection_view.topAnchor constraintEqualToAnchor:self.layoutMarginsGuide.topAnchor],
        [_options_collection_view.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_options_collection_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        _height_constraint,
        [_options_collection_view.bottomAnchor constraintEqualToAnchor:self.layoutMarginsGuide.bottomAnchor]
    ]];
}
-(void)setupLayout {
    self.backgroundColor = [UIColor clearColor];
    _options_collection_view.backgroundColor = [UIColor clearColor];
}

-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat row=MAX(100, 100 + ([UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline].lineHeight-18) + ([UIFont preferredFontForTextStyle:UIFontTextStyleCaption1].lineHeight-14));
    CGFloat wanted=2*row+19;
    if(ABS(_height_constraint.constant-wanted)>.5){_height_constraint.constant=wanted;[_options_collection_view.collectionViewLayout invalidateLayout];}
}

-(NSInteger)collectionView:(UICollectionView *)collection_view numberOfItemsInSection:(NSInteger)section {
    return 4;
}

-(CGSize)collectionView:(UICollectionView *)collection_view layout:(UICollectionViewLayout *)collection_view_layout sizeForItemAtIndexPath:(NSIndexPath *)index_path {
    CGFloat row=MAX(100, 100 + ([UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline].lineHeight-18) + ([UIFont preferredFontForTextStyle:UIFontTextStyleCaption1].lineHeight-14));
    return CGSizeMake(MAX(44,floor((collection_view.bounds.size.width-11)/2.0)),row);
}

-(UICollectionViewCell*)collectionView:(UICollectionView *)collection_view cellForItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    DiscoverOptionsCollectionViewCell* cell = [collection_view dequeueReusableCellWithReuseIdentifier:[DiscoverOptionsCollectionViewCell getIdentifier] forIndexPath:index_path];
    
    switch (index) {
        case 0:
            [cell setName:NSLocalizedString(@"app.discover.popular", "")];
            [cell setImage:[UIImage systemImageNamed:@"flame.fill"]];[cell setDetail:@"В тренде"];
            break;
        case 1:
            [cell setName:NSLocalizedString(@"app.discover.schedule", "")];
            [cell setImage:[UIImage systemImageNamed:@"calendar"]];[cell setDetail:@"Новые серии"];
            break;
        case 2:
            [cell setName:NSLocalizedString(@"app.discover.collections", "")];
            [cell setImage:[UIImage systemImageNamed:@"rectangle.stack"]];[cell setDetail:@"Подборки"];
            break;
        case 3:
            [cell setName:NSLocalizedString(@"app.discover.random", "")];
            [cell setImage:[UIImage systemImageNamed:@"shuffle"]];[cell setDetail:@"Найти новое"];
            break;
        default:
            [cell setName:nil];
            [cell setImage:nil];[cell setDetail:nil];
    }

    return cell;
}

-(void)collectionView:(UICollectionView *)collection_view didSelectItemAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = index_path.row;
    
    switch (index) {
        case 0:
            [self onPopularCellSelected];
            break;
        case 1:
            [self onScheduleCellSelected];
            break;
        case 2:
            [self onCollectionsCellSelected];
            break;
        case 3:
            [self onRandomCellSelected];
            break;
    }
}

-(void)onPopularCellSelected {
    [_delegate didPopularPressedForDiscoverOptionsView:self];
}
-(void)onScheduleCellSelected {
    [_delegate didSchedulePressedForDiscoverOptionsView:self];
}
-(void)onCollectionsCellSelected {
    [_delegate didCollectionsPressedForDiscoverOptionsView:self];
}
-(void)onRandomCellSelected {
    [_delegate didRandomPressedForDiscoverOptionsView:self];
}

@end

@implementation DiscoverViewController

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];

    [self setup];
    [self setupLayout];
    [self refresh];
}

-(void)setup {
    _scroll_view = [UIScrollView new];
    
    _content_stack_view = [UIStackView new];
    _content_stack_view.axis = UILayoutConstraintAxisVertical;
    _content_stack_view.distribution = UIStackViewDistributionFill;
    _content_stack_view.alignment = UIStackViewAlignmentCenter;
    _content_stack_view.spacing = 16;_content_stack_view.directionalLayoutMargins=NSDirectionalEdgeInsetsMake(9,12,22,12);
    _content_stack_view.layoutMarginsRelativeArrangement=YES;
    
    _interesting_view = [DiscoverInterestingView new];
    _interesting_view.delegate = self;
    
    _options_view = [DiscoverOptionsView new];
    _options_view.delegate = self;
    
    _recomended_view_controller = [[ReleasesCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _recomended_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_recomended_view_controller];
    
    _recomended_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.recomended", "") view:_recomended_view_controller.view];
    _recomended_section_view.layoutMargins = UIEdgeInsetsMake(14, 0, 14, 0);AniStyleCard(_recomended_section_view,25);
    [_recomended_section_view setShowAllButtonEnabled:YES];
    __weak DiscoverViewController* weakSelf=self;
    [_recomended_section_view setShowAllHandler:^{[weakSelf showRecommendations];}];
    
    _discussing_view_controller = [[ReleasesCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _discussing_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_discussing_view_controller];
    
    _discussing_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.discussing", "") view:_discussing_view_controller.view];
    _discussing_section_view.layoutMargins = UIEdgeInsetsMake(14, 0, 14, 0);AniStyleCard(_discussing_section_view,25);
    
    _watching_view_controller = [[ReleasesCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _watching_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_watching_view_controller];
    
    _watching_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.watching", "") view:_watching_view_controller.view];
    _watching_section_view.layoutMargins = UIEdgeInsetsMake(14, 0, 14, 0);AniStyleCard(_watching_section_view,25);
    
    _collections_view_controller = [[CollectionsCollectionViewController alloc] initWithAxis:UICollectionViewScrollDirectionHorizontal];
    _collections_view_controller.is_container_view_controller = YES;
    [self addChildViewController:_collections_view_controller];
    
    _collections_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.week_collections", "") view:_collections_view_controller.view];
    _collections_section_view.layoutMargins = UIEdgeInsetsMake(14, 0, 14, 0);AniStyleCard(_collections_section_view,25);
    
    _comments_view_controller = [[CommentsTableViewController alloc] initWithTableView:[DynamicTableView new] pages:_api_proxy.api->search().comments_week()];
    _comments_view_controller.enable_origin_reference = YES;
    _comments_view_controller.is_container_view_controller = YES;
    _comments_view_controller.delegate = self;
    [self addChildViewController:_comments_view_controller];
    
    _comments_section_view = [[NamedSectionView alloc] initWithName:NSLocalizedString(@"app.discover.week_comments", "") view:_comments_view_controller.view];
    _comments_section_view.layoutMargins = UIEdgeInsetsMake(11, 0, 9, 0);AniStyleCard(_comments_section_view,25);

    [self.view addSubview:_scroll_view];
    [_scroll_view addSubview:_content_stack_view];
    _recommendationHeader=[[AniRecommendationHeader alloc] initWithSettingsHandler:^{
        [weakSelf.navigationController pushViewController:[[FilterViewController alloc] initWithRecommendationPreferences] animated:YES];
    }];
    _recommendationHeader.translatesAutoresizingMaskIntoConstraints=NO;
    UIButton* recap=AniDiscoverYearBanner(self,@selector(openYearRecap));recap.translatesAutoresizingMaskIntoConstraints=NO;
    [_content_stack_view addArrangedSubview:recap];
    [_content_stack_view addArrangedSubview:_recommendationHeader];
    [_content_stack_view addArrangedSubview:_recomended_section_view];
    UIButton* telegram=AniTelegramChannelButton();
    telegram.translatesAutoresizingMaskIntoConstraints=NO;
    [_content_stack_view addArrangedSubview:telegram];
    [_content_stack_view addArrangedSubview:_interesting_view];
    [_content_stack_view addArrangedSubview:_options_view];
    [_content_stack_view addArrangedSubview:_discussing_section_view];
    [_content_stack_view addArrangedSubview:_watching_section_view];
    [_content_stack_view addArrangedSubview:_collections_section_view];
    [_content_stack_view addArrangedSubview:_comments_section_view];
    
    _scroll_view.translatesAutoresizingMaskIntoConstraints = NO;
    _content_stack_view.translatesAutoresizingMaskIntoConstraints = NO;
    _interesting_view.translatesAutoresizingMaskIntoConstraints = NO;
    _options_view.translatesAutoresizingMaskIntoConstraints = NO;
    _recomended_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _discussing_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _watching_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _collections_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    _comments_section_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_scroll_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_scroll_view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll_view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scroll_view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        
        [_content_stack_view.topAnchor constraintEqualToAnchor:_scroll_view.topAnchor],
        [_content_stack_view.leadingAnchor constraintEqualToAnchor:_scroll_view.leadingAnchor],
        [_content_stack_view.trailingAnchor constraintEqualToAnchor:_scroll_view.trailingAnchor],
        [_content_stack_view.widthAnchor constraintEqualToAnchor:_scroll_view.widthAnchor],
        [_content_stack_view.bottomAnchor constraintEqualToAnchor:_scroll_view.bottomAnchor],
        
        [_interesting_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_interesting_view.heightAnchor constraintEqualToConstant:200],
        [_options_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [recap.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [recap.heightAnchor constraintGreaterThanOrEqualToConstant:82],
        [_recommendationHeader.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_recomended_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_recomended_section_view.heightAnchor constraintEqualToConstant:290],
        [telegram.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [telegram.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [_discussing_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_discussing_section_view.heightAnchor constraintEqualToConstant:290],
        [_watching_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_watching_section_view.heightAnchor constraintEqualToConstant:290],
        [_collections_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_collections_section_view.heightAnchor constraintEqualToConstant:250],
        [_comments_section_view.widthAnchor constraintEqualToAnchor:_content_stack_view.layoutMarginsGuide.widthAnchor],
        [_comments_section_view.heightAnchor constraintGreaterThanOrEqualToConstant:200],
    ]];
    [_recomended_view_controller didMoveToParentViewController:self];
    [_discussing_view_controller didMoveToParentViewController:self];
    [_watching_view_controller didMoveToParentViewController:self];
    [_collections_view_controller didMoveToParentViewController:self];
    [_comments_view_controller didMoveToParentViewController:self];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(recommendationPreferencesChanged:) name:AniRecommendationPreferencesChanged object:nil];
}

-(void)showRecommendations {
    [self.navigationController pushViewController:[AniRecommendationsViewController new] animated:YES];
}

-(void)refresh {
    [_interesting_view refresh];
    
    [self refreshRecommendations];
    
    ReleasesPageableDataProvider* discussing_data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:_api_proxy.api->search().discussing()];
    [_discussing_view_controller setReleasesPageableDataProvider:discussing_data_provider];
    
    ReleasesPageableDataProvider* watching_data_provider = [[ReleasesPageableDataProvider alloc] initWithPages:_api_proxy.api->search().currently_watching(0)];
    [_watching_view_controller setReleasesPageableDataProvider:watching_data_provider];
    
    CollectionsPageableDataProvider* week_collections_data_provider = [[CollectionsPageableDataProvider alloc] initWithPages:_api_proxy.api->collections().all_collections(anixart::Collection::Sort::WeekPopular, 2, 0)];
    [_collections_view_controller setDataProvider:week_collections_data_provider];
    
    CommentsPageableDataProvider* comments_data_provider = [[CommentsPageableDataProvider alloc] initWithPages:_api_proxy.api->search().comments_week()];
    [_comments_view_controller setDataProvider:comments_data_provider];
}

-(void)recommendationPreferencesChanged:(NSNotification*)note{[self refreshRecommendations];}
-(void)refreshRecommendations {
    [_recommendationHeader updatePreferences];NSUInteger generation=++_recommendationGeneration;
    __weak DiscoverViewController* weakSelf=self;
    auto pages=AniMakeRecommendationPages(_api_proxy.api,^(ani::recommendation::Source source,BOOL hasItems){
        DiscoverViewController* owner=weakSelf;
        if(owner&&owner.recommendationGeneration==generation)[owner.recommendationHeader updateSource:source hasItems:hasItems];
    });
    ReleasesPageableDataProvider* provider=[[ReleasesPageableDataProvider alloc] initWithPages:std::move(pages)];
    [_recomended_view_controller setReleasesPageableDataProvider:provider];
}
-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
}

-(void)openYearRecap{[self.navigationController pushViewController:[AniYearRecapViewController new] animated:YES];}
-(IBAction)onFilterBarButtonPressed:(UIBarButtonItem*)sender {
    [self.navigationController pushViewController:[FilterViewController new] animated:YES];
}

-(void)didPopularPressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[ReleasesPopularPageViewController new] animated:YES];
}
-(void)didSchedulePressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[AniScheduleViewController new] animated:YES];
}
-(void)didCollectionsPressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[[CollectionsCollectionViewController alloc] initWithPages:_api_proxy.api->collections().all_collections(anixart::Collection::Sort::YearPopular, 1, 0) axis:UICollectionViewScrollDirectionVertical] animated:YES];
}
-(void)didRandomPressedForDiscoverOptionsView:(DiscoverOptionsView *)discover_options_view {
    [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithRandomRelease] animated:YES];
}

-(void)discoverInterestingView:(DiscoverInterestingView*)interesting_view didSelectInteresting:(anixart::Interesting::Ptr)interesting {
    if (interesting->type == anixart::Interesting::Type::OpenRelease) {
        [self.navigationController setNavigationBarHidden:NO];
        anixart::ReleaseID release_id = static_cast<anixart::ReleaseID>(std::stoll(interesting->action));
        [self.navigationController pushViewController:[[ReleaseViewController alloc] initWithReleaseID:release_id] animated:YES];
    }
}

-(void)didReplyPressedForCommentsTableView:(UITableView *)table_view comment:(anixart::Comment::Ptr)comment {
    [self.navigationController pushViewController:[[CommentRepliesViewController alloc] initWithReplyToComment:comment] animated:YES];
}

@end
