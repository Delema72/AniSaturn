//
//  FilterViewController.m
//  AniAnglia
//
//  Created by Toilettrauma on 13.12.2024.
//

#import <Foundation/Foundation.h>
#import "FilterViewController.h"
#import "AppColor.h"
#import "AniDesign.h"
#import "AniRecommendations.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "SearchViewController.h"
#import "ReleasesHistoryTableViewController.h"
#import "ReleasesViewController.h"
#import "ProfileListsView.h"
#include <algorithm>

@class MultiSelectMenuModalViewController;

@protocol MultiSelectMenuButtonPresenter <NSObject>
-(void)presentMultiSelectViewController:(UIViewController*)view_controller;
@end

@protocol MultiSelectMenuModalViewControllerDelegate <NSObject>
-(void)multiSelectMenuModalViewControllerDonePressed:(MultiSelectMenuModalViewController*)multi_select_menu_modal_view_controller;
@end

@interface SingleSelectMenuAction : NSObject
@property(nonatomic, retain) NSString* title;
@property(nonatomic, copy) void(^handler)();

+(instancetype)actionWithTitle:(NSString*)title handler:(void(^)())handler;
-(instancetype)initWithTitle:(NSString*)title handler:(void(^)())handler;

-(void)callHandler;
@end

@interface MultiSelectMenuAction : NSObject
@property(nonatomic, retain) NSString* title;
@property(nonatomic, copy) void(^handler)(BOOL selected);
@property(nonatomic) BOOL selected;

+(instancetype)actionWithTitle:(NSString*)title handler:(void(^)(BOOL selected))handler;
-(instancetype)initWithTitle:(NSString*)title handler:(void(^)(BOOL selected))handler;

-(void)switchSelected;
-(void)callHandler;
@end

@interface SingleSelectMenuButton : UIView
@property(nonatomic, retain) NSString* title;
@property(nonatomic, retain) UILabel* label;
@property(nonatomic, retain) UIButton* button;
@property(nonatomic, retain, readonly) NSArray<SingleSelectMenuAction*>* actions;

-(instancetype)initWithTitle:(NSString*)title buttonMenuActions:(NSArray<SingleSelectMenuAction*>*)actions;

-(void)updateActions:(NSArray<SingleSelectMenuAction*>*)actions;
@end

@interface MultiSelectMenuButton : UIView <MultiSelectMenuModalViewControllerDelegate>
@property(nonatomic, retain) NSString* title;
@property(nonatomic, retain) UILabel* label;
@property(nonatomic, retain) UIButton* button;
@property(nonatomic, retain, readonly) NSArray<MultiSelectMenuAction*>* actions;
@property(nonatomic, weak) id<MultiSelectMenuButtonPresenter> presenter;

-(instancetype)initWithTitle:(NSString*)locale_title buttonMenuActions:(NSArray<MultiSelectMenuAction*>*)actions;

-(void)updateActions:(NSArray<MultiSelectMenuAction*>*)actions;
@end

@interface MultiSelectMenuModalTableViewCell : UITableViewCell
@property(nonatomic, retain) UIImageView* checkbox_image_view;
@property(nonatomic, retain) UILabel* name_label;

+(NSString*)getIdentifier;
-(void)setCheckboxed:(BOOL)selected;
-(void)setName:(NSString*)name;
@end

@interface MultiSelectMenuModalViewController : UIViewController <UITableViewDelegate, UITableViewDataSource>
@property(nonatomic, retain) UIVisualEffectView* blur_effect_view;
@property(nonatomic, retain) UIView* content_view;
@property(nonatomic, retain) UILabel* title_label;
@property(nonatomic, retain) UITableView* actions_table_view;
@property(nonatomic, retain) UIButton* select_all_button;
@property(nonatomic, retain) UIButton* done_button;
@property(nonatomic, retain, readonly) NSArray<MultiSelectMenuAction*>* actions;
@property(nonatomic, retain) NSString* modal_title;
@property(nonatomic) NSInteger selected_count;
@property(nonatomic, weak) id<MultiSelectMenuModalViewControllerDelegate> delegate;

-(instancetype)initWithTitle:(NSString*)title actions:(NSArray<MultiSelectMenuAction*>*)actions;
-(void)updateActions:(NSArray<MultiSelectMenuAction*>*)actions;
@end

@interface FilterViewController () <MultiSelectMenuButtonPresenter> {
    anixart::requests::FilterRequest _filter_request;
    std::vector<anixart::EpisodeType::Ptr> _episode_types;
}
@property(nonatomic, strong) LibanixartApi* api_proxy;
@property(nonatomic, retain) UIScrollView* scroll_view;
@property(nonatomic, retain) UIStackView* stack_view;
@property(nonatomic, retain) SingleSelectMenuButton* status_select_button;
@property(nonatomic, retain) SingleSelectMenuButton* category_select_button;
@property(nonatomic, retain) MultiSelectMenuButton* genres_select_button;
@property(nonatomic, retain) UIButton* genres_exclude_mode_button;
@property(nonatomic, retain) SingleSelectMenuButton* country_select_button;
@property(nonatomic, retain) MultiSelectMenuButton* types_select_button;
@property(nonatomic, retain) SingleSelectMenuButton* studio_select_button;
@property(nonatomic, retain) SingleSelectMenuButton* season_select_button;
@property(nonatomic, retain) SingleSelectMenuButton* episode_count_select_button;
@property(nonatomic, retain) SingleSelectMenuButton* episode_duration_select_button;
@property(nonatomic, retain) MultiSelectMenuButton* list_exclude_select_button;
@property(nonatomic, retain) MultiSelectMenuButton* age_rating_select_button;
@property(nonatomic, retain) SingleSelectMenuButton* sort_select_button;
@property(nonatomic, retain) UIButton* search_button;
@property(nonatomic) BOOL recommendationMode;
-(void)syncRecommendationControls;

@end

@implementation SingleSelectMenuAction

