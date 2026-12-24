//
//  ViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 16.08.2024.
//

#import "AuthViewController.h"
#import "AppColor.h"
#import "TextErrorField.h"
#import "LibanixartApi.h"
#import "AppDataController.h"
#import "StringCvt.h"
#import "RestoreViewController.h"
#import "SignUpViewController.h"
#import "MainWindow.h"
#import "MainTabBarController.h"
#import "AniDesign.h"
#import "AniBrandLogo.h"
#import "AniCommunityLinks.h"
#import <QuartzCore/QuartzCore.h>

@interface AuthViewController ()
@property(nonatomic, retain) LibanixartApi* api_proxy;
@property(nonatomic, retain) AppDataController* data_controller;
@property(nonatomic, retain) TextErrorField* login_view;
@property(nonatomic, retain) UITextField* login_field;
@property(nonatomic, retain) TextErrorField* password_view;
@property(nonatomic, retain) UITextField* password_field;
@property(nonatomic, retain) UIButton* login_button;
@property(nonatomic, retain) UIActivityIndicatorView* login_indicator;
@property(nonatomic, retain) UIButton* forgot_button;
@property(nonatomic, retain) UIButton* signup_button;
@property(nonatomic, strong) UIScrollView* authScroll;
@property(nonatomic, strong) NSLayoutConstraint* scrollBottom;
@property(nonatomic, strong) CAGradientLayer* shade;
@property(nonatomic, strong) UIButton* eyeButton;
@property(nonatomic, strong) UILabel* statusLabel;
@property(nonatomic) BOOL signingIn;
@end

@implementation AuthViewController

