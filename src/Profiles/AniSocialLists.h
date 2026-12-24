#import <UIKit/UIKit.h>
#import "LibanixartApi.h"
typedef NS_ENUM(NSInteger,AniSocialListKind){AniSocialListLogins,AniSocialListVideos,AniSocialListBlocked,AniSocialListReleaseVideos};
@interface AniSocialLists : UITableViewController
-(instancetype)initWithProfileID:(anixart::ProfileID)ident kind:(AniSocialListKind)kind;
-(instancetype)initWithReleaseID:(anixart::ReleaseID)ident;
@end
