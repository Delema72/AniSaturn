//
//  SegmentedPageViewController.m
//  AniAnglia
//
//  Created by Toilettrauma on 11.04.2025.
//

#import <Foundation/Foundation.h>
#import "SegmentedPageViewController.h"
#import "AppColor.h"
#import "AniDesign.h"

@interface NoSwipeSegmentedControl : UISegmentedControl

@end

@interface SegmentedPageViewController () <UIPageViewControllerDataSource, UIPageViewControllerDelegate, UIGestureRecognizerDelegate>
@property(nonatomic, retain) UIScrollView* segments_scroll_view;
@property(nonatomic, retain) UISegmentedControl* segmented_control;
@property(nonatomic,strong) AniGlassView* segmentGlass;
@property(nonatomic, retain) UIPageViewController* page_view_controller;
@property(nonatomic, retain) UIGestureRecognizer* page_pan_gesture_recognizer;
@property(nonatomic, retain) NSArray<UIViewController*>* page_view_controllers;
@property(nonatomic, retain) NSArray<NSString*>* segment_titles;
@property(nonatomic) NSInteger current_page_index;
@property(nonatomic) BOOL is_changing_page;

@end

@implementation NoSwipeSegmentedControl

-(BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer*)gesture_recognizer {
    if([gesture_recognizer isKindOfClass:UITapGestureRecognizer.class]) {
        return NO;
    } else {
        return YES;
    }
}

@end

@implementation SegmentedPageViewController

-(void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    _segmented_control.userInteractionEnabled = YES;
    if(_current_page_index>0&&_segmented_control.numberOfSegments){
        CGFloat w=_segmented_control.frame.size.width/_segmented_control.numberOfSegments;CGFloat offset=MAX(0,MIN(w*(_current_page_index+.5)-_segments_scroll_view.bounds.size.width/2,_segmented_control.frame.size.width-_segments_scroll_view.bounds.size.width));
        [_segments_scroll_view setContentOffset:CGPointMake(offset,0) animated:NO];
    }
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self setup];
    [self setupLayout];
}

