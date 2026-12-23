#import "AniCinemaProcessing.h"
#import <MediaToolbox/MediaToolbox.h>
#import <CoreImage/CoreImage.h>
#import <AudioToolbox/AudioToolbox.h>
#include <atomic>
#include <memory>
#include <cmath>

namespace {
struct GainState { std::atomic<float> multiplier{1.f}; std::atomic<bool> ready{false}; };
struct TapContext { std::shared_ptr<GainState> gain; int format=0; };
static void tapInit(MTAudioProcessingTapRef tap, void* info, void** storage) {*storage=info;}
static void tapFinalize(MTAudioProcessingTapRef tap) {delete static_cast<TapContext*>(MTAudioProcessingTapGetStorage(tap));}
static void tapPrepare(MTAudioProcessingTapRef tap,CMItemCount frames,const AudioStreamBasicDescription* desc){
    auto* ctx=static_cast<TapContext*>(MTAudioProcessingTapGetStorage(tap));if(!ctx||!desc)return;
    ctx->format=0;
    if(desc->mFormatID==kAudioFormatLinearPCM && (desc->mFormatFlags&kAudioFormatFlagIsPacked)){
        if((desc->mFormatFlags&kAudioFormatFlagIsFloat)&&desc->mBitsPerChannel==32)ctx->format=1;
        else if((desc->mFormatFlags&kAudioFormatFlagIsSignedInteger)&&desc->mBitsPerChannel==16)ctx->format=2;
    }
}
static void tapUnprepare(MTAudioProcessingTapRef tap) {}
// Soft-knee limiter: no sample can exceed full scale, no allocations in the realtime callback.
static inline float limited(float value) {
    float a=std::fabs(value);if(a<=.90f)return value;
    float excess=a-.90f;
    return std::copysign(.90f+.10f*(excess/(excess+.10f)),value);
}
static void tapProcess(MTAudioProcessingTapRef tap,CMItemCount frames,MTAudioProcessingTapFlags flags,AudioBufferList* buffers,CMItemCount* outFrames,MTAudioProcessingTapFlags* outFlags) {
    OSStatus status=MTAudioProcessingTapGetSourceAudio(tap,frames,buffers,outFlags,nullptr,outFrames);if(status!=noErr){*outFrames=0;return;}
    auto* ctx=static_cast<TapContext*>(MTAudioProcessingTapGetStorage(tap));if(!ctx||!ctx->format)return;
    ctx->gain->ready.store(true,std::memory_order_relaxed);
    float multiplier=ctx->gain->multiplier.load(std::memory_order_relaxed);if(multiplier<=1.f)return;
    for(UInt32 b=0;b<buffers->mNumberBuffers;b++){
        AudioBuffer& ab=buffers->mBuffers[b];if(!ab.mData)continue;
        if(ctx->format==1){float* p=(float*)ab.mData;for(size_t i=0;i<ab.mDataByteSize/sizeof(float);i++) p[i]=limited(p[i]*multiplier);}
        else {int16_t* p=(int16_t*)ab.mData;for(size_t i=0;i<ab.mDataByteSize/sizeof(int16_t);i++) p[i]=(int16_t)std::lround(limited((p[i]/32768.f)*multiplier)*32767.f);}
    }
}
static BOOL fileCompatible(AVAsset* a){
    if(![a isKindOfClass:AVURLAsset.class])return NO;
    NSURL* url=((AVURLAsset*)a).URL;
    return url.isFileURL||[@[@"mp4",@"m4v",@"mov",@"mp3",@"m4a",@"aac"] containsObject:url.pathExtension.lowercaseString];
}
}

@interface AniCinemaProcessing () {
    std::shared_ptr<GainState> _gainState;
}
@property(nonatomic,weak) AVPlayer* player;
@property(nonatomic,weak) AVPlayerItem* item;
@property(nonatomic) BOOL compatibleFile;
@property(nonatomic) BOOL enhancementReady;
@property(nonatomic,readwrite) float gain;
@property(nonatomic,readwrite) NSInteger enhancementMode;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) NSUInteger enhancementGeneration;
@end

