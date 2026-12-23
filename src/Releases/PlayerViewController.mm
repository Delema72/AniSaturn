//
//  PlayerViewController.mm
//  iOSAnixart
//  Created by Toilettrauma on 07.10.2024.
//  Updated for AniSaturn's iOS player.
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>
#import <UIKit/UIKit.h>
#import "PlayerViewController.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "AppDataController.h"
#import "AniNativePlayerViewController.h"
#import "EpisodeSelectViewController.h"
#include <algorithm>
#include <cmath>
#include <cstdlib>
#include "AniOpeningTiming.hpp"
#import <CoreVideo/CoreVideo.h>
#include <string>
#include <unordered_map>

using StreamMap = std::unordered_map<std::string, std::string>;
static NSString* const QualityKey = @"selected_video_quality";
static NSString* const NextKey = @"player_auto_next";
static NSString* const SpeedKey = @"player_speed";
static NSString* const SkipKey = @"player_skip_seconds";
static NSString* const OpeningRecognitionKey = @"ani.opening.local-recognition";
static NSString* const OpeningLookupKey = @"ani.opening.catalog";
NSString* const AniHistoryDidChangeNotification = @"AniSaturnHistoryDidChange";
static void* AniItemStatusContext = &AniItemStatusContext;

static int64_t accountID(void) { return static_cast<int64_t>([[AppDataController sharedInstance] getMyProfileID]); }
static NSString* progressKey(int64_t profile, anixart::ReleaseID release, anixart::EpisodeSourceID source, long position) {
    return [NSString stringWithFormat:@"ani.progress.v1.%lld.%lld.%lld.%ld",(long long)profile,(long long)static_cast<int64_t>(release),(long long)static_cast<int64_t>(source),position];
}
static NSString* recentWatchKey(int64_t profile){return [NSString stringWithFormat:@"ani.recent.watch.%lld",(long long)profile];}
static NSString* pendingHistoryKey(int64_t profile) { return [NSString stringWithFormat:@"ani.pending-history.v1.%lld",(long long)profile]; }
static NSDictionary* savedProgress(int64_t profile,anixart::ReleaseID release,anixart::EpisodeSourceID source,long position) {
    return [[NSUserDefaults standardUserDefaults] dictionaryForKey:progressKey(profile,release,source,position)];
}

static NSURL* streamURL(const std::string& value) {
    if (value.empty()) return nil;
    NSString* str = [[NSString alloc] initWithBytes:value.data() length:value.size() encoding:NSUTF8StringEncoding];
    NSURL* url = str ? [NSURL URLWithString:str] : nil;
    NSString* scheme = url.scheme.lowercaseString;
    if (!url.host.length || (![scheme isEqualToString:@"https"] && ![scheme isEqualToString:@"http"])) return nil;
    return url;
}

static NSInteger qualityNumber(NSString* key) {
    // Provider labels may contain p, auto, HD or other non-numeric text.
    if (!key.length) return 0;
    NSScanner* scanner = [NSScanner scannerWithString:key];
    NSInteger value = 0;
    [scanner scanInteger:&value];
    return MAX(0, value);
}

static NSString* preferredQuality(void) {
    NSString* q = [[NSUserDefaults standardUserDefaults] stringForKey:QualityKey];
    return q.length ? q : @"720";
}

static NSString* chooseQuality(NSDictionary<NSString*,NSURL*>* streams) {
    NSString* pref = preferredQuality();
    if (streams[pref]) return pref;
    NSArray* sorted = [[streams allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString* a, NSString* b) {
        NSInteger qa = qualityNumber(a), qb = qualityNumber(b);
        if (qa != qb) return qa > qb ? NSOrderedAscending : NSOrderedDescending;
        return [a compare:b options:NSNumericSearch];
    }];
    for (NSString* key in sorted) {
        if (qualityNumber(key) == qualityNumber(pref) && qualityNumber(pref) > 0) return key;
    }
    return sorted.firstObject;
}

static NSString* openingNormalizedTitle(id value) {
    if(![value isKindOfClass:NSString.class])return @"";
    NSString* folded=[(NSString*)value stringByFoldingWithOptions:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch locale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
    return [[folded componentsSeparatedByCharactersInSet:[NSCharacterSet.alphanumericCharacterSet invertedSet]] componentsJoinedByString:@""].lowercaseString;
}
static NSDictionary* openingJSON(NSData* data) {
    if(!data.length)return nil;
    id result=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    return [result isKindOfClass:NSDictionary.class]?result:nil;
}
static BOOL openingNumeric(id x) {
    return [x isKindOfClass:NSNumber.class]&&std::isfinite([x doubleValue]);
}
static NSString* openingClock(double value) {
    long v=(long)floor(value);
    return [NSString stringWithFormat:@"%02ld:%02ld",v/60,v%60];
}
static double openingParseTime(NSString* value) {
    NSString* v=[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSArray<NSString*>* parts=[v componentsSeparatedByString:@":"];
    if(!parts.count||parts.count>3||!v.length)return NAN;
    double seconds=0;
    for(NSUInteger i=0;i<parts.count;i++){
        NSScanner* scanner=[NSScanner scannerWithString:parts[i]];
        scanner.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        double part=0;
        if(![scanner scanDouble:&part]||!scanner.isAtEnd||!std::isfinite(part)||part<0||(i>0&&part>=60)||(i+1<parts.count&&floor(part)!=part))return NAN;
        seconds=seconds*60+part;
    }
    return seconds;
}
static BOOL openingChapterTitle(NSString* title) {
    NSString* t=openingNormalizedTitle(title);
    return [@[@"op",@"opening",@"openingcredits",@"openingtheme",@"опенинг",@"заставка",@"オープニング"] containsObject:t];
}

static BOOL scanOpeningPixelBuffer(CVPixelBufferRef buffer, ani_opening::Frame& result) {
    if(!buffer||CVPixelBufferLockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly)!=kCVReturnSuccess)return NO;
    OSType format=CVPixelBufferGetPixelFormatType(buffer);
    BOOL planar=(format==kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange||format==kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)&&CVPixelBufferGetPlaneCount(buffer)>0;
    BOOL bgra=format==kCVPixelFormatType_32BGRA;
    const uint8_t* bytes=(const uint8_t*)(planar?CVPixelBufferGetBaseAddressOfPlane(buffer,0):CVPixelBufferGetBaseAddress(buffer));
    size_t w=planar?CVPixelBufferGetWidthOfPlane(buffer,0):CVPixelBufferGetWidth(buffer);
    size_t h=planar?CVPixelBufferGetHeightOfPlane(buffer,0):CVPixelBufferGetHeight(buffer);
    size_t stride=planar?CVPixelBufferGetBytesPerRowOfPlane(buffer,0):CVPixelBufferGetBytesPerRow(buffer);
    uint8_t grid[81]={};
    BOOL ok=bytes&&w>=24&&h>=24&&(planar||bgra)&&stride>=w*(bgra?4:1);
    if(ok){
        // Central region ignores borders and most subtitle area; average 3x3 taps per cell.
        for(int gy=0;gy<9;gy++)for(int gx=0;gx<9;gx++){
            unsigned sum=0;
            for(int sy=0;sy<3;sy++)for(int sx=0;sx<3;sx++){
                size_t x=std::min(w-1,(size_t)(w*(.10+.80*(gx+(sx+.5)/3)/9.0)));
                size_t y=std::min(h-1,(size_t)(h*(.08+.76*(gy+(sy+.5)/3)/9.0)));
                const uint8_t* pixel=bytes+y*stride+x*(bgra?4:1);
                sum+=planar?pixel[0]:(29*pixel[0]+150*pixel[1]+77*pixel[2])>>8;
            }
            grid[gy*9+gx]=uint8_t(sum/9);
        }
        ok=ani_opening::fingerprint(grid,result);
    }
    CVPixelBufferUnlockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly);return ok;
}

@interface PlayerController () {
    std::vector<ani_opening::Sample> _fingerprintObserved;
    std::vector<ani_opening::Sample> _fingerprintRecent;
    std::vector<ani_opening::Template> _fingerprintTemplates;
    double _fingerprintLastSample;
    BOOL _fingerprintLearned;
    size_t _fingerprintEvaluatedAtCount;
}
@property(nonatomic) anixart::ReleaseID release_id;
@property(nonatomic) anixart::EpisodeSourceID source_id;
@property(nonatomic) long source_position;
@property(nonatomic,strong) LibanixartApi* api_proxy;
@property(nonatomic,strong) NSDictionary<NSString*,NSURL*>* streams;
@property(nonatomic,copy) NSString* selected_quality;
@property(nonatomic,strong) NSURL* selected_stream_url;
@property(nonatomic,strong) AniNativePlayerViewController* player_view_controller;
@property(nonatomic,strong) AVPictureInPictureController* pipController;
@property(nonatomic,strong) NSArray<NSNumber*>* pending_positions;
@property(nonatomic,strong) NSDictionary<NSNumber*,NSString*>* pending_names;
@property(nonatomic) anixart::EpisodeTypeID pending_type;
@property(nonatomic) anixart::EpisodeTypeID current_type;
@property(nonatomic,copy) NSString* pending_type_name;
@property(nonatomic,copy) NSString* pending_source_name;
@property(nonatomic,copy) NSString* type_name;
@property(nonatomic,copy) NSString* source_name;
@property(nonatomic,strong) NSDictionary<NSNumber*,NSString*>* names;
@property(nonatomic,copy) NSString* releaseTitle;
@property(nonatomic,strong) AVPlayer* observedPlayer;
@property(nonatomic,strong) AVPlayerItem* observedItem;
@property(nonatomic,strong) id periodicObserver;
@property(nonatomic) BOOL preparingItem;
@property(nonatomic) NSUInteger streamWatchGeneration;
@property(nonatomic) double streamLastMovementAt;
@property(nonatomic) double streamLastPosition;
@property(nonatomic) BOOL playbackWanted;
@property(nonatomic) NSInteger fallbackCount;
@property(nonatomic,strong) NSMutableSet<NSString*>* attemptedStreams;
@property(nonatomic) BOOL statusHandled;
@property(nonatomic) BOOL playWhenReady;
@property(nonatomic) BOOL seeking;
@property(nonatomic) BOOL hasPlayed;
@property(nonatomic) BOOL historyQueued;
@property(nonatomic) BOOL historyBusy;
@property(nonatomic) BOOL finishedEpisode;
@property(nonatomic) double openingStart;
@property(nonatomic) double openingEnd;
@property(nonatomic) double openingDuration;
@property(nonatomic) BOOL openingSkipped;
@property(nonatomic) NSUInteger openingGeneration;
@property(nonatomic) BOOL openingChapterRequested;
@property(nonatomic) BOOL openingDatabaseRequested;
@property(nonatomic) BOOL openingManual;
@property(nonatomic) BOOL openingCatalog;
@property(nonatomic) BOOL openingInferred;
@property(nonatomic,strong) AVPlayerItemVideoOutput* openingOutput;
@property(nonatomic) BOOL openingOutputRequested;
@property(nonatomic,weak) AVPlayerItem* openingOutputItem;
@property(nonatomic,copy) NSString* openingFingerprintLoadedKey;
@property(nonatomic) double pendingManualOpeningStart;
@property(nonatomic) BOOL hasManualOpeningStart;
@property(nonatomic,copy) NSString* openingOrigin;
@property(nonatomic,strong) NSURLSessionDataTask* openingTask;
@property(nonatomic,strong) NSURLSessionDataTask* openingIdentityTask;
@property(nonatomic) NSUInteger releaseIdentityGeneration;
@property(nonatomic) NSInteger openingMALID;
@property(nonatomic) NSInteger releaseEpisodeCount;
@property(nonatomic,copy) NSString* openingOriginalTitle;
@property(nonatomic,copy) NSString* openingYear;
@property(nonatomic) int64_t playbackProfile;
@property(nonatomic) CMTime resumeTime;
@property(nonatomic) double lastSavedAt;
@property(nonatomic) double previousTime;
@property(nonatomic) NSTimeInterval lastSyncAttempt;

