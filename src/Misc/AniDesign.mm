#import "AniDesign.h"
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
