#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Authenticated account requests use the app's active account and selected API host.
// No credentials are sent to arbitrary URLs, no redirects and no cache.
typedef void (^AniAccountReply)(NSDictionary* _Nullable);
void AniAccountRequest(NSString* path, NSDictionary* _Nullable body, AniAccountReply completion);
NSString* AniText(id _Nullable value);
NSDictionary* AniDict(id _Nullable value);
NSArray* AniArray(id _Nullable value);
BOOL AniBool(id _Nullable value);
NS_ASSUME_NONNULL_END