@property(nonatomic,strong) NSArray<NSNumber*>* positions;
@property(nonatomic,strong) id end_observer;
@property(nonatomic,strong) id failure_observer;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) BOOL loading;
@property(nonatomic) BOOL pip_active;
@property(nonatomic) BOOL restored_pip;
@property(nonatomic) float speed;
@property(nonatomic) NSInteger skip;
-(void)loadEpisodeAt:(long)position completion:(void(^)(BOOL errored))completion;
-(void)showFailureForPosition:(long)position;
-(void)replaceStream:(NSURL*)url time:(CMTime)time play:(BOOL)play;
-(void)refreshChrome;
-(void)watchStream:(AVPlayerItem*)item generation:(NSUInteger)generation;
-(void)streamFailed:(AVPlayerItem*)item;
-(void)selectQuality:(NSString*)label;
-(void)selectSpeed:(float)speed;
-(void)saveProgress:(BOOL)force;
-(void)tick;
-(void)queueHistory;
-(void)closePlayer;
-(void)handleAction:(NSString*)action;
-(void)seekTo:(double)target;
-(void)seekTo:(double)target exact:(BOOL)exact;
-(void)showEpisodeOptions;
-(void)showSubtitleOptions;
-(void)showOpeningOptions;
-(void)showManualOpeningOptions;
-(void)clearOpeningForItem;
-(void)resolveOpeningForItem:(AVPlayerItem*)item;
-(void)resolveOpeningIdentity;
-(void)fetchCatalogOpeningForItem:(AVPlayerItem*)item duration:(double)duration;
-(void)setOpeningStart:(double)start end:(double)end duration:(double)duration origin:(NSString*)origin manual:(BOOL)manual catalog:(BOOL)catalog;
-(void)skipKnownOpening;
-(void)detachOpeningOutput;
-(void)sampleOpeningForItem:(AVPlayerItem*)item time:(double)time duration:(double)duration;
-(NSString*)openingFingerprintKey;
-(void)loadOpeningTemplates;
-(void)saveOpeningTemplate:(const ani_opening::Template&)value;
-(NSString*)openingRecordKey;
-(void)persistManualOpeningStart:(double)start end:(double)end duration:(double)duration;
-(void)prepareReadyItem:(AVPlayerItem*)item;
-(NSNumber*)positionOffset:(NSInteger)offset;
-(void)moveEpisode:(NSInteger)offset;
-(void)showPlayerOptions;
-(void)showQualityOptions;
-(void)showSpeedOptions;
-(void)showSkipOptions;
-(void)seekBy:(NSTimeInterval)seconds;
@end

@implementation PlayerController

-(instancetype)init {
    self = [super init];
    if (self) {
        _release_id = static_cast<anixart::ReleaseID>(-1);
        _source_id = static_cast<anixart::EpisodeSourceID>(-1);
        _source_position = -1;
        _api_proxy = [LibanixartApi sharedInstance];
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{NextKey:@YES, SpeedKey:@1.0, SkipKey:@10, OpeningRecognitionKey:@YES, OpeningLookupKey:@YES}];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onForeground:) name:UIApplicationDidBecomeActiveNotification object:nil];
    }
    return self;
}

-(void)setEpisodePositions:(NSArray<NSNumber*>*)positions {
    _pending_positions = [positions copy];
}
-(void)setPlaybackType:(anixart::EpisodeTypeID)type typeName:(NSString*)typeName sourceName:(NSString*)sourceName {
    _pending_type=type;_pending_type_name=typeName;_pending_source_name=sourceName;
}
+(NSDictionary*)mostRecentWatch {
    NSDictionary* all=[NSUserDefaults.standardUserDefaults dictionaryForKey:recentWatchKey(accountID())];NSDictionary* best=nil;
    for(NSDictionary* value in all.allValues){if(!best||[value[@"date"] doubleValue]>[best[@"date"] doubleValue])best=value;}
    return best;
}
+(NSDictionary*)recentWatchForRelease:(anixart::ReleaseID)release{
    return [NSUserDefaults.standardUserDefaults dictionaryForKey:recentWatchKey(accountID())][[NSString stringWithFormat:@"%lld",(long long)static_cast<int64_t>(release)]];
}
+(void)openWatch:(NSDictionary*)record from:(UIViewController*)host autoplay:(BOOL)autoplay{
    if(!record||!host.navigationController)return;
    anixart::ReleaseID release=static_cast<anixart::ReleaseID>([record[@"release"] longLongValue]);
    anixart::EpisodeTypeID type=static_cast<anixart::EpisodeTypeID>([record[@"type"] longLongValue]);
    anixart::EpisodeSourceID source=static_cast<anixart::EpisodeSourceID>([record[@"source"] longLongValue]);
    EpisodeSelectViewController* vc=[[EpisodeSelectViewController alloc] initWithReleaseID:release typeID:type typeName:record[@"typeName"]?:@"" sourceID:source sourceName:record[@"sourceName"]?:@""];
    if(autoplay)[vc setAutoPlayPosition:[record[@"position"] longValue]];
    [host.navigationController pushViewController:vc animated:YES];
}
-(void)setEpisodeNames:(NSDictionary<NSNumber*,NSString*>*)names { _pending_names=[names copy]; }
+(NSTimeInterval)savedPositionForReleaseID:(anixart::ReleaseID)release sourceID:(anixart::EpisodeSourceID)source position:(long)position {
    NSDictionary* record=savedProgress(accountID(),release,source,position);
    if([record[@"completed"] boolValue])return 0;
    double time=[record[@"time"] doubleValue], duration=[record[@"duration"] doubleValue];
    if(!std::isfinite(time)||time<0)return 0;
    if(duration>0&&time>=duration-8)return 0;
    return time;
}
+(BOOL)hasPlayedReleaseID:(anixart::ReleaseID)release sourceID:(anixart::EpisodeSourceID)source position:(long)position {
    return [savedProgress(accountID(),release,source,position)[@"started"] boolValue];
}
-(void)onBackground:(NSNotification*)n { [self saveProgress:YES]; }
-(void)onForeground:(NSNotification*)n { [self flushHistory]; [self refreshChrome]; }
-(void)removeObservers {
    ++_streamWatchGeneration;[self detachOpeningOutput];
    if(_observedItem) { [_observedItem removeObserver:self forKeyPath:@"status" context:AniItemStatusContext]; _observedItem=nil; }
    if(_periodicObserver && _observedPlayer) [_observedPlayer removeTimeObserver:_periodicObserver];
    _periodicObserver=nil;_observedPlayer=nil;
    if (_end_observer) [[NSNotificationCenter defaultCenter] removeObserver:_end_observer];
    if (_failure_observer) [[NSNotificationCenter defaultCenter] removeObserver:_failure_observer];
    _end_observer = nil;
    _failure_observer = nil;
}
-(UIViewController*)topController {
    UIWindow* window = nil;
    for (UIScene* scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive || ![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow* candidate in ((UIWindowScene*)scene).windows) {
            if (candidate.isKeyWindow) { window = candidate; break; }
        }
        if (window) break;
    }
    UIViewController* top = window.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    return top;
}
-(void)showViewController:(UIViewController*)controller {
    UIViewController* top = [self topController];
    if (top && controller && top != controller && !controller.presentingViewController) {
        [top presentViewController:controller animated:YES completion:nil];
    }
}

