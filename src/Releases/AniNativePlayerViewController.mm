#import "AniNativePlayerViewController.h"
#import <AVKit/AVKit.h>
#import <QuartzCore/QuartzCore.h>
#include <cmath>

@interface AniVideoSurface : UIView
@end
@implementation AniVideoSurface
+(Class)layerClass { return AVPlayerLayer.class; }
@end

static UIColor* tintViolet(void) { return [UIColor colorWithRed:0.80 green:0.65 blue:1.0 alpha:1.0]; }
static UIColor* panelColor(void) { return [UIColor colorWithRed:0.10 green:0.10 blue:0.19 alpha:0.83]; }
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
@property(nonatomic) double totalTime;
@property(nonatomic) NSUInteger hideGeneration;
@property(nonatomic) NSUInteger flashGeneration;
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
    if(pill){ b.backgroundColor=panelColor(); b.layer.cornerRadius=12; b.contentEdgeInsets=UIEdgeInsetsMake(5,9,5,9); }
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
    _surface=[AniVideoSurface new]; _surface.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:_surface];
    [NSLayoutConstraint activateConstraints:@[
        [_surface.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_surface.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_surface.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_surface.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    self.playerLayer.videoGravity=AVLayerVideoGravityResizeAspect;
    self.playerLayer.player=_player;
    _chrome=[UIView new]; _chrome.translatesAutoresizingMaskIntoConstraints=NO; [self.view addSubview:_chrome];
    [NSLayoutConstraint activateConstraints:@[
        [_chrome.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_chrome.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_chrome.topAnchor constraintEqualToAnchor:self.view.topAnchor],[_chrome.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];
    _shade=[CAGradientLayer layer];_shade.colors=@[(id)[UIColor colorWithWhite:0 alpha:.83].CGColor,(id)[UIColor colorWithWhite:0 alpha:.10].CGColor,(id)[UIColor colorWithWhite:0 alpha:.08].CGColor,(id)[UIColor colorWithWhite:0 alpha:.94].CGColor];
    _shade.locations=@[@0,@0.28,@0.57,@1]; [_chrome.layer insertSublayer:_shade atIndex:0];

    UIButton* back=[self control:@"close" symbol:@"chevron.left" title:nil label:@"Закрыть плеер" size:24 pill:NO];
    _titleLabel=[self label:19 weight:UIFontWeightBold color:UIColor.whiteColor]; _titleLabel.text=@"Anidelux";
    _episodeLabel=[self label:13 weight:UIFontWeightMedium color:[UIColor colorWithWhite:1 alpha:.72]];
    UIStackView* titles=[self stack:@[_titleLabel,_episodeLabel] axis:UILayoutConstraintAxisVertical spacing:3]; titles.alignment=UIStackViewAlignmentLeading;
    [titles setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [titles setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_titleLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_episodeLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIView* flexible=[UIView new]; [flexible setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    _quality=[self control:@"quality" symbol:nil title:@"720p" label:@"Качество" size:13 pill:YES];
    UIButton* gear=[self control:@"settings" symbol:@"gearshape" title:nil label:@"Настройки" size:23 pill:NO];
    _pipButton=[self control:@"pip" symbol:@"pip.enter" title:nil label:@"Картинка в картинке" size:20 pill:NO];
    _routePicker=[AVRoutePickerView new]; _routePicker.tintColor=UIColor.whiteColor; _routePicker.activeTintColor=tintViolet(); _routePicker.prioritizesVideoDevices=YES;
    _routePicker.translatesAutoresizingMaskIntoConstraints=NO; NSLayoutConstraint* routeWidth=[_routePicker.widthAnchor constraintEqualToConstant:44];routeWidth.priority=999;routeWidth.active=YES;[_routePicker.heightAnchor constraintEqualToConstant:44].active=YES;
    _lockButton=[self control:@"lock" symbol:@"lock" title:nil label:@"Заблокировать управление" size:20 pill:NO];
    _topStack=[self stack:@[back,titles,flexible,_quality,gear,_pipButton,_routePicker,_lockButton] axis:UILayoutConstraintAxisHorizontal spacing:9]; [_chrome addSubview:_topStack];

    _previous=[self control:@"previous" symbol:@"chevron.left" title:nil label:@"Предыдущая серия" size:21 pill:NO];
    _pauseButton=[self control:@"play" symbol:@"pause.fill" title:nil label:@"Пауза" size:36 pill:NO];
    _pauseButton.backgroundColor=[UIColor colorWithRed:.17 green:.14 blue:.30 alpha:.83];
    _pauseButton.layer.cornerRadius=37; _pauseButton.layer.borderWidth=1.5;_pauseButton.layer.borderColor=[tintViolet() colorWithAlphaComponent:.62].CGColor;
    [_pauseButton.widthAnchor constraintEqualToConstant:74].active=YES;[_pauseButton.heightAnchor constraintEqualToConstant:74].active=YES;
    _next=[self control:@"next" symbol:@"chevron.right" title:nil label:@"Следующая серия" size:21 pill:NO];
    UIStackView* middle=[self stack:@[_previous,_pauseButton,_next] axis:UILayoutConstraintAxisHorizontal spacing:45];[_chrome addSubview:middle];

    _elapsed=[self label:13 weight:UIFontWeightSemibold color:UIColor.whiteColor];_elapsed.text=@"00:00";_elapsed.font=[UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];
    _durationLabel=[self label:13 weight:UIFontWeightSemibold color:UIColor.whiteColor];_durationLabel.text=@"--:--";_durationLabel.font=_elapsed.font;
    [_elapsed setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[_durationLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _slider=[UISlider new];_slider.minimumValue=0;_slider.maximumValue=1;_slider.minimumTrackTintColor=tintViolet();_slider.maximumTrackTintColor=[UIColor colorWithWhite:1 alpha:.32];_slider.accessibilityLabel=@"Позиция видео";
    [_slider addTarget:self action:@selector(sliderDown:) forControlEvents:UIControlEventTouchDown];
    [_slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(sliderReleased:) forControlEvents:UIControlEventTouchUpInside|UIControlEventTouchUpOutside|UIControlEventTouchCancel];
    UIStackView* timeline=[self stack:@[_elapsed,_slider,_durationLabel] axis:UILayoutConstraintAxisHorizontal spacing:11];[_chrome addSubview:timeline];

    UIButton* episodeBtn=[self control:@"episodes" symbol:nil title:@"☰  Серии" label:@"Список серий" size:14 pill:YES];
    _speedButton=[self control:@"speed" symbol:nil title:@"1×" label:@"Скорость" size:14 pill:YES];
    UIButton* cc=[self control:@"subtitles" symbol:nil title:@"CC" label:@"Субтитры" size:14 pill:YES];
    _autoButton=[self control:@"auto" symbol:nil title:@"Автопереход" label:@"Автоматическая следующая серия" size:13 pill:YES];
    _fitButton=[self control:@"fit" symbol:@"arrow.up.left.and.arrow.down.right" title:nil label:@"Заполнить экран" size:19 pill:NO];
    UIView* spacing=[UIView new]; [spacing setContentHuggingPriority:1 forAxis:UILayoutConstraintAxisHorizontal];
    _bottomStack=[self stack:@[episodeBtn,_speedButton,cc,_autoButton,spacing,_fitButton] axis:UILayoutConstraintAxisHorizontal spacing:9]; [_chrome addSubview:_bottomStack];

    _skipOpening=[self control:@"opening" symbol:nil title:@"Пропустить опенинг ›" label:@"Пропустить опенинг" size:13 pill:YES];
    [_skipOpening setTitleColor:tintViolet() forState:UIControlStateNormal]; [self.view addSubview:_skipOpening]; _skipOpening.hidden=YES;
    _feedback=[self label:22 weight:UIFontWeightBold color:UIColor.whiteColor];_feedback.textAlignment=NSTextAlignmentCenter;_feedback.translatesAutoresizingMaskIntoConstraints=NO;_feedback.alpha=0; [self.view addSubview:_feedback];
    _feedback.backgroundColor=[UIColor colorWithWhite:0 alpha:.62];_feedback.layer.cornerRadius=12;_feedback.clipsToBounds=YES;[_feedback.heightAnchor constraintEqualToConstant:52].active=YES;[_feedback.widthAnchor constraintEqualToConstant:128].active=YES;

    _spinner=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleLarge]; _spinner.color=tintViolet();_spinner.translatesAutoresizingMaskIntoConstraints=NO;_spinner.hidesWhenStopped=YES;[self.view addSubview:_spinner];
    _unlockButton=[self control:@"lock" symbol:@"lock.fill" title:nil label:@"Разблокировать управление" size:23 pill:YES];_unlockButton.hidden=YES;[self.view addSubview:_unlockButton];
    UILayoutGuide* g=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_topStack.topAnchor constraintEqualToAnchor:g.topAnchor constant:5],[_topStack.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:10],[_topStack.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-10],
        [middle.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],[middle.centerYAnchor constraintEqualToAnchor:g.centerYAnchor],
        [_bottomStack.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-6],[_bottomStack.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:14],[_bottomStack.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-14],
        [timeline.bottomAnchor constraintEqualToAnchor:_bottomStack.topAnchor constant:-5],[timeline.leadingAnchor constraintEqualToAnchor:_bottomStack.leadingAnchor],[timeline.trailingAnchor constraintEqualToAnchor:_bottomStack.trailingAnchor],
        [_skipOpening.trailingAnchor constraintEqualToAnchor:timeline.trailingAnchor],[_skipOpening.bottomAnchor constraintEqualToAnchor:timeline.topAnchor constant:-9],
        [_feedback.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],[_feedback.centerYAnchor constraintEqualToAnchor:g.centerYAnchor constant:65],
        [_spinner.centerXAnchor constraintEqualToAnchor:g.centerXAnchor],[_spinner.centerYAnchor constraintEqualToAnchor:g.centerYAnchor],
        [_unlockButton.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-14],[_unlockButton.topAnchor constraintEqualToAnchor:g.topAnchor constant:10]
    ]];
    UITapGestureRecognizer* one=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(singleTap:)];
    UITapGestureRecognizer* two=[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTap:)];two.numberOfTapsRequired=2;
    one.delegate=self;two.delegate=self;[one requireGestureRecognizerToFail:two];
    [self.view addGestureRecognizer:one];[self.view addGestureRecognizer:two];
    [self showControls];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];_shade.frame=_chrome.bounds;
    BOOL compact=self.view.bounds.size.width<600;
    _routePicker.hidden=compact;_pipButton.hidden=compact;
    _topStack.spacing=compact?4:9;_bottomStack.spacing=compact?4:9;
}
-(AVPlayerLayer*)playerLayer { [self loadViewIfNeeded]; return (AVPlayerLayer*)_surface.layer; }
-(void)setPlayer:(AVPlayer*)player { _player=player; if(self.isViewLoaded) ((AVPlayerLayer*)_surface.layer).player=player; }

-(void)configureTitle:(NSString*)title episode:(NSString*)episode quality:(NSString*)quality speed:(float)speed previous:(BOOL)previous next:(BOOL)next autoNext:(BOOL)autoNext {
    [self loadViewIfNeeded];
    _titleLabel.text=title.length?title:@"Anidelux";_episodeLabel.text=episode;
    [_quality setTitle:quality.length?quality:@"Авто" forState:UIControlStateNormal];
    [_speedButton setTitle:[NSString stringWithFormat:@"%g×",speed] forState:UIControlStateNormal];
    _previous.enabled=previous; _next.enabled=next;_previous.alpha=previous?1:.32;_next.alpha=next?1:.32;
    [_autoButton setTitle:@"Авто" forState:UIControlStateNormal]; [_autoButton setTitleColor:autoNext?tintViolet():UIColor.whiteColor forState:UIControlStateNormal];
    _autoButton.accessibilityValue=autoNext?@"Включено":@"Выключено";
}
-(void)updateTime:(double)time duration:(double)duration playing:(BOOL)playing loading:(BOOL)loading openingAvailable:(BOOL)openingAvailable {
    [self loadViewIfNeeded];
    BOOL changed=_playing!=playing;_playing=playing;_totalTime=duration;
    _elapsed.text=formatTime(_scrubbing?(_slider.value*duration):time);_durationLabel.text=formatTime(duration);
    _slider.enabled=std::isfinite(duration)&&duration>0&&!loading;
    if(!_scrubbing && _slider.enabled && std::isfinite(time)) _slider.value=fmax(0,fmin(1,time/duration));
    _openingAvailable=openingAvailable;
    _skipOpening.hidden=!openingAvailable||_locked;
    [_pauseButton setImage:[UIImage systemImageNamed:playing?@"pause.fill":@"play.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:36 weight:UIImageSymbolWeightSemibold]] forState:UIControlStateNormal];
    _pauseButton.accessibilityLabel=playing?@"Пауза":@"Воспроизвести";
    _pauseButton.enabled=!loading;
    if(loading) [_spinner startAnimating]; else [_spinner stopAnimating];
    if(changed) { if(playing) [self armHide]; else [self showControls]; }
}
-(void)controlPressed:(UIButton*)button {
    NSString* action=button.accessibilityIdentifier;
    if([action isEqualToString:@"lock"]) { _locked=!_locked; _unlockButton.hidden=!_locked; _skipOpening.hidden=_locked||!_openingAvailable; if(_locked) { _hideGeneration++; _chrome.hidden=YES; } else [self showControls]; return; }
    [self showControls]; if(_actionHandler) _actionHandler(action);
}
-(BOOL)gestureRecognizer:(UIGestureRecognizer*)gesture shouldReceiveTouch:(UITouch*)touch {
    UIView* v=touch.view; while(v && v!=self.view){ if([v isKindOfClass:UIControl.class]||[v isKindOfClass:AVRoutePickerView.class]) return NO; v=v.superview;}
    return !_locked;
}
-(void)singleTap:(UITapGestureRecognizer*)g {
    if(_locked) return; if(_shown) { _hideGeneration++; _shown=NO;[UIView animateWithDuration:.20 animations:^{self->_chrome.alpha=0;} completion:^(BOOL done){if(!self->_shown)self->_chrome.hidden=YES;}]; [self setNeedsUpdateOfHomeIndicatorAutoHidden]; } else [self showControls];
}
-(void)doubleTap:(UITapGestureRecognizer*)g {
    if(_locked||!_doubleTapHandler) return;
    CGFloat x=[g locationInView:self.view].x; CGFloat w=self.view.bounds.size.width;
    if(x < w*.43) _doubleTapHandler(-1); else if(x>w*.57) _doubleTapHandler(1);
}
-(void)sliderDown:(UISlider*)s { _scrubbing=YES;_hideGeneration++; }
-(void)sliderChanged:(UISlider*)s { _elapsed.text=formatTime(s.value*_totalTime); }
-(void)sliderReleased:(UISlider*)s { _scrubbing=NO;if(_seekHandler&&s.enabled)_seekHandler(s.value);[self showControls]; }
-(void)showControls {
    if(_locked) return;_shown=YES;_chrome.hidden=NO;[UIView animateWithDuration:.18 animations:^{self->_chrome.alpha=1;}];
    [self setNeedsUpdateOfHomeIndicatorAutoHidden]; [self armHide];
}
-(void)armHide {
    NSUInteger generation=++_hideGeneration;if(!_playing||_scrubbing||_locked) return;
    __weak auto weak=self; dispatch_after(dispatch_time(DISPATCH_TIME_NOW,4*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        AniNativePlayerViewController* v=weak;if(!v||generation!=v->_hideGeneration||v->_scrubbing||v->_locked||!v->_playing||v.presentedViewController) return;
        v->_shown=NO;[UIView animateWithDuration:.25 animations:^{v->_chrome.alpha=0;} completion:^(BOOL done){if(!v->_shown)v->_chrome.hidden=YES;}]; [v setNeedsUpdateOfHomeIndicatorAutoHidden];
    });
}
-(void)flashSeek:(NSInteger)seconds {
    _feedback.text=[NSString stringWithFormat:@"%+ld сек.",(long)seconds];_feedback.alpha=1;
    NSUInteger generation=++_flashGeneration;__weak auto weak=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,700*NSEC_PER_MSEC),dispatch_get_main_queue(),^{AniNativePlayerViewController* v=weak;if(v&&generation==v->_flashGeneration)[UIView animateWithDuration:.25 animations:^{v->_feedback.alpha=0;}];});
}
-(void)toggleVideoFit { _zoomed=!_zoomed;self.playerLayer.videoGravity=_zoomed?AVLayerVideoGravityResizeAspectFill:AVLayerVideoGravityResizeAspect; _fitButton.accessibilityLabel=_zoomed?@"Вписать видео":@"Заполнить экран";[self showControls]; }
@end
