//
//  SearchViewController.m
//  AniAnglia
//
//  Created by Toilettrauma on 13.03.2025.
//

#import <Foundation/Foundation.h>
#import "SearchViewController.h"
#import "AppColor.h"
#import "AniDesign.h"

@interface SearchViewController ()
@property(nonatomic, retain) UISearchBar* search_bar;
@property(nonatomic, retain) UIBarButtonItem* back_bar_button;
@property(nonatomic, retain) UIViewController* inline_view_controller;
@property(nonatomic, retain) NSString* initial_search_bar_text;

@property(nonatomic,strong) NSArray<UIBarButtonItem*>* originalRight;
@property(nonatomic,strong) NSArray<UIBarButtonItem*>* originalLeft;
@property(nonatomic) BOOL searching;
@property(nonatomic,strong) AniSnowView* headerAmbient;

@end

@implementation SearchViewController

-(instancetype)initWithContentViewController:(UIViewController*)content_view_controller {
    self = [super init];
    
    _content_view_controller = content_view_controller;
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupLayout];
}
-(void)setup {
//    _content_view_controller.root_search_view_controller = self;
    _content_view_controller.additionalSafeAreaInsets = UIEdgeInsetsZero;
    
    _search_bar = [UISearchBar new];
    _search_bar.delegate = self;
    _search_bar.placeholder = _search_bar_placeholder;
    _search_bar.text = _initial_search_bar_text;
    _search_bar.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    _back_bar_button = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:@"chevron.left"] identifier:nil handler:^(UIAction* action){
        [self onBackButtonPressed];
    }]];
    
    [self addChildViewController:_content_view_controller];
    if(_rootBrand.length)[self showBrand];else self.navigationItem.titleView = _search_bar;
    [self.view addSubview:_content_view_controller.view];
    
    _content_view_controller.view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_content_view_controller.view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_content_view_controller.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_content_view_controller.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_content_view_controller.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_content_view_controller.view.widthAnchor constraintEqualToAnchor:self.view.widthAnchor],
        [_content_view_controller.view.heightAnchor constraintEqualToAnchor:self.view.heightAnchor],
    ]];
    
    [_content_view_controller didMoveToParentViewController:self];
    // Native theme decoration is confined to the header; the touch-through
    // layer never covers search controls or the deeper reading viewport.
    if(_rootBrand.length){
        _headerAmbient=[[AniSnowView alloc] initWithFrame:CGRectZero];
        _headerAmbient.translatesAutoresizingMaskIntoConstraints=NO;
        _headerAmbient.alpha=.27;_headerAmbient.userInteractionEnabled=NO;
        _headerAmbient.accessibilityElementsHidden=YES;
        [self.view addSubview:_headerAmbient];
        [NSLayoutConstraint activateConstraints:@[
            [_headerAmbient.topAnchor constraintEqualToAnchor:self.view.topAnchor],
            [_headerAmbient.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
            [_headerAmbient.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
            [_headerAmbient.heightAnchor constraintEqualToConstant:140]
        ]];
    }
}
-(void)setupLayout {
    self.view.backgroundColor=[AppColorProvider backgroundColor];
    if(_rootBrand.length)[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onDesignChanged:) name:@"AnideluxDesignChanged" object:nil];
}
-(void)onDesignChanged:(NSNotification*)n{if(_rootBrand.length&&!_searching)[self showBrand];}