-(AniNativePlayerViewController*)newNativeView {
    AniNativePlayerViewController* vc=[AniNativePlayerViewController new];
    __weak PlayerController* weakSelf=self;
    vc.actionHandler=^(NSString* action){[weakSelf handleAction:action];};
    vc.seekHandler=^(double fraction){PlayerController* owner=weakSelf; if(!owner)return; double duration=CMTimeGetSeconds(owner->_player_view_controller.player.currentItem.duration); if(std::isfinite(duration)&&duration>0)[owner seekTo:fraction*duration];};
    vc.doubleTapHandler=^(NSInteger direction){PlayerController* owner=weakSelf; if(!owner)return; [owner seekBy:direction*owner->_skip]; [owner->_player_view_controller flashSeek:direction*owner->_skip];};
    return vc;
}
-(void)playWithReleaseID:(anixart::ReleaseID)release_id sourceID:(anixart::EpisodeSourceID)source_id position:(long)position autoShow:(BOOL)auto_show completion:(void(^)(BOOL errored))completion_handler {
    [self saveProgress:YES];
    if(_pipController.isPictureInPictureActive) [_pipController stopPictureInPicture];
    _pipController.delegate=nil;_pipController=nil;
    [_player_view_controller.player pause]; _player_view_controller.player=nil;
    [self removeObservers];
    if(_player_view_controller.presentingViewController) [_player_view_controller dismissViewControllerAnimated:NO completion:nil];
    [self clearOpeningForItem];[_openingIdentityTask cancel];_openingIdentityTask=nil;NSUInteger identity=++_releaseIdentityGeneration;
    _openingMALID=0;_releaseEpisodeCount=0;_openingOriginalTitle=nil;_openingYear=nil;
    _release_id=release_id;_source_id=source_id;_source_position=position;
    _playbackProfile=accountID();_releaseTitle=@"Anidelux";
    _positions=_pending_positions?:@[];_pending_positions=nil;_names=_pending_names?:@{};_pending_names=nil;
    _current_type=_pending_type;_type_name=_pending_type_name;_source_name=_pending_source_name;_pending_type=static_cast<anixart::EpisodeTypeID>(0);_pending_type_name=nil;_pending_source_name=nil;
    _pip_active=NO;_restored_pip=NO;_hasPlayed=NO;_historyQueued=NO;_finishedEpisode=NO;_openingSkipped=NO;
    _speed=[[NSUserDefaults standardUserDefaults] floatForKey:SpeedKey];
    if(_speed<.5f||_speed>2.f)_speed=1.f;
    _skip=[[NSUserDefaults standardUserDefaults] integerForKey:SkipKey];if(_skip!=5&&_skip!=10&&_skip!=15&&_skip!=30)_skip=10;
    _player_view_controller=[self newNativeView];
    if(auto_show)[self showViewController:_player_view_controller];
    [self loadEpisodeAt:position completion:completion_handler];
    // Fetch existing release metadata for the title; failure does not stop playback.
    __block NSString* title=nil; __block NSString* original=nil; __block NSString* year=nil; __block NSInteger count=0; __block BOOL series=NO;
    anixart::ReleaseID requested=release_id;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api){
        auto info=api->releases().get_release(requested);
        if(info){title=TO_NSSTRING(info->title_ru);original=TO_NSSTRING(info->title_original);year=TO_NSSTRING(info->year);count=info->episodes_total;series=info->category==anixart::Release::Category::Series;}
        return !info;
    } completion:^(BOOL failed){
        if(!failed&&self->_release_id==requested&&self->_releaseIdentityGeneration==identity&&self->_player_view_controller){
            self->_releaseTitle=title;[self refreshChrome];
            if(series&&count>0){self->_openingOriginalTitle=original;self->_openingYear=year;self->_releaseEpisodeCount=count;[self resolveOpeningIdentity];}
        }
    }];
    [self flushHistory];
}
-(void)loadEpisodeAt:(long)position completion:(void(^)(BOOL errored))completion {
    [self saveProgress:YES];
    NSUInteger attempt=++_generation;
    [self clearOpeningForItem];_loading=YES;_preparingItem=NO;_seeking=NO;
    _attemptedStreams=[NSMutableSet new];_fallbackCount=0;
    [_player_view_controller.player pause];
    [self removeObservers];
    [_player_view_controller.player replaceCurrentItemWithPlayerItem:nil];
    _hasPlayed=NO;_historyQueued=NO;_finishedEpisode=NO;_openingSkipped=NO;_previousTime=-1;_lastSavedAt=0;
    _source_position=position;_streams=@{};_selected_quality=nil;
    [self refreshChrome];
    anixart::ReleaseID release = _release_id;
    anixart::EpisodeSourceID source = _source_id;
    __block NSMutableDictionary<NSString*,NSURL*>* resolved = [NSMutableDictionary dictionary];
    // Resolver work can finish late; invalidate it instead of leaving UI waiting forever.
    __weak PlayerController* timeoutOwner=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        PlayerController* owner=timeoutOwner;
        if(!owner||owner->_generation!=attempt||!owner->_loading||!owner->_player_view_controller)return;
        ++owner->_generation;owner->_loading=NO;owner->_preparingItem=NO;owner->_seeking=NO;
        [owner refreshChrome];if(completion)completion(YES);[owner showFailureForPosition:position];
    });
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        auto target = api->episodes().get_episode_target(release, source, static_cast<int32_t>(position));
        if (!target) return YES;
        auto map = self->_api_proxy.parsers->extract_info(target->url);
        for (auto& pair : map) {
            NSString* label = [[NSString alloc] initWithBytes:pair.first.data() length:pair.first.size() encoding:NSUTF8StringEncoding];
            NSURL* url = streamURL(pair.second);
            if (label.length && url) resolved[label] = url;
        }
        return resolved.count == 0;
    } completion:^(BOOL failed) {
        if (attempt != self->_generation || !self->_player_view_controller) return;
        self->_loading = NO;
        if (failed || resolved.count == 0) {
            [self refreshChrome];if (completion) completion(YES);
            [self showFailureForPosition:position];
            return;
        }
        self->_source_position = position;
        self->_streams = [resolved copy];
        self->_selected_quality = chooseQuality(resolved);
        self->_selected_stream_url = self->_streams[self->_selected_quality];
        [NSUserDefaults.standardUserDefaults registerDefaults:@{@"ani.resume.enabled":@YES}];
        double seconds=[NSUserDefaults.standardUserDefaults boolForKey:@"ani.resume.enabled"]?[PlayerController savedPositionForReleaseID:self->_release_id sourceID:self->_source_id position:position]:0;
        [self replaceStream:self->_selected_stream_url time:CMTimeMakeWithSeconds(seconds,600) play:YES];
        if (completion) completion(NO);
    }];
}
-(void)showFailureForPosition:(long)position {
    if (!_player_view_controller)return;
    if(!_player_view_controller.presentingViewController){
        // Presentation animation may still be in flight after a fast failure.
        __weak PlayerController* weakSelf=self;NSUInteger generation=_generation;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,1*NSEC_PER_SEC),dispatch_get_main_queue(),^{PlayerController* owner=weakSelf;if(owner&&generation==owner->_generation&&owner->_player_view_controller.presentingViewController)[owner showFailureForPosition:position];});return;
    }
    if(_player_view_controller.presentedViewController)return;
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Видео недоступно" message:@"Источник не ответил или поток не воспроизводится. Попробуй другое качество, повтори запрос или вернись к списку серий." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Повторить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
        if(position<0&&self->_selected_stream_url){self->_attemptedStreams=[NSMutableSet new];self->_fallbackCount=0;[self replaceStream:self->_selected_stream_url time:kCMTimeZero play:YES];}
        else [self loadEpisodeAt:position completion:nil];
    }]];
    if(_streams.count>1)[alert addAction:[UIAlertAction actionWithTitle:@"Другое качество" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showQualityOptions];});}]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Закрыть" style:UIAlertActionStyleCancel handler:^(UIAlertAction* action) {
        [self closePlayer];
    }]];
    [self showViewController:alert];
}
-(void)replaceStream:(NSURL*)url time:(CMTime)time play:(BOOL)play {
    if(!url||!_player_view_controller) return;
    [self clearOpeningForItem];[self removeObservers];
    AVPlayer* player=_player_view_controller.player;
    if(!player){ player=[AVPlayer new]; _player_view_controller.player=player; }
    [player pause];
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeMoviePlayback options:0 error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    AVPlayerItem* item=[AVPlayerItem playerItemWithURL:url];
    AVMutableMetadataItem* title=[AVMutableMetadataItem new];title.identifier=AVMetadataCommonIdentifierTitle;title.value=_releaseTitle?:@"Anidelux";title.extendedLanguageTag=@"und";item.externalMetadata=@[title];
    player.actionAtItemEnd=AVPlayerActionAtItemEndPause;
    _preparingItem=YES;_statusHandled=NO;_seeking=NO;_playWhenReady=play;_resumeTime=time;_playbackWanted=play;
    if(!_attemptedStreams)_attemptedStreams=[NSMutableSet new];
    if(url.absoluteString)[_attemptedStreams addObject:url.absoluteString];
    _streamLastMovementAt=NSProcessInfo.processInfo.systemUptime;_streamLastPosition=-1;
    [player replaceCurrentItemWithPlayerItem:item];
    _observedItem=item;_observedPlayer=player;
    [item addObserver:self forKeyPath:@"status" options:NSKeyValueObservingOptionInitial|NSKeyValueObservingOptionNew context:AniItemStatusContext];
    __weak PlayerController* weakSelf=self;
    _periodicObserver=[player addPeriodicTimeObserverForInterval:CMTimeMake(1,2) queue:dispatch_get_main_queue() usingBlock:^(CMTime t){[weakSelf tick];}];
    _end_observer=[[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification* note){
        PlayerController* owner=weakSelf;if(!owner||owner->_player_view_controller.player.currentItem!=item)return;owner->_playbackWanted=NO;
        owner->_finishedEpisode=YES;owner->_hasPlayed=YES;[owner queueHistory];[owner saveProgress:YES];[owner refreshChrome];
        if([[NSUserDefaults standardUserDefaults] boolForKey:NextKey])[owner moveEpisode:1];
    }];
    _failure_observer=[[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemFailedToPlayToEndTimeNotification object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification* note){PlayerController* owner=weakSelf;if(owner&&owner->_observedItem==item){[owner saveProgress:YES];[owner streamFailed:item];}}];
    if(!_pipController&&[AVPictureInPictureController isPictureInPictureSupported]){
        _pipController=[[AVPictureInPictureController alloc] initWithPlayerLayer:_player_view_controller.playerLayer];_pipController.delegate=self;
        if(@available(iOS 14.2,*))_pipController.canStartPictureInPictureAutomaticallyFromInline=YES;
    }
    [self refreshChrome];[self tick];[self watchStream:item generation:_streamWatchGeneration];
}
-(void)watchStream:(AVPlayerItem*)item generation:(NSUInteger)generation {
    __weak PlayerController* weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        PlayerController* owner=weakSelf;
        if(!owner||generation!=owner->_streamWatchGeneration||item!=owner->_observedItem||!owner->_player_view_controller)return;
        AVPlayer* p=owner->_player_view_controller.player;double now=NSProcessInfo.processInfo.systemUptime;
        double position=CMTimeGetSeconds(p.currentTime), duration=CMTimeGetSeconds(item.duration);
        BOOL foreground=UIApplication.sharedApplication.applicationState==UIApplicationStateActive||owner->_pip_active;
        BOOL running=owner->_preparingItem||owner->_seeking||(owner->_playbackWanted&&(p.timeControlStatus==AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate||p.rate>0));
        if(!foreground||owner->_finishedEpisode||!running){
            owner->_streamLastMovementAt=now;owner->_streamLastPosition=position;
        }else if(std::isfinite(position)&&fabs(position-owner->_streamLastPosition)>.2){
            owner->_streamLastPosition=position;owner->_streamLastMovementAt=now;
        }
        BOOL nearEnd=std::isfinite(duration)&&duration>0&&std::isfinite(position)&&position>=duration-.5;
        BOOL timedOut=foreground&&!nearEnd&&running&&now-owner->_streamLastMovementAt>22;
        if(item.status==AVPlayerItemStatusFailed||timedOut){[owner streamFailed:item];return;}
        [owner watchStream:item generation:generation];
    });
}
-(void)streamFailed:(AVPlayerItem*)item {
    if(item!=_observedItem||!_player_view_controller)return;
    AVPlayer* p=_player_view_controller.player;
    CMTime time=_preparingItem?_resumeTime:p.currentTime;
    BOOL wants=_preparingItem?_playWhenReady:_playbackWanted;if(!CMTIME_IS_NUMERIC(time))time=kCMTimeZero;
    // A provider can offer several stream URLs. Try at most two genuinely distinct
    // alternatives (lower quality first); never circle between broken URLs.
    NSString* alternative=nil;
    if(_fallbackCount<2){
        NSInteger selected=qualityNumber(_selected_quality);
        NSArray* labels=[[_streams allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString* a,NSString* b){
            NSInteger qa=qualityNumber(a),qb=qualityNumber(b);
            BOOL al=qa>0&&qa<selected,bl=qb>0&&qb<selected;
            if(al!=bl)return al?NSOrderedAscending:NSOrderedDescending;
            if(qa!=qb)return qa>qb?NSOrderedAscending:NSOrderedDescending;
            return [a compare:b];
        }];
        for(NSString* label in labels){
            NSURL* candidate=_streams[label];if(candidate&&candidate.absoluteString&&![_attemptedStreams containsObject:candidate.absoluteString]){alternative=label;break;}
        }
    }
    if(alternative){
        ++_fallbackCount;_selected_quality=alternative;_selected_stream_url=_streams[alternative];
        [self replaceStream:_selected_stream_url time:time play:wants];return;
    }
    // Stop spinner, KVO and watchdog before showing a recoverable failure.
    [self clearOpeningForItem];[self removeObservers];[p pause];[p replaceCurrentItemWithPlayerItem:nil];
    _loading=NO;_preparingItem=NO;_seeking=NO;_playbackWanted=NO;
    [self refreshChrome];[self showFailureForPosition:_source_position];
}
-(void)selectQuality:(NSString*)label {
    NSURL* url=_streams[label];if(!url||_loading)return;
    AVPlayer* p=_player_view_controller.player;
    if([label isEqualToString:_selected_quality]&&p.currentItem)return;
    [self saveProgress:YES];
    CMTime time=_preparingItem?_resumeTime:(p.currentItem?p.currentTime:kCMTimeZero);
    BOOL shouldPlay=_preparingItem?_playWhenReady:(!p.currentItem||p.timeControlStatus!=AVPlayerTimeControlStatusPaused);
    if(p.rate>0)_speed=p.rate;
    _selected_quality=label;_selected_stream_url=url;_attemptedStreams=[NSMutableSet new];_fallbackCount=0;
    [NSUserDefaults.standardUserDefaults setObject:label forKey:QualityKey];
    [self replaceStream:url time:time play:shouldPlay];
}
-(void)selectSpeed:(float)speed {
    BOOL valid=NO;for(NSNumber* n in @[@.5,@.75,@1.0,@1.25,@1.5,@1.75,@2.0])if(fabsf(speed-n.floatValue)<.001f){valid=YES;break;}if(!valid)return;
    _speed=speed;[NSUserDefaults.standardUserDefaults setFloat:_speed forKey:SpeedKey];
    AVPlayer* player=_player_view_controller.player;if(@available(iOS 16.0,*))player.defaultRate=_speed;
    if(player.timeControlStatus!=AVPlayerTimeControlStatusPaused)player.rate=_speed;
    [self refreshChrome];
}

