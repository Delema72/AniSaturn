#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>

// Native playback always remains underneath the optional GPU overlay.
// HLS and progressive media can use FX when an actual unprotected decoded
// pixel buffer is available. Audio gain >100% still needs a working audio tap.
@interface AniCinemaProcessing : NSObject
@property(nonatomic,readonly) BOOL canBoost;
@property(nonatomic,readonly) BOOL canEnhance;
@property(nonatomic,readonly) BOOL canRelight;
@property(nonatomic,readonly) BOOL canPiperSR;
@property(nonatomic,readonly) BOOL canAnime4K;
@property(nonatomic,readonly) double spatialSRMilliseconds;
@property(nonatomic,readonly) float gain;
@property(nonatomic,readonly) NSInteger enhancementMode;
@property(nonatomic,readonly) NSInteger selectedEnhancementMode;
@property(nonatomic,readonly,copy) NSString* enhancementStatus;
@property(nonatomic,readonly) BOOL hybridDepthApplied;
@property(nonatomic,readonly) BOOL displayingEnhancedFrame;
@property(nonatomic,readonly) BOOL neuralFrameApplied;
@property(nonatomic,readonly,strong) UIView* enhancedView;
@property(nonatomic,readonly,strong,nullable) UIColor* ambientColor;
-(void)preparePlayer:(AVPlayer*)player;
-(float)setRequestedGain:(float)gain;
-(void)setEnhancementMode:(NSInteger)mode completion:(void(^)(BOOL active,NSString* message))completion;
// Call before any display-link guards for hidden player chrome or pause.
-(void)renderFrameAtHostTime:(CFTimeInterval)hostTime;
-(void)setVideoFitFill:(BOOL)fill;
-(void)setRenderingSuspended:(BOOL)suspended;
-(void)invalidateRenderedFrame;
@end