-(void)setup {
    _segments_scroll_view = [UIScrollView new];
    _segments_scroll_view.showsHorizontalScrollIndicator = NO;
    _segments_scroll_view.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    
    if (_segment_titles) {
        _segmented_control = [[NoSwipeSegmentedControl alloc] initWithItems:_segment_titles];
    } else {
        _segmented_control = [NoSwipeSegmentedControl new];
    }
    NSInteger initial=_defaultSelectionKey.length?[NSUserDefaults.standardUserDefaults integerForKey:_defaultSelectionKey]:0;
    _current_page_index=MAX(0,MIN(initial,(NSInteger)_page_view_controllers.count-1));
    _segmented_control.selectedSegmentIndex = _current_page_index;
    if(_defaultSelectionKey.length)[_segmented_control addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(setDefaultPage:)]];
    [_segmented_control addTarget:self action:@selector(onPagesSegmentChanged:) forControlEvents:UIControlEventValueChanged];
    
    _page_view_controller = [[UIPageViewController alloc] initWithTransitionStyle:UIPageViewControllerTransitionStyleScroll navigationOrientation:UIPageViewControllerNavigationOrientationHorizontal options:nil];
    _page_view_controller.dataSource = self;
    _page_view_controller.delegate = self;
    if (_page_view_controllers) {
        [_page_view_controller setViewControllers:@[_page_view_controllers[_current_page_index]] direction:UIPageViewControllerNavigationDirectionForward animated:NO completion:nil];
    }
    [self addChildViewController:_page_view_controller];
    
    [self.view addSubview:_page_view_controller.view];
    _segmentGlass=[[AniGlassView alloc] initWithInteractive:NO];_segmentGlass.userInteractionEnabled=NO;_segmentGlass.layer.cornerRadius=23;
    _segmentGlass.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:_segmentGlass];
    [self.view addSubview:_segments_scroll_view];
    [_segments_scroll_view addSubview:_segmented_control];

    _segments_scroll_view.translatesAutoresizingMaskIntoConstraints = NO;
    _segmented_control.translatesAutoresizingMaskIntoConstraints = NO;
    _page_view_controller.view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_segments_scroll_view.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_segments_scroll_view.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:12],
        [_segments_scroll_view.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-12],
        [_segments_scroll_view.heightAnchor constraintEqualToConstant:46],
        [_segmentGlass.leadingAnchor constraintEqualToAnchor:_segments_scroll_view.leadingAnchor],
        [_segmentGlass.trailingAnchor constraintEqualToAnchor:_segments_scroll_view.trailingAnchor],
        [_segmentGlass.topAnchor constraintEqualToAnchor:_segments_scroll_view.topAnchor],
        [_segmentGlass.bottomAnchor constraintEqualToAnchor:_segments_scroll_view.bottomAnchor],
        
        [_segmented_control.topAnchor constraintEqualToAnchor:_segments_scroll_view.topAnchor],
        [_segmented_control.leadingAnchor constraintEqualToAnchor:_segments_scroll_view.leadingAnchor],
        [_segmented_control.trailingAnchor constraintEqualToAnchor:_segments_scroll_view.trailingAnchor],
        [_segmented_control.widthAnchor constraintGreaterThanOrEqualToAnchor:_segments_scroll_view.frameLayoutGuide.widthAnchor],
        [_segmented_control.heightAnchor constraintEqualToAnchor:_segments_scroll_view.heightAnchor],
        
        (_floatingCategories?[_page_view_controller.view.topAnchor constraintEqualToAnchor:self.view.topAnchor]:[_page_view_controller.view.topAnchor constraintEqualToAnchor:_segments_scroll_view.bottomAnchor constant:8]),
        [_page_view_controller.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_page_view_controller.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_page_view_controller.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    
    [_page_view_controller didMoveToParentViewController:self];
    // Page controller's internal horizontal pager must keep its full frame;
    // individual vertical table/collection views inherit the added safe area.
    if(_floatingCategories){
        for(UIView* v in _page_view_controller.view.subviews)
            if([v isKindOfClass:UIScrollView.class])
                ((UIScrollView*)v).contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
        [self updateOverlayInsets];
    }
    
    _page_pan_gesture_recognizer = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onPageViewControllerPanGesture:)];
    _page_pan_gesture_recognizer.delegate = self;
    [_page_view_controller.view addGestureRecognizer:_page_pan_gesture_recognizer];
}
-(void)updateOverlayInsets {
    if(!_floatingCategories||!_page_view_controller)return;
    UIEdgeInsets i=_page_view_controller.additionalSafeAreaInsets;
    // Keep the first item just below the 46 pt pill. Content then scrolls
    // freely behind it, including on both sides during horizontal paging.
    i.top=54;i.bottom=MAX(0,_obscuredBottomHeight);
    if(!UIEdgeInsetsEqualToEdgeInsets(i,_page_view_controller.additionalSafeAreaInsets))
        _page_view_controller.additionalSafeAreaInsets=i;
}
-(void)setObscuredBottomHeight:(CGFloat)height {
    if(ABS(_obscuredBottomHeight-height)<.5)return;
    _obscuredBottomHeight=height;[self updateOverlayInsets];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];[self updateOverlayInsets];
}
-(void)setupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
    _segmented_control.backgroundColor=UIColor.clearColor;_segmented_control.selectedSegmentTintColor=AniGlassSelectionColor();
    [_segmented_control setTitleTextAttributes:@{NSForegroundColorAttributeName:[AppColorProvider textSecondaryColor],NSFontAttributeName:[UIFont systemFontOfSize:14 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [_segmented_control setTitleTextAttributes:@{NSForegroundColorAttributeName:[AppColorProvider textColor],NSFontAttributeName:[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold]} forState:UIControlStateSelected];
    _segments_scroll_view.backgroundColor=UIColor.clearColor;
    if(_floatingCategories&&!AniReduceTransparency()){
        // Remove the stock opaque segmented-control track. The only track
        // background is our optical glass, which samples scrolling cards.
        UIImage* clear=[[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(1,1)] imageWithActions:^(UIGraphicsImageRendererContext* c){}];
        UIImage* selected=[[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(48,46)] imageWithActions:^(UIGraphicsImageRendererContext* c){
            [AniGlassSelectionColor() setFill];[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2,2,44,42) cornerRadius:21] fill];
        }];
        selected=[selected resizableImageWithCapInsets:UIEdgeInsetsMake(22,23,22,23) resizingMode:UIImageResizingModeStretch];
        [_segmented_control setBackgroundImage:clear forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [_segmented_control setBackgroundImage:selected forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
        [_segmented_control setDividerImage:clear forLeftSegmentState:UIControlStateNormal rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [_segmented_control setDividerImage:clear forLeftSegmentState:UIControlStateSelected rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
        [_segmented_control setDividerImage:clear forLeftSegmentState:UIControlStateNormal rightSegmentState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
    }
    _segmented_control.layer.cornerRadius=23;_segmented_control.layer.cornerCurve=kCACornerCurveContinuous;_segmented_control.clipsToBounds=YES;
}

-(void)setDefaultPage:(UILongPressGestureRecognizer*)g {
    if(g.state!=UIGestureRecognizerStateBegan||!_defaultSelectionKey.length||!_segment_titles.count)return;
    CGFloat width=_segmented_control.bounds.size.width/_segment_titles.count;
    NSInteger index=MAX(0,MIN((NSInteger)([g locationInView:_segmented_control].x/MAX(1,width)),(NSInteger)_segment_titles.count-1));
    UIAlertController* a=[UIAlertController alertControllerWithTitle:_segment_titles[index] message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Назначить по умолчанию" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[NSUserDefaults.standardUserDefaults setInteger:index forKey:self.defaultSelectionKey];self->_segmented_control.selectedSegmentIndex=index;[self goToPageAtIndex:index];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:AniAnimationsEnabled() completion:nil];
}
-(void)setPageViewControllers:(NSArray<UIViewController*>*)page_view_controllers {
    _page_view_controllers = page_view_controllers;
    if (!_page_view_controller) return;
    
    if ([_page_view_controllers count] > 0) {
        [_page_view_controller setViewControllers:@[_page_view_controllers[0]] direction:UIPageViewControllerNavigationDirectionForward animated:YES completion:nil];
    } else {
        [_page_view_controller setViewControllers:@[] direction:UIPageViewControllerNavigationDirectionForward animated:YES completion:nil];
    }
    _page_view_controller.dataSource = nil;
    _page_view_controller.dataSource = self;
}
-(void)setSegmentTitles:(NSArray<NSString*>*)segment_titles {
    _segment_titles = segment_titles;
    if (!_segmented_control) return;
    
    [_segmented_control removeAllSegments];
    NSInteger index = 0;
    for (NSString* title : segment_titles) {
        [_segmented_control insertSegmentWithTitle:title atIndex:index++ animated:NO];
    }
    [_segmented_control setSelectedSegmentIndex:0];
}

-(IBAction)onPagesSegmentChanged:(UISegmentedControl*)sender {
    [self goToPageAtIndex:_segmented_control.selectedSegmentIndex];
}

-(void)willTransitionToPageAtIndex:(NSInteger)index {
    _segmented_control.userInteractionEnabled = NO;
}

-(void)didTransitionToPageAtIndex:(NSInteger)index completed:(BOOL)completed {
    _segmented_control.userInteractionEnabled = YES;
    if (_segmented_control.selectedSegmentIndex == index || !completed) {
        return;
    }
    _segmented_control.selectedSegmentIndex = index;
    
    CGFloat segment_width = _segmented_control.frame.size.width / _segmented_control.numberOfSegments;
    CGFloat scroll_view_width = _segments_scroll_view.frame.size.width;
    CGFloat to_scroll_x = MAX(segment_width * (index + 0.5) - scroll_view_width / 2, 0);
    CGFloat max_to_scroll_x = _segmented_control.frame.size.width - scroll_view_width;
    [_segments_scroll_view setContentOffset:CGPointMake(MIN(to_scroll_x, max_to_scroll_x), 0) animated:YES];
}

-(UIViewController*)pageViewController:(UIPageViewController*)page_view_controller
    viewControllerBeforeViewController:(UIViewController*)view_controller {
    NSInteger index = [_page_view_controllers indexOfObject:view_controller];
    if (index == NSNotFound || index <= 0) {
        return nil;
    }
    return _page_view_controllers[index - 1];
}

-(UIViewController*)pageViewController:(UIPageViewController*)page_view_controller
     viewControllerAfterViewController:(UIViewController*)view_controller {
    NSInteger index = [_page_view_controllers indexOfObject:view_controller];
    if (index == NSNotFound || index + 1 >= [_page_view_controllers count]) {
        return nil;
    }
    return _page_view_controllers[index + 1];
}

-(void)pageViewController:(UIPageViewController*)page_view_controller didFinishAnimating:(BOOL)finished previousViewControllers:(NSArray*)previous_view_controllers transitionCompleted:(BOOL)completed {
    if (finished && completed && [previous_view_controllers count] > 0) {
        _current_page_index = [_page_view_controllers indexOfObject:_page_view_controller.viewControllers[0]];
        [self didTransitionToPageAtIndex:_current_page_index completed:completed];
    }
}

-(void)goToPageAtIndex:(NSInteger)index {
    if (_current_page_index == index || index >= [_page_view_controllers count]) {
        return;
    }
    UIPageViewControllerNavigationDirection direction = _current_page_index < index ? UIPageViewControllerNavigationDirectionForward : UIPageViewControllerNavigationDirectionReverse;
    _current_page_index = index;
    
    _page_view_controller.dataSource = nil;
    _page_view_controller.dataSource = self;
    [_page_view_controller setViewControllers:@[_page_view_controllers[index]] direction:direction animated:AniAnimationsEnabled() completion:nil];
}

-(BOOL)gestureRecognizer:(UIPanGestureRecognizer*)gesture_recognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer*)other_gesture_recognizer {
    if (![other_gesture_recognizer isKindOfClass:UIPanGestureRecognizer.class]) {
        return NO;
    }
    return YES;
}
-(void)onPageViewControllerPanGesture:(UIPanGestureRecognizer*)gesture_recognizer {
    if (gesture_recognizer.state == UIGestureRecognizerStateBegan) {
        _segmented_control.userInteractionEnabled = NO;
    } else if ((gesture_recognizer.state == UIGestureRecognizerStateEnded || gesture_recognizer.state == UIGestureRecognizerStateCancelled || gesture_recognizer.state == UIGestureRecognizerStateFailed)) {
        _segmented_control.userInteractionEnabled = YES;
    }
}

@end
