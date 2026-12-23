#import <AVFoundation/AVFoundation.h>

// File-based processing only: AVPlayer cannot apply audio taps or video
// compositions to every streaming format. Never pretend that a gain or FX is active.
@interface AniCinemaProcessing : NSObject
@property(nonatomic,readonly) BOOL canBoost;
@property(nonatomic,readonly) BOOL canEnhance;
@property(nonatomic,readonly) float gain;
@property(nonatomic,readonly) NSInteger enhancementMode;
-(void)preparePlayer:(AVPlayer*)player;
-(float)setRequestedGain:(float)gain;
-(void)setEnhancementMode:(NSInteger)mode completion:(void(^)(BOOL active,NSString* message))completion;
@end