-(void)showBrand {
    UILabel* label=[UILabel new];
    UIColor* silver=[AppColorProvider textColor];
    UIColor* violet=self.traitCollection.userInterfaceStyle==UIUserInterfaceStyleLight?[UIColor colorWithRed:.39 green:.18 blue:.68 alpha:1]:[UIColor colorWithRed:.79 green:.63 blue:1 alpha:1];
    UIFont* font=[UIFont systemFontOfSize:15 weight:UIFontWeightHeavy];
    NSMutableAttributedString* word=[[NSMutableAttributedString alloc] initWithString:@"ANIDELUX" attributes:@{NSFontAttributeName:font,NSForegroundColorAttributeName:silver,NSKernAttributeName:@1.05}];
    [word addAttribute:NSForegroundColorAttributeName value:violet range:NSMakeRange(7,1)];
    // Original, four-point crystalline logo motif: no emoji or external asset.
    UIGraphicsImageRenderer* renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(12,13)];
    UIImage* crystal=[renderer imageWithActions:^(UIGraphicsImageRendererContext* c){
        UIBezierPath* p=[UIBezierPath bezierPath];[p moveToPoint:CGPointMake(6,0.5)];
        [p addLineToPoint:CGPointMake(7.7,4.6)];[p addLineToPoint:CGPointMake(11.5,6.5)];
        [p addLineToPoint:CGPointMake(7.7,8.2)];[p addLineToPoint:CGPointMake(6,12.5)];
        [p addLineToPoint:CGPointMake(4.3,8.2)];[p addLineToPoint:CGPointMake(.5,6.5)];
        [p addLineToPoint:CGPointMake(4.3,4.6)];[p closePath];
        [violet setFill];[p fill];
        UIBezierPath* facet=[UIBezierPath bezierPath];[facet moveToPoint:CGPointMake(6,.5)];
        [facet addLineToPoint:CGPointMake(6,6.5)];[facet addLineToPoint:CGPointMake(.5,6.5)];
        [facet addLineToPoint:CGPointMake(4.3,4.6)];[facet closePath];
        [silver setFill];[facet fill];
    }];
    NSTextAttachment* attachment=[NSTextAttachment new];
    attachment.image=crystal;attachment.bounds=CGRectMake(2,-1,12,13);
    [word appendAttributedString:[[NSAttributedString alloc] initWithString:@" "]];
    [word appendAttributedString:[NSAttributedString attributedStringWithAttachment:attachment]];
    label.attributedText=word;label.accessibilityLabel=@"Anidelux";
    label.adjustsFontSizeToFitWidth=YES;label.minimumScaleFactor=.72;
    [label setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [label sizeToFit];self.navigationItem.titleView=label;
}
-(void)beginSearching{
    [self loadViewIfNeeded];if(_searching)return;
    self.navigationItem.titleView=_search_bar;[_search_bar becomeFirstResponder];
}
-(void)setBarButtonsHidden:(BOOL)hidden {
    if(hidden){
        if(!_searching)return;
        _searching=NO;
        [self.navigationItem setLeftBarButtonItems:_originalLeft animated:YES];
        [self.navigationItem setRightBarButtonItems:_originalRight animated:YES];
        if(_rootBrand.length)[self showBrand];
        return;
    }
    if(_searching)return;_searching=YES;
    _originalLeft=self.navigationItem.leftBarButtonItems;
    _originalRight=self.navigationItem.rightBarButtonItems;
    [self.navigationItem setLeftBarButtonItem:_back_bar_button animated:YES];
    [self.navigationItem setRightBarButtonItem:_right_bar_button animated:YES];
}
-(void)showInlineSearchViewController:(UIViewController*)view_controller {
    if (!view_controller) {
        return;
    }
    _inline_view_controller = view_controller;
    [self addChildViewController:_inline_view_controller];
    [self.view addSubview:_inline_view_controller.view];
    
    _inline_view_controller.view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_inline_view_controller.view.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_inline_view_controller.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_inline_view_controller.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_inline_view_controller.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    [_inline_view_controller didMoveToParentViewController:self];
}
-(void)hideInlineSearchViewController {
    if (!_inline_view_controller) {
        return;
    }
    [_inline_view_controller willMoveToParentViewController:nil];
    [_inline_view_controller.view removeFromSuperview];
    [_inline_view_controller removeFromParentViewController];
    _inline_view_controller=nil;
}

-(void)searchBarTextDidBeginEditing:(UISearchBar*)search_bar {
    if (search_bar != _search_bar) {
        return;
    }
    [self setBarButtonsHidden:NO];
    
    _inline_view_controller = [_data_source inlineViewControllerForSearchViewController:self];
    [self showInlineSearchViewController:_inline_view_controller];
}

-(void)searchBarSearchButtonClicked:(UISearchBar *)search_bar {
    if (search_bar != _search_bar) {
        return;
    }
    [search_bar endEditing:YES];
    [self hideInlineSearchViewController];
    [self setBarButtonsHidden:YES];
    [_delegate searchViewController:self didSearchWithQuery:_search_bar.text];
}

-(IBAction)searchBarCancelButtonPressed:(UIBarButtonItem*)sender {
    _search_bar.text = @"";
    [_search_bar endEditing:YES];
    [self setBarButtonsHidden:YES];
    [self hideInlineSearchViewController];
}
-(void)onBackButtonPressed {
    _search_bar.text = @"";
    [_search_bar endEditing:YES];
    [self setBarButtonsHidden:YES];
    [self hideInlineSearchViewController];
}

-(void)setSearchText:(NSString*)text {
    if (!_search_bar) {
        _initial_search_bar_text = text;
        return;
    }
    _search_bar.text = text;
}

-(void)endSearching {
    [_search_bar endEditing:YES];
    [self setBarButtonsHidden:YES];
    [self hideInlineSearchViewController];
}

@end
