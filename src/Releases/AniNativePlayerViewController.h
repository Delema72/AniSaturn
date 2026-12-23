#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>

@interface AniNativePlayerViewController : UIViewController
@property(nonatomic,strong) AVPlayer* player;
@property(nonatomic,copy) NSArray<NSString*>* qualityChoices;
@property(nonatomic,copy) NSArray<NSDictionary*>* episodeChoices;
@property(nonatomic,readonly) AVPlayerLayer* playerLayer;
@property(nonatomic,copy) void (^actionHandler)(NSString* action);
@property(nonatomic,copy) void (^seekHandler)(double fraction);
@property(nonatomic,copy) void (^doubleTapHandler)(NSInteger direction);
-(void)configureTitle:(NSString*)title episode:(NSString*)episode quality:(NSString*)quality speed:(float)speed previous:(BOOL)previous next:(BOOL)next autoNext:(BOOL)autoNext;
-(void)updateTime:(double)time duration:(double)duration playing:(BOOL)playing loading:(BOOL)loading openingAvailable:(BOOL)openingAvailable;
-(void)configureOpeningStart:(double)start end:(double)end;
-(void)flashSeek:(NSInteger)seconds;
-(void)toggleVideoFit;
-(void)showControls;
-(void)setPiPActive:(BOOL)active;
@end
