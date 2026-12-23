//
// SegmentedPageViewController.m
// AniAnglia
// Created by Toilettrauma on 11.04.2025.
// Anidelux 2.8: customized category rail.
//
#import "SegmentedPageViewController.h"
#import "AppColor.h"
#import "AniDesign.h"
#include "AniGlassMenuGeometry.hpp"
#include <cmath>

@interface SegmentedPageViewController () <UIPageViewControllerDataSource,UIPageViewControllerDelegate>
@property(nonatomic,strong) UIScrollView* segments_scroll_view;
@property(nonatomic,strong) UIView* railContent;
@property(nonatomic,strong) AniGlassView* segmentGlass;
@property(nonatomic,strong) UIView* activeCapsule;
@property(nonatomic,strong) NSArray<UIButton*>* categoryButtons;
@property(nonatomic,strong) UIPageViewController* page_view_controller;
@property(nonatomic,strong) NSArray<UIViewController*>* page_view_controllers;
@property(nonatomic,strong) NSArray<NSString*>* segment_titles;
@property(nonatomic) NSInteger current_page_index;
@property(nonatomic) BOOL is_changing_page;
@property(nonatomic) CGFloat lastRailWidth;
@end

@implementation SegmentedPageViewController

-(void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor=[AppColorProvider backgroundColor];
    NSInteger initial=_defaultSelectionKey.length?[NSUserDefaults.standardUserDefaults integerForKey:_defaultSelectionKey]:0;
    _current_page_index=MAX(0,MIN(initial,(NSInteger)_page_view_controllers.count-1));
    _page_view_controller=[[UIPageViewController alloc] initWithTransitionStyle:UIPageViewControllerTransitionStyleScroll navigationOrientation:UIPageViewControllerNavigationOrientationHorizontal options:nil];
    _page_view_controller.dataSource=self;
    _page_view_controller.delegate=self;
    if(_page_view_controllers.count)
        [_page_view_controller setViewControllers:@[_page_view_controllers[_current_page_index]] direction:UIPageViewControllerNavigationDirectionForward animated:NO completion:nil];
    [self addChildViewController:_page_view_controller];
    [self.view addSubview:_page_view_controller.view];

    _segmentGlass=[[AniGlassView alloc] initWithInteractive:NO];
    _segmentGlass.userInteractionEnabled=NO;_segmentGlass.layer.cornerRadius=23;
    _segmentGlass.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:_segmentGlass];
    _segments_scroll_view=[UIScrollView new];_segments_scroll_view.translatesAutoresizingMaskIntoConstraints=NO;
    _segments_scroll_view.backgroundColor=UIColor.clearColor;
    _segments_scroll_view.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    _segments_scroll_view.showsHorizontalScrollIndicator=NO;
    _segments_scroll_view.showsVerticalScrollIndicator=NO;
    _segments_scroll_view.alwaysBounceHorizontal=NO;
    _segments_scroll_view.clipsToBounds=YES;_segments_scroll_view.layer.cornerRadius=23;
    _segments_scroll_view.layer.cornerCurve=kCACornerCurveContinuous;
    [self.view addSubview:_segments_scroll_view];
    _railContent=[UIView new];_railContent.backgroundColor=UIColor.clearColor;
    [_segments_scroll_view addSubview:_railContent];
    _activeCapsule=[UIView new];_activeCapsule.userInteractionEnabled=NO;
    _activeCapsule.layer.cornerRadius=19;_activeCapsule.layer.cornerCurve=kCACornerCurveContinuous;
    _activeCapsule.layer.borderWidth=1.0/UIScreen.mainScreen.scale;
    _activeCapsule.layer.borderColor=[UIColor colorWithRed:.85 green:.75 blue:1 alpha:.25].CGColor;
    [_railContent addSubview:_activeCapsule];
    [self rebuildButtons];
    _page_view_controller.view.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        [_segments_scroll_view.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_segments_scroll_view.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:12],
        [_segments_scroll_view.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-12],
        [_segments_scroll_view.heightAnchor constraintEqualToConstant:46],
        [_segmentGlass.leadingAnchor constraintEqualToAnchor:_segments_scroll_view.leadingAnchor],
        [_segmentGlass.trailingAnchor constraintEqualToAnchor:_segments_scroll_view.trailingAnchor],
        [_segmentGlass.topAnchor constraintEqualToAnchor:_segments_scroll_view.topAnchor],
        [_segmentGlass.bottomAnchor constraintEqualToAnchor:_segments_scroll_view.bottomAnchor],
        (_floatingCategories?[_page_view_controller.view.topAnchor constraintEqualToAnchor:self.view.topAnchor]:[_page_view_controller.view.topAnchor constraintEqualToAnchor:_segments_scroll_view.bottomAnchor constant:8]),
        [_page_view_controller.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_page_view_controller.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_page_view_controller.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    [_page_view_controller didMoveToParentViewController:self];
    if(_floatingCategories){
        for(UIView* v in _page_view_controller.view.subviews)
            if([v isKindOfClass:UIScrollView.class])
                ((UIScrollView*)v).contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
        [self updateOverlayInsets];
    }
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onRailDesignChanged:) name:@"AnideluxDesignChanged" object:nil];
}
-(void)rebuildButtons {
    for(UIButton* b in _categoryButtons)[b removeFromSuperview];
    NSMutableArray<UIButton*>* buttons=[NSMutableArray array];
    for(NSString* title in _segment_titles){
        UIButton* b=[UIButton buttonWithType:UIButtonTypeCustom];b.tag=buttons.count;
        b.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        b.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;
        b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.82;
        [b setTitle:title forState:UIControlStateNormal];
        b.accessibilityLabel=title;
        [b addTarget:self action:@selector(categoryTapped:) forControlEvents:UIControlEventTouchUpInside];
        if(_defaultSelectionKey.length)
            [b addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(setDefaultPage:)]];
        [_railContent addSubview:b];[buttons addObject:b];
    }
    _categoryButtons=[buttons copy];
    _lastRailWidth=-1;[self.view setNeedsLayout];
}
-(void)onRailDesignChanged:(NSNotification*)n {
    self.view.backgroundColor=[AppColorProvider backgroundColor];
    [self updateCategorySelectionAnimated:NO center:NO];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];[self updateOverlayInsets];
    CGFloat viewport=_segments_scroll_view.bounds.size.width;
    if(viewport<=1)return;
    if(ABS(viewport-_lastRailWidth)>.5){
        _lastRailWidth=viewport;
        CGFloat x=4;
        for(UIButton* b in _categoryButtons){
            CGFloat measured=std::ceil([b.currentTitle sizeWithAttributes:@{NSFontAttributeName:b.titleLabel.font}].width)+30;
            CGFloat width=MIN(MAX(72,measured),MAX(72,viewport-48));
            b.frame=CGRectMake(x,0,width,46);x+=width+3;
        }
        // On wide screens evenly share free space while keeping the pill inset.
        CGFloat total=MAX(0,x+1);
        if(_categoryButtons.count&&total<viewport){
            CGFloat extra=(viewport-total)/_categoryButtons.count;
            x=4;
            for(UIButton* b in _categoryButtons){CGRect f=b.frame;f.origin.x=x;f.size.width+=extra;b.frame=f;x+=f.size.width+3;}
            total=viewport;
        }
        total=MAX(total,viewport);
        _railContent.frame=CGRectMake(0,0,total,46);
        _segments_scroll_view.contentSize=CGSizeMake(total,46);
        [self updateCategorySelectionAnimated:NO center:YES];
    }
}
-(void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    _segments_scroll_view.userInteractionEnabled=YES;
    [self updateCategorySelectionAnimated:NO center:YES];
}
-(void)updateCategorySelectionAnimated:(BOOL)animated center:(BOOL)center {
    if(_current_page_index<0||_current_page_index>=_categoryButtons.count){_activeCapsule.hidden=YES;return;}
    UIButton* selected=_categoryButtons[_current_page_index];_activeCapsule.hidden=NO;
    BOOL dark=self.traitCollection.userInterfaceStyle!=UIUserInterfaceStyleLight;
    _activeCapsule.backgroundColor=AniReduceTransparency()? [AppColorProvider foregroundColor2] : (dark?[UIColor colorWithRed:.56 green:.35 blue:.81 alpha:.32]:[UIColor colorWithRed:.68 green:.47 blue:.91 alpha:.29]);
    for(UIButton* b in _categoryButtons){
        BOOL active=b==selected;
        [b setTitleColor:active?[AppColorProvider textColor]:[AppColorProvider textSecondaryColor] forState:UIControlStateNormal];
        b.accessibilityTraits=UIAccessibilityTraitButton|(active?UIAccessibilityTraitSelected:0);
    }
    CGRect f=selected.frame;
    CGRect pill=CGRectMake(f.origin.x,4,f.size.width,38);
    CGFloat viewWidth=_segments_scroll_view.bounds.size.width;
    CGFloat target=ani_glass::categoryCenterOffset(CGRectGetMidX(f),viewWidth,_segments_scroll_view.contentSize.width);
    BOOL animate=animated&&AniAnimationsEnabled();
    void(^updates)(void)=^{self.activeCapsule.frame=pill;};
    if(animate)[UIView animateWithDuration:AniMotionDuration(.32) delay:0 usingSpringWithDamping:.86 initialSpringVelocity:0 options:UIViewAnimationOptionBeginFromCurrentState|UIViewAnimationOptionAllowUserInteraction animations:updates completion:nil];
    else updates();
    if(center)[_segments_scroll_view setContentOffset:CGPointMake(target,0) animated:animate];
}
-(void)updateOverlayInsets {
    if(!_floatingCategories||!_page_view_controller)return;
    UIEdgeInsets i=_page_view_controller.additionalSafeAreaInsets;i.top=54;i.bottom=MAX(0,_obscuredBottomHeight);
    if(!UIEdgeInsetsEqualToEdgeInsets(i,_page_view_controller.additionalSafeAreaInsets))_page_view_controller.additionalSafeAreaInsets=i;
}
-(void)setObscuredBottomHeight:(CGFloat)height {
    if(ABS(_obscuredBottomHeight-height)<.5)return;
    _obscuredBottomHeight=height;[self updateOverlayInsets];
}
-(void)setDefaultPage:(UILongPressGestureRecognizer*)g {
    if(g.state!=UIGestureRecognizerStateBegan||!_defaultSelectionKey.length)return;
    NSInteger index=g.view.tag;if(index<0||index>=_segment_titles.count)return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:_segment_titles[index] message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Назначить по умолчанию" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[NSUserDefaults.standardUserDefaults setInteger:index forKey:self.defaultSelectionKey];[self goToPageAtIndex:index];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:AniAnimationsEnabled() completion:nil];
}
-(void)setPageViewControllers:(NSArray<UIViewController*>*)pages {
    _page_view_controllers=pages;
    if(!_page_view_controller||!pages.count)return;
    _current_page_index=MAX(0,MIN(_current_page_index,(NSInteger)pages.count-1));
    [_page_view_controller setViewControllers:@[pages[_current_page_index]] direction:UIPageViewControllerNavigationDirectionForward animated:NO completion:nil];
    [self updateCategorySelectionAnimated:NO center:YES];
}
-(void)setSegmentTitles:(NSArray<NSString*>*)titles {
    _segment_titles=[titles copy];
    if(_railContent)[self rebuildButtons];
}
-(NSInteger)selectedPageIndex{return _current_page_index;}
-(void)categoryTapped:(UIButton*)sender{[self goToPageAtIndex:sender.tag];}
-(void)goToPageAtIndex:(NSInteger)index {
    if(index<0||index>=_page_view_controllers.count||_is_changing_page)return;
    if(index==_current_page_index){[self updateCategorySelectionAnimated:YES center:YES];return;}
    UIPageViewControllerNavigationDirection direction=index>_current_page_index?UIPageViewControllerNavigationDirectionForward:UIPageViewControllerNavigationDirectionReverse;
    _current_page_index=index;_is_changing_page=YES;
    [self updateCategorySelectionAnimated:YES center:YES];
    __weak typeof(self) weakSelf=self;
    [_page_view_controller setViewControllers:@[_page_view_controllers[index]] direction:direction animated:AniAnimationsEnabled() completion:^(BOOL finished){
        SegmentedPageViewController* owner=weakSelf;if(!owner)return;
        owner.is_changing_page=NO;
        UIViewController* shown=owner.page_view_controller.viewControllers.firstObject;
        NSInteger actual=shown?[owner.page_view_controllers indexOfObject:shown]:NSNotFound;
        if(actual!=NSNotFound&&actual!=owner.current_page_index){owner.current_page_index=actual;[owner updateCategorySelectionAnimated:YES center:YES];}
    }];
}
-(UIViewController*)pageViewController:(UIPageViewController*)page viewControllerBeforeViewController:(UIViewController*)vc {
    NSInteger index=[_page_view_controllers indexOfObject:vc];
    return index==NSNotFound||index<=0?nil:_page_view_controllers[index-1];
}
-(UIViewController*)pageViewController:(UIPageViewController*)page viewControllerAfterViewController:(UIViewController*)vc {
    NSInteger index=[_page_view_controllers indexOfObject:vc];
    return index==NSNotFound||index+1>=_page_view_controllers.count?nil:_page_view_controllers[index+1];
}
-(void)pageViewController:(UIPageViewController*)page willTransitionToViewControllers:(NSArray<UIViewController*>*)pending {
    _is_changing_page=YES;_segments_scroll_view.userInteractionEnabled=NO;
}
-(void)pageViewController:(UIPageViewController*)page didFinishAnimating:(BOOL)finished previousViewControllers:(NSArray*)previous transitionCompleted:(BOOL)completed {
    _is_changing_page=NO;_segments_scroll_view.userInteractionEnabled=YES;
    if(completed&&page.viewControllers.count){
        NSInteger index=[_page_view_controllers indexOfObject:page.viewControllers.firstObject];
        if(index!=NSNotFound){_current_page_index=index;[self updateCategorySelectionAnimated:YES center:YES];}
    }
}
@end
