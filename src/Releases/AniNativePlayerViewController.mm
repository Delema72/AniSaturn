#import "AniNativePlayerViewController.h"
#import <AVKit/AVKit.h>
#import <QuartzCore/QuartzCore.h>
#import "AniCinemaProcessing.h"
#import "AniDesign.h"
#include <cmath>
#import <objc/message.h>

@interface AniVideoSurface : UIView
@end
@implementation AniVideoSurface
+(Class)layerClass { return AVPlayerLayer.class; }
@end

static UIColor* tintViolet(void) { return [UIColor colorWithRed:0.88 green:0.77 blue:1.0 alpha:1.0]; }
static UIVisualEffect* cinemaGlass(BOOL interactive) {
    if (AniReduceTransparency())return nil;
    if(@available(iOS 26.0,*)){
        UIGlassEffect* glass=[UIGlassEffect effectWithStyle:interactive?UIGlassEffectStyleClear:UIGlassEffectStyleRegular];
        [glass setInteractive:interactive];
        glass.tintColor=[UIColor colorWithRed:.52 green:.29 blue:.83 alpha:interactive?.22:.18];
        return glass;
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark];
}
static void frost(UIVisualEffectView* view,CGFloat radius) {
    view.layer.cornerRadius=radius;view.layer.cornerCurve=kCACornerCurveContinuous;view.clipsToBounds=YES;
    view.layer.borderWidth=AniNativeGlassAvailable()&&!AniReduceTransparency()?0:.65;view.layer.borderColor=[UIColor colorWithRed:.9 green:.78 blue:1 alpha:.33].CGColor;
    view.backgroundColor=AniReduceTransparency()?[UIColor colorWithWhite:.13 alpha:1]:UIColor.clearColor;view.contentView.backgroundColor=AniNativeGlassAvailable()||AniReduceTransparency()?UIColor.clearColor:[UIColor colorWithRed:.16 green:.08 blue:.27 alpha:.23];
}
static UIImage* cinemaThumb(void) {
    UIGraphicsImageRenderer* r=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(15,15)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext* c){[tintViolet() setFill];[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(1.5,1.5,12,12)] fill];}];
}
static UIColor* panelColor(void) { return [UIColor colorWithRed:0.15 green:0.14 blue:0.18 alpha:0.82]; }
static NSString* formatTime(double seconds) {
    if (!std::isfinite(seconds) || seconds<0) return @"--:--";
    long t=(long)seconds;
    if (t>=3600) return [NSString stringWithFormat:@"%ld:%02ld:%02ld",t/3600,(t/60)%60,t%60];
    return [NSString stringWithFormat:@"%02ld:%02ld",t/60,t%60];
}

@interface AniNativePlayerViewController () <UIGestureRecognizerDelegate>
@property(nonatomic,strong) AniVideoSurface* surface;
@property(nonatomic,strong) UIView* chrome;
@property(nonatomic,strong) CAGradientLayer* shade;
@property(nonatomic,strong) UIStackView* topStack;
@property(nonatomic,strong) UIStackView* bottomStack;
@property(nonatomic,strong) UILabel* titleLabel;
@property(nonatomic,strong) UILabel* brandLabel;
@property(nonatomic,strong) UIView* gestureCoach;
@property(nonatomic,strong) UIView* scrubBubble;
@property(nonatomic,strong) UILabel* scrubValue;
@property(nonatomic,strong) UIStackView* timeRow;
@property(nonatomic,strong) NSLayoutConstraint* skipRaised;
@property(nonatomic,strong) NSLayoutConstraint* skipLow;
@property(nonatomic,strong) NSLayoutConstraint* playWidth;
@property(nonatomic,strong) NSLayoutConstraint* playHeight;
@property(nonatomic,strong) NSString* selectedQuality;
@property(nonatomic) float currentSpeed;
@property(nonatomic) BOOL autoNext;
@property(nonatomic) BOOL ambientEnabled;
@property(nonatomic,strong) UIVisualEffectView* loadingBadge;
@property(nonatomic,strong) UILabel* loadingLabel;

@property(nonatomic,strong) UILabel* episodeLabel;
@property(nonatomic,strong) UILabel* elapsed;
@property(nonatomic,strong) UILabel* durationLabel;
@property(nonatomic,strong) UILabel* feedback;
@property(nonatomic,strong) UIButton* quality;
@property(nonatomic,strong) UIButton* speedButton;
@property(nonatomic,strong) UIButton* autoButton;
@property(nonatomic,strong) UIButton* previous;
@property(nonatomic,strong) UIButton* next;
@property(nonatomic,strong) UIButton* pauseButton;
@property(nonatomic,strong) UIButton* skipOpening;
@property(nonatomic,strong) UIButton* lockButton;
@property(nonatomic,strong) UIButton* unlockButton;
@property(nonatomic,strong) UIButton* pipButton;
@property(nonatomic,strong) UIButton* fitButton;
@property(nonatomic,strong) AVRoutePickerView* routePicker;
@property(nonatomic,strong) UISlider* slider;
@property(nonatomic,strong) UIActivityIndicatorView* spinner;
@property(nonatomic) BOOL locked;
@property(nonatomic) BOOL shown;
@property(nonatomic) BOOL scrubbing;
@property(nonatomic) BOOL playing;
@property(nonatomic) BOOL openingAvailable;
@property(nonatomic) BOOL zoomed;
@property(nonatomic) BOOL fitOrientationKnown;
@property(nonatomic) BOOL fitLandscape;
@property(nonatomic) double totalTime;
@property(nonatomic) NSUInteger hideGeneration;
@property(nonatomic) NSUInteger flashGeneration;
@property(nonatomic,strong) AniCinemaProcessing* processing;
@property(nonatomic,strong) UIVisualEffectView* dock;
@property(nonatomic,strong) UIView* warmth;
@property(nonatomic,strong) UIView* overlay;
@property(nonatomic,strong) UIVisualEffectView* optionsPanel;
@property(nonatomic,strong) UIStackView* panelRows;
@property(nonatomic,strong) UIVisualEffectView* gauge;
@property(nonatomic,strong) UILabel* gaugeIcon;
@property(nonatomic,strong) UILabel* gaugeText;
@property(nonatomic,strong) UIView* gaugeTrack;
@property(nonatomic,strong) CALayer* gaugeFill;
@property(nonatomic,strong) NSLayoutConstraint* gaugeLeft;
@property(nonatomic,strong) NSLayoutConstraint* gaugeRight;
@property(nonatomic,strong) CALayer* introMark;
@property(nonatomic,strong) CADisplayLink* displayLink;
@property(nonatomic,strong) UIButton* fxButton;
@property(nonatomic,strong) UIButton* comfortButton;
@property(nonatomic) CGFloat originalBrightness;
@property(nonatomic) CGFloat panBrightness;
@property(nonatomic) float panGain;
@property(nonatomic) CGFloat panX;
@property(nonatomic) NSInteger panAxis;
@property(nonatomic) double panTime;
@property(nonatomic) double openingStart;
@property(nonatomic) double openingEnd;
@property(nonatomic) double lastDisplaySecond;
@property(nonatomic) BOOL temporaryFast;
@property(nonatomic) float priorRate;
@property(nonatomic,weak) AVPlayerItem* fastItem;
@property(nonatomic) NSUInteger gaugeGeneration;
@property(nonatomic) BOOL nightMode;
@property(nonatomic) BOOL pipActive;
@property(nonatomic) BOOL loadingState;
@property(nonatomic,strong) UIColor* lastAmbient;
-(void)openPanel:(NSString*)kind;
-(void)closePanel;
-(void)updateIntroTrack;
-(void)applyVideoFit:(BOOL)fill;

@end

@implementation AniNativePlayerViewController

-(instancetype)init {
    self=[super init];
    if(self) { self.modalPresentationStyle=UIModalPresentationFullScreen; self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark; }
    return self;
}
-(BOOL)prefersStatusBarHidden { return YES; }
-(BOOL)prefersHomeIndicatorAutoHidden { return !_shown; }
-(UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskAllButUpsideDown; }
-(BOOL)shouldAutorotate { return YES; }

