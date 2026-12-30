#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>

NS_ASSUME_NONNULL_BEGIN
// Immutable neural depth snapshot; at most one snapshot is retained by the player.
@interface AniDepthSnapshot : NSObject
@property(nonatomic,readonly,strong) CIImage* depthImage;
@property(nonatomic,readonly) float inverseRange;
-(instancetype)initWithImage:(CIImage*)depth inverseRange:(float)inverseRange;
@end
// Own, unprotected playback only; inference on a dedicated serial queue.
// No other app capture or network requests.
@interface AniDepthRelight : NSObject
+ (BOOL)bundledModelAvailable;
- (instancetype)initWithModelURL:(nullable NSURL*)url;
- (nullable AniDepthSnapshot*)estimateDepth:(CIImage*)source context:(CIContext*)context inferenceTime:(CFTimeInterval*)elapsed error:(NSError* _Nullable * _Nullable)error;
- (nullable CIImage*)applySnapshot:(AniDepthSnapshot*)snapshot toFrame:(CIImage*)source confidence:(float)confidence error:(NSError* _Nullable * _Nullable)error;
- (nullable CIImage*)relightFrame:(CIImage*)source
                         context:(CIContext*)context
                       inferenceTime:(CFTimeInterval*)elapsed
                           error:(NSError* _Nullable * _Nullable)error;
@end
NS_ASSUME_NONNULL_END