-(instancetype)init {
    self = [super init];
    
    _api_proxy = [LibanixartApi sharedInstance];
    _data_controller = [AppDataController sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    _screen_width = UIScreen.mainScreen.bounds.size.width;
    _screen_height = UIScreen.mainScreen.bounds.size.height;
    
    [self setup];
    [self setupLayout];
}

// The wallpaper is an offline bundle resource. Authentication and the existing
// registration / recovery flows remain native and unchanged.
-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
}
-(void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self.view endEditing:YES];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.shade.frame=self.view.bounds;
}
-(UILabel*)label:(NSString*)text size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor*)color {
    UILabel* l=[UILabel new];
    l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];
    l.textColor=color;l.numberOfLines=0;l.adjustsFontForContentSizeCategory=YES;
    return l;
}
-(UIView*)glassWithContent:(UIView*)content height:(CGFloat)height interactive:(BOOL)interactive {
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:interactive];
    glass.layer.cornerRadius=height/2;
    content.translatesAutoresizingMaskIntoConstraints=NO;
    [glass.contentView addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [glass.heightAnchor constraintEqualToConstant:height],
        [content.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor],
        [content.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor]
    ]];
    return glass;
}
-(UIButton*)button:(NSString*)title action:(SEL)action primary:(BOOL)primary {
    UIButton* b=[UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:primary?UIColor.whiteColor:[UIColor colorWithRed:.89 green:.81 blue:1 alpha:1] forState:UIControlStateNormal];
    b.titleLabel.font=[UIFont systemFontOfSize:primary?17:15 weight:primary?UIFontWeightSemibold:UIFontWeightMedium];
    b.titleLabel.adjustsFontForContentSizeCategory=YES;
    b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;
    b.tintColor=UIColor.whiteColor;
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    if(primary) {b.backgroundColor=[UIColor colorWithRed:.54 green:.31 blue:.85 alpha:.25];b.layer.cornerRadius=28;}
    return b;
}
-(UIView*)fieldRow:(TextErrorField*)wrapper icon:(NSString*)symbol placeholder:(NSString*)placeholder password:(BOOL)password {
    UITextField* f=wrapper.field;
    f.attributedPlaceholder=[[NSAttributedString alloc] initWithString:placeholder attributes:@{NSForegroundColorAttributeName:[UIColor colorWithRed:.83 green:.77 blue:.92 alpha:1]}];
    f.font=[UIFont systemFontOfSize:16 weight:UIFontWeightMedium];f.textColor=UIColor.whiteColor;
    f.tintColor=[UIColor colorWithRed:.82 green:.67 blue:1 alpha:1];
    f.backgroundColor=UIColor.clearColor;
    f.keyboardType=UIKeyboardTypeDefault;f.autocorrectionType=UITextAutocorrectionTypeNo;
    f.autocapitalizationType=UITextAutocapitalizationTypeNone;
    f.returnKeyType=password?UIReturnKeyGo:UIReturnKeyNext;f.secureTextEntry=password;
    f.textContentType=password?UITextContentTypePassword:UITextContentTypeUsername;
    f.accessibilityLabel=placeholder;f.delegate=self;
    f.borderStyle=UITextBorderStyleNone;f.layer.cornerRadius=26;
    f.layer.borderWidth=1;f.layer.borderColor=UIColor.clearColor.CGColor;
    // Keep the original error label and field validation, relocate their visual
    // chrome into the glass material instead of a solid field background.
    UIImageView* iv=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    iv.tintColor=[UIColor colorWithRed:.84 green:.73 blue:1 alpha:1];
    iv.contentMode=UIViewContentModeCenter;
    UIView* left=[[UIView alloc] initWithFrame:CGRectMake(0,0,45,48)];
    iv.frame=CGRectMake(10,0,26,48);[left addSubview:iv];
    f.leftView=left;f.leftViewMode=UITextFieldViewModeAlways;
    if(password) {
        self.eyeButton=[UIButton buttonWithType:UIButtonTypeSystem];
        self.eyeButton.frame=CGRectMake(0,0,48,48);
        self.eyeButton.tintColor=[UIColor colorWithRed:.84 green:.73 blue:1 alpha:1];
        [self.eyeButton setImage:[UIImage systemImageNamed:@"eye"] forState:UIControlStateNormal];
        self.eyeButton.accessibilityLabel=@"Показать пароль";
        [self.eyeButton addTarget:self action:@selector(togglePassword:) forControlEvents:UIControlEventTouchUpInside];
        f.rightView=self.eyeButton;f.rightViewMode=UITextFieldViewModeAlways;
    } else f.clearButtonMode=UITextFieldViewModeWhileEditing;
    wrapper.label.textColor=[UIColor colorWithRed:1 green:.67 blue:.76 alpha:1];
    wrapper.label.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    wrapper.label.adjustsFontSizeToFitWidth=YES;
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:NO];
    glass.layer.cornerRadius=26;glass.userInteractionEnabled=NO;
    glass.translatesAutoresizingMaskIntoConstraints=NO;
    [wrapper insertSubview:glass atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [glass.leadingAnchor constraintEqualToAnchor:f.leadingAnchor],
        [glass.trailingAnchor constraintEqualToAnchor:f.trailingAnchor],
        [glass.topAnchor constraintEqualToAnchor:f.topAnchor],
        [glass.bottomAnchor constraintEqualToAnchor:f.bottomAnchor],
        [wrapper.heightAnchor constraintEqualToConstant:72]
    ]];
    return wrapper;
}
-(void)setup {
    self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.view.backgroundColor=[UIColor colorWithRed:.045 green:.027 blue:.09 alpha:1];
    NSString* path=[[NSBundle mainBundle] pathForResource:@"AnideluxLoginAkame" ofType:@"jpg"];
    UIImageView* wallpaper=[[UIImageView alloc] initWithImage:path?[UIImage imageWithContentsOfFile:path]:nil];
    wallpaper.contentMode=UIViewContentModeScaleAspectFill;wallpaper.clipsToBounds=YES;
    wallpaper.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:wallpaper];
    UIView* veil=[UIView new];veil.userInteractionEnabled=NO;veil.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:veil];
    self.shade=[CAGradientLayer layer];self.shade.colors=@[
        (__bridge id)[UIColor colorWithRed:.035 green:.018 blue:.08 alpha:.20].CGColor,
        (__bridge id)[UIColor colorWithRed:.035 green:.018 blue:.08 alpha:.12].CGColor,
        (__bridge id)[UIColor colorWithRed:.035 green:.018 blue:.08 alpha:.52].CGColor,
        (__bridge id)[UIColor colorWithRed:.035 green:.018 blue:.08 alpha:.82].CGColor
    ];
    self.shade.locations=@[@0,@.30,@.58,@1];[veil.layer addSublayer:self.shade];
    AniSnowView* snow=[[AniSnowView alloc] initWithFrame:CGRectZero];snow.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:snow];
    for(UIView* v in @[wallpaper,veil,snow]){
        [NSLayoutConstraint activateConstraints:@[
            [v.topAnchor constraintEqualToAnchor:self.view.topAnchor],[v.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
            [v.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[v.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
        ]];
    }
    self.authScroll=[UIScrollView new];self.authScroll.translatesAutoresizingMaskIntoConstraints=NO;
    self.authScroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;
    self.authScroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.authScroll.alwaysBounceVertical=YES;self.authScroll.showsVerticalScrollIndicator=NO;
    [self.view addSubview:self.authScroll];
    UILayoutGuide* safe=self.view.safeAreaLayoutGuide;
    self.scrollBottom=[self.authScroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor];
    [NSLayoutConstraint activateConstraints:@[
        [self.authScroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.authScroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.authScroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],self.scrollBottom
    ]];
    UIStackView* stack=[UIStackView new];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=4;
    stack.translatesAutoresizingMaskIntoConstraints=NO;[self.authScroll addSubview:stack];
    UILayoutGuide* content=self.authScroll.contentLayoutGuide;
    UILayoutGuide* frame=self.authScroll.frameLayoutGuide;
    NSLayoutConstraint* preferredWidth=[stack.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-48];preferredWidth.priority=750;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:12],
        [stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-12],
        [stack.centerXAnchor constraintEqualToAnchor:frame.centerXAnchor],
        [content.widthAnchor constraintEqualToAnchor:frame.widthAnchor],
        [stack.widthAnchor constraintLessThanOrEqualToAnchor:frame.widthAnchor constant:-40],
        [stack.widthAnchor constraintLessThanOrEqualToConstant:440],preferredWidth
    ]];
    UIColor* lilac=[UIColor colorWithRed:.87 green:.78 blue:1 alpha:1];
    UIImageView* logo=[[UIImageView alloc] initWithImage:AniBrandLogo()];
    logo.contentMode=UIViewContentModeScaleAspectFill;logo.layer.cornerRadius=17;logo.clipsToBounds=YES;
    [logo.widthAnchor constraintEqualToConstant:58].active=YES;[logo.heightAnchor constraintEqualToConstant:58].active=YES;
    UILabel* wordmark=[self label:@"ANIDELUX" size:23 weight:UIFontWeightBold color:UIColor.whiteColor];
    UILabel* tag=[self label:@"Твой мир аниме" size:12 weight:UIFontWeightMedium color:lilac];
    UIStackView* brandText=[[UIStackView alloc] initWithArrangedSubviews:@[wordmark,tag]];
    brandText.axis=UILayoutConstraintAxisVertical;brandText.spacing=2;
    UIStackView* brand=[[UIStackView alloc] initWithArrangedSubviews:@[logo,brandText]];
    brand.alignment=UIStackViewAlignmentCenter;brand.spacing=12;
    [stack addArrangedSubview:brand];
    UIView* spacer=[UIView new];[stack addArrangedSubview:spacer];
    [spacer.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
    NSLayoutConstraint* hero=[spacer.heightAnchor constraintEqualToAnchor:frame.heightAnchor multiplier:.27];
    hero.priority=749;hero.active=YES;
    UILabel* title=[self label:@"С возвращением!" size:30 weight:UIFontWeightBold color:UIColor.whiteColor];
    UILabel* subtitle=[self label:@"Продолжи с того места, где остановился." size:15 weight:UIFontWeightRegular color:lilac];
    [stack addArrangedSubview:title];[stack addArrangedSubview:subtitle];[stack setCustomSpacing:19 afterView:subtitle];
    _login_view=[TextErrorField new];_login_field=_login_view.field;
    _password_view=[TextErrorField new];_password_field=_password_view.field;
    [stack addArrangedSubview:[self fieldRow:_login_view icon:@"person" placeholder:NSLocalizedString(@"app.auth.username_or_email","") password:NO]];
    [stack addArrangedSubview:[self fieldRow:_password_view icon:@"lock" placeholder:NSLocalizedString(@"app.auth.password","") password:YES]];
    _login_button=[self button:NSLocalizedString(@"app.auth.login.confirm","") action:@selector(loginButtonTapped:) primary:YES];
    [stack addArrangedSubview:[self glassWithContent:_login_button height:56 interactive:YES]];
    _login_indicator=[[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _login_indicator.color=UIColor.whiteColor;_login_indicator.hidesWhenStopped=YES;
    _login_indicator.translatesAutoresizingMaskIntoConstraints=NO;[_login_button addSubview:_login_indicator];
    [NSLayoutConstraint activateConstraints:@[[_login_indicator.trailingAnchor constraintEqualToAnchor:_login_button.trailingAnchor constant:-17],[_login_indicator.centerYAnchor constraintEqualToAnchor:_login_button.centerYAnchor]]];
    self.statusLabel=[self label:@"" size:13 weight:UIFontWeightMedium color:[UIColor colorWithRed:1 green:.70 blue:.79 alpha:1]];
    self.statusLabel.hidden=YES;[stack addArrangedSubview:self.statusLabel];
    _forgot_button=[self button:@"Забыли пароль?" action:@selector(forgotButtonTapped:) primary:NO];
    [_forgot_button setImage:[UIImage systemImageNamed:@"key.horizontal"] forState:UIControlStateNormal];_forgot_button.imageEdgeInsets=UIEdgeInsetsMake(0,-8,0,0);
    _forgot_button.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    [_forgot_button.heightAnchor constraintEqualToConstant:44].active=YES;
    [stack addArrangedSubview:_forgot_button];[stack setCustomSpacing:13 afterView:_forgot_button];
    UILabel* invitation=[self label:@"Впервые в Anidelux?" size:13 weight:UIFontWeightMedium color:lilac];invitation.textAlignment=NSTextAlignmentCenter;[stack addArrangedSubview:invitation];
    _signup_button=[self button:@"Зарегистрироваться" action:@selector(signUpButtonTapped:) primary:NO];
    [_signup_button setImage:[UIImage systemImageNamed:@"person.badge.plus"] forState:UIControlStateNormal];_signup_button.imageEdgeInsets=UIEdgeInsetsMake(0,-8,0,0);_signup_button.titleLabel.font=[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [stack addArrangedSubview:[self glassWithContent:_signup_button height:52 interactive:YES]];
    [stack setCustomSpacing:5 afterView:invitation];
    UIButton* community=[self button:@"  Anidelux · Telegram" action:@selector(openCommunity:) primary:NO];
    [community setImage:[UIImage systemImageNamed:@"paperplane"] forState:UIControlStateNormal];
    [community.heightAnchor constraintEqualToConstant:44].active=YES;
    [stack addArrangedSubview:community];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];
}
-(void)setupLayout {}
-(void)openCommunity:(id)sender {AniOpenTelegramChannel();}
-(void)togglePassword:(id)sender {
    _password_field.secureTextEntry=!_password_field.secureTextEntry;
    BOOL hidden=_password_field.secureTextEntry;
    [self.eyeButton setImage:[UIImage systemImageNamed:hidden?@"eye":@"eye.slash"] forState:UIControlStateNormal];
    self.eyeButton.accessibilityLabel=hidden?@"Показать пароль":@"Скрыть пароль";
}
-(void)keyboardChanged:(NSNotification*)notification {
    CGRect kb=[notification.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect local=[self.view convertRect:kb fromView:nil];
    CGFloat overlap=MAX(0,CGRectGetMaxY(self.view.bounds)-CGRectGetMinY(local)-self.view.safeAreaInsets.bottom);
    self.scrollBottom.constant=-overlap;
    NSTimeInterval duration=[notification.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    [UIView animateWithDuration:duration animations:^{[self.view layoutIfNeeded];} completion:^(BOOL done){
        UITextField* f=self->_password_field.isFirstResponder?self->_password_field:(self->_login_field.isFirstResponder?self->_login_field:nil);
        if(f) [self.authScroll scrollRectToVisible:CGRectInset([f convertRect:f.bounds toView:self.authScroll],0,-18) animated:YES];
    }];
}

-(IBAction)loginButtonTapped:(id)sender {
    if (self.signingIn || ![self checkAllFieldsIsCorrect]) {
        return;
    }
    [_login_field resignFirstResponder];
    [_password_field resignFirstResponder];
    self.signingIn=YES;self.statusLabel.hidden=YES;
    _login_button.enabled=NO;_forgot_button.enabled=NO;_signup_button.enabled=NO;
    [_login_indicator startAnimating];
    
    std::string login = TO_STDSTRING(_login_field.text);
    std::string password = TO_STDSTRING(_password_field.text);
    __block BOOL errored = NO;
    __block BOOL connectionError = NO;
    __block anixart::codes::auth::SignInCode error_code;
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        // TODO: change api to always execute UICompletion block and return error
        try {
            auto [profile, token] = api->auth().sign_in(login, password);
            [self->_data_controller setToken:TO_NSSTRING(token.token)];
            [self->_data_controller setMyProfileID:profile->id];
            self->_api_proxy.api->set_token(token.token);
        }
        catch (anixart::SignInError& e) {
            errored = YES;
            error_code = e.code;
        }
        catch (...) { connectionError=YES; }
        return YES;
    } withUICompletion:^{
        [self->_login_indicator stopAnimating];
        self.signingIn=NO;self->_login_button.enabled=YES;self->_forgot_button.enabled=YES;self->_signup_button.enabled=YES;
        if(connectionError) {self.statusLabel.text=@"Не удалось подключиться. Попробуй ещё раз.";self.statusLabel.hidden=NO;return;}
        if (errored) {
            if (error_code == anixart::codes::auth::SignInCode::InvalidLogin) {
                [self->_login_view showError:NSLocalizedString(@"app.auth.error.invalid_username_or_email", "")];
            }
            else if (error_code == anixart::codes::auth::SignInCode::InvalidPassword) {
                [self->_password_view showError:NSLocalizedString(@"app.auth.error.invalid_password", "")];
            } else {self.statusLabel.text=@"Не удалось войти. Проверь данные.";self.statusLabel.hidden=NO;}
        } else {
            [self setRootViewControllerToMain];
        }
    }];
}
-(IBAction)forgotButtonTapped:(id)sender {
    [self.navigationController pushViewController:[RestoreViewController new] animated:YES];
}
-(IBAction)signUpButtonTapped:(id)sender {
    [self.navigationController pushViewController:[SignUpViewController new] animated:YES];
}

-(void)textFieldDidBeginEditing:(UITextField *)text_field {
    if (text_field == _login_field) {
        [_login_view clearError];
    }
    else if (text_field == _password_field) {
        [_password_view clearError];
    }
}

-(void)textFieldDidEndEditing:(UITextField *)text_field reason:(UITextFieldDidEndEditingReason)reason {
    // Validate on submit, not while moving between fields.
}

-(BOOL)textFieldShouldReturn:(UITextField *)text_field {
    if(text_field==_login_field) [_password_field becomeFirstResponder];
    else [self loginButtonTapped:text_field];
    return NO;
}

-(void)setRootViewControllerToMain {
    MainWindow* main_window = (MainWindow*)[[[UIApplication sharedApplication] delegate] window];
    [main_window setRootViewController:[MainTabBarController new]];
}

-(BOOL)checkAllFieldsIsCorrect {
    BOOL is_all_corrent = YES;
    if ([_login_field.text length] == 0) {
        [_login_view showError:NSLocalizedString(@"app.auth.username.error.empty", "")];
        is_all_corrent = NO;
    }
    if ([_password_field.text length] == 0) {
        [_password_view showError:NSLocalizedString(@"app.auth.password.error.empty", "")];
        is_all_corrent = NO;
    }
    return is_all_corrent;
}

@end
