#import <UIKit/UIKit.h>
@interface AniNotificationHistory : UITableViewController
@end
@interface AniNotificationSettings : UITableViewController
@end
@interface AniBadgeSettings : UITableViewController
-(instancetype)initWithProfileID:(long long)profileID own:(BOOL)own;
@end
@interface AniShowcaseSettings : UITableViewController
@end
@interface AniAccountHealth : UITableViewController
@end
