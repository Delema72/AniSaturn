#import <UIKit/UIKit.h>
@interface AniContinueBanner : UIView
-(instancetype)initWithHost:(UIViewController*)host;
@property(nonatomic,weak) UIViewController* host;
@property(nonatomic,readonly) CGFloat preferredHeight;
-(void)refresh;
@end