+(instancetype)actionWithTitle:(NSString*)title handler:(void(^)())handler {
    return [[SingleSelectMenuAction alloc] initWithTitle:title handler:handler];
}
-(instancetype)initWithTitle:(NSString*)title handler:(void(^)())handler {
    self = [super init];
    
    _handler = [handler copy];
    _title = title;
    
    return self;
}

-(void)callHandler {
    _handler();
}
@end

@implementation MultiSelectMenuAction
+(instancetype)actionWithTitle:(NSString*)title handler:(void(^)(BOOL selected))handler {
    return [[MultiSelectMenuAction alloc] initWithTitle:title handler:handler];
}
-(instancetype)initWithTitle:(NSString*)title handler:(void(^)(BOOL selected))handler {
    self = [super init];
    
    _handler = [handler copy];
    _title = title;
    
    return self;
}

-(void)switchSelected {
    _selected = !_selected;
}
-(void)callHandler {
    _handler(_selected);
}
@end

@implementation SingleSelectMenuButton
-(instancetype)initWithTitle:(NSString*)title buttonMenuActions:(NSArray<SingleSelectMenuAction*>*)actions {
    self = [super init];
    
    _title = title;
    _actions = actions;
    
    [self setup];
    [self setupLayout];
    
    [self updateActions:actions];
    
    return self;
}

-(void)setup {
    _label = [UILabel new];
    _label.text = _title;
    _button = [UIButton new];
    [_button setTitle:_actions.firstObject.title?:@"Любой" forState:UIControlStateNormal];
    _button.showsMenuAsPrimaryAction = YES;
    
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:NO];glass.userInteractionEnabled=NO;glass.layer.cornerRadius=18;glass.clipsToBounds=YES;glass.translatesAutoresizingMaskIntoConstraints=NO;
    [self addSubview:_label];[self addSubview:glass];
    [self addSubview:_button];
    
    _label.translatesAutoresizingMaskIntoConstraints = NO;
    _button.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_label.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
        [_label.topAnchor constraintEqualToAnchor:self.topAnchor],

        [_button.topAnchor constraintEqualToAnchor:_label.bottomAnchor constant:6],
        [_button.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_button.widthAnchor constraintEqualToAnchor:self.widthAnchor],
        [glass.topAnchor constraintEqualToAnchor:_button.topAnchor],[glass.bottomAnchor constraintEqualToAnchor:_button.bottomAnchor],[glass.leadingAnchor constraintEqualToAnchor:_button.leadingAnchor],[glass.trailingAnchor constraintEqualToAnchor:_button.trailingAnchor],
        [_button.heightAnchor constraintEqualToConstant:50],
        [_button.bottomAnchor constraintEqualToAnchor:self.bottomAnchor]
    ]];
    [_label sizeToFit];
}
-(void)setupLayout {
    _label.textColor = [AppColorProvider textSecondaryColor];
    _label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];_label.adjustsFontForContentSizeCategory=YES;
    _button.layer.cornerRadius = 18;
    [_button setTitleColor:[AppColorProvider textColor] forState:UIControlStateNormal];
    _button.backgroundColor = UIColor.clearColor;
    _button.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];_button.titleLabel.adjustsFontForContentSizeCategory=YES;
    _button.titleLabel.adjustsFontSizeToFitWidth=YES;_button.titleLabel.minimumScaleFactor=.7;
    self.backgroundColor = [UIColor clearColor];
}
-(void)updateActions:(NSArray<SingleSelectMenuAction*>*)actions {
    _actions = actions;
    NSMutableArray<UIAction*>* menu_actions = [NSMutableArray arrayWithCapacity:[actions count]];
    __weak SingleSelectMenuButton* weakSelf=self;
    for (SingleSelectMenuAction* titled_action : actions) {
        UIAction* action=[UIAction actionWithTitle:titled_action.title image:nil identifier:nil handler:^(UIAction* item) {
            SingleSelectMenuButton* owner=weakSelf;
            [owner.button setTitle:titled_action.title forState:UIControlStateNormal];
            [titled_action callHandler];
            [owner updateActions:owner.actions];
        }];
        action.state=[_button.currentTitle isEqualToString:titled_action.title]?UIMenuElementStateOn:UIMenuElementStateOff;
        [menu_actions addObject:action];
    }
    UIMenu* menu = [UIMenu menuWithTitle:_title children:menu_actions];
    [_button setMenu:menu];
}
@end

@implementation MultiSelectMenuButton
-(instancetype)initWithTitle:(NSString*)title buttonMenuActions:(NSArray<MultiSelectMenuAction*>*)actions {
    self = [super init];
    
    _title = title;
    _actions = actions;
    
    [self setupView];
    [self setupLayout];
    [self updateSelectionSummary];
    return self;
}

