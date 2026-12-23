#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import "AniDesign.h"
#import "AppColor.h"
#include "AniGlassMenuGeometry.hpp"

@interface GlassSmokeController : UIViewController
@end
@implementation GlassSmokeController
-(void)viewDidLoad {
    [super viewDidLoad];self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.view.backgroundColor=[AppColorProvider backgroundColor];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if(self.view.subviews.count)return;
    CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height;
    if(w<1||h<1)return;
    // Render actual production material views over representative content.
    CAGradientLayer* backdrop=[CAGradientLayer layer];backdrop.frame=self.view.bounds;
    backdrop.colors=@[(id)[UIColor colorWithRed:.31 green:.13 blue:.51 alpha:1].CGColor,(id)[AppColorProvider backgroundColor].CGColor,(id)[UIColor colorWithRed:.29 green:.12 blue:.45 alpha:1].CGColor];backdrop.locations=@[@0,@.43,@1];[self.view.layer insertSublayer:backdrop atIndex:0];
    CGFloat top=self.view.safeAreaInsets.top+15,bottom=self.view.safeAreaInsets.bottom;
    UILabel* title=[[UILabel alloc] initWithFrame:CGRectMake(22,top,w-44,42)];title.text=@"Anidelux";title.font=[UIFont systemFontOfSize:25 weight:UIFontWeightHeavy];title.textColor=[AppColorProvider primaryColor];[self.view addSubview:title];
    for(int i=0;i<4;i++){
        UIView* card=[[UIView alloc] initWithFrame:CGRectMake(14,top+110+i*164,w-28,148)];AniStyleCard(card,24);[self.view addSubview:card];
        UIView* poster=[[UIView alloc] initWithFrame:CGRectMake(10,12,83,124)];poster.layer.cornerRadius=15;poster.clipsToBounds=YES;CAGradientLayer* art=[CAGradientLayer layer];art.frame=poster.bounds;
        art.colors=@[(id)[UIColor colorWithHue:.64+i*.10 saturation:.74 brightness:.90 alpha:1].CGColor,(id)[UIColor colorWithHue:.80+i*.04 saturation:.56 brightness:.37 alpha:1].CGColor];[poster.layer addSublayer:art];[card addSubview:poster];
        UILabel* txt=[[UILabel alloc] initWithFrame:CGRectMake(108,20,w-155,49)];txt.numberOfLines=2;txt.text=@[@"Новые эпизоды",@"Зимняя коллекция",@"Мой список",@"Продолжить просмотр"][i];txt.font=[UIFont systemFontOfSize:18 weight:UIFontWeightSemibold];txt.textColor=[AppColorProvider textColor];[card addSubview:txt];
    }
    AniGlassView* segment=[[AniGlassView alloc] initWithInteractive:YES];segment.frame=CGRectMake(13,top+51,w-26,46);segment.layer.cornerRadius=23;[self.view addSubview:segment];
    NSArray* titles=@[@"Главная",@"Онгоинги",@"Анонсы"];
    for(int i=0;i<3;i++){UILabel* l=[[UILabel alloc] initWithFrame:CGRectMake(i*segment.bounds.size.width/3,0,segment.bounds.size.width/3,46)];l.text=titles[i];l.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];l.textAlignment=NSTextAlignmentCenter;l.textColor=[AppColorProvider textColor];[segment.contentView addSubview:l];}
    CGFloat total=MIN(w-20,426),mw=total-66,y=h-bottom-70;
    AniGlassView* bar=[[AniGlassView alloc] initWithInteractive:YES];bar.frame=CGRectMake((w-total)/2,y,mw,56);bar.layer.cornerRadius=28;[self.view addSubview:bar];
    auto widths=ani_glass::widths(mw-8,false);
    UIView* pill=[[UIView alloc] initWithFrame:CGRectMake(4,4,widths.selected,48)];pill.backgroundColor=AniGlassSelectionColor();pill.layer.cornerRadius=24;[bar.contentView addSubview:pill];
    NSArray* icons=@[@"house.fill",@"safari",@"bookmark",@"newspaper"];CGFloat x=4;
    for(int i=0;i<4;i++){CGFloat width=i==0?widths.selected:widths.idle;UIImageView* ic=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:icons[i]]];ic.tintColor=UIColor.whiteColor;ic.contentMode=UIViewContentModeScaleAspectFit;ic.frame=CGRectMake(x+(i==0?12:(width-22)/2),17,22,22);[bar.contentView addSubview:ic];if(i==0){UILabel* l=[[UILabel alloc] initWithFrame:CGRectMake(x+40,0,width-42,56)];l.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];l.textColor=UIColor.whiteColor;l.text=@"Главная";[bar.contentView addSubview:l];}x+=width;}
    AniGlassView* search=[[AniGlassView alloc] initWithInteractive:YES];search.frame=CGRectMake(CGRectGetMaxX(bar.frame)+10,y,56,56);search.layer.cornerRadius=28;[self.view addSubview:search];
    UIImageView* icon=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"magnifyingglass"]];icon.tintColor=UIColor.whiteColor;icon.contentMode=UIViewContentModeScaleAspectFit;icon.frame=CGRectMake(15,15,26,26);[search.contentView addSubview:icon];
}
@end
@interface GlassSmokeDelegate : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow* window;
@end
@implementation GlassSmokeDelegate
-(BOOL)application:(UIApplication*)app didFinishLaunchingWithOptions:(NSDictionary*)opts {
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.window.rootViewController=[GlassSmokeController new];[self.window makeKeyAndVisible];return YES;
}
@end
int main(int argc,char** argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass(GlassSmokeDelegate.class));}}
