#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>

NS_ASSUME_NONNULL_BEGIN
// Own asset playback only. Runs on the existing serial frame-processing queue.
// No capture of other apps, no network requests and no frame retention.
@interface AniDepthRelight : NSObject
+ (BOOL)bundledModelAvailable;
- (instancetype)initWithModelURL:(nullable NSURL*)url;
- (nullable CIImage*)relightFrame:(CIImage*)source
                         context:(CIContext*)context
                       inferenceTime:(CFTimeInterval*)elapsed
                           error:(NSError* _Nullable * _Nullable)error;
@end
NS_ASSUME_NONNULL_END
