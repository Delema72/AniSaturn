#import "AniContinueBanner.h"
#import "PlayerViewController.h"
#import "AppColor.h"
#import "AniDesign.h"
@interface AniContinueBanner ()
@property(nonatomic,strong) AniGlassView* glass;
@property(nonatomic,strong) UIButton* play;
@property(nonatomic,strong) UIButton* dismissButton;
@property(nonatomic,strong) UILabel* titleLabel;
@property(nonatomic,strong) UILabel* episodeLabel;
@property(nonatomic,strong) UILabel* caption;
@property(nonatomic,strong) NSDictionary* record;
@property(nonatomic) CGFloat preferredHeight;
@end
@implementation AniContinueBanner
-(instancetype)initWithHost:(UIViewController*)host{
    self=[super init];if(!self)return nil;_host=host;
    self.backgroundColor=UIColor.clearColor;self.hidden=YES;
    _glass=[[AniGlassView alloc] initWithInteractive:YES];_glass.layer.cornerRadius=27;
    _glass.translatesAutoresizingMaskIntoConstraints=NO;[self addSubview:_glass];
    _play=[UIButton buttonWithType:UIButtonTypeSystem];
    [_play setImage:[UIImage systemImageNamed:@"play.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightBold]] forState:UIControlStateNormal];
    _play.tintColor=[AppColorProvider textColor];_play.backgroundColor=AniGlassSelectionColor();_play.layer.cornerRadius=22;
    _play.translatesAutoresizingMaskIntoConstraints=NO;[_play addTarget:self action:@selector(open) forControlEvents:UIControlEventTouchUpInside];_play.accessibilityLabel=@"Продолжить просмотр";
    _dismissButton=[UIButton buttonWithType:UIButtonTypeSystem];_dismissButton.translatesAutoresizingMaskIntoConstraints=NO;
    [_dismissButton setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    _dismissButton.tintColor=[AppColorProvider textSecondaryColor];[_dismissButton addTarget:self action:@selector(hide) forControlEvents:UIControlEventTouchUpInside];
    _dismissButton.accessibilityLabel=@"Скрыть последнюю серию";
    _caption=[UILabel new];_caption.font=[UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];_caption.textColor=[AppColorProvider primaryColor];_caption.text=@"ПРОДОЛЖИТЬ ПРОСМОТР";
    _titleLabel=[UILabel new];_titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];_titleLabel.textColor=[AppColorProvider textColor];_titleLabel.lineBreakMode=NSLineBreakByTruncatingTail;
    _episodeLabel=[UILabel new];_episodeLabel.font=[UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium];_episodeLabel.textColor=[AppColorProvider textSecondaryColor];_episodeLabel.lineBreakMode=NSLineBreakByTruncatingTail;_episodeLabel.adjustsFontSizeToFitWidth=YES;_episodeLabel.minimumScaleFactor=.78;
    UIStackView* labels=[[UIStackView alloc] initWithArrangedSubviews:@[_caption,_titleLabel,_episodeLabel]];
    labels.axis=UILayoutConstraintAxisVertical;labels.spacing=2;labels.translatesAutoresizingMaskIntoConstraints=NO;
    labels.userInteractionEnabled=YES;[labels addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(open)]];
    [labels setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_glass.contentView addSubview:labels];[_glass.contentView addSubview:_play];[_glass.contentView addSubview:_dismissButton];
    [NSLayoutConstraint activateConstraints:@[
        [_glass.topAnchor constraintEqualToAnchor:self.topAnchor],[_glass.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_glass.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],[_glass.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [labels.leadingAnchor constraintEqualToAnchor:_glass.contentView.leadingAnchor constant:17],
        [labels.centerYAnchor constraintEqualToAnchor:_glass.contentView.centerYAnchor],
        [labels.trailingAnchor constraintEqualToAnchor:_play.leadingAnchor constant:-9],
        [_play.widthAnchor constraintEqualToConstant:44],[_play.heightAnchor constraintEqualToConstant:44],[_play.centerYAnchor constraintEqualToAnchor:_glass.contentView.centerYAnchor],
        [_play.trailingAnchor constraintEqualToAnchor:_dismissButton.leadingAnchor constant:-2],
        [_dismissButton.widthAnchor constraintEqualToConstant:44],[_dismissButton.heightAnchor constraintEqualToConstant:44],
        [_dismissButton.trailingAnchor constraintEqualToAnchor:_glass.contentView.trailingAnchor constant:-3],[_dismissButton.centerYAnchor constraintEqualToAnchor:_glass.contentView.centerYAnchor]
    ]];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(changed:) name:@"AnideluxRecentWatchChanged" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(changed:) name:@"AnideluxPlaybackSettingsChanged" object:nil];
    [self refresh];return self;
}
-(void)changed:(NSNotification*)n{
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{[self refresh];});return;}
    [self refresh];
}
-(void)refresh{
    [NSUserDefaults.standardUserDefaults registerDefaults:@{@"ani.continue.banner":@YES}];_record=[PlayerController mostRecentWatch];
    BOOL enabled=[NSUserDefaults.standardUserDefaults boolForKey:@"ani.continue.banner"]&&_record!=nil&&[_record[@"date"] doubleValue]>[NSUserDefaults.standardUserDefaults doubleForKey:@"ani.continue.dismissed"];
    _preferredHeight=enabled?74:0;
    _titleLabel.text=_record[@"title"]?:@"Anidelux";
    NSString* ep=_record[@"episode"]?:@"Серия";double time=MAX(0,[_record[@"time"] doubleValue]);
    _episodeLabel.text=[NSString stringWithFormat:@"%@ · %02ld:%02ld",ep,(long)time/60,(long)time%60];
    _play.accessibilityHint=[NSString stringWithFormat:@"%@, %@",_titleLabel.text,_episodeLabel.text];
    [self.superview setNeedsLayout];
}
-(void)hide{[NSUserDefaults.standardUserDefaults setDouble:[_record[@"date"] doubleValue] forKey:@"ani.continue.dismissed"];[self refresh];}
-(void)open{if(_record)[PlayerController openWatch:_record from:_host autoplay:YES];}
@end
