#import "AniAuthForm.h"
#import "AniDesign.h"
#import "AniBrandLogo.h"
#import "TextErrorField.h"
@interface AniAuthScroll : UIScrollView
@property(nonatomic,strong) NSLayoutConstraint* bottom;
@end
@implementation AniAuthScroll
-(void)didMoveToWindow{[super didMoveToWindow];[NSNotificationCenter.defaultCenter removeObserver:self];if(self.window)[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];}
-(void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];}
-(void)keyboard:(NSNotification*)n{
    if(!self.window)return;
    CGRect rect=[self.superview convertRect:[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue] fromView:nil];
    CGFloat overlap=MAX(0,CGRectGetMaxY(self.superview.bounds)-CGRectGetMinY(rect)-self.superview.safeAreaInsets.bottom);
    self.bottom.constant=-overlap;
    NSTimeInterval duration=[n.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    [UIView animateWithDuration:duration animations:^{[self.superview layoutIfNeeded];} completion:nil];
}
@end
static UILabel* AuthLabel(NSString* title,CGFloat size,UIFontWeight weight,UIColor* tint){UILabel* l=[UILabel new];l.text=title;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=tint;l.numberOfLines=0;l.adjustsFontForContentSizeCategory=YES;return l;}
UIStackView* AniAuthForm(UIViewController* owner,NSString* title,NSString* subtitle,NSString* symbol){
    owner.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    owner.navigationItem.title=title;owner.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    UIView* root=owner.view;root.backgroundColor=[UIColor colorWithRed:.055 green:.036 blue:.12 alpha:1];
    AniSnowView* snow=[[AniSnowView alloc] initWithFrame:CGRectZero];snow.userInteractionEnabled=NO;snow.translatesAutoresizingMaskIntoConstraints=NO;[root addSubview:snow];
    [NSLayoutConstraint activateConstraints:@[[snow.topAnchor constraintEqualToAnchor:root.topAnchor],[snow.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],[snow.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],[snow.trailingAnchor constraintEqualToAnchor:root.trailingAnchor]]];
    AniAuthScroll* scroll=[AniAuthScroll new];scroll.translatesAutoresizingMaskIntoConstraints=NO;scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeInteractive;scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;scroll.alwaysBounceVertical=YES;[root addSubview:scroll];UILayoutGuide* safe=root.safeAreaLayoutGuide;scroll.bottom=[scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor];
    [NSLayoutConstraint activateConstraints:@[[scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],scroll.bottom,[scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor]]];
    UIStackView* stack=[UIStackView new];stack.axis=UILayoutConstraintAxisVertical;stack.spacing=10;stack.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:stack];UILayoutGuide* content=scroll.contentLayoutGuide,*frame=scroll.frameLayoutGuide;
    NSLayoutConstraint* width=[stack.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-40];width.priority=UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[[stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:24],[stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-24],[stack.centerXAnchor constraintEqualToAnchor:frame.centerXAnchor],[content.widthAnchor constraintEqualToAnchor:frame.widthAnchor],[stack.widthAnchor constraintLessThanOrEqualToConstant:440],[stack.widthAnchor constraintLessThanOrEqualToAnchor:frame.widthAnchor constant:-32],width]];
    UIImageView* icon=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];icon.tintColor=[UIColor colorWithRed:.85 green:.70 blue:1 alpha:1];icon.contentMode=UIViewContentModeScaleAspectFit;[icon.widthAnchor constraintEqualToConstant:30].active=YES;[icon.heightAnchor constraintEqualToConstant:30].active=YES;
    UIView* badge=[UIView new];AniStyleCard(badge,22);badge.translatesAutoresizingMaskIntoConstraints=NO;[badge addSubview:icon];icon.translatesAutoresizingMaskIntoConstraints=NO;[NSLayoutConstraint activateConstraints:@[[badge.heightAnchor constraintEqualToConstant:54],[badge.widthAnchor constraintEqualToConstant:54],[icon.centerXAnchor constraintEqualToAnchor:badge.centerXAnchor],[icon.centerYAnchor constraintEqualToAnchor:badge.centerYAnchor]]];
    UILabel* brand=AuthLabel(@"ANIDELUX",15,UIFontWeightSemibold,[UIColor colorWithRed:.84 green:.70 blue:1 alpha:1]);UILabel* heading=AuthLabel(title,28,UIFontWeightBold,UIColor.whiteColor);UILabel* message=AuthLabel(subtitle,15,UIFontWeightRegular,[UIColor colorWithRed:.85 green:.79 blue:.94 alpha:1]);
    UIStackView* row=[[UIStackView alloc] initWithArrangedSubviews:@[badge,brand]];row.spacing=12;row.alignment=UIStackViewAlignmentCenter;
    [stack addArrangedSubview:row];[stack addArrangedSubview:heading];[stack addArrangedSubview:message];[stack setCustomSpacing:21 afterView:message];return stack;
}
void AniAuthField(UIStackView* stack,TextErrorField* wrapper,NSString* icon){
    UITextField* f=wrapper.field;NSString* hint=f.placeholder?:@"";
    f.attributedPlaceholder=[[NSAttributedString alloc] initWithString:hint attributes:@{NSForegroundColorAttributeName:[UIColor colorWithRed:.83 green:.77 blue:.92 alpha:1]}];
    f.font=[UIFont systemFontOfSize:16 weight:UIFontWeightMedium];f.textColor=UIColor.whiteColor;f.tintColor=[UIColor colorWithRed:.82 green:.67 blue:1 alpha:1];f.backgroundColor=UIColor.clearColor;f.textAlignment=NSTextAlignmentLeft;f.layer.borderColor=UIColor.clearColor.CGColor;f.layer.cornerRadius=25;f.accessibilityLabel=hint;
    UIImageView* iv=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:icon]];iv.tintColor=[UIColor colorWithRed:.84 green:.73 blue:1 alpha:1];iv.contentMode=UIViewContentModeCenter;UIView* left=[[UIView alloc] initWithFrame:CGRectMake(0,0,45,48)];iv.frame=CGRectMake(10,0,26,48);[left addSubview:iv];f.leftView=left;f.leftViewMode=UITextFieldViewModeAlways;
    wrapper.label.textColor=[UIColor colorWithRed:1 green:.67 blue:.76 alpha:1];wrapper.label.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];wrapper.label.adjustsFontSizeToFitWidth=YES;
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:NO];glass.layer.cornerRadius=25;glass.userInteractionEnabled=NO;glass.translatesAutoresizingMaskIntoConstraints=NO;[wrapper insertSubview:glass atIndex:0];[NSLayoutConstraint activateConstraints:@[[glass.leadingAnchor constraintEqualToAnchor:f.leadingAnchor],[glass.trailingAnchor constraintEqualToAnchor:f.trailingAnchor],[glass.topAnchor constraintEqualToAnchor:f.topAnchor],[glass.bottomAnchor constraintEqualToAnchor:f.bottomAnchor],[wrapper.heightAnchor constraintEqualToConstant:76]]];[stack addArrangedSubview:wrapper];
}
void AniAuthButton(UIStackView* stack,UIButton* button,NSString* title,NSString* icon,BOOL primary){
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:YES];glass.layer.cornerRadius=26;
    button.translatesAutoresizingMaskIntoConstraints=NO;button.layer.cornerRadius=26;button.backgroundColor=primary?[UIColor colorWithRed:.54 green:.31 blue:.85 alpha:.25]:UIColor.clearColor;
    [button setTitle:title forState:UIControlStateNormal];[button setTitleColor:primary?UIColor.whiteColor:[UIColor colorWithRed:.89 green:.81 blue:1 alpha:1] forState:UIControlStateNormal];button.tintColor=[UIColor colorWithRed:.93 green:.88 blue:1 alpha:1];[button setImage:[UIImage systemImageNamed:icon] forState:UIControlStateNormal];button.imageEdgeInsets=UIEdgeInsetsMake(0,-6,0,0);button.titleLabel.font=[UIFont systemFontOfSize:primary?17:15 weight:UIFontWeightSemibold];button.titleLabel.adjustsFontSizeToFitWidth=YES;button.titleLabel.minimumScaleFactor=.75;
    [glass.contentView addSubview:button];[NSLayoutConstraint activateConstraints:@[[glass.heightAnchor constraintEqualToConstant:54],[button.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor],[button.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor],[button.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor],[button.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor]]];[stack addArrangedSubview:glass];
}
