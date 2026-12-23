//
// PlayerController - native AniSaturn playback.
// Original project: Toilettrauma, 2024.
//
#import <UIKit/UIKit.h>
#import <AVKit/AVKit.h>
#import "LibanixartApi.h"

FOUNDATION_EXPORT NSString* const AniHistoryDidChangeNotification;

@interface PlayerController : NSObject <AVPictureInPictureControllerDelegate>
@property(nonatomic,readonly,getter=getPlayer) UIViewController* player;
-(void)setEpisodePositions:(NSArray<NSNumber*>*)positions;
-(void)setPlaybackType:(anixart::EpisodeTypeID)type typeName:(NSString*)typeName sourceName:(NSString*)sourceName;
+(NSDictionary*)mostRecentWatch;
+(NSDictionary*)recentWatchForRelease:(anixart::ReleaseID)release;
+(void)openWatch:(NSDictionary*)watch from:(UIViewController*)host autoplay:(BOOL)autoplay;
-(void)setEpisodeNames:(NSDictionary<NSNumber*,NSString*>*)names;
-(void)playWithReleaseID:(anixart::ReleaseID)release_id sourceID:(anixart::EpisodeSourceID)source_id position:(long)position autoShow:(BOOL)auto_show completion:(void(^)(BOOL errored))completion_handler;
-(void)playWithURL:(NSURL*)url;
-(UIViewController*)getPlayer;
-(void)flushHistory;
+(NSTimeInterval)savedPositionForReleaseID:(anixart::ReleaseID)release sourceID:(anixart::EpisodeSourceID)source position:(long)position;
+(BOOL)hasPlayedReleaseID:(anixart::ReleaseID)release sourceID:(anixart::EpisodeSourceID)source position:(long)position;
+(instancetype)sharedInstance;
@end
