#import "AniContinueBanner.h"
#import "PlayerViewController.h"
#import "EpisodeSelectViewController.h"
#import "AppColor.h"
@interface AniContinueBanner ()
@property(nonatomic,weak) UIViewController* host;
@property(nonatomic,strong) UIButton* play;
@property(nonatomic,strong) UIButton* dismissButton;
@property(nonatomic,strong) NSLayoutConstraint* heightRule;
@property(nonatomic,strong) NSDictionary* record;
@end
@implementation AniContinueBanner
-(instancetype)initWithHost:(UIViewController*)host{
 self=[super init];if(!self)return nil;_host=host;self.translatesAutoresizingMaskIntoConstraints=NO;self.clipsToBounds=YES;self.backgroundColor=[AppColorProvider foregroundColor1];self.layer.cornerRadius=14;
 _play=[UIButton buttonWithType:UIButtonTypeSystem];_play.translatesAutoresizingMaskIntoConstraints=NO;_play.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];_play.titleLabel.numberOfLines=2;_play.titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;_play.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;[_play setTitleColor:[AppColorProvider textColor] forState:UIControlStateNormal];[_play addTarget:self action:@selector(open) forControlEvents:UIControlEventTouchUpInside];
 _dismissButton=[UIButton buttonWithType:UIButtonTypeSystem];_dismissButton.translatesAutoresizingMaskIntoConstraints=NO;[_dismissButton setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];_dismissButton.tintColor=[AppColorProvider textSecondaryColor];[_dismissButton addTarget:self action:@selector(hide) forControlEvents:UIControlEventTouchUpInside];_dismissButton.accessibilityLabel=@"Скрыть последнюю серию";
 [self addSubview:_play];[self addSubview:_dismissButton];_heightRule=[self.heightAnchor constraintEqualToConstant:0];
 [NSLayoutConstraint activateConstraints:@[_heightRule,[_play.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:14],[_play.topAnchor constraintEqualToAnchor:self.topAnchor],[_play.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],[_play.trailingAnchor constraintEqualToAnchor:_dismissButton.leadingAnchor],[_dismissButton.widthAnchor constraintEqualToConstant:44],[_dismissButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],[_dismissButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor]]];
 [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(changed:) name:@"AnideluxRecentWatchChanged" object:nil];[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(changed:) name:@"AnideluxPlaybackSettingsChanged" object:nil];
 [self refresh];return self;
}
-(void)changed:(NSNotification*)n{[self refresh];}
-(void)refresh{
 [NSUserDefaults.standardUserDefaults registerDefaults:@{@"ani.continue.banner":@YES}];_record=[PlayerController mostRecentWatch];
 BOOL enabled=[NSUserDefaults.standardUserDefaults boolForKey:@"ani.continue.banner"]&&_record!=nil&&[_record[@"date"] doubleValue]>[NSUserDefaults.standardUserDefaults doubleForKey:@"ani.continue.dismissed"];
 _heightRule.constant=enabled?68:0;self.hidden=!enabled;
 NSString* title=_record[@"title"]?:@"Anidelux"; NSString* ep=_record[@"episode"]?:@"Серия"; double time=[_record[@"time"] doubleValue];
 [_play setTitle:[NSString stringWithFormat:@"▶  Продолжить · %@\n%@ · %02ld:%02ld",ep,title,(long)time/60,(long)time%60] forState:UIControlStateNormal];
}
-(void)hide{[NSUserDefaults.standardUserDefaults setDouble:[_record[@"date"] doubleValue] forKey:@"ani.continue.dismissed"];[self refresh];}
-(void)open{if(_record)[PlayerController openWatch:_record from:_host autoplay:YES];}
@end