-(void)setupView {
    _label = [UILabel new];
    _label.text = _title;
    _button = [UIButton new];
    [_button setTitle:_title forState:UIControlStateNormal];
    [_button addTarget:self action:@selector(onButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _button.showsMenuAsPrimaryAction = NO;
    _button.layer.cornerRadius = 18;
    
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:NO];glass.userInteractionEnabled=NO;glass.layer.cornerRadius=18;glass.clipsToBounds=YES;glass.translatesAutoresizingMaskIntoConstraints=NO;
    [self addSubview:_label];[self addSubview:glass];
    [self addSubview:_button];
    
    _label.translatesAutoresizingMaskIntoConstraints = NO;
    _button.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_label.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:10],
        [_label.topAnchor constraintEqualToAnchor:self.topAnchor],
        
        [_button.topAnchor constraintEqualToAnchor:_label.bottomAnchor constant:6],
        [_button.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_button.widthAnchor constraintEqualToAnchor:self.widthAnchor],
        [glass.topAnchor constraintEqualToAnchor:_button.topAnchor],[glass.bottomAnchor constraintEqualToAnchor:_button.bottomAnchor],[glass.leadingAnchor constraintEqualToAnchor:_button.leadingAnchor],[glass.trailingAnchor constraintEqualToAnchor:_button.trailingAnchor],
        [_button.heightAnchor constraintEqualToConstant:50],
        [_button.bottomAnchor constraintEqualToAnchor:self.bottomAnchor]
    ]];
    [_label sizeToFit];
}
-(void)setupLayout {
    _label.textColor = [AppColorProvider textColor];
    [_button setTitleColor:[AppColorProvider textColor] forState:UIControlStateNormal];
    _button.backgroundColor = UIColor.clearColor;
    _button.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];_button.titleLabel.adjustsFontForContentSizeCategory=YES;
    _button.titleLabel.adjustsFontSizeToFitWidth=YES;_button.titleLabel.minimumScaleFactor=.7;
    self.backgroundColor = [UIColor clearColor];
}
-(void)updateActions:(NSArray<MultiSelectMenuAction*>*)actions {
    _actions = actions;[self updateSelectionSummary];
}
-(void)updateSelectionSummary {
    NSInteger count=0;NSString* first=nil;
    for(MultiSelectMenuAction* item in _actions)if(item.selected){count++;if(!first)first=item.title;}
    NSString* title=count==0?@"Не выбрано":count==1?first:[NSString stringWithFormat:@"Выбрано: %ld",(long)count];
    [_button setTitle:title forState:UIControlStateNormal];
    _button.accessibilityValue=title;
}
-(void)multiSelectMenuModalViewControllerDonePressed:(MultiSelectMenuModalViewController*)controller{[self updateSelectionSummary];}
-(IBAction)onButtonPressed:(UIButton*)sender {
    MultiSelectMenuModalViewController* view_controller = [[MultiSelectMenuModalViewController alloc] initWithTitle:_title actions:_actions];
    view_controller.delegate=self;
    
    [_presenter presentMultiSelectViewController:view_controller];
}
@end

@implementation MultiSelectMenuModalTableViewCell

+(NSString*)getIdentifier {
    return @"MultiSelectMenuModalTableViewCell";
}

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier {
    self = [super initWithStyle:style reuseIdentifier:reuse_identifier];
    
    [self setup];
    [self setupLayout];
    
    return self;
}

-(void)setup {
    _checkbox_image_view = [UIImageView new];
    _name_label = [UILabel new];
    _name_label.numberOfLines = 1;
    
    [self addSubview:_checkbox_image_view];
    [self addSubview:_name_label];
    
    _checkbox_image_view.translatesAutoresizingMaskIntoConstraints = NO;
    _name_label.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_checkbox_image_view.centerYAnchor constraintEqualToAnchor:self.layoutMarginsGuide.centerYAnchor],
        [_checkbox_image_view.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [_checkbox_image_view.widthAnchor constraintEqualToAnchor:self.layoutMarginsGuide.heightAnchor],
        [_checkbox_image_view.heightAnchor constraintEqualToAnchor:self.layoutMarginsGuide.heightAnchor],
        
        [_name_label.centerYAnchor constraintEqualToAnchor:self.layoutMarginsGuide.centerYAnchor],
        [_name_label.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [_name_label.trailingAnchor constraintEqualToAnchor:_checkbox_image_view.leadingAnchor constant:-5],
        [_name_label.heightAnchor constraintEqualToAnchor:self.layoutMarginsGuide.heightAnchor]
    ]];
}

-(void)setupLayout {
    self.backgroundColor = [UIColor clearColor];
    _checkbox_image_view.tintColor = [UIColor systemGrayColor];
    _name_label.textColor = [AppColorProvider textColor];
}

-(void)setCheckboxed:(BOOL)selected {
    if (selected) {
        _checkbox_image_view.image = [UIImage systemImageNamed:@"checkmark.square"];
        _checkbox_image_view.tintColor = [AppColorProvider primaryColor];
    } else {
        _checkbox_image_view.image = [UIImage systemImageNamed:@"square"];
        _checkbox_image_view.tintColor = [UIColor systemGrayColor];
    }
}
-(void)setName:(NSString*)name {
    _name_label.text = name;
}

@end

@implementation MultiSelectMenuModalViewController

