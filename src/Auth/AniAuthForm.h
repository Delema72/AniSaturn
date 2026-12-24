#import <UIKit/UIKit.h>
@class TextErrorField;
UIStackView* AniAuthForm(UIViewController* owner,NSString* title,NSString* subtitle,NSString* symbol);
void AniAuthField(UIStackView* stack,TextErrorField* wrapper,NSString* icon);
void AniAuthButton(UIStackView* stack,UIButton* button,NSString* title,NSString* icon,BOOL primary);
