#import <UIKit/UIKit.h>
#import "LibanixartApi.h"
@interface AniShowcaseView : UIStackView
-(void)showProfile:(anixart::Profile::Ptr)profile raw:(NSDictionary*)raw badges:(NSDictionary*)badges section:(NSInteger)section own:(BOOL)own openRelease:(void(^)(anixart::Release::Ptr))openRelease openAll:(void(^)(void))openAll;
@end