-(instancetype)initWithTitle:(NSString *)title actions:(NSArray<MultiSelectMenuAction*>*)actions {
    self = [super init];
    
    _selected_count = 0;
    _actions = actions;
    _modal_title = title;
    
    for (MultiSelectMenuAction* action : _actions) {
        if (action.selected) {
            _selected_count++;
        }
    }
    
    self.modalPresentationStyle = UIModalPresentationOverFullScreen;
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupLayout];
}
-(void)setup {
    _blur_effect_view = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleRegular]];
    
    _content_view = [[AniGlassView alloc] initWithInteractive:NO];
    _content_view.layoutMargins = UIEdgeInsetsMake(16, 16, 16, 16);
    _content_view.layer.cornerRadius = 26;_content_view.clipsToBounds=YES;
    
    _title_label = [UILabel new];
    _title_label.numberOfLines = 1;
    _title_label.text = _modal_title;
    
    _actions_table_view = [UITableView new];
    _actions_table_view.delegate = self;
    _actions_table_view.dataSource = self;
    [_actions_table_view registerClass:MultiSelectMenuModalTableViewCell.class forCellReuseIdentifier:[MultiSelectMenuModalTableViewCell getIdentifier]];
    _actions_table_view.layer.cornerRadius = 8;
    
    _select_all_button = [UIButton new];
    [_select_all_button addTarget:self action:@selector(onSelectAllPressed:) forControlEvents:UIControlEventTouchUpInside];
    [_select_all_button setImage:[UIImage systemImageNamed:@"square"] forState:UIControlStateNormal];
    _select_all_button.contentVerticalAlignment = UIControlContentVerticalAlignmentFill;
    _select_all_button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentFill;
    
    _done_button = [UIButton new];
    [_done_button addTarget:self action:@selector(onDoneButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [_done_button setTitle:NSLocalizedString(@"app.filter.multi_select.done", "") forState:UIControlStateNormal];
    _done_button.layer.cornerRadius = 8;
    
    [self.view addSubview:_blur_effect_view];
    [self.view addSubview:_content_view];
    [self.view addSubview:_title_label];
    [self.view addSubview:_select_all_button];
    [self.view addSubview:_actions_table_view];
    [self.view addSubview:_done_button];
    
    _blur_effect_view.translatesAutoresizingMaskIntoConstraints = NO;
    _content_view.translatesAutoresizingMaskIntoConstraints = NO;
    _title_label.translatesAutoresizingMaskIntoConstraints = NO;
    _actions_table_view.translatesAutoresizingMaskIntoConstraints = NO;
    _select_all_button.translatesAutoresizingMaskIntoConstraints = NO;
    _done_button.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_blur_effect_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_blur_effect_view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_blur_effect_view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_blur_effect_view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        
        [_content_view.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_content_view.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [_content_view.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.88],
        [_content_view.heightAnchor constraintEqualToAnchor:self.view.heightAnchor multiplier:0.65],
        
        [_select_all_button.topAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.topAnchor],
        [_select_all_button.trailingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.trailingAnchor constant:-16],
        [_select_all_button.widthAnchor constraintEqualToConstant:28],
        [_select_all_button.heightAnchor constraintEqualToConstant:25],
        
        [_title_label.topAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.topAnchor],
        [_title_label.leadingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.leadingAnchor],
        [_title_label.trailingAnchor constraintEqualToAnchor:_select_all_button.leadingAnchor],
        [_title_label.bottomAnchor constraintEqualToAnchor:_select_all_button.bottomAnchor],
        
        [_done_button.bottomAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.bottomAnchor],
        [_done_button.leadingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.leadingAnchor],
        [_done_button.trailingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.trailingAnchor],
        [_done_button.heightAnchor constraintEqualToConstant:50],
        
        [_actions_table_view.topAnchor constraintEqualToAnchor:_title_label.bottomAnchor constant:10],
        [_actions_table_view.leadingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.leadingAnchor],
        [_actions_table_view.trailingAnchor constraintEqualToAnchor:_content_view.layoutMarginsGuide.trailingAnchor],
        [_actions_table_view.bottomAnchor constraintEqualToAnchor:_done_button.topAnchor constant:-10]
    ]];
}
-(void)setupLayout {
    self.view.backgroundColor = [UIColor clearColor];
    _title_label.textColor = [AppColorProvider textColor];_title_label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    _actions_table_view.backgroundColor = UIColor.clearColor;
    [self updateSelectedCount];
    _done_button.backgroundColor = [UIColor colorWithRed:.39 green:.24 blue:.63 alpha:1];
    _done_button.layer.cornerRadius=20;[_done_button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
}

-(NSInteger)tableView:(UITableView*)table_view numberOfRowsInSection:(NSInteger)section {
    return [_actions count];
}
-(CGFloat)tableView:(UITableView*)table_view heightForRowAtIndexPath:(NSIndexPath*)index_path {
    return 50;
}
-(UITableViewCell*)tableView:(UITableView*)table_view cellForRowAtIndexPath:(NSIndexPath*)index_path {
    MultiSelectMenuModalTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[MultiSelectMenuModalTableViewCell getIdentifier] forIndexPath:index_path];
    NSInteger index = [index_path item];
    MultiSelectMenuAction* action = _actions[index];

    [cell setName:action.title];
    [cell setCheckboxed:action.selected];
    
    return cell;
}

-(void)tableView:(UITableView*)table_view didSelectRowAtIndexPath:(NSIndexPath*)index_path {
    [table_view deselectRowAtIndexPath:index_path animated:YES];
    NSInteger index = [index_path item];
    MultiSelectMenuModalTableViewCell* cell = [table_view cellForRowAtIndexPath:index_path];
    MultiSelectMenuAction* action = _actions[index];
    
    [action switchSelected];
    if (action.selected) {
        _selected_count++;
    } else {
        _selected_count--;
    }
    [self updateSelectedCount];
    
    [cell setCheckboxed:action.selected];
    [action callHandler];
}

-(IBAction)onSelectAllPressed:(UIButton*)sender {
    BOOL to_be_selected = _selected_count < [_actions count];
    _selected_count = to_be_selected ? [_actions count] : 0;
    
    for (size_t i = 0; i < [_actions count]; ++i) {
        MultiSelectMenuAction* action = _actions[i];
        
        BOOL was_selected = action.selected;
        action.selected = to_be_selected;
        if (was_selected != to_be_selected) {
            [action callHandler];
        }
    }
    [_actions_table_view reloadData];
    [self updateSelectedCount];
}
-(IBAction)onDoneButtonPressed:(UIButton*)sender {
    [self.presentingViewController dismissViewControllerAnimated:YES completion:nil];
    [_delegate multiSelectMenuModalViewControllerDonePressed:self];
}

-(void)updateSelectedCount {
    if (_selected_count <= 0) {
        [_select_all_button setImage:[UIImage systemImageNamed:@"square"] forState:UIControlStateNormal];
        _select_all_button.tintColor = [UIColor systemGrayColor];
    }
    else if (_selected_count >= [_actions count]) {
        [_select_all_button setImage:[UIImage systemImageNamed:@"checkmark.square"] forState:UIControlStateNormal];
        _select_all_button.tintColor = [AppColorProvider primaryColor];
    }
    else {
        [_select_all_button setImage:[UIImage systemImageNamed:@"dot.square"] forState:UIControlStateNormal];
        _select_all_button.tintColor = [AppColorProvider primaryColor];
    }
}

-(void)updateActions:(NSArray<MultiSelectMenuAction*>*)actions {
    // TODO
}

@end

@implementation FilterViewController