-(UILabel*)label:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor*)color {
    UILabel* l=[UILabel new]; l.font=[UIFont systemFontOfSize:size weight:weight]; l.textColor=color;
    l.numberOfLines=1; l.lineBreakMode=NSLineBreakByTruncatingTail;
    return l;
}
-(UIButton*)control:(NSString*)action symbol:(NSString*)symbol title:(NSString*)title label:(NSString*)label size:(CGFloat)size pill:(BOOL)pill {
    UIButton* b=[UIButton buttonWithType:UIButtonTypeSystem];
    b.accessibilityIdentifier=action; b.accessibilityLabel=label;
    b.tintColor=UIColor.whiteColor;
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    if(symbol) [b setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:size weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    if(title) { [b setTitle:title forState:UIControlStateNormal]; b.titleLabel.font=[UIFont systemFontOfSize:size weight:UIFontWeightSemibold]; }
    b.translatesAutoresizingMaskIntoConstraints=NO;
    if(pill){
        b.layer.cornerRadius=19;b.layer.cornerCurve=kCACornerCurveContinuous;b.contentEdgeInsets=UIEdgeInsetsMake(5,10,5,10);
        UIVisualEffectView* glass=[[UIVisualEffectView alloc] initWithEffect:cinemaGlass(YES)];
        glass.userInteractionEnabled=NO;glass.frame=b.bounds;glass.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[b insertSubview:glass atIndex:0];frost(glass,19);
    }
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
    NSLayoutConstraint* minWidth=[b.widthAnchor constraintGreaterThanOrEqualToConstant:44];minWidth.priority=999;minWidth.active=YES;
    [b addTarget:self action:@selector(controlPressed:) forControlEvents:UIControlEventTouchUpInside];
    return b;
}
-(UIStackView*)stack:(NSArray<UIView*>*)views axis:(UILayoutConstraintAxis)axis spacing:(CGFloat)spacing {
    UIStackView* s=[[UIStackView alloc] initWithArrangedSubviews:views];
    s.axis=axis;s.alignment=UIStackViewAlignmentCenter;s.distribution=UIStackViewDistributionFill;s.spacing=spacing;
    s.translatesAutoresizingMaskIntoConstraints=NO; return s;
}
-(void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor=UIColor.blackColor;
    _processing=[AniCinemaProcessing new];_openingStart=-1;_openingEnd=-1;_lastDisplaySecond=-1;
    _ambientEnabled=![NSUserDefaults.standardUserDefaults boolForKey:@"ani.cinema.ambient.off"];_originalBrightness=UIScreen.mainScreen.brightness;_nightMode=[NSUserDefaults.standardUserDefaults boolForKey:@"ani.cinema.night"];

    _surface=[AniVideoSurface new]; _surface.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:_surface];
    [NSLayoutConstraint activateConstraints:@[
        [_surface.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_surface.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_surface.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_surface.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    self.playerLayer.videoGravity=AVLayerVideoGravityResizeAspect;
    self.playerLayer.player=_player;
    UIView* enhanced=_processing.enhancedView;enhanced.translatesAutoresizingMaskIntoConstraints=NO;enhanced.userInteractionEnabled=NO;[self.view addSubview:enhanced];
    [NSLayoutConstraint activateConstraints:@[[enhanced.leadingAnchor constraintEqualToAnchor:_surface.leadingAnchor],[enhanced.trailingAnchor constraintEqualToAnchor:_surface.trailingAnchor],[enhanced.topAnchor constraintEqualToAnchor:_surface.topAnchor],[enhanced.bottomAnchor constraintEqualToAnchor:_surface.bottomAnchor]]];
    _warmth=[UIView new];_warmth.translatesAutoresizingMaskIntoConstraints=NO;_warmth.userInteractionEnabled=NO;
    _warmth.backgroundColor=[UIColor colorWithRed:.31 green:.13 blue:0 alpha:(_nightMode?.10:0)];
    [self.view addSubview:_warmth];[NSLayoutConstraint activateConstraints:@[
        [_warmth.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_warmth.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_warmth.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_warmth.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    _chrome=[UIView new]; _chrome.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:_chrome];
    [NSLayoutConstraint activateConstraints:@[
        [_chrome.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_chrome.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_chrome.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_chrome.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    _shade=[CAGradientLayer layer];_shade.colors=@[(id)[UIColor colorWithWhite:0 alpha:.73].CGColor,(id)[UIColor colorWithWhite:0 alpha:.02].CGColor,(id)[UIColor colorWithWhite:0 alpha:.02].CGColor,(id)[UIColor colorWithWhite:0 alpha:.82].CGColor];
    _shade.locations=@[@0,@0.28,@0.57,@1]; [_chrome.layer insertSublayer:_shade atIndex:0];

    UIButton* back=[self control:@"close" symbol:@"chevron.left" title:nil label:@"Закрыть плеер" size:23 pill:YES];
    back.layer.cornerRadius=17;
    _brandLabel=[self label:9 weight:UIFontWeightSemibold color:tintViolet()];
    _brandLabel.attributedText=[[NSAttributedString alloc] initWithString:@"ANIDELUX CINEMA" attributes:@{NSKernAttributeName:@1.7}];
    _titleLabel=[self label:19 weight:UIFontWeightBold color:UIColor.whiteColor]; _titleLabel.text=@"Anidelux";
    _episodeLabel=[self label:13 weight:UIFontWeightMedium color:[UIColor colorWithWhite:1 alpha:.72]];
    UIStackView* titles=[self stack:@[_brandLabel,_titleLabel,_episodeLabel] axis:UILayoutConstraintAxisVertical spacing:3]; titles.alignment=UIStackViewAlignmentLeading;
    [titles setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [titles setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_titleLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_episodeLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIView* flexible=[UIView new]; [flexible setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    _quality=[self control:@"quality" symbol:nil title:@"720p" label:@"Качество" size:13 pill:YES];
    _pipButton=[self control:@"pip" symbol:@"pip.enter" title:nil label:@"Картинка в картинке" size:20 pill:NO];
    _routePicker=[AVRoutePickerView new]; _routePicker.tintColor=UIColor.whiteColor; _routePicker.activeTintColor=tintViolet(); _routePicker.prioritizesVideoDevices=YES;
    _routePicker.translatesAutoresizingMaskIntoConstraints=NO; NSLayoutConstraint* routeWidth=[_routePicker.widthAnchor constraintEqualToConstant:44];routeWidth.priority=999;routeWidth.active=YES;[_routePicker.heightAnchor constraintEqualToConstant:44].active=YES;
    _lockButton=[self control:@"lock" symbol:@"lock" title:nil label:@"Заблокировать управление" size:20 pill:YES];
    _quality.layer.cornerRadius=22;_lockButton.layer.cornerRadius=17;
    _topStack=[self stack:@[back,titles,flexible,_quality,_pipButton,_routePicker,_lockButton] axis:UILayoutConstraintAxisHorizontal spacing:9]; [_chrome addSubview:_topStack];

    _previous=[self control:@"previous" symbol:@"chevron.left" title:nil label:@"Предыдущая серия" size:21 pill:NO];
    _pauseButton=[self control:@"play" symbol:@"play.fill" title:nil label:@"Воспроизвести" size:36 pill:NO];
    _pauseButton.backgroundColor=[UIColor colorWithRed:.10 green:.13 blue:.20 alpha:.76];
    _pauseButton.layer.cornerRadius=37; _pauseButton.layer.borderWidth=1.5;_pauseButton.layer.borderColor=[tintViolet() colorWithAlphaComponent:.40].CGColor;
    _playWidth=[_pauseButton.widthAnchor constraintEqualToConstant:76];_playHeight=[_pauseButton.heightAnchor constraintEqualToConstant:76];_playWidth.active=YES;_playHeight.active=YES;
    _pauseButton.layer.shadowColor=tintViolet().CGColor;_pauseButton.layer.shadowOpacity=.20;_pauseButton.layer.shadowRadius=12;_pauseButton.layer.shadowOffset=CGSizeZero;
    _next=[self control:@"next" symbol:@"chevron.right" title:nil label:@"Следующая серия" size:21 pill:NO];
    UIStackView* middle=[self stack:@[_previous,_pauseButton,_next] axis:UILayoutConstraintAxisHorizontal spacing:32];[_chrome addSubview:middle];

    _elapsed=[self label:13 weight:UIFontWeightSemibold color:UIColor.whiteColor];_elapsed.text=@"00:00";_elapsed.font=[UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];
    _durationLabel=[self label:13 weight:UIFontWeightSemibold color:UIColor.whiteColor];_durationLabel.text=@"--:--";_durationLabel.font=_elapsed.font;
    [_elapsed setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[_durationLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _slider=[UISlider new];_slider.minimumValue=0;_slider.maximumValue=1;_slider.minimumTrackTintColor=tintViolet();_slider.maximumTrackTintColor=[UIColor colorWithWhite:1 alpha:.32];_slider.accessibilityLabel=@"Позиция видео";
    [_slider addTarget:self action:@selector(sliderDown:) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sliderReleased:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel];
    [_slider setThumbImage:cinemaThumb() forState:UIControlStateNormal];
    _slider.translatesAutoresizingMaskIntoConstraints=NO;[_slider.heightAnchor constraintEqualToConstant:30].active=YES;
    UIStackView* timeline=[self stack:@[_slider] axis:UILayoutConstraintAxisVertical spacing:0];timeline.alignment=UIStackViewAlignmentFill;[_chrome addSubview:timeline];
    UIView* timeSpacer=[UIView new];[timeSpacer setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    _timeRow=[self stack:@[_elapsed,timeSpacer,_durationLabel] axis:UILayoutConstraintAxisHorizontal spacing:8];[_chrome addSubview:_timeRow];
    _scrubBubble=[UIView new];_scrubBubble.translatesAutoresizingMaskIntoConstraints=NO;_scrubBubble.backgroundColor=[UIColor colorWithRed:.13 green:.15 blue:.21 alpha:.94];_scrubBubble.layer.cornerRadius=17;_scrubBubble.hidden=YES;_scrubBubble.userInteractionEnabled=NO;[_chrome addSubview:_scrubBubble];
    _scrubValue=[self label:15 weight:UIFontWeightSemibold color:tintViolet()];_scrubValue.translatesAutoresizingMaskIntoConstraints=NO;_scrubValue.textAlignment=NSTextAlignmentCenter;[_scrubBubble addSubview:_scrubValue];
    [NSLayoutConstraint activateConstraints:@[[_scrubBubble.widthAnchor constraintEqualToConstant:100],[_scrubBubble.heightAnchor constraintEqualToConstant:38],[_scrubBubble.centerXAnchor constraintEqualToAnchor:timeline.centerXAnchor],[_scrubBubble.bottomAnchor constraintEqualToAnchor:timeline.topAnchor constant:-6],[_scrubValue.centerXAnchor constraintEqualToAnchor:_scrubBubble.centerXAnchor],[_scrubValue.centerYAnchor constraintEqualToAnchor:_scrubBubble.centerYAnchor]]];

    UIButton* episodeBtn=[self control:@"episodes" symbol:@"rectangle.stack" title:nil label:@"Список серий" size:19 pill:NO];
    _speedButton=[self control:@"speed" symbol:nil title:@"1×" label:@"Скорость" size:14 pill:NO];
    UIButton* cc=[self control:@"subtitles" symbol:nil title:@"CC" label:@"Субтитры" size:14 pill:NO];
    _autoButton=[self control:@"auto" symbol:nil title:@"Автопереход" label:@"Автоматическая следующая серия" size:13 pill:YES];
    _fitButton=[self control:@"fit" symbol:@"arrow.up.left.and.arrow.down.right" title:nil label:@"Заполнить экран" size:19 pill:NO];
    _fxButton=[self control:@"fx" symbol:@"sparkles.rectangle.stack" title:nil label:@"Апскейл" size:18 pill:NO];
    [_fxButton setImage:[UIImage systemImageNamed:@"square.on.square" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightMedium]] forState:UIControlStateNormal];
    _comfortButton=[self control:@"comfort" symbol:@"moon" title:nil label:@"Комфорт" size:19 pill:NO];
    UIButton* settings=[self control:@"settings" symbol:@"slider.horizontal.3" title:nil label:@"Настройки" size:20 pill:NO];settings.backgroundColor=[UIColor colorWithRed:.50 green:.27 blue:.76 alpha:.655];settings.layer.cornerRadius=22;
    _dock=[[UIVisualEffectView alloc] initWithEffect:cinemaGlass(YES)];
    _dock.translatesAutoresizingMaskIntoConstraints=NO;frost(_dock,31);
    [_fxButton setTitle:@"FX" forState:UIControlStateNormal];_fxButton.titleLabel.font=[UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
    [_chrome addSubview:_dock];_bottomStack=[self stack:@[episodeBtn,_speedButton,cc,_fxButton,_comfortButton,settings,_fitButton] axis:UILayoutConstraintAxisHorizontal spacing:5];[_dock.contentView addSubview:_bottomStack];
    [NSLayoutConstraint activateConstraints:@[
        [_bottomStack.leadingAnchor constraintEqualToAnchor:_dock.contentView.leadingAnchor constant:8],[_bottomStack.trailingAnchor constraintEqualToAnchor:_dock.contentView.trailingAnchor constant:-8],
        [_bottomStack.topAnchor constraintEqualToAnchor:_dock.contentView.topAnchor constant:5],[_bottomStack.bottomAnchor constraintEqualToAnchor:_dock.contentView.bottomAnchor constant:-5]
    ]];
    _introMark=[CALayer layer];_introMark.backgroundColor=[UIColor colorWithRed:.94 green:.75 blue:.45 alpha:.95].CGColor;_introMark.cornerRadius=2;_introMark.hidden=YES;[_slider.layer addSublayer:_introMark];


    _skipOpening=[self control:@"opening" symbol:@"forward.end.fill" title:@"  Пропустить опенинг" label:@"Пропустить опенинг" size:14 pill:YES];
    [_skipOpening setTitleColor:tintViolet() forState:UIControlStateNormal]; [self.view addSubview:_skipOpening]; _skipOpening.layer.cornerRadius=23;_skipOpening.hidden=YES;[_skipOpening.heightAnchor constraintEqualToConstant:54].active=YES;
    _feedback=[self label:22 weight:UIFontWeightBold color:UIColor.whiteColor];_feedback.textAlignment=NSTextAlignmentCenter;_feedback.adjustsFontSizeToFitWidth=YES;_feedback.minimumScaleFactor=.6;_feedback.translatesAutoresizingMaskIntoConstraints=NO;_feedback.alpha=0; [self.view addSubview:_feedback];
    _feedback.backgroundColor=[UIColor colorWithWhite:0 alpha:.62];_feedback.layer.cornerRadius=12;_feedback.clipsToBounds=YES;[_feedback.heightAnchor constraintEqualToConstant:52].active=YES;[_feedback.widthAnchor constraintGreaterThanOrEqualToConstant:128].active=YES;_feedback.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];

    _spinner=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge]; _spinner.color=tintViolet();_spinner.translatesAutoresizingMaskIntoConstraints=NO;_spinner.hidesWhenStopped=YES;_spinner.userInteractionEnabled=NO;
    _loadingBadge=[[UIVisualEffectView alloc] initWithEffect:cinemaGlass(NO)];_loadingBadge.translatesAutoresizingMaskIntoConstraints=NO;frost(_loadingBadge,23);_loadingBadge.userInteractionEnabled=NO;_loadingBadge.hidden=YES;[self.view addSubview:_loadingBadge];
    _loadingLabel=[self label:13 weight:UIFontWeightMedium color:tintViolet()];_loadingLabel.text=@"Загрузка видео…";
    UIStackView* loader=[self stack:@[_spinner,_loadingLabel] axis:UILayoutConstraintAxisVertical spacing:7];[_loadingBadge.contentView addSubview:loader];
    [NSLayoutConstraint activateConstraints:@[[loader.leadingAnchor constraintEqualToAnchor:_loadingBadge.contentView.leadingAnchor constant:17],[loader.trailingAnchor constraintEqualToAnchor:_loadingBadge.contentView.trailingAnchor constant:-17],[loader.topAnchor constraintEqualToAnchor:_loadingBadge.contentView.topAnchor constant:12],[loader.bottomAnchor constraintEqualToAnchor:_loadingBadge.contentView.bottomAnchor constant:-12]]];
    _unlockButton=[self control:@"lock" symbol:@"lock.fill" title:nil label:@"Разблокировать управление" size:23 pill:YES];_unlockButton.hidden=YES;[self.view addSubview:_unlockButton];
    UILayoutGuide* g=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_topStack.topAnchor constraintEqualToAnchor:g.topAnchor constant:5],[_topStack.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:10],[_topStack.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-10],
        [middle.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],[middle.centerYAnchor constraintEqualToAnchor:g.centerYAnchor],
        [_dock.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-8],[_dock.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],
        [_dock.leadingAnchor constraintGreaterThanOrEqualToAnchor:g.leadingAnchor constant:8],[_dock.trailingAnchor constraintLessThanOrEqualToAnchor:g.trailingAnchor constant:-8],
        [_timeRow.bottomAnchor constraintEqualToAnchor:_dock.topAnchor constant:-9],[_timeRow.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:18],[_timeRow.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-18],
        [timeline.bottomAnchor constraintEqualToAnchor:_timeRow.topAnchor constant:1],[timeline.leadingAnchor constraintEqualToAnchor:_timeRow.leadingAnchor],[timeline.trailingAnchor constraintEqualToAnchor:_timeRow.trailingAnchor],
        [_skipOpening.trailingAnchor constraintEqualToAnchor:timeline.trailingAnchor],
        [_feedback.widthAnchor constraintLessThanOrEqualToAnchor:g.widthAnchor multiplier:.88],[_feedback.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],[_feedback.centerYAnchor constraintEqualToAnchor:g.centerYAnchor constant:65],
        [_loadingBadge.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],[_loadingBadge.centerYAnchor constraintEqualToAnchor:g.centerYAnchor],
        [_unlockButton.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-14],[_unlockButton.topAnchor constraintEqualToAnchor:g.topAnchor constant:10]
    ]];
    if(![NSUserDefaults.standardUserDefaults boolForKey:@"ani.cinema.coach.seen"]){
        UILabel* left=[self label:11 weight:UIFontWeightMedium color:[UIColor colorWithWhite:1 alpha:.70]];left.text=@"☀  Свайп слева";
        UILabel* right=[self label:11 weight:UIFontWeightMedium color:[UIColor colorWithWhite:1 alpha:.70]];right.text=@"♪  Свайп справа";
        UIView* gap=[UIView new];[gap setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
        UIStackView* coach=[self stack:@[left,gap,right] axis:UILayoutConstraintAxisHorizontal spacing:6];coach.userInteractionEnabled=NO;_gestureCoach=coach;[_chrome addSubview:coach];
        [NSLayoutConstraint activateConstraints:@[[coach.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:20],[coach.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-20],[coach.topAnchor constraintEqualToAnchor:middle.bottomAnchor constant:23]]];
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"ani.cinema.coach.seen"];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,6*NSEC_PER_SEC),dispatch_get_main_queue(),^{coach.hidden=YES;});
    }
    _skipRaised=[_skipOpening.bottomAnchor constraintEqualToAnchor:timeline.topAnchor constant:-9];_skipLow=[_skipOpening.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-24];_skipRaised.active=YES;
    UITapGestureRecognizer* one=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(singleTap:)];
    UITapGestureRecognizer* two=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTap:)];two.numberOfTapsRequired=2;
    one.delegate=self;two.delegate=self;[one requireGestureRecognizerToFail:two];
    UIPanGestureRecognizer* pan=[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panCinema:)];pan.maximumNumberOfTouches=1;pan.delegate=self;
    UILongPressGestureRecognizer* hold=[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(holdCinema:)];hold.minimumPressDuration=.5;hold.allowableMovement=12;hold.delegate=self;
    [one requireGestureRecognizerToFail:pan];[two requireGestureRecognizerToFail:pan];
    [self.view addGestureRecognizer:one];[self.view addGestureRecognizer:two];[self.view addGestureRecognizer:pan];[self.view addGestureRecognizer:hold];
    [self buildGauge];[self showControls];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];_shade.frame=_chrome.bounds;
    BOOL landscape=self.view.bounds.size.width>self.view.bounds.size.height;
    if(!_fitOrientationKnown || _fitLandscape!=landscape) {
        _fitOrientationKnown=YES;_fitLandscape=landscape;
        NSString* key=landscape?@"ani.cinema.fill.landscape":@"ani.cinema.fill.portrait";
        NSNumber* stored=[NSUserDefaults.standardUserDefaults objectForKey:key];
        [self applyVideoFit:stored?stored.boolValue:landscape];
    }
    BOOL compact=self.view.bounds.size.width<600;
    _routePicker.hidden=YES;_pipButton.hidden=YES;
    BOOL shortHeight=self.view.bounds.size.height<500;
    _playWidth.constant=shortHeight?58:76;_playHeight.constant=_playWidth.constant;_pauseButton.layer.cornerRadius=_playWidth.constant/2;
    if(_brandLabel.font.pointSize!=(compact?9:10))_brandLabel.font=[UIFont systemFontOfSize:compact?9:10 weight:UIFontWeightSemibold];
    _topStack.spacing=compact?4:9;_bottomStack.spacing=compact?0:6;[self updateIntroTrack];
}
-(AVPlayerLayer*)playerLayer { [self loadViewIfNeeded]; return (AVPlayerLayer*)_surface.layer; }
-(void)setPlayer:(AVPlayer*)player { BOOL closing=_player!=nil&&player==nil;_player=player; if(self.isViewLoaded) {if(closing)UIScreen.mainScreen.brightness=_originalBrightness;((AVPlayerLayer*)_surface.layer).player=player;[_processing preparePlayer:player];} }

-(void)configureTitle:(NSString*)title episode:(NSString*)episode quality:(NSString*)quality speed:(float)speed previous:(BOOL)previous next:(BOOL)next autoNext:(BOOL)autoNext {
    [self loadViewIfNeeded];
    _titleLabel.text=title.length?title:@"Anidelux";_episodeLabel.text=episode;_selectedQuality=quality.length?quality:@"Авто";_currentSpeed=speed;_autoNext=autoNext;
    [_quality setTitle:quality.length?quality:@"Авто" forState:UIControlStateNormal];
    [_speedButton setTitle:[NSString stringWithFormat:@"%g×",speed] forState:UIControlStateNormal];
    _previous.enabled=previous; _next.enabled=next;_previous.alpha=previous?1:.32;_next.alpha=next?1:.32;
    [_autoButton setTitle:@"Авто" forState:UIControlStateNormal]; [_autoButton setTitleColor:autoNext?tintViolet():UIColor.whiteColor forState:UIControlStateNormal];
    _autoButton.accessibilityValue=autoNext?@"Включено":@"Выключено";
}
-(void)updateTime:(double)time duration:(double)duration playing:(BOOL)playing loading:(BOOL)loading openingAvailable:(BOOL)openingAvailable {
    [self loadViewIfNeeded];
    BOOL changed=_playing!=playing;_playing=playing;_totalTime=duration;_loadingState=loading;
    _elapsed.text=formatTime(_scrubbing?(_slider.value*duration):time);_durationLabel.text=std::isfinite(duration)&&duration>0?[NSString stringWithFormat:@"−%@",formatTime(MAX(0,duration-(_scrubbing?_slider.value*duration:time)))]:@"--:--";
    _slider.enabled=std::isfinite(duration)&&duration>0&&!loading;
    if(!_scrubbing && _slider.enabled && std::isfinite(time)) _slider.value=fmax(0,fmin(1,time/duration));
    [_processing preparePlayer:_player];
    _openingAvailable=openingAvailable;
    _skipOpening.hidden=!openingAvailable||_locked||_overlay!=nil;
    if(openingAvailable&&_openingEnd>time)[_skipOpening setTitle:[NSString stringWithFormat:@"  Пропустить опенинг · %@",formatTime(_openingEnd-time)] forState:UIControlStateNormal];
    else [_skipOpening setTitle:@"Пропустить опенинг ›" forState:UIControlStateNormal];
    _fxButton.tintColor=_processing.displayingEnhancedFrame?tintViolet():UIColor.whiteColor;[_fxButton setTitle:_processing.displayingEnhancedFrame?@"FX+":@"FX" forState:UIControlStateNormal];
    [self updateIntroTrack];
    if(changed||!_pauseButton.currentImage) [_pauseButton setImage:[UIImage systemImageNamed:playing?@"pause.fill":@"play.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:36 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    _pauseButton.accessibilityLabel=playing?@"Пауза":@"Воспроизвести";
    _pauseButton.enabled=!loading;
    _pauseButton.alpha=loading?0:1;_loadingBadge.hidden=!loading;
    if(loading) [_spinner startAnimating]; else [_spinner stopAnimating];
    if(changed) { if(playing) [self armHide]; else [self showControls]; }
}
-(void)controlPressed:(UIButton*)button {
    NSString* action=button.accessibilityIdentifier;
    if([action isEqualToString:@"panel-close"]){[self closePanel];return;}
    if([action isEqualToString:@"lock"]) { _locked=!_locked; _unlockButton.hidden=!_locked; _skipOpening.hidden=_locked||!_openingAvailable; if(_locked) { _hideGeneration++; _chrome.hidden=YES; } else [self showControls]; return; }
    [self showControls];
    if([@[@"settings",@"fx",@"comfort",@"quality",@"speed",@"episodes"] containsObject:action]){[self openPanel:[action isEqualToString:@"quality"]?@"settings":[action isEqualToString:@"fx"]?@"settings":action];return;}
    if([@[@"opening",@"previous",@"next"] containsObject:action])[_processing invalidateRenderedFrame];if(_actionHandler) _actionHandler(action);
}
-(BOOL)gestureRecognizer:(UIGestureRecognizer*)gesture shouldReceiveTouch:(UITouch*)touch {
    UIView* v=touch.view; while(v && v!=self.view){ if([v isKindOfClass:UIControl.class]||[v isKindOfClass:AVRoutePickerView.class]) return NO; v=v.superview;}
    return !_locked&&!_overlay;
}
-(void)singleTap:(UITapGestureRecognizer*)g {
    if(_locked||_overlay) return; if(_shown) { _hideGeneration++; _shown=NO;_skipRaised.active=NO;_skipLow.active=YES;[UIView animateWithDuration:AniMotionDuration(.20) animations:^{self->_chrome.alpha=0;} completion:^(BOOL done){if(!self->_shown)self->_chrome.hidden=YES;}]; [self setNeedsUpdateOfHomeIndicatorAutoHidden]; } else [self showControls];
}
-(void)doubleTap:(UITapGestureRecognizer*)g {
    if(_locked||_overlay||!_doubleTapHandler) return;
    CGFloat x=[g locationInView:self.view].x; CGFloat w=self.view.bounds.size.width;
    if(x < w*.43){[_processing invalidateRenderedFrame];_doubleTapHandler(-1);} else if(x>w*.57){[_processing invalidateRenderedFrame];_doubleTapHandler(1);}
}
-(void)sliderDown:(UISlider*)s { _scrubbing=YES;_hideGeneration++;_scrubBubble.hidden=NO;_scrubValue.text=formatTime(s.value*_totalTime); }
-(void)sliderChanged:(UISlider*)s { _elapsed.text=formatTime(s.value*_totalTime);_scrubValue.text=_elapsed.text;_scrubBubble.hidden=NO; }
-(void)sliderReleased:(UISlider*)s { _scrubbing=NO;_scrubBubble.hidden=YES;if(_seekHandler&&s.enabled){[_processing invalidateRenderedFrame];_seekHandler(s.value);}[self showControls]; }
-(void)showControls {
    if(_locked) return;_shown=YES;_skipLow.active=NO;_skipRaised.active=YES;_chrome.hidden=NO;[UIView animateWithDuration:AniMotionDuration(.18) animations:^{self->_chrome.alpha=1;}];
    [self setNeedsUpdateOfHomeIndicatorAutoHidden]; [self armHide];
}
-(void)armHide {
    NSUInteger generation=++_hideGeneration;if(!_playing||_scrubbing||_locked||_overlay) return;
    __weak auto weak=self; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,4*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        AniNativePlayerViewController* v=weak;if(!v||generation!=v->_hideGeneration||v->_scrubbing||v->_locked||v->_overlay||!v->_playing||v.presentedViewController) return;
        v->_shown=NO;v->_skipRaised.active=NO;v->_skipLow.active=YES;[UIView animateWithDuration:AniMotionDuration(.25) animations:^{v->_chrome.alpha=0;} completion:^(BOOL done){if(!v->_shown)v->_chrome.hidden=YES;}]; [v setNeedsUpdateOfHomeIndicatorAutoHidden];
    });
}
-(void)flashSeek:(NSInteger)seconds {
    [self flashMessage:[NSString stringWithFormat:@"%+ld сек.",(long)seconds]];
}
-(void)flashMessage:(NSString*)message {
    _feedback.text=message;_feedback.alpha=1;
    NSUInteger generation=++_flashGeneration;__weak auto weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,700*NSEC_PER_MSEC),dispatch_get_main_queue(),^{AniNativePlayerViewController* v=weak;if(v&&generation==v->_flashGeneration)[UIView animateWithDuration:AniMotionDuration(.25) animations:^{v->_feedback.alpha=0;}];});
}
-(void)configureOpeningStart:(double)start end:(double)end { _openingStart=start;_openingEnd=end;[self updateIntroTrack]; }
-(void)updateIntroTrack {
    if(!_introMark||!_slider)return;
    if(!std::isfinite(_totalTime)||_totalTime<=0||!std::isfinite(_openingStart)||!std::isfinite(_openingEnd)||_openingStart<0||_openingEnd<=_openingStart){_introMark.hidden=YES;return;}
    CGRect r=[_slider trackRectForBounds:_slider.bounds];CGFloat x=r.origin.x+r.size.width*fmax(0,fmin(1,_openingStart/_totalTime));
    CGFloat width=r.size.width*fmax(0,fmin(1,(_openingEnd-_openingStart)/_totalTime));
    [CATransaction begin];[CATransaction setDisableActions:YES];_introMark.frame=CGRectMake(x,CGRectGetMidY(r)+4,MAX(1,width),3);_introMark.hidden=NO;[CATransaction commit];
}
-(void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];[_processing setRenderingSuspended:_pipActive];
    if(!_displayLink){_displayLink=[CADisplayLink displayLinkWithTarget:self selector:@selector(displayFrame:)];
        if(@available(iOS 15.0,*))_displayLink.preferredFrameRateRange=CAFrameRateRangeMake(60,UIScreen.mainScreen.maximumFramesPerSecond,UIScreen.mainScreen.maximumFramesPerSecond);
        else _displayLink.preferredFramesPerSecond=UIScreen.mainScreen.maximumFramesPerSecond;
        [_displayLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];}
}
-(void)setPiPActive:(BOOL)active { _pipActive=active;[_processing setRenderingSuspended:active||!self.view.window]; }
-(void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];[_processing setRenderingSuspended:YES];[_displayLink invalidate];_displayLink=nil;
    if(self.isBeingDismissed||!self.presentingViewController)UIScreen.mainScreen.brightness=_originalBrightness;
}
-(void)displayFrame:(CADisplayLink*)link {
    [_processing renderFrameAtHostTime:link.targetTimestamp>0?link.targetTimestamp:link.timestamp];
    BOOL enhanced=_processing.displayingEnhancedFrame;
    NSString* fxTitle=enhanced?(_processing.neuralFrameApplied?@"AI+":@"FX+"):@"FX";
    if(![_fxButton.currentTitle isEqualToString:fxTitle]){
        [_fxButton setTitle:fxTitle forState:UIControlStateNormal];
        _fxButton.tintColor=enhanced?tintViolet():UIColor.whiteColor;
    }
    UIColor* ambient=_ambientEnabled?_processing.ambientColor:nil;
    CGFloat r=0,g=0,b=0,a=1;
    [ambient getRed:&r green:&g blue:&b alpha:&a];
    UIColor* background=[UIColor colorWithRed:r*.28 green:g*.28 blue:b*.34 alpha:1];
    if(![_lastAmbient isEqual:background]){_lastAmbient=background;
        [CATransaction begin];[CATransaction setAnimationDuration:.5];self.playerLayer.backgroundColor=background.CGColor;[CATransaction commit];
    }
    if(!_playing||_scrubbing||_locked||!_shown||!_player.currentItem||!std::isfinite(_totalTime)||_totalTime<=0)return;
    double time=CMTimeGetSeconds(_player.currentTime);if(!std::isfinite(time))return;
    _slider.value=fmax(0,fmin(1,time/_totalTime));
    if(floor(time)!=_lastDisplaySecond){_lastDisplaySecond=floor(time);_elapsed.text=formatTime(time);_durationLabel.text=[@"−" stringByAppendingString:formatTime(MAX(0,_totalTime-time))];}
}
-(void)buildGauge {
    _gauge=[[UIVisualEffectView alloc] initWithEffect:cinemaGlass(NO)];
    _gauge.translatesAutoresizingMaskIntoConstraints=NO;frost(_gauge,24);_gauge.alpha=0;_gauge.userInteractionEnabled=NO;[self.view addSubview:_gauge];
    _gaugeIcon=[self label:19 weight:UIFontWeightSemibold color:UIColor.whiteColor];_gaugeIcon.textAlignment=NSTextAlignmentCenter;
    _gaugeText=[self label:12 weight:UIFontWeightSemibold color:UIColor.whiteColor];_gaugeText.textAlignment=NSTextAlignmentCenter;
    _gaugeTrack=[UIView new];_gaugeTrack.backgroundColor=[UIColor colorWithWhite:1 alpha:.22];_gaugeTrack.layer.cornerRadius=3;_gaugeTrack.clipsToBounds=YES;
    _gaugeFill=[CALayer layer];_gaugeFill.backgroundColor=tintViolet().CGColor;[_gaugeTrack.layer addSublayer:_gaugeFill];
    UIStackView* stack=[self stack:@[_gaugeIcon,_gaugeTrack,_gaugeText] axis:UILayoutConstraintAxisVertical spacing:10];
    [_gauge.contentView addSubview:stack];_gaugeTrack.translatesAutoresizingMaskIntoConstraints=NO;
    UILayoutGuide* g=self.view.safeAreaLayoutGuide;_gaugeLeft=[_gauge.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:12];_gaugeRight=[_gauge.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-12];_gaugeLeft.active=YES;
    [NSLayoutConstraint activateConstraints:@[
        [_gauge.widthAnchor constraintEqualToConstant:53],[_gauge.centerYAnchor constraintEqualToAnchor:g.centerYAnchor],
        [stack.topAnchor constraintEqualToAnchor:_gauge.contentView.topAnchor constant:13],[stack.bottomAnchor constraintEqualToAnchor:_gauge.contentView.bottomAnchor constant:-13],
        [stack.centerXAnchor constraintEqualToAnchor:_gauge.contentView.centerXAnchor],[_gaugeTrack.widthAnchor constraintEqualToConstant:6],[_gaugeTrack.heightAnchor constraintEqualToConstant:100]
    ]];
}
-(void)showGauge:(BOOL)left fraction:(CGFloat)fraction text:(NSString*)text boost:(BOOL)boost {
    _gaugeRight.active=NO;_gaugeLeft.active=NO;if(left)_gaugeLeft.active=YES;else _gaugeRight.active=YES;
    _gaugeIcon.text=left?@"☀":@"♫";_gaugeText.text=text;_gaugeText.textColor=boost?[UIColor colorWithRed:.98 green:.8 blue:.56 alpha:1]:UIColor.whiteColor;
    [_gauge layoutIfNeeded];CGFloat h=100*fmax(0,fmin(1,fraction));[CATransaction begin];[CATransaction setDisableActions:YES];_gaugeFill.frame=CGRectMake(0,100-h,6,h);_gaugeFill.backgroundColor=_gaugeText.textColor.CGColor;[CATransaction commit];
    _gauge.alpha=1;NSUInteger generation=++_gaugeGeneration;__weak auto weak=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,800*NSEC_PER_MSEC),dispatch_get_main_queue(),^{AniNativePlayerViewController* v=weak;if(v&&generation==v->_gaugeGeneration)[UIView animateWithDuration:AniMotionDuration(.2) animations:^{v->_gauge.alpha=0;}];});
}
-(void)panCinema:(UIPanGestureRecognizer*)g {
    if(_locked||_overlay)return;_gestureCoach.hidden=YES;CGPoint travel=[g translationInView:self.view];
    if(g.state==UIGestureRecognizerStateBegan){
        _panAxis=0;_panBrightness=UIScreen.mainScreen.brightness;_panGain=_processing.gain;
        _panX=[g locationInView:self.view].x;_panTime=CMTimeGetSeconds(_player.currentTime);if(!std::isfinite(_panTime))_panTime=0;
        _hideGeneration++;
    }
    if(g.state==UIGestureRecognizerStateChanged){
        if(!_panAxis){if(fabs(travel.y)<8&&fabs(travel.x)<8)return;_panAxis=fabs(travel.y)>=fabs(travel.x)?1:2;}
        if(_panAxis==1){
            BOOL left=_panX<self.view.bounds.size.width*.5;CGFloat amount=-travel.y/MAX(200,self.view.bounds.size.height*.65);
            if(left){CGFloat val=fmax(0,fmin(1,_panBrightness+amount));UIScreen.mainScreen.brightness=val;[self showGauge:YES fraction:val text:[NSString stringWithFormat:@"%.0f%%",val*100] boost:NO];}
            else {float desired=fmaxf(0,fminf(2,_panGain+amount*1.6));float actual=[_processing setRequestedGain:desired];[self showGauge:NO fraction:actual/(self->_processing.canBoost?2.f:1.f) text:[NSString stringWithFormat:@"%.0f%%",actual*100] boost:actual>1];if(desired>1&&actual<=1&&_panGain<1)[self flashMessage:@"Усиление недоступно для потока"];}
        } else if(_panAxis==2&&std::isfinite(_totalTime)&&_totalTime>0){
            _scrubbing=YES;double t=fmax(0,fmin(_totalTime,_panTime+travel.x*.5));_slider.value=t/_totalTime;_elapsed.text=formatTime(t);_scrubValue.text=_elapsed.text;_scrubBubble.hidden=NO;[self showControls];
        }
    }
    if(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){
        if(_panAxis==2&&_scrubbing){_scrubbing=NO;_scrubBubble.hidden=YES;if(g.state==UIGestureRecognizerStateEnded&&_seekHandler){[_processing invalidateRenderedFrame];_seekHandler(_slider.value);}[self showControls];}
        else [self armHide];_panAxis=0;
    }
}
-(void)holdCinema:(UILongPressGestureRecognizer*)g {
    if(_locked||_overlay)return;
    if(g.state==UIGestureRecognizerStateBegan&&_player.rate>0){_priorRate=_player.rate;_fastItem=_player.currentItem;_temporaryFast=YES;_player.rate=2;[self flashMessage:@"2× · Ускорение"];}
    if(g.state==UIGestureRecognizerStateEnded||g.state==UIGestureRecognizerStateCancelled||g.state==UIGestureRecognizerStateFailed){if(_temporaryFast&&_fastItem==_player.currentItem&&_player.rate>0)_player.rate=_priorRate;_temporaryFast=NO;}
}
-(UIButton*)optionRow:(NSString*)key title:(NSString*)title {
    UIButton* row=[UIButton buttonWithType:UIButtonTypeSystem];row.accessibilityIdentifier=key;row.accessibilityLabel=title;[row setTitle:title forState:UIControlStateNormal];[row setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    row.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;row.contentEdgeInsets=UIEdgeInsetsMake(9,14,9,14);row.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];row.titleLabel.numberOfLines=2;row.backgroundColor=[UIColor colorWithWhite:1 alpha:.09];row.layer.cornerRadius=16;row.translatesAutoresizingMaskIntoConstraints=NO;
    [row.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[row addTarget:self action:@selector(optionPressed:) forControlEvents:UIControlEventTouchUpInside];return row;
}
-(void)addSection:(NSString*)name {
    UILabel* label=[self label:12 weight:UIFontWeightSemibold color:[UIColor colorWithWhite:1 alpha:.74]];
    label.text=name;[_panelRows addArrangedSubview:label];[_panelRows setCustomSpacing:6 afterView:label];
}
-(void)addNote:(NSString*)note {
    UILabel* label=[self label:12 weight:UIFontWeightRegular color:[UIColor colorWithWhite:1 alpha:.72]];
    label.numberOfLines=0;label.text=note;[_panelRows addArrangedSubview:label];
}
-(void)addChoiceGrid:(NSArray<NSString*>*)titles keys:(NSArray<NSString*>*)keys selected:(NSInteger)selected columns:(NSUInteger)columns {
    if(!titles.count||titles.count!=keys.count)return;
    for(NSUInteger i=0;i<titles.count;i+=columns){
        UIStackView* row=[self stack:@[] axis:UILayoutConstraintAxisHorizontal spacing:6];row.distribution=UIStackViewDistributionFillEqually;
        for(NSUInteger j=i;j<MIN(titles.count,i+columns);j++){
            UIButton* button=[self optionRow:keys[j] title:titles[j]];button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentCenter;
            button.contentEdgeInsets=UIEdgeInsetsMake(5,5,5,5);button.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];button.titleLabel.adjustsFontSizeToFitWidth=YES;button.titleLabel.minimumScaleFactor=.75;
            if((NSInteger)j==selected){button.backgroundColor=[UIColor colorWithRed:.50 green:.27 blue:.76 alpha:.65];button.layer.borderWidth=.7;button.layer.borderColor=[tintViolet() colorWithAlphaComponent:.32].CGColor;}
            [row addArrangedSubview:button];
        }
        [_panelRows addArrangedSubview:row];
    }
}
-(void)closePanel {
    if(!_overlay)return;[_overlay removeFromSuperview];_overlay=nil;_optionsPanel=nil;_panelRows=nil;
    _skipOpening.hidden=!_openingAvailable||_locked;[self showControls];
}
-(void)openPanel:(NSString*)kind {
    [self closePanel];
    _overlay=[UIView new];_overlay.translatesAutoresizingMaskIntoConstraints=NO;_overlay.backgroundColor=[UIColor colorWithWhite:0 alpha:.20];[self.view addSubview:_overlay];
    [NSLayoutConstraint activateConstraints:@[
        [_overlay.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_overlay.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_overlay.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_overlay.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]]];
    UIButton* backdrop=[UIButton buttonWithType:UIButtonTypeSystem];backdrop.translatesAutoresizingMaskIntoConstraints=NO;[backdrop addTarget:self action:@selector(closePanel) forControlEvents:UIControlEventTouchUpInside];backdrop.accessibilityLabel=@"Закрыть панель";[_overlay addSubview:backdrop];
    [NSLayoutConstraint activateConstraints:@[ [backdrop.leadingAnchor constraintEqualToAnchor:_overlay.leadingAnchor],[backdrop.trailingAnchor constraintEqualToAnchor:_overlay.trailingAnchor],[backdrop.topAnchor constraintEqualToAnchor:_overlay.topAnchor],[backdrop.bottomAnchor constraintEqualToAnchor:_overlay.bottomAnchor] ]];
    _optionsPanel=[[UIVisualEffectView alloc] initWithEffect:cinemaGlass(NO)];_optionsPanel.translatesAutoresizingMaskIntoConstraints=NO;frost(_optionsPanel,29);[_overlay addSubview:_optionsPanel];
    UIScrollView* scroll=[UIScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.showsVerticalScrollIndicator=NO;[_optionsPanel.contentView addSubview:scroll];
    _panelRows=[self stack:@[] axis:UILayoutConstraintAxisVertical spacing:8];_panelRows.alignment=UIStackViewAlignmentFill;[scroll addSubview:_panelRows];
    UILayoutGuide* safe=self.view.safeAreaLayoutGuide;BOOL compact=self.view.bounds.size.width<600;
    NSLayoutConstraint* desiredWidth=[_optionsPanel.widthAnchor constraintEqualToConstant:370];desiredWidth.priority=750;
    NSLayoutConstraint* naturalHeight=[scroll.heightAnchor constraintEqualToAnchor:_panelRows.heightAnchor];naturalHeight.priority=750;
    [NSLayoutConstraint activateConstraints:@[
        [_optionsPanel.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],[_optionsPanel.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:12],desiredWidth,
        [_optionsPanel.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-10],[_optionsPanel.topAnchor constraintGreaterThanOrEqualToAnchor:safe.topAnchor constant:12],
        [scroll.leadingAnchor constraintEqualToAnchor:_optionsPanel.contentView.leadingAnchor constant:14],[scroll.trailingAnchor constraintEqualToAnchor:_optionsPanel.contentView.trailingAnchor constant:-14],
        [scroll.topAnchor constraintEqualToAnchor:_optionsPanel.contentView.topAnchor constant:14],[scroll.bottomAnchor constraintEqualToAnchor:_optionsPanel.contentView.bottomAnchor constant:-14],
        [_panelRows.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[_panelRows.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [_panelRows.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],[_panelRows.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [_panelRows.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],naturalHeight
    ]];
    UILabel* eyebrow=[self label:10 weight:UIFontWeightSemibold color:tintViolet()];
    eyebrow.attributedText=[[NSAttributedString alloc] initWithString:@"CINEMA CONTROL" attributes:@{NSKernAttributeName:@1.5}];
    UILabel* header=[self label:22 weight:UIFontWeightBold color:UIColor.whiteColor];header.numberOfLines=1;
    header.text=[kind isEqualToString:@"episodes"]?@"Серии":[kind isEqualToString:@"speed"]?@"Скорость":@"Настройки";
    UIStackView* heading=[self stack:@[eyebrow,header] axis:UILayoutConstraintAxisVertical spacing:3];heading.alignment=UIStackViewAlignmentLeading;
    UIView* headSpace=[UIView new];[headSpace setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    UIButton* close=[self control:@"panel-close" symbol:@"xmark" title:nil label:@"Закрыть настройки" size:16 pill:YES];[close.widthAnchor constraintEqualToConstant:44].active=YES;
    UIStackView* head=[self stack:@[heading,headSpace,close] axis:UILayoutConstraintAxisHorizontal spacing:6];[_panelRows addArrangedSubview:head];
    if([kind isEqualToString:@"episodes"]){
        if(!_episodeChoices.count)[self addNote:@"Список серий пока загружается."];
        for(NSDictionary* item in _episodeChoices){
            NSString* title=item[@"title"]?:@"Серия";NSString* detail=item[@"detail"]?:@"";
            UIButton* row=[self optionRow:[@"episode:" stringByAppendingString:item[@"id"]?:@""] title:[NSString stringWithFormat:@"%@%@%@",title,detail.length?@"  ·  ":@"",detail]];
            if([item[@"selected"] boolValue])row.backgroundColor=[UIColor colorWithRed:.50 green:.27 blue:.76 alpha:.65];
            [_panelRows addArrangedSubview:row];
        }
    }else if([kind isEqualToString:@"speed"]){
        [self addSection:@"Скорость воспроизведения"];
        NSArray* rates=@[@"0.5",@"0.75",@"1",@"1.25",@"1.5",@"1.75",@"2"];
        NSMutableArray* titles=[NSMutableArray array],* keys=[NSMutableArray array];NSInteger selected=-1;
        for(NSString* r in rates){if(fabsf(r.floatValue-_currentSpeed)<.001f)selected=titles.count;[titles addObject:[r stringByAppendingString:@"×"]];[keys addObject:[@"speed:" stringByAppendingString:r]];}
        [self addChoiceGrid:titles keys:keys selected:selected columns:4];[self addNote:@"Удерживай кадр во время просмотра, чтобы временно ускорить до 2×."];
    }else{
        NSArray* tabs=@[@"Видео",@"Декодер",@"Комфорт",@"Жесты"];
        NSArray* tabKeys=@[@"tab-settings",@"tab-decoder",@"tab-comfort",@"tab-gestures"];
        NSInteger selected=[kind isEqualToString:@"decoder"]?1:[kind isEqualToString:@"comfort"]?2:[kind isEqualToString:@"gestures"]?3:0;
        [self addChoiceGrid:tabs keys:tabKeys selected:selected columns:4];
        if(selected==0){
            [self addSection:@"Качество источника"];
            if(_qualityChoices.count){
                NSMutableArray* keys=[NSMutableArray array];NSMutableArray* titles=[NSMutableArray array];NSInteger index=-1;
                for(NSString* q in _qualityChoices){NSString* display=q;if(q.integerValue>0&&[q rangeOfString:@"p" options:NSCaseInsensitiveSearch].location==NSNotFound)display=[q stringByAppendingString:@"p"];if([display isEqualToString:_selectedQuality]||[q isEqualToString:_selectedQuality])index=(NSInteger)titles.count;[titles addObject:display];[keys addObject:[@"quality:" stringByAppendingString:q]];}
                [self addChoiceGrid:titles keys:keys selected:index columns:3];
            }
            else [self addNote:@"Список доступных качеств пока загружается."];
            if(_loadingState)[_panelRows addArrangedSubview:[self optionRow:@"retry" title:@"Повторить загрузку"]];
            [self addSection:@"Улучшение изображения"];
            NSArray* names=@[@"Выкл.",@"Мягкий",@"Anime",@"Высокое",@"Cinematic",@"Cinematic AI",@"PiperSR ×2",@"Anime4K CNN",@"Neural Cinema"];
            [self addChoiceGrid:names keys:@[@"enhance-0",@"enhance-1",@"enhance-2",@"enhance-3",@"enhance-4",@"enhance-5",@"enhance-6",@"enhance-7",@"enhance-8"] selected:_processing.selectedEnhancementMode columns:3];
            [self addNote:_processing.canRelight?@"AI: глубина рассчитывается в фоне, видео не ждёт нейросеть. AI+ означает применённый прогноз; FX+ — безопасная обработка без актуальной карты глубины.":@"Cinematic AI требует iOS 17+, модель и доступные декодированные кадры."];
            [self addNote:_processing.canPiperSR?@"PiperSR ×2 · Core ML (предпочтение ANE), 360–720p. Ben Racicot / ModelPiper, CC BY 4.0.":@"PiperSR: модель доступна только при поддержке устройства и декодированном кадре."];
            [self addNote:_processing.canAnime4K?@"Anime4K CNN · настоящая пространственная реконструкция и подавление артефактов аниме, до 1080p.":@"Anime4K CNN: требуется Metal и декодированный кадр."];
            if(_processing.selectedEnhancementMode>=6){
                [self addNote:_processing.enhancementStatus];
                NSProcessInfoThermalState thermal=NSProcessInfo.processInfo.thermalState;
                NSString* thermalLabel=thermal==NSProcessInfoThermalStateNominal?@"Nominal":thermal==NSProcessInfoThermalStateFair?@"Fair":thermal==NSProcessInfoThermalStateSerious?@"Serious":@"Critical";
                [self addNote:[NSString stringWithFormat:@"Состояние iOS: %@ (не °C). При Serious CNN приостановлена; автоматическое возобновление после 10 с охлаждения.",thermalLabel]];
            }
            [self addNote:@"Neural Cinema · Anime4K + карта глубины для объёмного света. Это реконструкция и освещение, не генеративный фотореализм."];
            if(_processing.enhancementMode>=6&&_processing.spatialSRMilliseconds>0)[self addNote:[NSString stringWithFormat:@"Последний обработанный кадр: %.1f мс (весь путь).",_processing.spatialSRMilliseconds]];
            [self addNote:_processing.canEnhance?@"Обработка декодированных кадров · фактический апскейл.":@"После появления кадров плеер проверит доступность обработки. Если кадры недоступны, останется исходное видео."];
            [_panelRows addArrangedSubview:[self optionRow:@"fit-toggle" title:_zoomed?@"Заполнить экран   ✓":@"Заполнить экран"]];
            [_panelRows addArrangedSubview:[self optionRow:@"subtitles" title:@"Субтитры"]];
        }else if(selected==1){
            [self addSection:@"Декодирование на лету"];
            [self addChoiceGrid:@[@"Авто"] keys:@[@"decoder"] selected:0 columns:1];
            [self addNote:@"Системный AVPlayer подбирает декодер. Ручной выбор аппаратного/программного режима ещё не поддерживается."];
            [self addSection:@"Аудиоусиление"];
            [self addNote:_processing.canBoost?@"Свайп справа до 200% · активный аудиоограничитель.":@"Для этого потока доступна громкость до 100%. Усиление зависит от формата."];
            [_panelRows addArrangedSubview:[self optionRow:@"pip" title:@"Картинка в картинке"]];
            AVRoutePickerView* air=[AVRoutePickerView new];air.tintColor=tintViolet();air.activeTintColor=UIColor.whiteColor;air.translatesAutoresizingMaskIntoConstraints=NO;[air.heightAnchor constraintEqualToConstant:44].active=YES;[air.widthAnchor constraintEqualToConstant:50].active=YES;
            UILabel* airLabel=[self label:14 weight:UIFontWeightMedium color:UIColor.whiteColor];airLabel.text=@"AirPlay";
            UIView* airSpace=[UIView new];[airSpace setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];[_panelRows addArrangedSubview:[self stack:@[airLabel,airSpace,air] axis:UILayoutConstraintAxisHorizontal spacing:5]];
        }else if(selected==2){
            [_panelRows addArrangedSubview:[self optionRow:@"night" title:_nightMode?@"Ночной фильтр  ·  включён ✓":@"Ночной фильтр  ·  выключен"]];
            [_panelRows addArrangedSubview:[self optionRow:@"ambient" title:_ambientEnabled?@"Мягкая подсветка  ·  включена ✓":@"Мягкая подсветка  ·  выключена"]];
            [_panelRows addArrangedSubview:[self optionRow:@"auto" title:_autoNext?@"Следующая серия автоматически  ✓":@"Следующая серия автоматически"]];
            [_panelRows addArrangedSubview:[self optionRow:@"opening-settings" title:@"Распознавание опенинга"]];
            [self addNote:@"Пропуск только после нажатия кнопки. Если граница не найдена, видео не перематывается."];
        }else{
            [self addSection:@"Свайп вверх или вниз слева"];[self addNote:@"Яркость экрана"];
            [self addSection:@"Свайп вверх или вниз справа"];[self addNote:@"Громкость"];
            [self addSection:@"Двойной тап слева / справа"];[self addNote:@"Переход назад / вперёд"];
            [self addSection:@"Горизонтальный свайп по видео"];[self addNote:@"Точная перемотка с показом времени"];
            [self addSection:@"Удержание видео"];[self addNote:@"Временное ускорение до 2×"];
            [_panelRows addArrangedSubview:[self optionRow:@"settings-legacy" title:@"Интервал перемотки и другие параметры"]];
        }
    }
    (void)compact;_skipOpening.hidden=YES;_hideGeneration++;_optionsPanel.alpha=1;_optionsPanel.transform=CGAffineTransformMakeTranslation(0,20);
    [UIView animateWithDuration:AniMotionDuration(.28) delay:0 usingSpringWithDamping:.86 initialSpringVelocity:.35 options:UIViewAnimationOptionBeginFromCurrentState animations:^{self->_optionsPanel.alpha=1;self->_optionsPanel.transform=CGAffineTransformIdentity;} completion:nil];
}
-(void)optionPressed:(UIButton*)row {
    NSString* key=row.accessibilityIdentifier;
    if([key hasPrefix:@"tab-"]){[self openPanel:[key substringFromIndex:4]];return;}
    if([key isEqualToString:@"fit-toggle"]){[self toggleVideoFit];[self openPanel:@"settings"];return;}
    if([key isEqualToString:@"ambient"]){_ambientEnabled=!_ambientEnabled;[NSUserDefaults.standardUserDefaults setBool:!_ambientEnabled forKey:@"ani.cinema.ambient.off"];[self openPanel:@"comfort"];return;}
    if([key isEqualToString:@"auto"]){if(_actionHandler)_actionHandler(key);[self openPanel:@"comfort"];return;}
    if([key hasPrefix:@"enhance-"]){NSInteger mode=[[key substringFromIndex:8] integerValue];[self closePanel];__weak auto weak=self;[_processing setEnhancementMode:mode completion:^(BOOL ok,NSString* message){AniNativePlayerViewController* v=weak;if(v){v->_fxButton.tintColor=v->_processing.enhancementMode?tintViolet():UIColor.whiteColor;[v flashMessage:message];}}];return;}
    if([key isEqualToString:@"open-fx"]){[self openPanel:@"fx"];return;}
    if([key isEqualToString:@"open-comfort"]){[self openPanel:@"comfort"];return;}
    if([key isEqualToString:@"night"]){_nightMode=!_nightMode;[NSUserDefaults.standardUserDefaults setBool:_nightMode forKey:@"ani.cinema.night"];[UIView animateWithDuration:AniMotionDuration(.2) animations:^{self->_warmth.backgroundColor=[UIColor colorWithRed:.31 green:.13 blue:0 alpha:(self->_nightMode?.10:0)];}];[self openPanel:@"comfort"];return;}
    if([key isEqualToString:@"decoder"]){return;}
    [self closePanel];if([key isEqualToString:@"settings-legacy"])key=@"settings";if(_actionHandler)_actionHandler(key);
}
-(void)applyVideoFit:(BOOL)fill {
    _zoomed=fill;
    // The full-screen surface extends behind safe areas; fill crops rather
    // than stretching and the Metal enhancement path uses the same geometry.
    [_processing setVideoFitFill:fill];
    self.playerLayer.videoGravity=fill?AVLayerVideoGravityResizeAspectFill:AVLayerVideoGravityResizeAspect;
    NSString* symbol=fill?@"arrow.down.right.and.arrow.up.left":@"arrow.up.left.and.arrow.down.right";
    [_fitButton setImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    _fitButton.accessibilityLabel=fill?@"Вписать видео":@"Заполнить экран";
    _fitButton.accessibilityValue=fill?@"На весь экран":@"Исходные пропорции";
}
-(void)toggleVideoFit {
    BOOL fill=!_zoomed;
    NSString* key=_fitLandscape?@"ani.cinema.fill.landscape":@"ani.cinema.fill.portrait";
    [NSUserDefaults.standardUserDefaults setBool:fill forKey:key];
    [self applyVideoFit:fill];
    [self showControls];
    [self flashMessage:fill?@"На весь экран":@"Вписать видео"];
}
@end