-(void)observeValueForKeyPath:(NSString*)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id>*)change context:(void*)context {
    if(context!=AniItemStatusContext){[super observeValueForKeyPath:keyPath ofObject:object change:change context:context];return;}
    AVPlayerItem* item=(AVPlayerItem*)object;
    dispatch_async(dispatch_get_main_queue(),^{[self prepareReadyItem:item];});
}
-(void)prepareReadyItem:(AVPlayerItem*)item {
    if(item!=_observedItem||_statusHandled||!_player_view_controller)return;
    if(item.status==AVPlayerItemStatusUnknown)return;
    _statusHandled=YES;
    if(item.status==AVPlayerItemStatusFailed){[self streamFailed:item];return;}
    AVPlayer* player=_player_view_controller.player;
    double seconds=CMTimeGetSeconds(_resumeTime), duration=CMTimeGetSeconds(item.duration);
    if(std::isfinite(duration)&&seconds>=duration-8)seconds=0;
    void (^ready)(BOOL)=^(BOOL ok){
        dispatch_async(dispatch_get_main_queue(),^{
            if(self->_observedItem!=item||!self->_player_view_controller)return;
            self->_preparingItem=NO; self->_previousTime=-1;
            self->_streamLastMovementAt=NSProcessInfo.processInfo.systemUptime;
            [self resolveOpeningForItem:item];
            if(self->_playWhenReady){[player play];player.rate=self->_speed;}
            if(seconds>2&&ok){[self->_player_view_controller showControls];}
            [self tick];
        });
    };
    if(std::isfinite(seconds)&&seconds>0){[player seekToTime:CMTimeMakeWithSeconds(seconds,600) toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:ready];}
    else ready(YES);
}
-(void)refreshChrome {
    AniNativePlayerViewController* vc=_player_view_controller;if(!vc)return;
    NSString* episode=_names[@(_source_position)];
    if(!episode.length&&_source_position>=0)episode=[NSString stringWithFormat:@"Серия %ld",_source_position];
    NSString* quality=_selected_quality;
    if(qualityNumber(quality)>0&&[quality rangeOfString:@"p" options:NSCaseInsensitiveSearch].location==NSNotFound)quality=[quality stringByAppendingString:@"p"];
    vc.qualityChoices=[[_streams allKeys] sortedArrayUsingSelector:@selector(localizedStandardCompare:)]?:@[];
    NSMutableArray* choices=[NSMutableArray arrayWithCapacity:_positions.count];
    for(NSNumber* pos in _positions){
        NSString* title=_names[pos];if(!title.length)title=[NSString stringWithFormat:@"Серия %@",pos];
        NSDictionary* prior=savedProgress(_playbackProfile,_release_id,_source_id,pos.longValue);
        double resume=[PlayerController savedPositionForReleaseID:_release_id sourceID:_source_id position:pos.longValue];
        NSString* detail=resume>2?[NSString stringWithFormat:@"Продолжить: %@",openingClock(resume)]:([prior[@"completed"] boolValue]?@"Просмотрено":@"");
        [choices addObject:@{@"id":pos.stringValue,@"title":title,@"detail":detail,@"selected":@(pos.longValue==_source_position)}];
    }
    vc.episodeChoices=choices;
    [vc configureTitle:_releaseTitle episode:episode quality:quality speed:_speed previous:[self positionOffset:-1]!=nil next:[self positionOffset:1]!=nil autoNext:[[NSUserDefaults standardUserDefaults] boolForKey:NextKey]];
    [self tick];
}
-(void)tick {
    AVPlayer* player=_player_view_controller.player;if(!_player_view_controller)return;
    double time=player.currentItem?CMTimeGetSeconds(player.currentTime):0;
    double duration=player.currentItem?CMTimeGetSeconds(player.currentItem.duration):0;
    BOOL playing=player.rate>0;
    BOOL waiting=_loading||_preparingItem||(player.currentItem&&player.timeControlStatus==AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate);
    if(!_preparingItem&&!_loading&&!_seeking&&playing&&std::isfinite(time)){
        if(_previousTime>=0&&time>_previousTime+.05){_hasPlayed=YES;[self queueHistory];[self saveProgress:NO];if(_lastSyncAttempt>0&&NSDate.date.timeIntervalSince1970-_lastSyncAttempt>30){_lastSyncAttempt=0;[self flushHistory];}}
        _previousTime=time;
    }
    if(player.currentItem&&!_loading&&!_preparingItem&&std::isfinite(duration)&&duration>0)[self resolveOpeningForItem:player.currentItem];
    if(player.currentItem&&playing&&!waiting&&!_seeking&&std::isfinite(time)&&std::isfinite(duration))[self sampleOpeningForItem:player.currentItem time:time duration:duration];
    BOOL opening=!_seeking&&!waiting&&ani_opening::contains({_openingStart,_openingEnd},time,duration)&&fabs(duration-_openingDuration)<=1.0;
    // Recognition only offers a button. It must never seek without a tap.
    [_player_view_controller updateTime:time duration:duration playing:playing loading:waiting openingAvailable:opening];
}
-(void)saveProgress:(BOOL)force {
    if(!_hasPlayed||_preparingItem||_loading||_seeking||_source_position<0||_playbackProfile<=0||accountID()!=_playbackProfile)return;
    AVPlayer* p=_player_view_controller.player;
    if(!p.currentItem)return;
    double now=CMTimeGetSeconds(p.currentTime), duration=CMTimeGetSeconds(p.currentItem.duration);
    if(!std::isfinite(now)||now<0)return;
    double stamp=NSDate.date.timeIntervalSince1970;
    if(!force&&stamp-_lastSavedAt<5)return;
    _lastSavedAt=stamp;
    [[NSUserDefaults standardUserDefaults] setObject:@{@"started":@YES,@"time":@(now),@"duration":@(std::isfinite(duration)?duration:0),@"completed":@(_finishedEpisode),@"date":@(stamp)} forKey:progressKey(_playbackProfile,_release_id,_source_id,_source_position)];
    if(static_cast<int64_t>(_current_type)>0){
        NSString* key=recentWatchKey(_playbackProfile);
        NSMutableDictionary* recent=[[NSUserDefaults.standardUserDefaults dictionaryForKey:key] mutableCopy]?:[NSMutableDictionary dictionary];
        NSString* release=[NSString stringWithFormat:@"%lld",(long long)static_cast<int64_t>(_release_id)];
        recent[release]=@{@"release":@(static_cast<int64_t>(_release_id)),@"type":@(static_cast<int64_t>(_current_type)),@"source":@(static_cast<int64_t>(_source_id)),@"position":@(_source_position),@"title":_releaseTitle?:@"Anidelux",@"episode":_names[@(_source_position)]?:[NSString stringWithFormat:@"Серия %ld",_source_position],@"typeName":_type_name?:@"",@"sourceName":_source_name?:@"",@"time":@(now),@"duration":@(std::isfinite(duration)?duration:0),@"completed":@(_finishedEpisode),@"date":@(stamp)};
        [NSUserDefaults.standardUserDefaults setObject:recent forKey:key];[[NSNotificationCenter defaultCenter] postNotificationName:@"AnideluxRecentWatchChanged" object:nil];
    }
}
-(void)queueHistory {
    if(_historyQueued||_source_position<0||_playbackProfile<=0||accountID()!=_playbackProfile)return;
    _historyQueued=YES;
    NSString* key=pendingHistoryKey(_playbackProfile);
    NSMutableDictionary* pending=[[[NSUserDefaults standardUserDefaults] dictionaryForKey:key] mutableCopy]?:[NSMutableDictionary dictionary];
    NSString* release=[NSString stringWithFormat:@"%lld",(long long)static_cast<int64_t>(_release_id)];
    pending[release]=@{@"release":@(static_cast<int64_t>(_release_id)),@"source":@(static_cast<int64_t>(_source_id)),@"position":@(_source_position),@"date":@(NSDate.date.timeIntervalSince1970)};
    [[NSUserDefaults standardUserDefaults] setObject:pending forKey:key];
    [self flushHistory];
}
-(void)flushHistory {
    if(_historyBusy)return;
    int64_t profile=accountID();if(profile<=0||![[[AppDataController sharedInstance] getToken] length])return;
    NSString* key=pendingHistoryKey(profile);
    NSDictionary* pending=[[NSUserDefaults standardUserDefaults] dictionaryForKey:key];
    if(!pending.count)return;
    NSArray* keys=[[pending allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString* a,NSString* b){return [pending[a][@"date"] compare:pending[b][@"date"]];}];
    NSString* releaseKey=keys.firstObject;NSDictionary* info=pending[releaseKey];
    anixart::ReleaseID release=static_cast<anixart::ReleaseID>([info[@"release"] longLongValue]);
    anixart::EpisodeSourceID source=static_cast<anixart::EpisodeSourceID>([info[@"source"] longLongValue]);
    int32_t position=[info[@"position"] intValue];
    _historyBusy=YES;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api){
        if(accountID()!=profile)return YES;
        api->releases().add_to_history(release,source,position);
        // Keep the existing watched-episode behavior, but do not invalidate a successful history update if this flag fails.
        try { api->episodes().add_watched_episode(release,source,position); } catch(...) { NSLog(@"Could not mark watched episode."); }
        return NO;
    } completion:^(BOOL failed){
        self->_historyBusy=NO;
        if(!failed){
            NSMutableDictionary* latest=[[[NSUserDefaults standardUserDefaults] dictionaryForKey:key] mutableCopy]?:[NSMutableDictionary dictionary];
            if([latest[releaseKey] isEqual:info])[latest removeObjectForKey:releaseKey];
            [[NSUserDefaults standardUserDefaults] setObject:latest forKey:key];
            if(accountID()==profile)[[NSNotificationCenter defaultCenter] postNotificationName:AniHistoryDidChangeNotification object:nil];
            [self flushHistory];
        } else {
            // Keep queued entries for a later foreground or viewing session.
            self->_lastSyncAttempt=NSDate.date.timeIntervalSince1970;
        }
    }];
}
-(void)closePlayer {
    [self saveProgress:YES];[self flushHistory];_generation++;[self clearOpeningForItem];[_openingIdentityTask cancel];_openingIdentityTask=nil;++_releaseIdentityGeneration;_loading=NO;
    _pipController.delegate=nil;if(_pipController.isPictureInPictureActive)[_pipController stopPictureInPicture];_pipController=nil;
    [_player_view_controller.player pause];[self removeObservers];_player_view_controller.player=nil;
    AniNativePlayerViewController* vc=_player_view_controller;_player_view_controller=nil;[vc dismissViewControllerAnimated:YES completion:nil];
}
-(void)handleAction:(NSString*)action {
    if([action isEqualToString:@"close"]){[self closePlayer];return;}
    if([action isEqualToString:@"retry"]){
        if(_source_position>=0)[self loadEpisodeAt:_source_position completion:nil];
        else if(_selected_stream_url){_attemptedStreams=[NSMutableSet new];_fallbackCount=0;[self replaceStream:_selected_stream_url time:kCMTimeZero play:YES];}
        return;
    }
    if([action isEqualToString:@"fit"]){[_player_view_controller toggleVideoFit];return;}
    if([action isEqualToString:@"settings"]){[self showPlayerOptions];return;}
    if([action isEqualToString:@"opening-settings"]||[action isEqualToString:@"opening_options"]){[self showOpeningOptions];return;}
    if([action isEqualToString:@"auto-opening"]){return;} // Old action intentionally inert.
    if([action isEqualToString:@"auto"]){NSUserDefaults* d=NSUserDefaults.standardUserDefaults;[d setBool:![d boolForKey:NextKey] forKey:NextKey];[self refreshChrome];return;}
    if([action hasPrefix:@"quality:"]){[self selectQuality:[action substringFromIndex:8]];return;}
    if([action hasPrefix:@"episode:"]){NSString* raw=[action substringFromIndex:8];NSScanner* scanner=[NSScanner scannerWithString:raw];long long position=0;if([scanner scanLongLong:&position]&&scanner.isAtEnd&&[_positions containsObject:@(position)]&&position!=_source_position)[self loadEpisodeAt:(long)position completion:nil];return;}
    if([action hasPrefix:@"speed:"]){NSString* raw=[action substringFromIndex:6];NSScanner* scanner=[NSScanner scannerWithString:raw];float speed=0;if([scanner scanFloat:&speed]&&scanner.isAtEnd)[self selectSpeed:speed];return;}
    if([action isEqualToString:@"previous"]){[self moveEpisode:-1];return;}
    if([action isEqualToString:@"next"]){[self moveEpisode:1];return;}
    if(_loading||_preparingItem)return;
    if([action isEqualToString:@"play"]){
        AVPlayer* p=_player_view_controller.player;
        if(!p.currentItem){if(_source_position>=0)[self loadEpisodeAt:_source_position completion:nil];else if(_selected_stream_url){_attemptedStreams=[NSMutableSet new];_fallbackCount=0;[self replaceStream:_selected_stream_url time:kCMTimeZero play:YES];}return;}
        if(p.rate>0||p.timeControlStatus==AVPlayerTimeControlStatusWaitingToPlayAtSpecifiedRate){_playbackWanted=NO;[p pause];[self saveProgress:YES];}
        else {_playbackWanted=YES;_streamLastMovementAt=NSProcessInfo.processInfo.systemUptime;if(_finishedEpisode){_finishedEpisode=NO;[self seekTo:0];}[p play];p.rate=_speed;}
        [self tick];return;
    }

    if([action isEqualToString:@"quality"]){[self showQualityOptions];return;}
    if([action isEqualToString:@"speed"]){[self showSpeedOptions];return;}
    if([action isEqualToString:@"episodes"]){[self showEpisodeOptions];return;}
    if([action isEqualToString:@"subtitles"]){[self showSubtitleOptions];return;}
    if([action isEqualToString:@"opening"]){[self skipKnownOpening];return;}
    if([action isEqualToString:@"pip"]){if(_pipController.isPictureInPicturePossible)[_pipController startPictureInPicture];else {UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Картинка в картинке" message:@"Этот поток пока не поддерживает фоновые мини-окна." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"ОК" style:UIAlertActionStyleCancel handler:nil]];[self showViewController:a];}return;}
}
-(void)showPlayerOptions {
    if(!_player_view_controller.presentingViewController)return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Настройки плеера" message:@"Два касания слева/справа — перемотка. Маленькие стрелки — серии." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Качество видео" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showQualityOptions];});}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Скорость" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showSpeedOptions];});}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Интервал перемотки" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showSkipOptions];});}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Опенинг: точные метки" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showOpeningOptions];});}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Картинка в картинке" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self handleAction:@"pip"];});}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];[self showViewController:a];
}
-(void)showEpisodeOptions {
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Серии" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for(NSNumber* pos in _positions){
        NSString* title=_names[pos]?:[NSString stringWithFormat:@"Серия %@",pos];
        if(pos.longValue==_source_position)title=[title stringByAppendingString:@" ✓"];
        double resume=[PlayerController savedPositionForReleaseID:_release_id sourceID:_source_id position:pos.longValue];
        if(resume>2)title=[title stringByAppendingFormat:@" · %02ld:%02ld",(long)resume/60,(long)resume%60];
        [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){if(pos.longValue!=self->_source_position)[self loadEpisodeAt:pos.longValue completion:nil];}]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    if(a.popoverPresentationController){a.popoverPresentationController.sourceView=_player_view_controller.view;a.popoverPresentationController.sourceRect=CGRectMake(_player_view_controller.view.bounds.size.width/2,_player_view_controller.view.bounds.size.height-40,1,1);}
    [self showViewController:a];
}
-(void)showSubtitleOptions {
    AVPlayerItem* item=_player_view_controller.player.currentItem;
    if(!item)return;
    AVMediaSelectionGroup* group=[item.asset mediaSelectionGroupForMediaCharacteristic:AVMediaCharacteristicLegible];
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Субтитры" message:group.options.count?nil:@"В текущем видеопотоке нет встроенных дорожек субтитров." preferredStyle:UIAlertControllerStyleAlert];
    if(group){
        [a addAction:[UIAlertAction actionWithTitle:@"Выключить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[item selectMediaOption:nil inMediaSelectionGroup:group];}]];
        AVMediaSelectionOption* active=[item.currentMediaSelection selectedMediaOptionInMediaSelectionGroup:group];
        for(AVMediaSelectionOption* opt in group.options){
            NSString* label=opt.displayName?:@"Субтитры";if([active isEqual:opt])label=[label stringByAppendingString:@" ✓"];
            [a addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[item selectMediaOption:opt inMediaSelectionGroup:group];}]];
        }
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];[self showViewController:a];
}
-(NSString*)openingFingerprintKey {
    if(_source_position<0||_release_id==static_cast<anixart::ReleaseID>(-1)||_source_id==static_cast<anixart::EpisodeSourceID>(-1)||!_selected_quality.length)return nil;
    return [NSString stringWithFormat:@"%lld.%lld.%lld.%@",(long long)static_cast<int64_t>(_release_id),(long long)static_cast<int64_t>(_source_id),(long long)static_cast<int64_t>(_current_type),_selected_quality];
}
-(void)detachOpeningOutput {
    if(_openingOutput&&_openingOutputItem)[_openingOutputItem removeOutput:_openingOutput];
    _openingOutput=nil;_openingOutputItem=nil;_openingOutputRequested=NO;
}
-(void)loadOpeningTemplates {
    NSString* key=[self openingFingerprintKey];if(!key||[_openingFingerprintLoadedKey isEqualToString:key])return;
    _openingFingerprintLoadedKey=key;_fingerprintTemplates.clear();
    NSDictionary* all=[NSUserDefaults.standardUserDefaults dictionaryForKey:@"ani.opening.visual.v1"];
    NSDictionary* record=[all[key] isKindOfClass:NSDictionary.class]?all[key]:nil;
    NSArray* templates=[record[@"templates"] isKindOfClass:NSArray.class]?record[@"templates"]:nil;
    for(id entry in templates){
        if(_fingerprintTemplates.size()>=2||![entry isKindOfClass:NSDictionary.class]||!openingNumeric(entry[@"episode"])||!openingNumeric(entry[@"length"]))continue;
        NSArray* frames=[entry[@"samples"] isKindOfClass:NSArray.class]?entry[@"samples"]:nil;if(!frames.count||frames.count>600)continue;
        ani_opening::Template t;t.episode=[entry[@"episode"] longValue];t.length=[entry[@"length"] doubleValue];
        for(id value in frames){
            if(![value isKindOfClass:NSArray.class]||[value count]!=4||!openingNumeric(value[0])||![value[1] isKindOfClass:NSString.class]||![value[2] isKindOfClass:NSString.class]||!openingNumeric(value[3]))continue;
            NSString* a=value[1],*b=value[2];if(a.length!=16||b.length!=16)continue;
            const char* sa=a.UTF8String,*sb=b.UTF8String;char* ea=nullptr,*eb=nullptr;
            uint64_t ah=strtoull(sa,&ea,16),bh=strtoull(sb,&eb,16);if(!ea||*ea||!eb||*eb)continue;
            NSInteger l=[value[3] integerValue];if(l<0||l>255)continue;
            t.samples.push_back({[value[0] doubleValue],{ah,bh,(uint8_t)l}});
        }
        if(ani_opening::validTemplate(t))_fingerprintTemplates.push_back(std::move(t));
    }
}
-(void)saveOpeningTemplate:(const ani_opening::Template&)value {
    NSString* key=[self openingFingerprintKey];if(!key||!ani_opening::validTemplate(value))return;
    _fingerprintTemplates.erase(std::remove_if(_fingerprintTemplates.begin(),_fingerprintTemplates.end(),[&](auto& t){return t.episode==value.episode;}),_fingerprintTemplates.end());
    _fingerprintTemplates.insert(_fingerprintTemplates.begin(),value);
    if(_fingerprintTemplates.size()>2)_fingerprintTemplates.resize(2);
    NSMutableArray* encoded=[NSMutableArray array];
    for(const auto& t:_fingerprintTemplates){
        NSMutableArray* frames=[NSMutableArray arrayWithCapacity:t.samples.size()];
        for(const auto& f:t.samples)[frames addObject:@[@(f.time),[NSString stringWithFormat:@"%016llx",(unsigned long long)f.frame.horizontal],[NSString stringWithFormat:@"%016llx",(unsigned long long)f.frame.vertical],@(f.frame.luminance)]];
        [encoded addObject:@{@"episode":@(t.episode),@"length":@(t.length),@"samples":frames}];
    }
    NSUserDefaults* defaults=NSUserDefaults.standardUserDefaults;
    NSMutableDictionary* all=[[defaults dictionaryForKey:@"ani.opening.visual.v1"] mutableCopy]?:[NSMutableDictionary dictionary];
    all[key]=@{@"at":@(NSDate.date.timeIntervalSince1970),@"templates":encoded};
    // Bound disk use across series: only tiny non-reconstructive descriptors, never media.
    if(all.count>24){NSArray* sorted=[all.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString* a,NSString* b){return [all[b][@"at"] compare:all[a][@"at"]];}];for(NSUInteger i=24;i<sorted.count;i++)[all removeObjectForKey:sorted[i]];}
    [defaults setObject:all forKey:@"ani.opening.visual.v1"];
}
-(void)sampleOpeningForItem:(AVPlayerItem*)item time:(double)time duration:(double)duration {
    if(_pip_active||![NSUserDefaults.standardUserDefaults boolForKey:OpeningRecognitionKey]||![self openingFingerprintKey]||duration<=0||time<0)return;
    if(time>fmax(600.0,_openingEnd+4.0)){[self detachOpeningOutput];return;}
    [self loadOpeningTemplates];
    if(!_openingOutput&&!_openingOutputRequested){
        _openingOutputRequested=YES;NSUInteger generation=_openingGeneration;
        AVAsset* asset=item.asset;__weak PlayerController* weakSelf=self;
        [asset loadValuesAsynchronouslyForKeys:@[@"hasProtectedContent"] completionHandler:^{
            // Never access frames of protected media; check asynchronously to avoid blocking UI.
            if([asset statusOfValueForKey:@"hasProtectedContent" error:nil]!=AVKeyValueStatusLoaded||asset.hasProtectedContent)return;
            dispatch_async(dispatch_get_main_queue(),^{
                PlayerController* owner=weakSelf;
                if(!owner||owner->_openingGeneration!=generation||owner->_observedItem!=item||!owner->_openingOutputRequested||owner->_openingOutput||![NSUserDefaults.standardUserDefaults boolForKey:OpeningRecognitionKey])return;
                NSDictionary* attr=@{(id)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange)};
                AVPlayerItemVideoOutput* output=[[AVPlayerItemVideoOutput alloc] initWithPixelBufferAttributes:attr];
                output.suppressesPlayerRendering=NO;[item addOutput:output];owner->_openingOutput=output;owner->_openingOutputItem=item;
            });
        }];
    }
    if(!_openingOutput||item!=_openingOutputItem)return;
    if(_fingerprintLastSample>=0&&time>=_fingerprintLastSample&&time-_fingerprintLastSample<.38)return;
    if(_fingerprintLastSample>=0&&(time<_fingerprintLastSample||time-_fingerprintLastSample>2.0))_fingerprintRecent.clear();
    _fingerprintLastSample=time;
    CMTime request=CMTimeMakeWithSeconds(time,600),display=kCMTimeInvalid;
    if([_openingOutput hasNewPixelBufferForItemTime:request]){
        CVPixelBufferRef buffer=[_openingOutput copyPixelBufferForItemTime:request itemTimeForDisplay:&display];
        ani_opening::Frame signature{};
        if(buffer&&scanOpeningPixelBuffer(buffer,signature)){
            double actual=CMTimeGetSeconds(display);if(!std::isfinite(actual)||fabs(actual-time)>.75)actual=time;
            ani_opening::Sample sample{actual,signature};
            auto at=std::lower_bound(_fingerprintObserved.begin(),_fingerprintObserved.end(),actual,[](auto& a,double b){return a.time<b;});
            if(_fingerprintObserved.size()<1500&&(at==_fingerprintObserved.end()||fabs(at->time-actual)>.25)&&(at==_fingerprintObserved.begin()||fabs((at-1)->time-actual)>.25))_fingerprintObserved.insert(at,sample);
            if(!_fingerprintRecent.empty()&&(actual<=_fingerprintRecent.back().time||actual-_fingerprintRecent.back().time>2.0))_fingerprintRecent.clear();
            _fingerprintRecent.push_back(sample);if(_fingerprintRecent.size()>18)_fingerprintRecent.erase(_fingerprintRecent.begin());
        }
        if(buffer)CVPixelBufferRelease(buffer);
    }
    // Learn exclusively from a fully watched, credible interval (native chapters, explicit
    // marks, or the strict identity+duration catalogue match). Never bootstrap a guessed cut.
    if(!_openingInferred&&!_fingerprintLearned&&_openingOrigin.length&&time>=_openingEnd&&_fingerprintObserved.size()!=_fingerprintEvaluatedAtCount){
        _fingerprintEvaluatedAtCount=_fingerprintObserved.size();
        auto learned=ani_opening::learn(_source_position,{_openingStart,_openingEnd},duration,_fingerprintObserved);
        if(ani_opening::validTemplate(learned)){[self saveOpeningTemplate:learned];_fingerprintLearned=YES;}
    }
    if(_openingOrigin.length||_fingerprintRecent.size()<10)return;
    ani_opening::Interval found{};
    for(const auto& t:_fingerprintTemplates){if(t.episode==_source_position)continue;
        auto candidate=ani_opening::match(_fingerprintRecent,t,duration);
        if(!ani_opening::valid(candidate,duration))continue;
        if(ani_opening::valid(found,duration)&&(fabs(found.start-candidate.start)>1||fabs(found.end-candidate.end)>1))return;
        found=candidate;
    }
    if(ani_opening::contains(found,time,duration)){
        _openingStart=found.start;_openingEnd=found.end;_openingDuration=duration;_openingOrigin=@"Распознано по повторяющимся кадрам";_openingInferred=YES;_openingCatalog=NO;_openingManual=NO;
        [_player_view_controller configureOpeningStart:_openingStart end:_openingEnd];
    }
}