-(instancetype)initWithRecommendationPreferences {
    if((self=[super init]))_recommendationMode=YES;
    return self;
}
-(void)viewDidLoad {
    [super viewDidLoad];
    
    _api_proxy = [LibanixartApi sharedInstance];
    if(_recommendationMode){
        _filter_request=AniLoadRecommendationPreferences();
        self.title=@"Моя подборка";
        self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Сброс" style:UIBarButtonItemStylePlain target:self action:@selector(resetRecommendationDraft)];
    }else self.title=@"Фильтр";
    [self setup];
    [self setupLayout];
    if(_recommendationMode)[self syncRecommendationControls];
}

-(void)setup {
    __weak FilterViewController* weakSelf=self;
    _scroll_view = [UIScrollView new];
    _scroll_view.contentInset = UIEdgeInsetsMake(12, 0, 10, 0);
    _scroll_view.clipsToBounds = NO;
    
    _stack_view = [UIStackView new];
    _stack_view.distribution = UIStackViewDistributionFill;
    _stack_view.axis = UILayoutConstraintAxisVertical;
    _stack_view.alignment = UIStackViewAlignmentFill;
    _stack_view.spacing = 15;
    _stack_view.clipsToBounds = YES;
    _stack_view.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(0, 15, 0, 15);
    _stack_view.layoutMarginsRelativeArrangement = YES;
    
    _status_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.status", "") buttonMenuActions:@[
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.selection.none", "") handler:^{
            [weakSelf onStatusMenuItemSelected:anixart::Release::Status::Unknown];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getStatusNameFor:anixart::Release::Status::Finished] handler:^{
            [weakSelf onStatusMenuItemSelected:anixart::Release::Status::Finished];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getStatusNameFor:anixart::Release::Status::Ongoing] handler:^{
            [weakSelf onStatusMenuItemSelected:anixart::Release::Status::Ongoing];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getStatusNameFor:anixart::Release::Status::Upcoming] handler:^{
            [weakSelf onStatusMenuItemSelected:anixart::Release::Status::Upcoming];
        }]
    ]];

    _category_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.category", "") buttonMenuActions:@[
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.selection.none", "") handler:^{
            [weakSelf onCategoryMenuItemSelected:anixart::Release::Category::Unknown];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getCategoryNameFor:anixart::Release::Category::Series] handler:^{
            [weakSelf onCategoryMenuItemSelected:anixart::Release::Category::Series];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getCategoryNameFor:anixart::Release::Category::Movies] handler:^{
            [weakSelf onCategoryMenuItemSelected:anixart::Release::Category::Movies];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getCategoryNameFor:anixart::Release::Category::Ova] handler:^{
            [weakSelf onCategoryMenuItemSelected:anixart::Release::Category::Ova];
        }]
    ]];
    
    _genres_select_button = [[MultiSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.genres", "") buttonMenuActions:[self createGenreActions]];
    
    _genres_exclude_mode_button = [UIButton new];
    [_genres_exclude_mode_button setImage:[UIImage systemImageNamed:@"square.slash"] forState:UIControlStateNormal];
    [_genres_exclude_mode_button addTarget:self action:@selector(onGenresExcludeModePressed:) forControlEvents:UIControlEventTouchUpInside];
    _genres_exclude_mode_button.contentVerticalAlignment = UIControlContentVerticalAlignmentFill;
    _genres_exclude_mode_button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentFill;
    _genres_exclude_mode_button.accessibilityLabel=@"Исключать выбранные жанры";
    _genres_select_button.button.contentEdgeInsets=UIEdgeInsetsMake(0,14,0,42);
    
    _country_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.country", "") buttonMenuActions:@[
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.selection.none", "") handler:^{
            [weakSelf onCountryMenuItemSelected:nil];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.country.japan", "") handler:^{
            [weakSelf onCountryMenuItemSelected:@"Япония"];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.country.china", "") handler:^{
            [weakSelf onCountryMenuItemSelected:@"Китай"];
        }]
    ]];
    
    if(!_recommendationMode){
    _types_select_button = [[MultiSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.types", "") buttonMenuActions:@[]];
    
    _studio_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.studio", "") buttonMenuActions:[self createStudioActions]];
    
    _season_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.season", "") buttonMenuActions:@[
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.selection.none", "") handler:^{
        [weakSelf onSeasonMenuItemSelected:anixart::Release::Season::Unknown];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getSeasonNameFor:anixart::Release::Season::Winter] handler:^{
        [weakSelf onSeasonMenuItemSelected:anixart::Release::Season::Winter];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getSeasonNameFor:anixart::Release::Season::Spring] handler:^{
        [weakSelf onSeasonMenuItemSelected:anixart::Release::Season::Spring];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getSeasonNameFor:anixart::Release::Season::Summer] handler:^{
        [weakSelf onSeasonMenuItemSelected:anixart::Release::Season::Summer];
        }],
        [SingleSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getSeasonNameFor:anixart::Release::Season::Fall] handler:^{
            [weakSelf onSeasonMenuItemSelected:anixart::Release::Season::Fall];
        }]
    ]];
    
    _episode_count_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.episodes_count", "") buttonMenuActions:@[
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.selection.none", "") handler:^{
            [weakSelf onEpisodeCountMenuItemSelected:0];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.episodes_count.1_to_12", "") handler:^{
            [weakSelf onEpisodeCountMenuItemSelected:1];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.episodes_count.13_to_24", "") handler:^{
            [weakSelf onEpisodeCountMenuItemSelected:2];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.episodes_count.25_to_100", "") handler:^{
            [weakSelf onEpisodeCountMenuItemSelected:3];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.episodes_count.100_plus", "") handler:^{
            [weakSelf onEpisodeCountMenuItemSelected:4];
        }]
    ]];
    
    _episode_duration_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.episodes_duration", "") buttonMenuActions:@[
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.selection.none", "") handler:^{
            [weakSelf onEpisodeDurationMenuItemSelected:0];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.episodes_duration.to_10", "") handler:^{
            [weakSelf onEpisodeDurationMenuItemSelected:1];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.episodes_duration.to_30", "") handler:^{
            [weakSelf onEpisodeDurationMenuItemSelected:2];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.episodes_duration.30_plus", "") handler:^{
            [weakSelf onEpisodeDurationMenuItemSelected:3];
        }]
    ]];
    
    _list_exclude_select_button = [[MultiSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.list_exclude", "") buttonMenuActions:@[
        [MultiSelectMenuAction actionWithTitle:[ProfileListsView getListName:anixart::Profile::List::Favorite] handler:^(BOOL selected) {
            [weakSelf onProfileListExlusionMenuItemSelected:anixart::Profile::List::Favorite selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ProfileListsView getListName:anixart::Profile::List::Watching] handler:^(BOOL selected) {
            [weakSelf onProfileListExlusionMenuItemSelected:anixart::Profile::List::Watching selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ProfileListsView getListName:anixart::Profile::List::Plan] handler:^(BOOL selected) {
            [weakSelf onProfileListExlusionMenuItemSelected:anixart::Profile::List::Plan selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ProfileListsView getListName:anixart::Profile::List::Watched] handler:^(BOOL selected) {
            [weakSelf onProfileListExlusionMenuItemSelected:anixart::Profile::List::Watched selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ProfileListsView getListName:anixart::Profile::List::HoldOn] handler:^(BOOL selected) {
            [weakSelf onProfileListExlusionMenuItemSelected:anixart::Profile::List::HoldOn selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ProfileListsView getListName:anixart::Profile::List::Dropped] handler:^(BOOL selected) {
            [weakSelf onProfileListExlusionMenuItemSelected:anixart::Profile::List::Dropped selected:selected];
        }]
    ]];
    
    _age_rating_select_button = [[MultiSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.age_rating", "") buttonMenuActions:@[
        [MultiSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getAgeRatingNameFor:anixart::Release::AgeRating::G] handler:^(BOOL selected) {
            [weakSelf onAgeRatingMenuItemSelected:anixart::Release::AgeRating::G selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getAgeRatingNameFor:anixart::Release::AgeRating::PG6] handler:^(BOOL selected) {
        [weakSelf onAgeRatingMenuItemSelected:anixart::Release::AgeRating::PG6 selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getAgeRatingNameFor:anixart::Release::AgeRating::PG12] handler:^(BOOL selected) {
        [weakSelf onAgeRatingMenuItemSelected:anixart::Release::AgeRating::PG12 selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getAgeRatingNameFor:anixart::Release::AgeRating::R16] handler:^(BOOL selected) {
        [weakSelf onAgeRatingMenuItemSelected:anixart::Release::AgeRating::R16 selected:selected];
        }],
        [MultiSelectMenuAction actionWithTitle:[ReleasesPageableDataProvider getAgeRatingNameFor:anixart::Release::AgeRating::R18] handler:^(BOOL selected) {
        [weakSelf onAgeRatingMenuItemSelected:anixart::Release::AgeRating::R18 selected:selected];
        }]
    ]];
    
    _sort_select_button = [[SingleSelectMenuButton alloc] initWithTitle:NSLocalizedString(@"app.filter.sort.date_update", "") buttonMenuActions:@[
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.sort.date_update", "") handler:^{
            [weakSelf onSortSelectMenuItemSelected:anixart::requests::FilterRequest::Sort::DateUpdate];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.sort.grade", "") handler:^{
            [weakSelf onSortSelectMenuItemSelected:anixart::requests::FilterRequest::Sort::Grade];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.sort.year", "") handler:^{
            [weakSelf onSortSelectMenuItemSelected:anixart::requests::FilterRequest::Sort::Year];
        }],
        [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.sort.popular", "") handler:^{
            [weakSelf onSortSelectMenuItemSelected:anixart::requests::FilterRequest::Sort::Popular];
        }],
    ]];
    
    }
    _search_button = [UIButton new];
    [_search_button setTitle:_recommendationMode?@"Сохранить подборку":NSLocalizedString(@"app.filter.search", "") forState:UIControlStateNormal];
    [_search_button addTarget:self action:@selector(onSearchButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    _search_button.layer.cornerRadius = 8;
    
    _genres_select_button.presenter = self;
    _types_select_button.presenter = self;
    _list_exclude_select_button.presenter = self;
    _age_rating_select_button.presenter = self;
    
    [self.view addSubview:_scroll_view];
    [_scroll_view addSubview:_stack_view];
    if(_recommendationMode){
        UILabel* caption=[UILabel new];caption.numberOfLines=0;caption.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];caption.textColor=[AppColorProvider textSecondaryColor];
        caption.text=@"Выбери любимые жанры, статус, формат и страну. Релизы подберутся из настоящего каталога по твоим настройкам.";
        [_stack_view addArrangedSubview:caption];
    }
    [_stack_view addArrangedSubview:_status_select_button];
    [_stack_view addArrangedSubview:_category_select_button];
    [_stack_view addArrangedSubview:_genres_select_button];
    [_genres_select_button.button addSubview:_genres_exclude_mode_button];
    [_stack_view addArrangedSubview:_country_select_button];
    if(!_recommendationMode){
        [_stack_view addArrangedSubview:_types_select_button];
        [_stack_view addArrangedSubview:_studio_select_button];
        [_stack_view addArrangedSubview:_season_select_button];
        [_stack_view addArrangedSubview:_episode_count_select_button];
        [_stack_view addArrangedSubview:_episode_duration_select_button];
        [_stack_view addArrangedSubview:_list_exclude_select_button];
        [_stack_view addArrangedSubview:_age_rating_select_button];
        [_stack_view addArrangedSubview:_sort_select_button];
    }
    [self.view addSubview:_search_button];
    
    _scroll_view.translatesAutoresizingMaskIntoConstraints = NO;
    _stack_view.translatesAutoresizingMaskIntoConstraints = NO;
    _status_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _category_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _genres_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _genres_exclude_mode_button.translatesAutoresizingMaskIntoConstraints = NO;
    _country_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _types_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _studio_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _season_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _episode_count_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _episode_duration_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _list_exclude_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _age_rating_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _sort_select_button.translatesAutoresizingMaskIntoConstraints = NO;
    _search_button.translatesAutoresizingMaskIntoConstraints = NO;
    
    [NSLayoutConstraint activateConstraints:@[
        [_scroll_view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_scroll_view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scroll_view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_scroll_view.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.bottomAnchor],
        
        [_stack_view.topAnchor constraintEqualToAnchor:_scroll_view.topAnchor],
        [_stack_view.leadingAnchor constraintEqualToAnchor:_scroll_view.leadingAnchor],
        [_stack_view.trailingAnchor constraintEqualToAnchor:_scroll_view.trailingAnchor],
        [_stack_view.bottomAnchor constraintEqualToAnchor:_scroll_view.bottomAnchor],
        [_stack_view.widthAnchor constraintEqualToAnchor:_scroll_view.widthAnchor],
//        [_stack_view.heightAnchor constraintGreaterThanOrEqualToAnchor:_scroll_view.heightAnchor],
        
        [_genres_exclude_mode_button.centerYAnchor constraintEqualToAnchor:_genres_select_button.button.layoutMarginsGuide.centerYAnchor],
        [_genres_exclude_mode_button.trailingAnchor constraintEqualToAnchor:_genres_select_button.button.layoutMarginsGuide.trailingAnchor],
        [_genres_exclude_mode_button.widthAnchor constraintEqualToAnchor:_genres_select_button.button.layoutMarginsGuide.heightAnchor],
        [_genres_exclude_mode_button.heightAnchor constraintEqualToAnchor:_genres_select_button.button.layoutMarginsGuide.heightAnchor],
        
        [_search_button.topAnchor constraintEqualToAnchor:_scroll_view.bottomAnchor],
        [_search_button.leadingAnchor constraintEqualToAnchor:_scroll_view.layoutMarginsGuide.leadingAnchor],
        [_search_button.trailingAnchor constraintEqualToAnchor:_scroll_view.layoutMarginsGuide.trailingAnchor],
        [_search_button.heightAnchor constraintEqualToConstant:50],
        [_search_button.bottomAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.bottomAnchor],
    ]];
    
    if(!_recommendationMode)[self tryLoadEpisodeTypes];
}

-(void)syncRecommendationControls {
    NSString* none=NSLocalizedString(@"app.filter.selection.none", @"");
    [_status_select_button.button setTitle:_filter_request.status?[ReleasesPageableDataProvider getStatusNameFor:*_filter_request.status]:none forState:UIControlStateNormal];
    [_status_select_button updateActions:_status_select_button.actions];
    [_category_select_button.button setTitle:_filter_request.category?[ReleasesPageableDataProvider getCategoryNameFor:*_filter_request.category]:none forState:UIControlStateNormal];
    [_category_select_button updateActions:_category_select_button.actions];
    NSString* country=none;
    if(_filter_request.country)country=(*_filter_request.country=="Япония")?NSLocalizedString(@"app.filter.country.japan",@""):NSLocalizedString(@"app.filter.country.china",@"");
    [_country_select_button.button setTitle:country forState:UIControlStateNormal];
    [_country_select_button updateActions:_country_select_button.actions];
    [_genres_select_button updateActions:[self createGenreActions]];
    [self updateGenresExcludeButton];
}
-(void)resetRecommendationDraft{
    _filter_request=anixart::requests::FilterRequest{};
    _filter_request.sort=anixart::requests::FilterRequest::Sort::Popular;
    [self syncRecommendationControls];
}

-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    _search_button.backgroundColor=[UIColor colorWithRed:.39 green:.24 blue:.63 alpha:1];
    _search_button.layer.cornerRadius=22;[_search_button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    _search_button.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    [self updateGenresExcludeButton];
}

-(NSArray<MultiSelectMenuAction*>*)createGenreActions {
    NSArray<NSString*>* genres = [_api_proxy getGenresArray];
    NSMutableArray<MultiSelectMenuAction*>* actions = [NSMutableArray arrayWithCapacity:[genres count]];
    __weak FilterViewController* weakSelf=self;
    for (size_t i = 0; i < [genres count]; ++i) {
        MultiSelectMenuAction* action=[MultiSelectMenuAction actionWithTitle:genres[i] handler:^(BOOL selected) {
            [weakSelf onGenresMenuItemSelectedAtIndex:i selected:selected];
        }];
        auto name=TO_STDSTRING(genres[i]);
        action.selected=std::find(_filter_request.genres.begin(),_filter_request.genres.end(),name)!=_filter_request.genres.end();
        [actions addObject:action];
    }
    return actions;
}

-(NSArray<SingleSelectMenuAction*>*)createStudioActions {
    NSArray<NSString*>* studios = [_api_proxy getStudiosArray];
    NSMutableArray<SingleSelectMenuAction*>* actions = [NSMutableArray arrayWithCapacity:1 + [studios count]];
    actions[0] = [SingleSelectMenuAction actionWithTitle:NSLocalizedString(@"app.filter.selection.none", "") handler:^{
        [self onStudioMenuItemSelectedAtIndex:0];
    }];
    for (size_t i = 0; i < [studios count]; ++i) {
        actions[1 + i] = [SingleSelectMenuAction actionWithTitle:studios[i] handler:^{
            [self onStudioMenuItemSelectedAtIndex:1 + i];
        }];
    }
    return actions;
}

-(void)tryLoadEpisodeTypes {
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api){
        self->_episode_types = api->episodes().get_all_types();
        return YES;
    } withUICompletion:^{
        [self updateTypesButtonActions];
    }];
}

-(void)updateTypesButtonActions {
    NSMutableArray<MultiSelectMenuAction*>* actions = [NSMutableArray arrayWithCapacity:_episode_types.size()];
    for (size_t i = 0; i < _episode_types.size(); ++i) {
        actions[i] = [MultiSelectMenuAction actionWithTitle:TO_NSSTRING(_episode_types[i]->name) handler:^(BOOL selected) {
            [self onTypeMenuItemSelectedAtIndex:i selected:selected];
        }];
    }
    [_types_select_button updateActions:actions];
}

-(void)updateGenresExcludeButton {
    if (_filter_request.is_genres_exclude_mode) {
        _genres_exclude_mode_button.tintColor = [AppColorProvider primaryColor];
    } else {
        _genres_exclude_mode_button.tintColor = [UIColor systemGrayColor];
    }
}

-(void)presentMultiSelectViewController:(UIViewController*)view_controller {
    [self presentViewController:view_controller animated:YES completion:nil];
}

-(void)onStatusMenuItemSelected:(anixart::Release::Status)status {
    if (status == anixart::Release::Status::Unknown) {
        _filter_request.status = std::nullopt;
        return;
    }
    _filter_request.status = status;
}
-(void)onCategoryMenuItemSelected:(anixart::Release::Category)category {
    if (category == anixart::Release::Category::Unknown) {
        _filter_request.category = std::nullopt;
        return;
    }
    _filter_request.category = category;
}
-(void)onCountryMenuItemSelected:(NSString*)country {
    if (country == nil) {
        _filter_request.country = std::nullopt;
        return;
    }
    _filter_request.country = TO_STDSTRING(country);
}
-(void)onStudioMenuItemSelectedAtIndex:(size_t)index {
    if (index == 0) {
        _filter_request.studio = std::nullopt;
        return;
    }
    NSArray<NSString*>* studios = [_api_proxy getStudiosArray];
    _filter_request.studio = TO_STDSTRING(studios[index - 1]);
}
-(void)onSeasonMenuItemSelected:(anixart::Release::Season)season {
    if (season == anixart::Release::Season::Unknown) {
        _filter_request.season = std::nullopt;
        return;
    }
    _filter_request.season = season;
}
-(void)onEpisodeCountMenuItemSelected:(NSInteger)count_index {
    if (count_index == 0) {
        _filter_request.episodes_count_from = std::nullopt;
        _filter_request.episodes_count_to = std::nullopt;
        return;
    }
    switch (count_index) {
        case 1:
            _filter_request.episodes_count_from = std::nullopt;
            _filter_request.episodes_count_to = 12;
            break;
        case 2:
            _filter_request.episodes_count_from = 13;
            _filter_request.episodes_count_to = 24;
            break;
        case 3:
            _filter_request.episodes_count_from = 25;
            _filter_request.episodes_count_to = 100;
            break;
        case 4:
            _filter_request.episodes_count_from = 101;
            _filter_request.episodes_count_to = std::nullopt;
            break;
    }
}
-(void)onEpisodeDurationMenuItemSelected:(NSInteger)duration_index {
    if (duration_index == 0) {
        _filter_request.episode_duration_from = std::nullopt;
        _filter_request.episode_duration_to = std::nullopt;
        return;
    }
    switch (duration_index) {
        case 1:
            _filter_request.episode_duration_from = std::nullopt;
            _filter_request.episode_duration_to = std::chrono::minutes(10);
            break;
        case 2:
            _filter_request.episode_duration_from = std::nullopt;
            _filter_request.episode_duration_to = std::chrono::minutes(30);
            break;
        case 3:
            _filter_request.episode_duration_from = std::chrono::minutes(30);
            _filter_request.episode_duration_to = std::nullopt;
            break;
    }
}

-(void)onSortSelectMenuItemSelected:(anixart::requests::FilterRequest::Sort)sort {
    _filter_request.sort = sort;
}

-(void)onGenresMenuItemSelectedAtIndex:(size_t)index selected:(BOOL)selected {
    NSArray<NSString*>* genres = [_api_proxy getGenresArray];
    std::string selected_genre = TO_STDSTRING(genres[index]);
    if (selected) {
        _filter_request.genres.push_back(selected_genre);
        return;
    }
    std::erase_if(_filter_request.genres, [&selected_genre](const std::string& genre) {
        return genre == selected_genre;
    });
}

-(void)onTypeMenuItemSelectedAtIndex:(size_t)index selected:(BOOL)selected {
    anixart::EpisodeTypeID selected_episode_type_id = _episode_types[index]->id;
    if (selected) {
        _filter_request.types.push_back(selected_episode_type_id);
        return;
    }
    std::erase_if(_filter_request.types, [&selected_episode_type_id](const anixart::EpisodeTypeID& episode_type_id) {
        return episode_type_id == selected_episode_type_id;
    });
}

-(void)onProfileListExlusionMenuItemSelected:(anixart::Profile::List)profile_list selected:(BOOL)selected {
    if (selected) {
        _filter_request.profile_list_exclusions.push_back(profile_list);
        return;
    }
    std::erase_if(_filter_request.profile_list_exclusions, [&profile_list](const anixart::Profile::List& list) {
        return list == profile_list;
    });
}


-(void)onAgeRatingMenuItemSelected:(anixart::Release::AgeRating)age_rating selected:(BOOL)selected {
    if (selected) {
        _filter_request.age_ratings.push_back(age_rating);
        return;
    }
    std::erase_if(_filter_request.age_ratings, [&age_rating](const anixart::Release::AgeRating& rating) {
        return rating == age_rating;
    });
}

-(IBAction)onGenresExcludeModePressed:(UIButton*)sender {
    _filter_request.is_genres_exclude_mode = !_filter_request.is_genres_exclude_mode;
    [self updateGenresExcludeButton];
}

-(IBAction)onSearchButtonPressed:(UIButton*)sender {
    if(_recommendationMode){
        AniSaveRecommendationPreferences(_filter_request);
        [self.navigationController popViewControllerAnimated:YES];
        return;
    }
    anixart::FilterPages::UPtr pages = _api_proxy.api->search().filter_search(_filter_request, false, 0);
    
    ReleasesViewController* releases_view_controller = [[ReleasesViewController alloc] initWithPages:std::move(pages)];
    [self.navigationController pushViewController:releases_view_controller animated:YES];
}

@end
