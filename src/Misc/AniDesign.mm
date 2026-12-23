#import "AniDesign.h"
#import "AppColor.h"
#import <objc/message.h>
#import <QuartzCore/QuartzCore.h>
#include <cmath>
static NSString* const MotionKey=@"ani.design.motion.v1";
static NSString* const AmbientKey=@"ani.design.ambient.v1";
AniMotionStyle AniCurrentMotionStyle(void){
    NSUserDefaults* d=NSUserDefaults.standardUserDefaults;
    if(![d objectForKey:MotionKey])return [d boolForKey:@"ani.design.reduce"]?AniMotionStyleOff:AniMotionStyleStandard;
    NSInteger n=[d integerForKey:MotionKey];
    return n>=AniMotionStyleStandard&&n<=AniMotionStyleOff?(AniMotionStyle)n:AniMotionStyleStandard;
}
void AniSetMotionStyle(AniMotionStyle style){
    if(style<AniMotionStyleStandard||style>AniMotionStyleOff)return;
    NSUserDefaults* d=NSUserDefaults.standardUserDefaults;
    [d setInteger:style forKey:MotionKey];
    [d setBool:style==AniMotionStyleOff forKey:@"ani.design.reduce"];
    AniDesignChanged();
}
BOOL AniAnimationsEnabled(void) {
    return !UIAccessibilityIsReduceMotionEnabled() && AniCurrentMotionStyle()!=AniMotionStyleOff;
}
NSTimeInterval AniMotionDuration(NSTimeInterval base){
    if(!AniAnimationsEnabled())return 0;
    static const double rhythm[]={1.00,1.08,.91,1.12,.96};
    return base*rhythm[AniCurrentColorPalette()]*(AniCurrentMotionStyle()==AniMotionStyleSoft?.72:1.0);
}
AniAmbientEffect AniCurrentAmbientEffect(void){
    NSUserDefaults* d=NSUserDefaults.standardUserDefaults;
    if(![d objectForKey:AmbientKey]){
        NSNumber* winter=[d objectForKey:@"ani.design.winter"];
        return winter?(winter.boolValue?AniAmbientEffectSnow:AniAmbientEffectOff):AniAmbientEffectPalette;
    }
    NSInteger n=[d integerForKey:AmbientKey];
    return n>=AniAmbientEffectPalette&&n<=AniAmbientEffectSeasonal?(AniAmbientEffect)n:AniAmbientEffectPalette;
}
void AniSetAmbientEffect(AniAmbientEffect effect){
    if(effect<AniAmbientEffectPalette||effect>AniAmbientEffectSeasonal)return;
    [NSUserDefaults.standardUserDefaults setInteger:effect forKey:AmbientKey];
    AniDesignChanged();
}
BOOL AniWinterEnabled(void){
    AniAmbientEffect effect=AniCurrentAmbientEffect();
    if(effect==AniAmbientEffectPalette)return AniCurrentColorPalette()==AniColorPaletteFrost;
    if(effect!=AniAmbientEffectSeasonal)return effect==AniAmbientEffectSnow;
    NSDateComponents* c=[[NSCalendar currentCalendar] components:NSCalendarUnitMonth|NSCalendarUnitDay fromDate:NSDate.date];
    return (c.month==12&&c.day>=15)||(c.month==1&&c.day<=10);
}
static AniAmbientEffect ActiveAmbientEffect(){
    if(!AniAnimationsEnabled()||AniReduceTransparency()||NSProcessInfo.processInfo.lowPowerModeEnabled)return AniAmbientEffectOff;
    AniAmbientEffect effect=AniCurrentAmbientEffect();
    if(effect==AniAmbientEffectSeasonal)return AniWinterEnabled()?AniAmbientEffectSnow:AniAmbientEffectOff;
    if(effect==AniAmbientEffectPalette){
        static const AniAmbientEffect signatures[]={AniAmbientEffectStars,AniAmbientEffectMidnight,AniAmbientEffectSnow,AniAmbientEffectPetals,AniAmbientEffectFireflies};
        return signatures[AniCurrentColorPalette()];
    }
    return effect;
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
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* t){
        UIColor* glow=[AniColorPaletteGlow() resolvedColorWithTraitCollection:t];
        return [glow colorWithAlphaComponent:t.userInterfaceStyle==UIUserInterfaceStyleLight?.095:.15];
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
        UIColor* glow=[AniColorPaletteGlow() resolvedColorWithTraitCollection:t];
        if(AniReduceTransparency())return [[AppColorProvider foregroundColor2] resolvedColorWithTraitCollection:t];
        return [glow colorWithAlphaComponent:t.userInterfaceStyle==UIUserInterfaceStyleLight?.31:.44];
    }];
}
void AniStyleCard(UIView* view,CGFloat radius){
    if(!view)return;
    view.backgroundColor=[UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* t){
        UIColor* surface=[[AppColorProvider foregroundColor1] resolvedColorWithTraitCollection:t];
        return [surface colorWithAlphaComponent:AniReduceTransparency()?1:(t.userInterfaceStyle==UIUserInterfaceStyleLight?.94:.87)];
    }];
    view.layer.cornerRadius=radius;view.layer.cornerCurve=kCACornerCurveContinuous;
    view.layer.borderWidth=1.0/UIScreen.mainScreen.scale;
    view.layer.borderColor=[[[AppColorProvider primaryColor] resolvedColorWithTraitCollection:view.traitCollection] colorWithAlphaComponent:.20].CGColor;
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
    self.layer.borderColor=[[[AppColorProvider primaryColor] resolvedColorWithTraitCollection:self.traitCollection] colorWithAlphaComponent:opaque?.24:.36].CGColor;
}
-(void)traitCollectionDidChange:(UITraitCollection*)previous{
    [super traitCollectionDidChange:previous];
    if([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous])[self refreshGlass];
}
@end
@implementation AniSnowView {
    CAEmitterLayer* _particles;
    AniAmbientEffect _renderedEffect;
    UIUserInterfaceStyle _renderedStyle;
    AniColorPalette _renderedPalette;
    BOOL _active;
}
-(instancetype)initWithFrame:(CGRect)frame{
    self=[super initWithFrame:frame];if(!self)return nil;
    self.userInteractionEnabled=NO;self.isAccessibilityElement=NO;self.accessibilityElementsHidden=YES;
    self.clipsToBounds=YES;self.backgroundColor=UIColor.clearColor;
    _particles=[CAEmitterLayer layer];_particles.emitterShape=kCAEmitterLayerLine;
    _particles.renderMode=kCAEmitterLayerUnordered;_particles.birthRate=0;
    [self.layer addSublayer:_particles];
    NSNotificationCenter* center=NSNotificationCenter.defaultCenter;
    for(NSNotificationName name in @[@"AnideluxDesignChanged",UIAccessibilityReduceMotionStatusDidChangeNotification,
       UIAccessibilityReduceTransparencyStatusDidChangeNotification,NSProcessInfoPowerStateDidChangeNotification,
       UIApplicationDidBecomeActiveNotification,UIApplicationWillResignActiveNotification,UIApplicationSignificantTimeChangeNotification]){
       [center addObserver:self selector:@selector(ambientChanged:) name:name object:nil];
    }
    return self;
}
-(void)ambientChanged:(NSNotification*)n{
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self ambientChanged:n];});return;}
    if([n.name isEqualToString:UIApplicationWillResignActiveNotification]){
        [self stopAmbient];return;
    }
    [self updateAmbient];
}
-(void)stopAmbient{
    self.hidden=YES;
    if(_active){_particles.birthRate=0;_particles.emitterCells=nil;_active=NO;}
}
-(void)didMoveToWindow{[super didMoveToWindow];[self updateAmbient];}
-(void)traitCollectionDidChange:(UITraitCollection*)previous{
    [super traitCollectionDidChange:previous];
    if([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previous])[self updateAmbient];
}
-(void)layoutSubviews{
    [super layoutSubviews];
    [CATransaction begin];[CATransaction setDisableActions:YES];
    _particles.frame=self.bounds;
    [CATransaction commit];
    [self updateAmbient];
}
-(UIImage*)spriteForEffect:(AniAmbientEffect)effect{
    BOOL stars=effect==AniAmbientEffectStars;
    UIColor* color=[[AppColorProvider primaryColor] resolvedColorWithTraitCollection:self.traitCollection];
    if(effect==AniAmbientEffectSnow)color=[UIColor colorWithRed:.81 green:.91 blue:1 alpha:1];
    if(effect==AniAmbientEffectPetals)color=[UIColor colorWithRed:.98 green:.61 blue:.78 alpha:1];
    UIGraphicsImageRenderer* render=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(18,18)];
    return [render imageWithActions:^(UIGraphicsImageRendererContext* c){
        CGContextRef g=c.CGContext;
        if(stars){
            CGContextSetFillColorWithColor(g,color.CGColor);
            CGContextMoveToPoint(g,9,1);
            CGContextAddQuadCurveToPoint(g,10.6,7.4,17,9);
            CGContextAddQuadCurveToPoint(g,10.6,10.6,9,17);
            CGContextAddQuadCurveToPoint(g,7.4,10.6,1,9);
            CGContextAddQuadCurveToPoint(g,7.4,7.4,9,1);
            CGContextClosePath(g);CGContextFillPath(g);return;
        }
        if(effect==AniAmbientEffectPetals){
            CGContextSetFillColorWithColor(g,color.CGColor);
            CGContextMoveToPoint(g,3,13);CGContextAddCurveToPoint(g,4,5,8,2,14,2);
            CGContextAddQuadCurveToPoint(g,15,4,13,5);
            CGContextAddQuadCurveToPoint(g,15,5,16,6);
            CGContextAddCurveToPoint(g,14,13,9,16,3,13);CGContextClosePath(g);CGContextFillPath(g);return;
        }
        if(effect==AniAmbientEffectMidnight || effect==AniAmbientEffectFireflies){
            BOOL firefly=effect==AniAmbientEffectFireflies;
            UIColor* dotColor=firefly?[UIColor colorWithRed:.58 green:.97 blue:.64 alpha:1]:color;
            CGContextSetFillColorWithColor(g,[dotColor colorWithAlphaComponent:.15].CGColor);
            CGContextFillEllipseInRect(g,CGRectMake(0,0,18,18));
            CGContextSetFillColorWithColor(g,[dotColor colorWithAlphaComponent:.36].CGColor);
            CGContextFillEllipseInRect(g,CGRectMake(4,4,10,10));
            CGContextSetFillColorWithColor(g,dotColor.CGColor);
            CGContextFillEllipseInRect(g,firefly?CGRectMake(7,7,4,4):CGRectMake(6,6,6,6));return;
        }
        CGContextSetStrokeColorWithColor(g,color.CGColor);CGContextSetLineWidth(g,1.35);CGContextSetLineCap(g,kCGLineCapRound);
        for(int i=0;i<6;i++){
            CGFloat a=i*M_PI/3;
            CGContextMoveToPoint(g,9,9);CGContextAddLineToPoint(g,9+7*cos(a),9+7*sin(a));
            for(int side=-1;side<=1;side+=2){
                CGFloat x=9+4*cos(a), y=9+4*sin(a);
                CGContextMoveToPoint(g,x,y);CGContextAddLineToPoint(g,x+2.25*cos(a+side*.84),y+2.25*sin(a+side*.84));
            }
        }
        CGContextStrokePath(g);
    }];
}
-(void)updateAmbient{
    AniAmbientEffect effect=ActiveAmbientEffect();
    BOOL visible=self.window!=nil&&!CGRectIsEmpty(self.bounds)&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
    if(effect==AniAmbientEffectOff||!visible){[self stopAmbient];return;}
    BOOL stars=effect==AniAmbientEffectStars;
    BOOL mist=effect==AniAmbientEffectMidnight;
    BOOL petals=effect==AniAmbientEffectPetals;
    BOOL fireflies=effect==AniAmbientEffectFireflies;
    BOOL rising=stars||mist||fireflies;
    [CATransaction begin];[CATransaction setDisableActions:YES];
    _particles.emitterPosition=CGPointMake(CGRectGetMidX(self.bounds),rising?CGRectGetMaxY(self.bounds)+6:-8);
    _particles.emitterSize=CGSizeMake(MIN(CGRectGetWidth(self.bounds),640),1);
    UIUserInterfaceStyle style=self.traitCollection.userInterfaceStyle;
    AniColorPalette palette=AniCurrentColorPalette();
    if(!_active || _renderedEffect!=effect || _renderedStyle!=style || _renderedPalette!=palette){
        UIImage* icon=[self spriteForEffect:effect];
        CAEmitterCell* cell=[CAEmitterCell emitterCell];cell.contents=(id)icon.CGImage;
        cell.birthRate=stars?2.2:mist?1.7:fireflies?1.9:petals?2.5:3.2;
        cell.lifetime=mist?17:fireflies?13:petals?14:11;
        cell.velocity=stars?24:mist?19:fireflies?23:petals?24:29;
        cell.velocityRange=mist?6:fireflies?12:9;
        cell.yAcceleration=mist?-1:fireflies?-3:rising?0:4;
        cell.xAcceleration=mist?4:fireflies?-4:petals?5:0;
        cell.emissionLongitude=rising?-M_PI_2:M_PI_2;
        cell.emissionRange=M_PI/(fireflies?4:petals?6:8);
        cell.scale=stars?.23:mist?.40:fireflies?.25:petals?.43:.30;cell.scaleRange=.12;
        cell.spin=petals?.66:stars?.06:.22;cell.spinRange=petals?.49:.18;
        cell.alphaRange=.14;cell.alphaSpeed=mist?-.027:fireflies?-.040:-.048;
        cell.color=[UIColor colorWithWhite:1 alpha:mist?.44:stars?.62:.77].CGColor;
        _particles.beginTime=CACurrentMediaTime();_particles.emitterCells=@[cell];
        _renderedEffect=effect;_renderedStyle=style;_renderedPalette=palette;
    }
    self.hidden=NO;_particles.birthRate=1;_active=YES;
    [CATransaction commit];
}
@end