@implementation AniCinemaProcessing
-(instancetype)init{if((self=[super init])){_gain=1.f;_gainState=std::make_shared<GainState>();}return self;}
-(BOOL)canBoost {return _item&&_compatibleFile&&_gainState&&_gainState->ready.load(std::memory_order_relaxed);}
-(BOOL)canEnhance {return _item&&_compatibleFile&&_enhancementReady;}
-(void)preparePlayer:(AVPlayer*)player {
    AVPlayerItem* item=player.currentItem;
    if(_player==player&&_item==item)return;
    _player=player;_item=item;_generation++;_enhancementGeneration++;_gainState=std::make_shared<GainState>();
    _compatibleFile=NO;_enhancementReady=NO;_enhancementMode=0;
    _gain=fminf(_gain,1.f);player.volume=_gain;
    if(!item||!fileCompatible(item.asset))return;
    AVAsset* asset=item.asset;NSUInteger gen=_generation;__weak AniCinemaProcessing* weakSelf=self;
    [asset loadValuesAsynchronouslyForKeys:@[@"tracks",@"hasProtectedContent"] completionHandler:^{
        if([asset statusOfValueForKey:@"tracks" error:nil]!=AVKeyValueStatusLoaded||[asset statusOfValueForKey:@"hasProtectedContent" error:nil]!=AVKeyValueStatusLoaded||asset.hasProtectedContent)return;
        NSArray<AVAssetTrack*>* audio=[asset tracksWithMediaType:AVMediaTypeAudio];
        BOOL video=[asset tracksWithMediaType:AVMediaTypeVideo].count>0;
        dispatch_async(dispatch_get_main_queue(),^{
            AniCinemaProcessing* owner=weakSelf;if(!owner||owner->_generation!=gen||owner->_item!=item||owner->_player.currentItem!=item)return;
            owner->_compatibleFile=YES;owner->_enhancementReady=video;
            NSMutableArray* input=[NSMutableArray array];
            for(AVAssetTrack* track in audio){
                TapContext* context=new TapContext{owner->_gainState,0};
                MTAudioProcessingTapCallbacks callbacks={kMTAudioProcessingTapCallbacksVersion_0,context,tapInit,tapFinalize,tapPrepare,tapUnprepare,tapProcess};
                MTAudioProcessingTapRef tap=nullptr;
                OSStatus result=MTAudioProcessingTapCreate(kCFAllocatorDefault,&callbacks,kMTAudioProcessingTapCreationFlag_PostEffects,&tap);
                if(result!=noErr||!tap){delete context;continue;}
                AVMutableAudioMixInputParameters* param=[AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
                param.audioTapProcessor=tap;CFRelease(tap);[input addObject:param];
            }
            if(input.count){AVMutableAudioMix* mix=[AVMutableAudioMix audioMix];mix.inputParameters=input;item.audioMix=mix;}
        });
    }];
}
-(float)setRequestedGain:(float)value {
    value=fminf(2.f,fmaxf(0.f,value));
    if(value>1.f&&!self.canBoost)value=1.f;
    _gain=value;if(_gainState)_gainState->multiplier.store(fmaxf(1.f,value),std::memory_order_relaxed);
    _player.volume=fminf(1.f,value);return value;
}
-(void)setEnhancementMode:(NSInteger)mode completion:(void(^)(BOOL,NSString*))completion {
    NSUInteger revision=++_enhancementGeneration;
    AVPlayerItem* item=_item;
    if(mode==0){item.videoComposition=nil;_enhancementMode=0;if(completion)completion(YES,@"Апскейл выключен");return;}
    if(!self.canEnhance||item.status!=AVPlayerItemStatusReadyToPlay){if(completion)completion(NO,@"Апскейл недоступен для этого видеопотока");return;}
    AVAsset* asset=item.asset;__weak AniCinemaProcessing* weakSelf=self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        AVAssetTrack* track=[asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
        CGSize source=CGSizeApplyAffineTransform(track.naturalSize,track.preferredTransform);source=CGSizeMake(fabs(source.width),fabs(source.height));
        if(source.width<1||source.height<1){dispatch_async(dispatch_get_main_queue(),^{if(completion)completion(NO,@"Не удалось определить кадр");});return;}
        CGFloat wanted=mode==1?1.25:mode==2?1.6:2.0;
        CGFloat scale=fmax(1.0,fmin(wanted,2560.0/fmax(source.width,source.height)));
        CGSize target=CGSizeMake(floor(source.width*scale/2)*2,floor(source.height*scale/2)*2);
        CGFloat sharpness=mode==1?.18:mode==2?.38:.5;
        AVVideoComposition* base=[AVVideoComposition videoCompositionWithAsset:asset applyingCIFiltersWithHandler:^(AVAsynchronousCIImageFilteringRequest* req){
            @autoreleasepool {
                CIImage* original=req.sourceImage;CGRect bounds=original.extent;
                if(CGRectIsEmpty(bounds)){[req finishWithImage:original context:nil];return;}
                CIImage* image=[original imageByApplyingTransform:CGAffineTransformMakeTranslation(-bounds.origin.x,-bounds.origin.y)];
                CGFloat factor=target.width/bounds.size.width;CGFloat ratio=(target.height/bounds.size.height)/factor;
                CIFilter* lanczos=[CIFilter filterWithName:@"CILanczosScaleTransform"];[lanczos setValue:image forKey:kCIInputImageKey];[lanczos setValue:@(factor) forKey:kCIInputScaleKey];[lanczos setValue:@(ratio) forKey:kCIInputAspectRatioKey];
                CIImage* scaled=lanczos.outputImage?:[image imageByApplyingTransform:CGAffineTransformMakeScale(factor,factor*ratio)];
                CIFilter* sharpen=[CIFilter filterWithName:@"CISharpenLuminance"];[sharpen setValue:[scaled imageByClampingToExtent] forKey:kCIInputImageKey];[sharpen setValue:@(sharpness) forKey:kCIInputSharpnessKey];
                CIImage* output=[(sharpen.outputImage?:scaled) imageByCroppingToRect:CGRectMake(0,0,target.width,target.height)];
                [req finishWithImage:output context:nil];
            }
        }];
        AVMutableVideoComposition* comp=[base mutableCopy];comp.renderSize=target;
        dispatch_async(dispatch_get_main_queue(),^{
            AniCinemaProcessing* owner=weakSelf;if(!owner||owner->_enhancementGeneration!=revision||owner->_item!=item||owner->_player.currentItem!=item)return;
            if(!comp){if(completion)completion(NO,@"Апскейл не удалось включить");return;}
            item.videoComposition=comp;owner->_enhancementMode=mode;
            if(completion)completion(YES,[NSString stringWithFormat:@"FX · %.0f × %.0f",target.width,target.height]);
        });
    });
}
@end
