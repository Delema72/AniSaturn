#import "AniDesign.h"
#import "AppColor.h"
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#include <cmath>
BOOL AniAnimationsEnabled(void) {
    return !UIAccessibilityIsReduceMotionEnabled() && ![NSUserDefaults.standardUserDefaults boolForKey:@"ani.design.reduce"];
}
BOOL AniWinterEnabled(void){
    NSNumber* value=[NSUserDefaults.standardUserDefaults objectForKey:@"ani.design.winter"];
    if(value)return value.boolValue;
    NSDateComponents* c=[[NSCalendar currentCalendar] components:NSCalendarUnitMonth|NSCalendarUnitDay fromDate:NSDate.date];
    return (c.month==12&&c.day>=15)||(c.month==1&&c.day<=10);
}
void AniDesignChanged(void){[[NSNotificationCenter defaultCenter] postNotificationName:@"AnideluxDesignChanged" object:nil];}
BOOL AniReduceTransparency(void){
    return UIAccessibilityIsReduceTransparencyEnabled() || [NSUserDefaults.standardUserDefaults boolForKey:@"ani.design.opaque"];
}
BOOL AniNativeGlassAvailable(void){
    if (@available(iOS 26.0,*)) return YES;
    return NO;
}
static UIColor* AniBrandGlassTint(void) {
    // The Anidelux icon uses a lilac -> rich violet palette.
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* t){
        return t.userInterfaceStyle==UIUserInterfaceStyleDark
          ? [UIColor colorWithRed:.49 green:.27 blue:.78 alpha:.12]
          : [UIColor colorWithRed:.65 green:.40 blue:.87 alpha:.09];
    }];
}
static UIVisualEffect* AniMakeGlassEffect(BOOL interactive){
    if(AniReduceTransparency())return nil;
    if(@available(iOS 26.0,*)){
        UIGlassEffect* glass=[UIGlassEffect effectWithStyle:UIGlassEffectStyleClear];
        glass.tintColor=AniBrandGlassTint();
        [glass setInteractive:interactive];
        return glass;
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
}
UIColor* AniGlassSelectionColor(void){
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* t){
        if(t.userInterfaceStyle==UIUserInterfaceStyleDark)return [UIColor colorWithRed:.54 green:.30 blue:.79 alpha:.43];
        return [UIColor colorWithRed:.77 green:.59 blue:.94 alpha:.49];
    }];
}
void AniStyleCard(UIView* view,CGFloat radius){
    if(!view)return;
    view.backgroundColor=[UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* t){
        if(AniReduceTransparency())return [[AppColorProvider foregroundColor1] resolvedColorWithTraitCollection:t];
        return t.userInterfaceStyle==UIUserInterfaceStyleDark?[UIColor colorWithRed:.15 green:.095 blue:.24 alpha:.82]:[UIColor colorWithRed:.96 green:.94 blue:1 alpha:.86];
    }];
    view.layer.cornerRadius=radius;view.layer.cornerCurve=kCACornerCurveContinuous;
    view.layer.borderWidth=1.0/UIScreen.mainScreen.scale;
    view.layer.borderColor=[UIColor colorWithRed:.74 green:.57 blue:.91 alpha:.17].CGColor;
    view.clipsToBounds=YES;
}
@interface AniGlassView ()
@property(nonatomic) BOOL aniInteractive;
@end
@implementation AniGlassView
-(instancetype)initWithInteractive:(BOOL)interactive{
    self=[super initWithEffect:nil];if(!self)return nil;
    _aniInteractive=interactive;self.layer.cornerCurve=kCACornerCurveContinuous;
    self.layer.borderWidth=0;self.clipsToBounds=NO;
    [self refreshGlass];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onGlassChanged:) name:@"AnideluxDesignChanged" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onGlassChanged:) name:UIAccessibilityReduceTransparencyStatusDidChangeNotification object:nil];
    return self;
}
-(void)onGlassChanged:(NSNotification*)notification{[self refreshGlass];}
-(void)refreshGlass{
    BOOL opaque=AniReduceTransparency();self.effect=AniMakeGlassEffect(_aniInteractive);
    BOOL native=(!opaque)&&AniNativeGlassAvailable();
    // Do not paint over the optical material: tint belongs to UIGlassEffect,
    // not to its content view. Preserve native refraction and edge highlights.
    self.backgroundColor=UIColor.clearColor;
    self.contentView.backgroundColor=native?UIColor.clearColor:(opaque?[AppColorProvider foregroundColor1]:AniBrandGlassTint());
    self.clipsToBounds=!native;self.layer.borderWidth=native?0:1.0/UIScreen.mainScreen.scale;
    self.layer.borderColor=[UIColor colorWithRed:.84 green:.68 blue:1 alpha:opaque?.25:.45].CGColor;
}
-(void)traitCollectionDidChange:(UITraitCollection*)previous{
    [super traitCollectionDidChange:previous];
    if([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous])[self refreshGlass];
}
@end
@implementation AniSnowView {
    CAEmitterLayer* _snow;
}
-(instancetype)initWithFrame:(CGRect)frame{
    self=[super initWithFrame:frame];if(!self)return nil;
    self.userInteractionEnabled=NO;self.isAccessibilityElement=NO;self.clipsToBounds=YES;self.backgroundColor=UIColor.clearColor;
    _snow=[CAEmitterLayer layer];_snow.emitterShape=kCAEmitterLayerLine;_snow.renderMode=kCAEmitterLayerUnordered;
    UIGraphicsImageRenderer* render=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(18,18)];
    UIImage* flake=[render imageWithActions:^(UIGraphicsImageRendererContext* c){
        CGContextRef g=c.CGContext;CGContextSetStrokeColorWithColor(g,UIColor.whiteColor.CGColor);CGContextSetLineWidth(g,1.3);
        CGContextSetLineCap(g,kCGLineCapRound);
        for(int i=0;i<6;i++){CGFloat a=i*M_PI/3;CGFloat x=9+7*cos(a),y=9+7*sin(a);CGContextMoveToPoint(g,9,9);CGContextAddLineToPoint(g,x,y);CGContextMoveToPoint(g,9+4*cos(a),9+4*sin(a));CGContextAddLineToPoint(g,9+4*cos(a)+2.5*cos(a+.85),9+4*sin(a)+2.5*sin(a+.85));CGContextMoveToPoint(g,9+4*cos(a),9+4*sin(a));CGContextAddLineToPoint(g,9+4*cos(a)+2.5*cos(a-.85),9+4*sin(a)+2.5*sin(a-.85));}CGContextStrokePath(g);
    }];
    CAEmitterCell* cell=[CAEmitterCell emitterCell];cell.contents=(id)flake.CGImage;cell.birthRate=5;cell.lifetime=9;cell.velocity=36;cell.velocityRange=14;cell.yAcceleration=7;cell.emissionLongitude=M_PI_2;cell.emissionRange=M_PI/5;cell.scale=.34;cell.scaleRange=.22;cell.spin=.3;cell.spinRange=.6;cell.alphaRange=.2;cell.alphaSpeed=-.035;
    _snow.emitterCells=@[cell];[self.layer addSublayer:_snow];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(designChanged:) name:@"AnideluxDesignChanged" object:nil];
    return self;
}
-(void)designChanged:(NSNotification*)n{[self updateSnow];}
-(void)didMoveToWindow{[super didMoveToWindow];[self updateSnow];}
-(void)layoutSubviews{[super layoutSubviews];_snow.frame=self.bounds;_snow.emitterPosition=CGPointMake(CGRectGetMidX(self.bounds),-10);_snow.emitterSize=CGSizeMake(self.bounds.size.width,1);[self updateSnow];}
-(void)updateSnow{BOOL show=self.window!=nil&&AniWinterEnabled()&&AniAnimationsEnabled();self.hidden=!show;_snow.birthRate=show?1:0;}
@end