-(NSString*)openingRecordKey {
    if(_source_position<0||_release_id==static_cast<anixart::ReleaseID>(-1)||_source_id==static_cast<anixart::EpisodeSourceID>(-1)||!_selected_quality.length)return nil;
    // Do not share timestamps between releases, dub/source IDs, episodes or qualities.
    return [NSString stringWithFormat:@"ani.opening.manual.v2.%lld.%lld.%ld.%@",(long long)static_cast<int64_t>(_release_id),(long long)static_cast<int64_t>(_source_id),_source_position,_selected_quality];
}
-(void)clearOpeningForItem {
    ++_openingGeneration;[_openingTask cancel];_openingTask=nil;
    _openingStart=0;_openingEnd=0;_openingDuration=0;_openingOrigin=nil;
    _openingChapterRequested=NO;_openingDatabaseRequested=NO;_openingSkipped=NO;_openingManual=NO;_openingCatalog=NO;_openingInferred=NO;_hasManualOpeningStart=NO;
    [self detachOpeningOutput];_fingerprintObserved.clear();_fingerprintRecent.clear();_fingerprintTemplates.clear();_openingFingerprintLoadedKey=nil;_fingerprintLastSample=-1;_fingerprintLearned=NO;_fingerprintEvaluatedAtCount=0;
    [_player_view_controller configureOpeningStart:0 end:0];
}
-(void)setOpeningStart:(double)start end:(double)end duration:(double)duration origin:(NSString*)origin manual:(BOOL)manual catalog:(BOOL)catalog {
    if(!ani_opening::valid({start,end},duration))return;
    if(_openingManual&&!manual)return;
    if(_openingOrigin.length&&!_openingCatalog&&!_openingInferred&&catalog)return;
    _openingInferred=NO;
    _openingStart=start;_openingEnd=end;_openingDuration=duration;_openingOrigin=origin;_openingManual=manual;_openingCatalog=catalog;
    [_player_view_controller configureOpeningStart:start end:end];
    [self tick];
}
-(void)resolveOpeningForItem:(AVPlayerItem*)item {
    if(!item||item!=_observedItem||item.status!=AVPlayerItemStatusReadyToPlay||_loading||_preparingItem)return;
    double duration=CMTimeGetSeconds(item.duration);
    if(!std::isfinite(duration)||duration<=0)return;
    // Manual marks are local to the exact source, episode, quality and matching running time.
    if(!_openingChapterRequested){
        _openingChapterRequested=YES;
        NSString* key=[self openingRecordKey];
        NSDictionary* record=key?[NSUserDefaults.standardUserDefaults dictionaryForKey:key]:nil;
        if(openingNumeric(record[@"start"])&&openingNumeric(record[@"end"])&&openingNumeric(record[@"duration"])&&fabs([record[@"duration"] doubleValue]-duration)<=.5){
            [self setOpeningStart:[record[@"start"] doubleValue] end:[record[@"end"] doubleValue] duration:duration origin:@"Ручные метки" manual:YES catalog:NO];
        }
        if(_openingManual)return;
        NSUInteger generation=_openingGeneration;
        AVAsset* asset=item.asset;
        __weak PlayerController* weakSelf=self;
        [asset loadValuesAsynchronouslyForKeys:@[@"availableChapterLocales"] completionHandler:^{
            if([asset statusOfValueForKey:@"availableChapterLocales" error:nil]!=AVKeyValueStatusLoaded)return;
            NSArray<NSLocale*>* locales=asset.availableChapterLocales;
            ani_opening::Interval found{}; BOOL ambiguous=NO;
            for(NSLocale* locale in locales){
                NSArray<AVTimedMetadataGroup*>* chapters=[asset chapterMetadataGroupsWithTitleLocale:locale containingItemsWithCommonKeys:@[AVMetadataCommonKeyTitle]];
                for(AVTimedMetadataGroup* chapter in chapters){
                    BOOL match=NO;for(AVMetadataItem* m in chapter.items){if(openingChapterTitle(m.stringValue)){match=YES;break;}}
                    if(!match)continue;
                    double start=CMTimeGetSeconds(chapter.timeRange.start),end=CMTimeGetSeconds(CMTimeRangeGetEnd(chapter.timeRange));
                    ani_opening::Interval candidate{start,end};
                    if(!ani_opening::valid(candidate,duration)||end-start<5.0||end-start>240.0||end>duration-1.0)continue;
                    if(found.end>found.start&&(fabs(found.start-start)>.2||fabs(found.end-end)>.2)){ambiguous=YES;break;}
                    found=candidate;
                }
                if(ambiguous)break;
            }
            if(ambiguous||!ani_opening::valid(found,duration))return;
            dispatch_async(dispatch_get_main_queue(),^{
                PlayerController* owner=weakSelf;
                if(!owner||owner->_openingGeneration!=generation||owner->_observedItem!=item||owner->_openingManual)return;
                [owner->_openingTask cancel];owner->_openingTask=nil;
                [owner setOpeningStart:found.start end:found.end duration:duration origin:@"Глава видеопотока" manual:NO catalog:NO];
            });
        }];
    }
    if(!_openingManual&&(!_openingOrigin.length||_openingCatalog||_openingInferred)){[self fetchCatalogOpeningForItem:item duration:duration];}
}
-(void)resolveOpeningIdentity {
    if(_openingMALID>0||_openingIdentityTask||!_openingOriginalTitle.length||_releaseEpisodeCount<=0||![NSUserDefaults.standardUserDefaults boolForKey:OpeningLookupKey])return;
    NSString* title=[_openingOriginalTitle stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(title.length<2||title.length>160)return;
    NSRegularExpression* regex=[NSRegularExpression regularExpressionWithPattern:@"^[0-9]{4}$" options:0 error:nil];
    if(![regex numberOfMatchesInString:_openingYear?:@"" options:0 range:NSMakeRange(0,_openingYear.length)])return;
    NSInteger year=_openingYear.integerValue,count=_releaseEpisodeCount;
    if(year<1900||year>2100||count<=0)return;
    NSString* normalized=openingNormalizedTitle(title);if(normalized.length<2)return;
    NSURLComponents* components=[NSURLComponents componentsWithString:@"https://api.jikan.moe/v4/anime"];
    components.queryItems=@[[NSURLQueryItem queryItemWithName:@"q" value:title],[NSURLQueryItem queryItemWithName:@"limit" value:@"25"],[NSURLQueryItem queryItemWithName:@"type" value:@"tv"]];
    NSMutableURLRequest* req=[NSMutableURLRequest requestWithURL:components.URL];req.timeoutInterval=8;[req setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    NSUInteger identity=_releaseIdentityGeneration;
    __weak PlayerController* weakSelf=self;
    _openingIdentityTask=[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData* bytes,NSURLResponse* response,NSError* err){
        NSInteger selected=0;BOOL ambiguous=NO;
        if(!err&&[response isKindOfClass:NSHTTPURLResponse.class]&&((NSHTTPURLResponse*)response).statusCode==200){
            NSDictionary* body=openingJSON(bytes);id entries=body[@"data"];
            // If results are paginated, identity is not proven unique. Reject, rather than picking first.
            NSDictionary* pagination=[body[@"pagination"] isKindOfClass:NSDictionary.class]?body[@"pagination"]:nil;
            if([entries isKindOfClass:NSArray.class]&&pagination&&[pagination[@"has_next_page"] isKindOfClass:NSNumber.class]&&![pagination[@"has_next_page"] boolValue]){
                for(id entry in (NSArray*)entries){
                    if(![entry isKindOfClass:NSDictionary.class])continue;
                    NSDictionary* media=(NSDictionary*)entry;
                    if(!openingNumeric(media[@"episodes"])||[media[@"episodes"] integerValue]!=count||!openingNumeric(media[@"mal_id"]))continue;
                    // Accept only exact title (no fuzzy score / sequel matching), first-air year and count.
                    NSInteger actualYear=openingNumeric(media[@"year"])?[media[@"year"] integerValue]:0;
                    NSDictionary* aired=[media[@"aired"] isKindOfClass:NSDictionary.class]?media[@"aired"]:nil;
                    NSDictionary* prop=[aired[@"prop"] isKindOfClass:NSDictionary.class]?aired[@"prop"]:nil;
                    NSDictionary* from=[prop[@"from"] isKindOfClass:NSDictionary.class]?prop[@"from"]:nil;
                    if(actualYear!=year&&(!openingNumeric(from[@"year"])||[from[@"year"] integerValue]!=year))continue;
                    BOOL match=NO;for(NSString* k in @[@"title",@"title_english",@"title_japanese"]){if([openingNormalizedTitle(media[k]) isEqualToString:normalized]){match=YES;break;}}
                    if(!match)continue;
                    NSInteger mal=[media[@"mal_id"] integerValue];if(mal<=0)continue;
                    if(selected&&selected!=mal){ambiguous=YES;break;}selected=mal;
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(),^{
            PlayerController* owner=weakSelf;if(!owner||owner->_releaseIdentityGeneration!=identity)return;
            owner->_openingIdentityTask=nil;
            if(!ambiguous&&selected>0&&[NSUserDefaults.standardUserDefaults boolForKey:OpeningLookupKey]){owner->_openingMALID=selected;[owner resolveOpeningForItem:owner->_observedItem];}
        });
    }];[_openingIdentityTask resume];
}
-(NSInteger)openingEpisodeNumber {
    // Provider position may be zero-based. Prefer an unambiguous explicitly numbered label.
    NSString* label=_names[@(_source_position)];
    if(![label isKindOfClass:NSString.class]||!label.length)return 0;
    NSRegularExpression* re=[NSRegularExpression regularExpressionWithPattern:@"^\\s*(?:(?:серия|эпизод|episode|ep\\.?)[ \\t]*)?([0-9]{1,5})(?:\\s*(?:серия|эпизод|episode))?\\s*$" options:NSRegularExpressionCaseInsensitive error:nil];
    NSTextCheckingResult* m=[re firstMatchInString:label options:0 range:NSMakeRange(0,label.length)];
    if(!m||m.numberOfRanges!=2)return 0;
    NSInteger number=[[label substringWithRange:[m rangeAtIndex:1]] integerValue];
    if(number<=0||number>_releaseEpisodeCount)return 0;
    // Resolve only when displayed numbering agrees with either 0- or 1-based position.
    return (number==_source_position||number==_source_position+1)?number:0;
}
-(void)fetchCatalogOpeningForItem:(AVPlayerItem*)item duration:(double)duration {
    if(_openingDatabaseRequested||_openingMALID<=0||!item||_openingManual||(![NSUserDefaults.standardUserDefaults boolForKey:OpeningLookupKey]))return;
    NSInteger number=[self openingEpisodeNumber];if(number<=0)return;
    _openingDatabaseRequested=YES;
    NSURLComponents* parts=[NSURLComponents componentsWithString:[NSString stringWithFormat:@"https://api.aniskip.com/v2/skip-times/%ld/%ld",(long)_openingMALID,(long)number]];
    parts.queryItems=@[[NSURLQueryItem queryItemWithName:@"types" value:@"op"],[NSURLQueryItem queryItemWithName:@"episodeLength" value:[NSString stringWithFormat:@"%.3f",duration]]];
    NSMutableURLRequest* req=[NSMutableURLRequest requestWithURL:parts.URL];req.timeoutInterval=8;[req setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    NSUInteger generation=_openingGeneration;__weak PlayerController* weakSelf=self;
    _openingTask=[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData* bytes,NSURLResponse* response,NSError* err){
        ani_opening::Interval found{};BOOL ambiguous=NO;
        if(!err&&[response isKindOfClass:NSHTTPURLResponse.class]&&((NSHTTPURLResponse*)response).statusCode==200){
            NSDictionary* body=openingJSON(bytes);id results=body[@"results"];
            if([body[@"found"] isKindOfClass:NSNumber.class]&&[body[@"found"] boolValue]&&[results isKindOfClass:NSArray.class]){
                for(id entry in (NSArray*)results){
                    if(![entry isKindOfClass:NSDictionary.class]||![entry[@"skipType"] isEqual:@"op"])continue;
                    NSDictionary* interval=[entry[@"interval"] isKindOfClass:NSDictionary.class]?entry[@"interval"]:nil;
                    if(!openingNumeric(interval[@"startTime"])||!openingNumeric(interval[@"endTime"])||!openingNumeric(entry[@"episodeLength"]))continue;
                    ani_opening::Interval i{[interval[@"startTime"] doubleValue],[interval[@"endTime"] doubleValue]};
                    if(!ani_opening::databaseMatches(i,[entry[@"episodeLength"] doubleValue],duration))continue;
                    if(found.end>found.start&&(fabs(found.start-i.start)>.2||fabs(found.end-i.end)>.2)){ambiguous=YES;break;}
                    found=i;
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(),^{
            PlayerController* owner=weakSelf;if(!owner||owner->_openingGeneration!=generation||owner->_observedItem!=item)return;
            owner->_openingTask=nil;
            if(!ambiguous&&ani_opening::valid(found,duration)&&[NSUserDefaults.standardUserDefaults boolForKey:OpeningLookupKey]){
                [owner setOpeningStart:found.start end:found.end duration:duration origin:@"AniSkip · сверено по длительности" manual:NO catalog:YES];
            }
        });
    }];[_openingTask resume];
}
-(void)skipKnownOpening {
    AVPlayer* p=_player_view_controller.player;if(!p.currentItem||_loading||_preparingItem||_seeking)return;
    double now=CMTimeGetSeconds(p.currentTime),duration=CMTimeGetSeconds(p.currentItem.duration);
    if(!ani_opening::contains({_openingStart,_openingEnd},now,duration)||fabs(duration-_openingDuration)>1.0)return;
    // Never use a fixed jump. Seek to the actual known boundary, accurately.
    _openingSkipped=YES;[self seekTo:_openingEnd exact:YES];
    [_player_view_controller flashSeek:(NSInteger)ceil(_openingEnd-now)];
}
-(void)persistManualOpeningStart:(double)start end:(double)end duration:(double)duration {
    if(!ani_opening::valid({start,end},duration))return;
    NSString* key=[self openingRecordKey];
    if(key)[NSUserDefaults.standardUserDefaults setObject:@{@"start":@(start),@"end":@(end),@"duration":@(duration)} forKey:key];
    [_openingTask cancel];_openingTask=nil;_hasManualOpeningStart=NO;
    [self setOpeningStart:start end:end duration:duration origin:@"Ручные метки" manual:YES catalog:NO];
}
-(void)showManualOpeningOptions {
    AVPlayer* p=_player_view_controller.player;
    double duration=p.currentItem?CMTimeGetSeconds(p.currentItem.duration):0;
    double position=p.currentItem?CMTimeGetSeconds(p.currentTime):0;
    if(!_player_view_controller||!std::isfinite(duration)||duration<=0)return;
    NSUInteger generation=_openingGeneration;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Границы опенинга" message:[NSString stringWithFormat:@"Текущая позиция %@. Введи начало и конец заставки в формате мм:сс или в секундах. Сохраняется для этой серии и источника.",openingClock(std::isfinite(position)?position:0)] preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField* f){f.placeholder=@"Начало, например 01:07";f.keyboardType=UIKeyboardTypeNumbersAndPunctuation;if(self->_openingOrigin.length)f.text=openingClock(self->_openingStart);}];
    [a addTextFieldWithConfigurationHandler:^(UITextField* f){f.placeholder=@"Конец, например 02:36";f.keyboardType=UIKeyboardTypeNumbersAndPunctuation;if(self->_openingOrigin.length)f.text=openingClock(self->_openingEnd);}];
    [a addAction:[UIAlertAction actionWithTitle:@"Сохранить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){
        if(self->_openingGeneration!=generation)return;
        double start=openingParseTime(a.textFields.firstObject.text),end=openingParseTime(a.textFields.lastObject.text);
        if(!ani_opening::valid({start,end},duration)){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                if(self->_openingGeneration!=generation)return;
                UIAlertController* invalid=[UIAlertController alertControllerWithTitle:@"Некорректное время" message:@"Начало должно быть раньше конца, в пределах продолжительности серии." preferredStyle:UIAlertControllerStyleAlert];
                [invalid addAction:[UIAlertAction actionWithTitle:@"ОК" style:UIAlertActionStyleCancel handler:nil]];[self showViewController:invalid];
            });return;
        }
        [self persistManualOpeningStart:start end:end duration:duration];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];[self showViewController:a];
}
-(void)showOpeningOptions {
    NSString* detail=_openingOrigin.length?[NSString stringWithFormat:@"%@: %@ – %@.",_openingOrigin,openingClock(_openingStart),openingClock(_openingEnd)]:@"Кнопка появится по меткам или при распознавании уже известной заставки. Сначала полностью посмотри заставку с метками; кадры останутся на устройстве только как небольшие отпечатки. Без совпадения ничего не перематывается.";
    if(_openingCatalog)detail=[detail stringByAppendingString:@" Метки из каталога могут отличаться в другой версии серии. Пропустить можно только кнопкой."];
    UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Опенинг" message:detail preferredStyle:UIAlertControllerStyleAlert];
    NSUserDefaults* prefs=NSUserDefaults.standardUserDefaults;
    BOOL recognize=[prefs boolForKey:OpeningRecognitionKey];
    [a addAction:[UIAlertAction actionWithTitle:recognize?@"Распознавание кадров: включено ✓":@"Распознавание кадров: выключено" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){
        [prefs setBool:!recognize forKey:OpeningRecognitionKey];if(recognize){[self detachOpeningOutput];self->_fingerprintObserved.clear();self->_fingerprintRecent.clear();if(self->_openingInferred){self->_openingStart=0;self->_openingEnd=0;self->_openingDuration=0;self->_openingOrigin=nil;self->_openingInferred=NO;[self->_player_view_controller configureOpeningStart:0 end:0];[self tick];}}
    }]];
    BOOL catalog=[prefs boolForKey:OpeningLookupKey];
    [a addAction:[UIAlertAction actionWithTitle:catalog?@"Поиск меток AniSkip: включён ✓":@"Поиск меток AniSkip: выключен" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){
        [prefs setBool:!catalog forKey:OpeningLookupKey];
        if(catalog){
            [self->_openingTask cancel];self->_openingTask=nil;[self->_openingIdentityTask cancel];self->_openingIdentityTask=nil;++self->_releaseIdentityGeneration;
            if(self->_openingCatalog){self->_openingStart=0;self->_openingEnd=0;self->_openingDuration=0;self->_openingOrigin=nil;self->_openingCatalog=NO;[self->_player_view_controller configureOpeningStart:0 end:0];}
        }else{self->_openingDatabaseRequested=NO;[self resolveOpeningIdentity];[self resolveOpeningForItem:self->_observedItem];}
        [self tick];
    }]];
    AVPlayer* p=_player_view_controller.player;
    double now=p.currentItem?CMTimeGetSeconds(p.currentTime):NAN, duration=p.currentItem?CMTimeGetSeconds(p.currentItem.duration):NAN;
    if(std::isfinite(now)&&std::isfinite(duration)&&now>=0&&now<duration){
        NSUInteger generation=_openingGeneration;
        [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Отметить начало здесь (%@)",openingClock(now)] style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){if(self->_openingGeneration==generation){self->_pendingManualOpeningStart=now;self->_hasManualOpeningStart=YES;}}]];
        double start=_pendingManualOpeningStart;
        if(_hasManualOpeningStart&&ani_opening::valid({start,now},duration)){
            [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Сохранить конец здесь (%@)",openingClock(now)] style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){if(self->_openingGeneration==generation)[self persistManualOpeningStart:start end:now duration:duration];}]];
        }
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Указать границы вручную" style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showManualOpeningOptions];});}]];
    if(_openingManual)[a addAction:[UIAlertAction actionWithTitle:@"Удалить ручные метки" style:UIAlertActionStyleDestructive handler:^(UIAlertAction* x){
        NSString* key=[self openingRecordKey];if(key)[prefs removeObjectForKey:key];[self clearOpeningForItem];[self resolveOpeningForItem:self->_observedItem];[self tick];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];[self showViewController:a];
}

-(void)showQualityOptions {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Качество" message:nil preferredStyle:UIAlertControllerStyleAlert];
    for (NSString* label in [[_streams allKeys] sortedArrayUsingSelector:@selector(localizedStandardCompare:)]) {
        NSString* title = [label isEqualToString:_selected_quality] ? [label stringByAppendingString:@" ✓"] : label;
        [alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
            [self selectQuality:label];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [self showViewController:alert];
}
-(void)showSpeedOptions {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Скорость воспроизведения" message:nil preferredStyle:UIAlertControllerStyleAlert];
    for (NSNumber* speed in @[@0.5,@0.75,@1.0,@1.25,@1.5,@1.75,@2.0]) {
        [alert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@×%@",speed,(fabsf(speed.floatValue-_speed)<0.001f ? @" ✓" : @"")] style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
            [self selectSpeed:speed.floatValue];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [self showViewController:alert];
}
-(void)showSkipOptions {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Интервал перемотки" message:nil preferredStyle:UIAlertControllerStyleAlert];
    for (NSNumber* seconds in @[@5,@10,@15,@30]) {
        [alert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ сек.",seconds] style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
            self->_skip = seconds.integerValue;
            [[NSUserDefaults standardUserDefaults] setInteger:self->_skip forKey:SkipKey];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [self showViewController:alert];
}
-(void)seekTo:(double)target { [self seekTo:target exact:NO]; }
-(void)seekTo:(double)target exact:(BOOL)exact {
    AVPlayer* player=_player_view_controller.player;if(!player.currentItem||_loading||_preparingItem||!std::isfinite(target))return;
    double duration=CMTimeGetSeconds(player.currentItem.duration);
    target=fmax(0,target);if(std::isfinite(duration)&&duration>0)target=fmin(target,duration);
    _seeking=YES;_finishedEpisode=NO;_streamLastMovementAt=NSProcessInfo.processInfo.systemUptime;_fingerprintRecent.clear();AVPlayerItem* item=player.currentItem;
    [player seekToTime:CMTimeMakeWithSeconds(target,600) toleranceBefore:(exact?kCMTimeZero:CMTimeMakeWithSeconds(.1,600)) toleranceAfter:(exact?kCMTimeZero:CMTimeMakeWithSeconds(.1,600)) completionHandler:^(BOOL done){
        dispatch_async(dispatch_get_main_queue(),^{if(self->_player_view_controller.player.currentItem!=item)return;self->_seeking=NO;self->_previousTime=-1;if(done)[self saveProgress:YES];[self tick];});
    }];
}
-(void)seekBy:(NSTimeInterval)seconds {
    AVPlayer* p=_player_view_controller.player;if(!p.currentItem)return;
    double now=CMTimeGetSeconds(p.currentTime);if(std::isfinite(now))[self seekTo:now+seconds];
}
-(NSNumber*)positionOffset:(NSInteger)offset {
    NSUInteger index = [_positions indexOfObject:@(_source_position)];
    if (index == NSNotFound) return nil;
    NSInteger candidate = (NSInteger)index + offset;
    if (candidate < 0 || candidate >= (NSInteger)_positions.count) return nil;
    return _positions[candidate];
}
-(void)moveEpisode:(NSInteger)offset {
    if(!_player_view_controller||(!_player_view_controller.presentingViewController&&!_pip_active))return;
    NSNumber* next=[self positionOffset:offset];if(next)[self loadEpisodeAt:next.longValue completion:nil];
}
-(void)showAndRunPlayer { [self showViewController:_player_view_controller];if(!_preparingItem){_playbackWanted=YES;_streamLastMovementAt=NSProcessInfo.processInfo.systemUptime;[_player_view_controller.player play];_player_view_controller.player.rate=_speed;} }
-(void)playWithURL:(NSURL*)url {
    if(!url)return;
    [self saveProgress:YES];[self removeObservers];[_player_view_controller.player pause];
    if(!_player_view_controller)_player_view_controller=[self newNativeView];
    _generation++;[self clearOpeningForItem];[_openingIdentityTask cancel];_openingIdentityTask=nil;++_releaseIdentityGeneration;_openingMALID=0;_releaseEpisodeCount=0;_positions=@[];_names=@{};_streams=@{};_selected_quality=nil;_source_position=-1;_releaseTitle=@"Anidelux";_playbackProfile=0;_speed=1.f;_skip=10;_hasPlayed=NO;_historyQueued=NO;_finishedEpisode=NO;_openingSkipped=NO;_loading=NO;
    _attemptedStreams=[NSMutableSet new];_fallbackCount=0;_selected_stream_url=url;[self showViewController:_player_view_controller];[self replaceStream:url time:kCMTimeZero play:YES];
}
-(UIViewController*)getPlayer { return _player_view_controller; }
+(instancetype)sharedInstance {
    static PlayerController* instance;static dispatch_once_t once;
    dispatch_once(&once,^{instance=[PlayerController new];});return instance;
}
-(void)pictureInPictureControllerWillStartPictureInPicture:(AVPictureInPictureController*)controller { _pip_active=YES;_restored_pip=NO;[_player_view_controller setPiPActive:YES]; }
-(void)pictureInPictureControllerDidStopPictureInPicture:(AVPictureInPictureController*)controller { _pip_active=NO;[_player_view_controller setPiPActive:NO]; if(!_restored_pip&&!_player_view_controller.presentingViewController)[self closePlayer];_restored_pip=NO; }
-(void)pictureInPictureController:(AVPictureInPictureController*)controller failedToStartPictureInPictureWithError:(NSError*)error {_pip_active=NO;[_player_view_controller setPiPActive:NO]; }
-(void)pictureInPictureController:(AVPictureInPictureController*)controller restoreUserInterfaceForPictureInPictureStopWithCompletionHandler:(void (^)(BOOL))completion {
    _restored_pip=YES;UIViewController* top=[self topController];
    if(!_player_view_controller){completion(NO);return;}
    if(_player_view_controller.presentingViewController||top==_player_view_controller){completion(YES);return;}
    if(!top){completion(NO);return;}
    [top presentViewController:_player_view_controller animated:NO completion:^{completion(YES);}];
}
@end
