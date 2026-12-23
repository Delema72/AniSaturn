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
#include <algorithm>
#include <cmath>
#include <string>
#include <unordered_map>

using StreamMap = std::unordered_map<std::string, std::string>;
static NSString* const QualityKey = @"selected_video_quality";
static NSString* const NextKey = @"player_auto_next";
static NSString* const SpeedKey = @"player_speed";
static NSString* const SkipKey = @"player_skip_seconds";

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

@interface PlayerController ()
@property(nonatomic) anixart::ReleaseID release_id;
@property(nonatomic) anixart::EpisodeSourceID source_id;
@property(nonatomic) long source_position;
@property(nonatomic,strong) LibanixartApi* api_proxy;
@property(nonatomic,strong) NSDictionary<NSString*,NSURL*>* streams;
@property(nonatomic,copy) NSString* selected_quality;
@property(nonatomic,strong) NSURL* selected_stream_url;
@property(nonatomic,weak) AVPlayerViewController* player_view_controller;
@property(nonatomic,strong) AVPlayerViewController* pending_view;
@property(nonatomic,strong) NSArray<NSNumber*>* pending_positions;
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
-(void)installControls;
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
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{NextKey:@YES, SpeedKey:@1.0, SkipKey:@10}];
    }
    return self;
}

-(void)setEpisodePositions:(NSArray<NSNumber*>*)positions {
    _pending_positions = [positions copy];
}
-(void)removeObservers {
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

-(void)playWithReleaseID:(anixart::ReleaseID)release_id sourceID:(anixart::EpisodeSourceID)source_id position:(long)position autoShow:(BOOL)auto_show completion:(void(^)(BOOL errored))completion_handler {
    [_player_view_controller.player pause];
    _player_view_controller.player = nil;
    [self removeObservers];
    _release_id = release_id;
    _source_id = source_id;
    _source_position = position;
    _positions = _pending_positions ?: @[];
    _pending_positions = nil;
    _pip_active = NO;
    _restored_pip = NO;
    _speed = [[NSUserDefaults standardUserDefaults] floatForKey:SpeedKey];
    if (_speed < 0.5f || _speed > 2.0f) _speed = 1.0f;
    _skip = [[NSUserDefaults standardUserDefaults] integerForKey:SkipKey];
    if (_skip != 5 && _skip != 10 && _skip != 15 && _skip != 30) _skip = 10;
    AVPlayerViewController* vc = [AVPlayerViewController new];
    vc.delegate = self;
    vc.modalPresentationStyle = UIModalPresentationFullScreen;
    vc.allowsPictureInPicturePlayback = YES;
    vc.showsPlaybackControls = YES;
    _player_view_controller = vc;
    _pending_view = auto_show ? nil : vc;
    if (auto_show) [self showViewController:vc];
    [self loadEpisodeAt:position completion:completion_handler];
}
-(void)loadEpisodeAt:(long)position completion:(void(^)(BOOL errored))completion {
    NSUInteger attempt = ++_generation;
    _loading = YES;
    [_player_view_controller.player pause];
    anixart::ReleaseID release = _release_id;
    anixart::EpisodeSourceID source = _source_id;
    __block NSMutableDictionary<NSString*,NSURL*>* resolved = [NSMutableDictionary dictionary];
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
            if (completion) completion(YES);
            [self showFailureForPosition:position];
            return;
        }
        self->_source_position = position;
        self->_streams = [resolved copy];
        self->_selected_quality = chooseQuality(resolved);
        self->_selected_stream_url = self->_streams[self->_selected_quality];
        [self replaceStream:self->_selected_stream_url time:kCMTimeZero play:YES];
        if (completion) completion(NO);
    }];
}
-(void)showFailureForPosition:(long)position {
    if (!_player_view_controller.presentingViewController) return;
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Видео недоступно" message:@"Не удалось открыть выбранный поток. Можно повторить запрос или вернуться к списку серий." preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Повторить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
        [self loadEpisodeAt:position completion:nil];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Закрыть" style:UIAlertActionStyleCancel handler:^(UIAlertAction* action) {
        [self->_player_view_controller dismissViewControllerAnimated:YES completion:nil];
    }]];
    [self showViewController:alert];
}
-(void)replaceStream:(NSURL*)url time:(CMTime)time play:(BOOL)play {
    if (!url || !_player_view_controller) return;
    [self removeObservers];
    AVPlayer* player = _player_view_controller.player;
    if (!player) {
        player = [AVPlayer new];
        _player_view_controller.player = player;
    }
    [player pause];
    AVPlayerItem* item = [AVPlayerItem playerItemWithURL:url];
    AVMutableMetadataItem* title = [AVMutableMetadataItem new];
    title.identifier = AVMetadataCommonIdentifierTitle;
    title.value = _source_position >= 0 ? [NSString stringWithFormat:@"AniSaturn · Серия %ld",_source_position] : @"AniSaturn";
    title.extendedLanguageTag = @"und";
    item.externalMetadata = @[title];
    player.actionAtItemEnd = AVPlayerActionAtItemEndPause;
    [player replaceCurrentItemWithPlayerItem:item];

    __weak PlayerController* weakSelf = self;
    _end_observer = [[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemDidPlayToEndTimeNotification object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification* note) {
        PlayerController* owner = weakSelf;
        if (owner && [[NSUserDefaults standardUserDefaults] boolForKey:NextKey]) [owner moveEpisode:1];
    }];
    _failure_observer = [[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemFailedToPlayToEndTimeNotification object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification* note) {
        PlayerController* owner = weakSelf;
        if (owner) [owner showFailureForPosition:owner.source_position];
    }];
    [self installControls];
    if (@available(iOS 16.0, *)) player.defaultRate = self.speed;
    if (CMTIME_IS_NUMERIC(time) && CMTimeCompare(time,kCMTimeZero) > 0) {
        [player seekToTime:time toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished) {
            if (finished && player.currentItem == item && play) {
                [player play];
                player.rate = self.speed;
            }
        }];
    } else if (play) {
        [player play];
        player.rate = self.speed;
    }
}
-(void)installControls {
    // AVKit owns the timeline, subtitles/audio tracks, PiP and fullscreen.
    // Our separate overlay gives access to episode and quality controls.
    UIView* overlay = _player_view_controller.contentOverlayView;
    if (!overlay || [overlay viewWithTag:17428]) return;
    UIButton* button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tag = 17428;
    [button setImage:[UIImage systemImageNamed:@"gearshape.fill"] forState:UIControlStateNormal];
    button.tintColor = UIColor.whiteColor;
    button.backgroundColor = [UIColor colorWithWhite:0 alpha:0.68];
    button.layer.cornerRadius = 21;
    button.accessibilityLabel = @"Настройки просмотра";
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [button addTarget:self action:@selector(showPlayerOptions) forControlEvents:UIControlEventTouchUpInside];
    [overlay addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [button.topAnchor constraintEqualToAnchor:overlay.safeAreaLayoutGuide.topAnchor constant:12],
        [button.widthAnchor constraintEqualToConstant:44],
        [button.heightAnchor constraintEqualToConstant:44]
    ]];
}
-(void)showPlayerOptions {
    if (_loading || !_player_view_controller.presentingViewController) return;
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Настройки просмотра" message:_selected_quality ? [NSString stringWithFormat:@"Качество: %@",_selected_quality] : nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Качество видео" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{[self showQualityOptions];});}]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Скорость" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{[self showSpeedOptions];});}]];
    [alert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Назад %ld сек.",(long)_skip] style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {[self seekBy:-self->_skip];}]];
    [alert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Вперед %ld сек.",(long)_skip] style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {[self seekBy:self->_skip];}]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Интервал перемотки" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 400 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{[self showSkipOptions];});}]];
    if ([self positionOffset:-1]) [alert addAction:[UIAlertAction actionWithTitle:@"Предыдущая серия" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {[self moveEpisode:-1];}]];
    if ([self positionOffset:1]) [alert addAction:[UIAlertAction actionWithTitle:@"Следующая серия" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {[self moveEpisode:1];}]];
    BOOL autoNext = [[NSUserDefaults standardUserDefaults] boolForKey:NextKey];
    [alert addAction:[UIAlertAction actionWithTitle:(autoNext ? @"Автопереход: вкл." : @"Автопереход: выкл.") style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
        [[NSUserDefaults standardUserDefaults] setBool:!autoNext forKey:NextKey];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];
    [self showViewController:alert];
}
-(void)showQualityOptions {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Качество" message:nil preferredStyle:UIAlertControllerStyleAlert];
    for (NSString* label in [[_streams allKeys] sortedArrayUsingSelector:@selector(localizedStandardCompare:)]) {
        NSString* title = [label isEqualToString:_selected_quality] ? [label stringByAppendingString:@" ✓"] : label;
        [alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
            if ([label isEqualToString:self->_selected_quality]) return;
            AVPlayer* player = self->_player_view_controller.player;
            CMTime time = player.currentTime;
            BOOL shouldPlay = player.timeControlStatus != AVPlayerTimeControlStatusPaused;
            if (player.rate > 0) self->_speed = player.rate;
            self->_selected_quality = label;
            self->_selected_stream_url = self->_streams[label];
            [[NSUserDefaults standardUserDefaults] setObject:label forKey:QualityKey];
            [self replaceStream:self->_selected_stream_url time:time play:shouldPlay];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [self showViewController:alert];
}
-(void)showSpeedOptions {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:@"Скорость воспроизведения" message:nil preferredStyle:UIAlertControllerStyleAlert];
    for (NSNumber* speed in @[@0.5,@0.75,@1.0,@1.25,@1.5,@1.75,@2.0]) {
        [alert addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@×%@",speed,(fabsf(speed.floatValue-_speed)<0.001f ? @" ✓" : @"")] style:UIAlertActionStyleDefault handler:^(UIAlertAction* action) {
            self->_speed = speed.floatValue;
            [[NSUserDefaults standardUserDefaults] setFloat:self->_speed forKey:SpeedKey];
            AVPlayer* player = self->_player_view_controller.player;
            if (@available(iOS 16.0,*)) player.defaultRate = self->_speed;
            if (player.timeControlStatus != AVPlayerTimeControlStatusPaused) player.rate = self->_speed;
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
-(void)seekBy:(NSTimeInterval)seconds {
    AVPlayer* player = _player_view_controller.player;
    if (!player.currentItem) return;
    double now = CMTimeGetSeconds(player.currentTime);
    double duration = CMTimeGetSeconds(player.currentItem.duration);
    if (!std::isfinite(now)) return;
    double target = std::max(0.0,now+seconds);
    if (std::isfinite(duration)) target = std::min(target,duration);
    [player seekToTime:CMTimeMakeWithSeconds(target,600)];
}
-(NSNumber*)positionOffset:(NSInteger)offset {
    NSUInteger index = [_positions indexOfObject:@(_source_position)];
    if (index == NSNotFound) return nil;
    NSInteger candidate = (NSInteger)index + offset;
    if (candidate < 0 || candidate >= (NSInteger)_positions.count) return nil;
    return _positions[candidate];
}
-(void)moveEpisode:(NSInteger)offset {
    if (_loading || (!_player_view_controller.presentingViewController && !_pip_active)) return;
    NSNumber* next = [self positionOffset:offset];
    if (!next) return;
    [self loadEpisodeAt:next.longValue completion:^(BOOL failed) {
        if (failed) return;
        anixart::ReleaseID release = self->_release_id;
        anixart::EpisodeSourceID source = self->_source_id;
        int32_t position = (int32_t)self->_source_position;
        [self->_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
            api->episodes().add_watched_episode(release,source,position);
            return NO;
        } withUICompletion:^{}];
    }];
}
-(void)showAndRunPlayer {
    AVPlayerViewController* vc = _player_view_controller;
    [self showViewController:vc];
    _pending_view = nil;
    [vc.player play];
}
-(void)playWithURL:(NSURL*)url {
    if (!url) return;
    AVPlayerViewController* vc = _player_view_controller;
    if (!vc) {
        vc = [AVPlayerViewController new];
        vc.delegate = self;
        vc.modalPresentationStyle = UIModalPresentationFullScreen;
        vc.allowsPictureInPicturePlayback = YES;
        _player_view_controller = vc;
    }
    _generation++;
    _positions = @[];
    _streams = @{};
    _selected_quality = nil;
    _source_position = -1;
    _speed = 1.0f;
    _skip = 10;
    _selected_stream_url = url;
    [self showViewController:vc];
    [self replaceStream:url time:kCMTimeZero play:YES];
}
-(AVPlayerViewController*)getPlayer { return _player_view_controller; }
+(instancetype)sharedInstance {
    static PlayerController* instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{instance = [PlayerController new];});
    return instance;
}
-(void)playerViewControllerWillStartPictureInPicture:(AVPlayerViewController*)vc { _pip_active = YES; _restored_pip = NO; }
-(void)playerViewControllerDidStopPictureInPicture:(AVPlayerViewController*)vc {
    _pip_active = NO;
    if (!_restored_pip && !vc.presentingViewController) { [vc.player pause]; vc.player = nil; [self removeObservers]; }
    _restored_pip = NO;
}
-(void)playerViewController:(AVPlayerViewController*)vc restoreUserInterfaceForPictureInPictureStopWithCompletionHandler:(void (^)(BOOL))completion {
    _restored_pip = YES;
    UIViewController* top = [self topController];
    if (vc.presentingViewController || top == vc) { completion(YES); return; }
    if (!top) { completion(NO); return; }
    [top presentViewController:vc animated:NO completion:^{completion(YES);}];
}
@end
