#import "AniCinemaProcessing.h"
#import "AniDepthRelight.h"
#import "AniSpatialSR.h"
#import <MediaToolbox/MediaToolbox.h>
#import <CoreImage/CoreImage.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <AudioToolbox/AudioToolbox.h>
#include <atomic>
#include <memory>
#include <cmath>
#include "AniCinemaGeometry.hpp"

namespace {
struct GainState { std::atomic<float> multiplier{1.f}; std::atomic<bool> ready{false}; };
struct TapContext { std::shared_ptr<GainState> gain; int format=0; };
static void tapInit(MTAudioProcessingTapRef tap, void* info, void** storage) {*storage=info;}
static void tapFinalize(MTAudioProcessingTapRef tap) {delete static_cast<TapContext*>(MTAudioProcessingTapGetStorage(tap));}
static void tapPrepare(MTAudioProcessingTapRef tap,CMItemCount frames,const AudioStreamBasicDescription* desc){
    auto* ctx=static_cast<TapContext*>(MTAudioProcessingTapGetStorage(tap));if(!ctx||!desc)return;
    ctx->format=0;ctx->gain->ready.store(false,std::memory_order_relaxed);
    if(desc->mFormatID==kAudioFormatLinearPCM && (desc->mFormatFlags&kAudioFormatFlagIsPacked)){
        if((desc->mFormatFlags&kAudioFormatFlagIsFloat)&&desc->mBitsPerChannel==32)ctx->format=1;
        else if((desc->mFormatFlags&kAudioFormatFlagIsSignedInteger)&&desc->mBitsPerChannel==16)ctx->format=2;
    }
}
static void tapUnprepare(MTAudioProcessingTapRef tap) {
    auto* ctx=static_cast<TapContext*>(MTAudioProcessingTapGetStorage(tap));if(ctx){ctx->format=0;ctx->gain->ready.store(false,std::memory_order_relaxed);}
}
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
static BOOL definitelyHLS(AVAsset* a) {
    if(![a isKindOfClass:AVURLAsset.class])return NO;
    NSString* path=((AVURLAsset*)a).URL.path.lowercaseString;
    return [path containsString:@".m3u8"]||[path containsString:@".m3u"];
}

// Sample only 36 pixels, one time per second, on the render queue.
// No images or fingerprints are persisted or sent anywhere.
static ani::cinema::SceneSignature sceneSignatureFromBuffer(CVPixelBufferRef buffer) {
    ani::cinema::SceneSignature sig;
    if(!buffer||CVPixelBufferGetPixelFormatType(buffer)!=kCVPixelFormatType_32BGRA)return sig;
    if(CVPixelBufferLockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly)!=kCVReturnSuccess)return sig;
    size_t width=CVPixelBufferGetWidth(buffer),height=CVPixelBufferGetHeight(buffer),stride=CVPixelBufferGetBytesPerRow(buffer);
    const uint8_t* bytes=(const uint8_t*)CVPixelBufferGetBaseAddress(buffer);
    if(bytes&&width&&height&&stride>=width*4){
        for(unsigned y=0;y<8;y++)for(unsigned x=0;x<8;x++){
            const uint8_t* px=bytes+(height*(2*y+1)/16)*stride+(width*(2*x+1)/16)*4;
            sig.luma[y*8+x]=uint8_t((77u*px[2]+150u*px[1]+29u*px[0])>>8);
        }
        sig.valid=true;
    }
    CVPixelBufferUnlockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly);return sig;
}
static UIColor* ambientFromBuffer(CVPixelBufferRef buffer) {
    if(CVPixelBufferGetPixelFormatType(buffer)!=kCVPixelFormatType_32BGRA)return nil;
    if(CVPixelBufferLockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly)!=kCVReturnSuccess)return nil;
    size_t width=CVPixelBufferGetWidth(buffer),height=CVPixelBufferGetHeight(buffer),stride=CVPixelBufferGetBytesPerRow(buffer);
    const uint8_t* bytes=(const uint8_t*)CVPixelBufferGetBaseAddress(buffer);
    double r=0,g=0,b=0,w=0;
    if(bytes&&width&&height){
        for(int y=1;y<=6;y++)for(int x=1;x<=6;x++){
            const uint8_t* px=bytes+(height*y/7)*stride+(width*x/7)*4;
            double v=MAX(px[0],MAX(px[1],px[2]))/255.0;
            if(v<.08)continue; // black letterbox and scene fades mustn't dominate
            double weight=.5+v;
            b+=px[0]*weight;g+=px[1]*weight;r+=px[2]*weight;w+=weight;
        }
    }
    CVPixelBufferUnlockBaseAddress(buffer,kCVPixelBufferLock_ReadOnly);
    if(w==0)return nil;
    return [UIColor colorWithRed:r/(255*w) green:g/(255*w) blue:b/(255*w) alpha:1];
}

static CIImage* normalizedImage(CVPixelBufferRef px,CGAffineTransform transform) {
    CIImage* image=[CIImage imageWithCVPixelBuffer:px];
    if(!CGAffineTransformIsIdentity(transform))image=[image imageByApplyingTransform:transform];
    CGRect e=image.extent;
    if(CGRectIsEmpty(e)||CGRectIsInfinite(e))return nil;
    return [image imageByApplyingTransform:CGAffineTransformMakeTranslation(-e.origin.x,-e.origin.y)];
}

// A real resampling pass, not an AVPlayer resolution label. Core Image performs
// the filters on the GPU. Clamp the scale to a sensible mobile render budget.
static CIImage* enhancedImage(CIImage* image,NSInteger mode,CGSize outputSize,BOOL fill) {
    CGRect s=image.extent;if(s.size.width<1||s.size.height<1)return nil;
    double scale=ani::cinema::enhancementFactor((int)mode,s.size.width,s.size.height);
    CIFilter* lanczos=[CIFilter filterWithName:@"CILanczosScaleTransform"];
    [lanczos setValue:image forKey:kCIInputImageKey];
    [lanczos setValue:@(scale) forKey:kCIInputScaleKey];
    [lanczos setValue:@1 forKey:kCIInputAspectRatioKey];
    CIImage* scaled=lanczos.outputImage?:[image imageByApplyingTransform:CGAffineTransformMakeScale(scale,scale)];
    CGRect target=scaled.extent;
    if(CGRectIsEmpty(target)||CGRectIsInfinite(target))return nil;
    if(mode==4){
        // Cinematic is a deliberately moderate GPU lighting/grade prototype.
        // Work at the bounded intermediate resolution; no new model is claimed.
        CIFilter* tone=[CIFilter filterWithName:@"CIHighlightShadowAdjust"];
        [tone setValue:scaled forKey:kCIInputImageKey];
        [tone setValue:@.24 forKey:@"inputShadowAmount"];
        [tone setValue:@.82 forKey:@"inputHighlightAmount"];
        scaled=[(tone.outputImage?:scaled) imageByCroppingToRect:target];
        CIFilter* contrast=[CIFilter filterWithName:@"CIColorControls"];
        [contrast setValue:scaled forKey:kCIInputImageKey];
        [contrast setValue:@.94 forKey:kCIInputSaturationKey];
        [contrast setValue:@1.055 forKey:kCIInputContrastKey];
        [contrast setValue:@0 forKey:kCIInputBrightnessKey];
        scaled=[(contrast.outputImage?:scaled) imageByCroppingToRect:target];
        CIFilter* detail=[CIFilter filterWithName:@"CIUnsharpMask"];
        [detail setValue:[scaled imageByClampingToExtent] forKey:kCIInputImageKey];
        [detail setValue:@2.0 forKey:kCIInputRadiusKey];
        [detail setValue:@.26 forKey:kCIInputIntensityKey];
        scaled=[(detail.outputImage?:scaled) imageByCroppingToRect:target];
    }
    CIFilter* sharp=[CIFilter filterWithName:@"CISharpenLuminance"];
    [sharp setValue:[scaled imageByClampingToExtent] forKey:kCIInputImageKey];
    [sharp setValue:@(mode==1?.18:mode==2?.38:mode==4?.12:.50) forKey:kCIInputSharpnessKey];
    CIImage* result=[(sharp.outputImage?:scaled) imageByCroppingToRect:target];
    // Match AVPlayerLayer's fit/fill exactly. Transparent letterboxes leave
    // the original surface visible, including the host's ambient backdrop.
    auto placement=ani::cinema::aspectPlacement(target.size.width,target.size.height,outputSize.width,outputSize.height,fill);
    if(placement.scale<=0)return nil;
    CGFloat fitted=placement.scale;
    result=[result imageByApplyingTransform:CGAffineTransformMakeTranslation(-target.origin.x,-target.origin.y)];
    result=[result imageByApplyingTransform:CGAffineTransformMakeScale(fitted,fitted)];
    result=[result imageByApplyingTransform:CGAffineTransformMakeTranslation(placement.x,placement.y)];
    CGRect viewport=CGRectMake(0,0,outputSize.width,outputSize.height);
    CIImage* transparent=[[CIImage imageWithColor:[CIColor colorWithRed:0 green:0 blue:0 alpha:0]] imageByCroppingToRect:viewport];
    return [[result imageByCompositingOverImage:transparent] imageByCroppingToRect:viewport];
}
// Spatial CNN output has already been reconstructed; avoid the legacy
// Lanczos + sharpening filters on top of it. Match existing fit/fill geometry.
static CIImage* placeSpatialImage(CIImage* result,CGSize outputSize,BOOL fill) {
    CGRect target=result.extent;
    if(!result||CGRectIsEmpty(target)||CGRectIsInfinite(target))return nil;
    auto placement=ani::cinema::aspectPlacement(target.size.width,target.size.height,outputSize.width,outputSize.height,fill);
    if(placement.scale<=0)return nil;
    result=[result imageByApplyingTransform:CGAffineTransformMakeTranslation(-target.origin.x,-target.origin.y)];
    result=[result imageByApplyingTransform:CGAffineTransformMakeScale(placement.scale,placement.scale)];
    result=[result imageByApplyingTransform:CGAffineTransformMakeTranslation(placement.x,placement.y)];
    CGRect viewport=CGRectMake(0,0,outputSize.width,outputSize.height);
    CIImage* transparent=[[CIImage imageWithColor:[CIColor colorWithRed:0 green:0 blue:0 alpha:0]] imageByCroppingToRect:viewport];
    return [[result imageByCompositingOverImage:transparent] imageByCroppingToRect:viewport];
}
}

@interface AniEnhancedSurface : UIView
@end
@implementation AniEnhancedSurface
+(Class)layerClass {return CAMetalLayer.class;}
-(instancetype)init {
    if((self=[super initWithFrame:CGRectZero])){
        self.opaque=NO;self.userInteractionEnabled=NO;self.accessibilityElementsHidden=YES;
        CAMetalLayer* metal=(CAMetalLayer*)self.layer;
        metal.device=MTLCreateSystemDefaultDevice();
        metal.pixelFormat=MTLPixelFormatBGRA8Unorm;
        metal.framebufferOnly=NO;metal.opaque=NO;metal.allowsNextDrawableTimeout=YES;
        CGColorSpaceRef colors=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);metal.colorspace=colors;CGColorSpaceRelease(colors);
        self.alpha=.001;
    }
    return self;
}
-(void)layoutSubviews {
    [super layoutSubviews];
    CGFloat scale=self.window.screen.scale?:UIScreen.mainScreen.scale;
    CGSize s=CGSizeMake(self.bounds.size.width*scale,self.bounds.size.height*scale);
    CGFloat ceiling=2560./MAX(1.,MAX(s.width,s.height));
    CGFloat clamp=MIN(1.,ceiling);
    CGSize drawable=CGSizeMake(MAX(1.,floor(s.width*clamp)),MAX(1.,floor(s.height*clamp)));
    CAMetalLayer* metal=(CAMetalLayer*)self.layer;
    if(!CGSizeEqualToSize(metal.drawableSize,drawable))metal.drawableSize=drawable;
}
@end

@interface AniCinemaProcessing () {
    std::shared_ptr<GainState> _gainState;
    CVPixelBufferRef _lastPixelBuffer;
    ani::cinema::SceneSignature _depthSignature;
    ani::cinema::AdaptiveSR _adaptiveSR;
}
@property(nonatomic,weak) AVPlayer* player;
@property(nonatomic,weak) AVPlayerItem* item;
@property(nonatomic,strong) AVPlayerItemVideoOutput* videoOutput;
@property(nonatomic,strong) AVMediaSelectionGroup* legibleGroup;
@property(nonatomic,strong) AniEnhancedSurface* renderSurface;
@property(nonatomic,strong) CIContext* renderContext;
@property(nonatomic,strong) id<MTLCommandQueue> commandQueue;
@property(nonatomic,strong) dispatch_queue_t workQueue;
@property(nonatomic,strong) UIColor* ambientColor;
@property(nonatomic) BOOL enhancementReady;
@property(nonatomic,readwrite) BOOL displayingEnhancedFrame;
@property(nonatomic,readwrite) float gain;
@property(nonatomic,readwrite) NSInteger enhancementMode;
@property(nonatomic) NSInteger requestedMode;
@property(nonatomic,copy) NSString* srFallbackReason;
@property(nonatomic,readwrite) BOOL hybridDepthApplied;
@property(nonatomic) double lastPiperMilliseconds;
@property(nonatomic) unsigned cinematicSlowStreak;
@property(nonatomic,strong) AniDepthRelight* depthRelight;
@property(nonatomic,strong) AniPiperSR* piperSR;
@property(nonatomic,strong) AniAnime4K* animeSR;
@property(nonatomic,readwrite) double spatialSRMilliseconds;
@property(nonatomic) NSUInteger spatialSRFrames;
@property(nonatomic) double spatialSRTotalMS;
@property(nonatomic) double spatialSRMaxMS;
@property(nonatomic,strong) CIContext* depthContext;
@property(nonatomic,strong) dispatch_queue_t depthQueue;
@property(nonatomic,strong) AniDepthSnapshot* latestDepth;
@property(nonatomic) double depthTime;
@property(nonatomic) CFTimeInterval nextDepthRequest;
@property(nonatomic) BOOL depthInFlight;
@property(nonatomic) BOOL depthFailed;
@property(nonatomic,readwrite) BOOL neuralFrameApplied;
@property(nonatomic) BOOL fillVideo;
@property(nonatomic) BOOL suspended;
@property(nonatomic) BOOL inFlight;
@property(nonatomic) BOOL redraw;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) NSUInteger renderRevision;
@property(nonatomic) NSUInteger requestRevision;
@property(nonatomic) CFTimeInterval lastFrameHostTime;
@property(nonatomic) CFTimeInterval lastPresentedHostTime;
@property(nonatomic) CFTimeInterval lastColorHostTime;
@property(nonatomic) double lastPixelTime;
@property(nonatomic) CGSize lastDrawSize;
@property(nonatomic) CGAffineTransform videoTransform;
@property(nonatomic,copy) void(^pendingCompletion)(BOOL,NSString*);
@end

@implementation AniCinemaProcessing
-(instancetype)init{
    if((self=[super init])){
        _gain=1.f;_gainState=std::make_shared<GainState>();
        _workQueue=dispatch_queue_create("com.anidelux.cinema.frames",DISPATCH_QUEUE_SERIAL);
        _depthQueue=dispatch_queue_create("com.anidelux.cinema.neural",DISPATCH_QUEUE_SERIAL);
        _depthContext=[CIContext contextWithOptions:@{kCIContextCacheIntermediates:@NO}];
        _renderSurface=[AniEnhancedSurface new];
        id<MTLDevice> device=((CAMetalLayer*)_renderSurface.layer).device;
        if(device){
            _commandQueue=[device newCommandQueue];
            _renderContext=[CIContext contextWithMTLDevice:device options:@{kCIContextCacheIntermediates:@NO}];
        }
        _depthRelight=[[AniDepthRelight alloc] initWithModelURL:nil];
        _piperSR=[[AniPiperSR alloc] initWithModelURL:nil];
        _animeSR=[[AniAnime4K alloc] initWithDevice:device sourceURL:nil];
        _videoTransform=CGAffineTransformIdentity;_lastPixelTime=-1;
    }
    return self;
}
-(void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if(_videoOutput&&_item)[_item removeOutput:_videoOutput];
    if(_lastPixelBuffer)CVPixelBufferRelease(_lastPixelBuffer);
}
-(UIView*)enhancedView {return _renderSurface;}
-(BOOL)canBoost {return _item&&_gainState&&_gainState->ready.load(std::memory_order_relaxed);}
-(BOOL)canEnhance {return _item&&_enhancementReady&&_renderContext&&_commandQueue;}
-(BOOL)canRelight {return self.canEnhance&&[AniDepthRelight bundledModelAvailable];}
-(BOOL)canPiperSR {return self.canEnhance&&[AniPiperSR bundledModelAvailable];}
-(BOOL)canAnime4K {return self.canEnhance&&[NSBundle.mainBundle URLForResource:@"AniAnime4KShader" withExtension:@"txt"]!=nil;}
-(NSInteger)selectedEnhancementMode {return _adaptiveSR.selected>=6?_adaptiveSR.selected:_requestedMode;}
-(NSString*)enhancementStatus {
    if(_adaptiveSR.selected<6)return @"";
    NSProcessInfoThermalState state=NSProcessInfo.processInfo.thermalState;
    if(_adaptiveSR.thermalPaused||state>=NSProcessInfoThermalStateSerious)
        return state>=NSProcessInfoThermalStateCritical?@"Critical · нативное видео, CNN приостановлена":state>=NSProcessInfoThermalStateSerious?@"Serious · нативное видео; возобновление после охлаждения":@"Охлаждение · ждём 10 секунд стабильного состояния";
    if(_adaptiveSR.budgetHeld)return _srFallbackReason?:@"Нативное видео · выберите CNN повторно";
    if(_adaptiveSR.downgraded)return _srFallbackReason?:@"Адаптивно: Anime4K CNN";
    if(_requestedMode==8)return _hybridDepthApplied?@"Neural Cinema · Anime4K + карта глубины":@"Neural Cinema · Anime4K, карта глубины ожидается";
    return _displayingEnhancedFrame?(_requestedMode==6?@"Активный режим: PiperSR ×2":@"Активный режим: Anime4K CNN"):(_requestedMode==6?@"PiperSR ×2 · ожидается кадр":@"Anime4K CNN · ожидается кадр");
}
-(void)hideEnhanced {
    _displayingEnhancedFrame=NO;_neuralFrameApplied=NO;_hybridDepthApplied=NO;
    // Keep an almost transparent drawable surface attached to the video. The
    // native AVPlayerLayer remains visible beneath even during an output failure.
    _renderSurface.alpha=.001;
}
-(void)releaseLastPixel {
    if(_lastPixelBuffer){CVPixelBufferRelease(_lastPixelBuffer);_lastPixelBuffer=nullptr;}
    _lastPixelTime=-1;
}
-(void)completePending:(BOOL)active message:(NSString*)message {
    auto completion=_pendingCompletion;_pendingCompletion=nil;
    if(completion)completion(active,message);
}
-(void)preparePlayer:(AVPlayer*)player {
    AVPlayerItem* item=player.currentItem;
    if(_player==player&&_item==item)return;
    AVPlayerItem* old=_item;
    if(_videoOutput&&old)[old removeOutput:_videoOutput];
    [[NSNotificationCenter defaultCenter] removeObserver:self name:AVPlayerItemTimeJumpedNotification object:old];
    _videoOutput=nil;
    _player=player;_item=item;_generation++;_renderRevision++;_requestRevision++;
    [self completePending:NO message:@"Видеопоток сменился"];
    [self releaseLastPixel];[self hideEnhanced];
    _latestDepth=nil;_depthTime=-1;_nextDepthRequest=0;_depthFailed=NO;_depthSignature={};
    _spatialSRMilliseconds=0;_spatialSRFrames=0;_spatialSRTotalMS=0;_spatialSRMaxMS=0;
    _adaptiveSR.select(0);_srFallbackReason=nil;_lastPiperMilliseconds=0;
    _enhancementReady=NO;_enhancementMode=0;_requestedMode=0;_cinematicSlowStreak=0;_legibleGroup=nil;_ambientColor=nil;
    _lastFrameHostTime=0;_lastPresentedHostTime=0;_lastColorHostTime=0;
    _videoTransform=CGAffineTransformIdentity;_redraw=NO;
    _gainState=std::make_shared<GainState>();_gain=fminf(_gain,1.f);player.volume=_gain;
    if(!item)return;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(itemTimeJumped:) name:AVPlayerItemTimeJumpedNotification object:item];
    AVAsset* asset=item.asset;NSUInteger gen=_generation;__weak AniCinemaProcessing* weakSelf=self;
    // Checking for protection is mandatory. Never use a video output on a
    // protected or unverified asset. Do not wait on tracks (HLS can be slow).
    [asset loadValuesAsynchronouslyForKeys:@[@"hasProtectedContent"] completionHandler:^{
        if([asset statusOfValueForKey:@"hasProtectedContent" error:nil]!=AVKeyValueStatusLoaded||asset.hasProtectedContent)return;
        dispatch_async(dispatch_get_main_queue(),^{
            AniCinemaProcessing* owner=weakSelf;
            if(!owner||owner->_generation!=gen||owner->_item!=item||owner->_player.currentItem!=item||!owner->_renderContext)return;
            AVPlayerItemVideoOutput* output=[[AVPlayerItemVideoOutput alloc] initWithPixelBufferAttributes:@{
                (__bridge NSString*)kCVPixelBufferPixelFormatTypeKey:@(kCVPixelFormatType_32BGRA),
                (__bridge NSString*)kCVPixelBufferMetalCompatibilityKey:@YES}];
            output.suppressesPlayerRendering=NO;
            owner->_videoOutput=output;[item addOutput:output];
        });
        // Audio mixing is file-only in AVFoundation. Check actual tracks for
        // progressive URLs, including signed URLs without a .mp4 extension.
        [asset loadValuesAsynchronouslyForKeys:@[@"tracks",@"availableMediaCharacteristicsWithMediaSelectionOptions"] completionHandler:^{
            BOOL tracksLoaded=[asset statusOfValueForKey:@"tracks" error:nil]==AVKeyValueStatusLoaded;
            NSArray<AVAssetTrack*>* audio=tracksLoaded&&!definitelyHLS(asset)?[asset tracksWithMediaType:AVMediaTypeAudio]:@[];
            AVAssetTrack* video=tracksLoaded?[asset tracksWithMediaType:AVMediaTypeVideo].firstObject:nil;
            AVMediaSelectionGroup* legible=nil;
            if([asset statusOfValueForKey:@"availableMediaCharacteristicsWithMediaSelectionOptions" error:nil]==AVKeyValueStatusLoaded)
                legible=[asset mediaSelectionGroupForMediaCharacteristic:AVMediaCharacteristicLegible];
            if(video)[video loadValuesAsynchronouslyForKeys:@[@"preferredTransform"] completionHandler:^{
                if([video statusOfValueForKey:@"preferredTransform" error:nil]!=AVKeyValueStatusLoaded)return;
                CGAffineTransform transform=video.preferredTransform;
                dispatch_async(dispatch_get_main_queue(),^{
                    AniCinemaProcessing* owner=weakSelf;
                    if(owner&&owner->_generation==gen&&owner->_item==item){
                        owner->_videoTransform=transform;owner->_redraw=YES;
                    }
                });
            }];
            dispatch_async(dispatch_get_main_queue(),^{
                AniCinemaProcessing* owner=weakSelf;
                if(!owner||owner->_generation!=gen||owner->_item!=item||owner->_player.currentItem!=item)return;
                owner->_legibleGroup=legible;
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
                // Gain deliberately remains capped until a real PCM callback
                // has been received (HLS will not provide one).
                if(input.count){AVMutableAudioMix* mix=[AVMutableAudioMix audioMix];mix.inputParameters=input;item.audioMix=mix;}
            });
        }];
    }];
}
-(float)setRequestedGain:(float)value {
    value=fminf(2.f,fmaxf(0.f,value));
    if(value>1.f&&!self.canBoost)value=1.f;
    _gain=value;if(_gainState)_gainState->multiplier.store(fmaxf(1.f,value),std::memory_order_relaxed);
    _player.volume=fminf(1.f,value);return value;
}
-(void)itemTimeJumped:(NSNotification*)notification {
    __weak auto weakSelf=self;
    dispatch_async(dispatch_get_main_queue(),^{
        AniCinemaProcessing* owner=weakSelf;
        if(owner&&notification.object==owner->_item)[owner invalidateRenderedFrame];
    });
}
-(void)invalidateRenderedFrame {
    _latestDepth=nil;_depthTime=-1;_nextDepthRequest=0;_depthSignature={};
    _renderRevision++;[self hideEnhanced];[self releaseLastPixel];_lastPresentedHostTime=0;_redraw=YES;
}
-(void)setVideoFitFill:(BOOL)fill {
    if(_fillVideo==fill)return;
    _fillVideo=fill;_renderRevision++;_latestDepth=nil;_depthTime=-1;_nextDepthRequest=0;[self hideEnhanced];_redraw=YES;
}
-(void)setRenderingSuspended:(BOOL)suspended {
    if(_suspended==suspended)return;
    _suspended=suspended;[self invalidateRenderedFrame];
}
-(void)transitionAdaptiveSRTo:(NSInteger)mode {
    if(_requestedMode==mode)return;
    _requestedMode=mode;_enhancementMode=0;_renderRevision++;_redraw=mode!=0;
    _cinematicSlowStreak=0;_latestDepth=nil;_depthTime=-1;_nextDepthRequest=0;_depthSignature={};
    _spatialSRMilliseconds=0;_spatialSRFrames=0;_spatialSRTotalMS=0;_spatialSRMaxMS=0;
    [self hideEnhanced];
}
-(void)updateAdaptiveSRAtTime:(CFTimeInterval)now {
    if(_adaptiveSR.selected<6)return;
    NSInteger mode=_adaptiveSR.update((int)NSProcessInfo.processInfo.thermalState,now);
    [self transitionAdaptiveSRTo:mode];
}
-(void)fallbackAdaptiveSR:(NSString*)reason {
    if(_adaptiveSR.selected<6)return;
    NSInteger previous=_requestedMode;
    if(previous==6)_lastPiperMilliseconds=_spatialSRMilliseconds;
    _adaptiveSR.fallback(self.canAnime4K);
    _srFallbackReason=_adaptiveSR.budgetHeld?[NSString stringWithFormat:@"Нативное видео · %@; выберите режим заново",reason]:[NSString stringWithFormat:@"Адаптивно: Anime4K · %@",reason];
    [self updateAdaptiveSRAtTime:CACurrentMediaTime()];
    [self completePending:NO message:_srFallbackReason];
}
-(void)disableCinematicForBudget:(NSString*)reason {
    if(_adaptiveSR.selected>=6){[self fallbackAdaptiveSR:reason];return;}
    _requestedMode=0;_enhancementMode=0;_cinematicSlowStreak=0;_renderRevision++;_requestRevision++;_latestDepth=nil;_depthTime=-1;
    [self hideEnhanced];[self completePending:NO message:reason];
}
-(void)setEnhancementMode:(NSInteger)mode completion:(void(^)(BOOL,NSString*))completion {
    if(mode<0||mode>8){if(completion)completion(NO,@"Неизвестный режим");return;}
    if(mode!=0&&!self.canEnhance){if(completion)completion(NO,@"Нет декодированных кадров для FX — дождитесь начала видео");return;}
    if(mode!=0&&_legibleGroup&&[_item.currentMediaSelection selectedMediaOptionInMediaSelectionGroup:_legibleGroup]){
        if(completion)completion(NO,@"FX временно недоступен при встроенных субтитрах");return;
    }
    if(mode==5&&!self.canRelight){if(completion)completion(NO,@"Нейросеть глубины недоступна");return;}
    if(mode==6&&!self.canPiperSR){if(completion)completion(NO,@"PiperSR: модель недоступна");return;}
    if((mode==7||mode==8)&&!self.canAnime4K){if(completion)completion(NO,@"Anime4K: модель недоступна");return;}
    if(mode==8&&!self.canRelight){if(completion)completion(NO,@"Neural Cinema: модель глубины недоступна");return;}
    if(mode>=4&&mode<6&&NSProcessInfo.processInfo.thermalState>=NSProcessInfoThermalStateCritical){
        if(completion)completion(NO,@"Cinematic недоступен: критическое состояние нагрева");return;
    }
    [self completePending:NO message:@"Режим изменён"];
    _requestRevision++;_renderRevision++;_cinematicSlowStreak=0;
    _spatialSRMilliseconds=0;_spatialSRFrames=0;_spatialSRTotalMS=0;_spatialSRMaxMS=0;
    _latestDepth=nil;_depthTime=-1;_nextDepthRequest=0;_depthSignature={};_depthFailed=NO;
    _adaptiveSR.select(mode>=6?(int)mode:0);_srFallbackReason=nil;_lastPiperMilliseconds=0;
    _requestedMode=mode;_enhancementMode=0;_redraw=mode!=0;[self hideEnhanced];
    if(mode==0){if(completion)completion(YES,@"Апскейл выключен");return;}
    if(mode>=6){
        [self updateAdaptiveSRAtTime:CACurrentMediaTime()];
        if(!_requestedMode){if(completion)completion(NO,self.enhancementStatus);return;}
    }
    _pendingCompletion=completion;
    NSUInteger request=_requestRevision;__weak auto weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,4*NSEC_PER_SEC),dispatch_get_main_queue(),^{
        AniCinemaProcessing* owner=weakSelf;
        if(owner&&owner->_requestRevision==request&&owner->_pendingCompletion){
            if(owner->_adaptiveSR.selected>=6){
                if(owner->_adaptiveSR.thermalPaused)[owner completePending:NO message:owner.enhancementStatus];
                else [owner fallbackAdaptiveSR:@"CNN не получила кадр за 4 секунды"];
            }else{
                owner->_requestedMode=0;owner->_enhancementMode=0;owner->_renderRevision++;
                [owner hideEnhanced];[owner completePending:NO message:@"FX не получил кадр — исходное видео сохранено"];
            }
        }
    });
}
-(void)renderFrameAtHostTime:(CFTimeInterval)hostTime {
    if(!_item||_item!=_player.currentItem)return;
    if(_gain>1.f&&!self.canBoost)[self setRequestedGain:1.f];
    BOOL hot=NSProcessInfo.processInfo.thermalState>=NSProcessInfoThermalStateSerious;
    [self updateAdaptiveSRAtTime:hostTime];
    if(_adaptiveSR.selected<6&&_requestedMode>=4&&NSProcessInfo.processInfo.thermalState>=NSProcessInfoThermalStateCritical){
        [self disableCinematicForBudget:@"Cinematic отключён: критическая температура"];
    }
    if(hot){_latestDepth=nil;_depthTime=-1;}
    if(_adaptiveSR.selected>=6&&_adaptiveSR.thermalPaused){[self hideEnhanced];[self completePending:NO message:self.enhancementStatus];return;}
    if(_suspended||!_renderSurface.window||_player.externalPlaybackActive||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        if(_displayingEnhancedFrame)[self invalidateRenderedFrame];
        return;
    }
    // Ensure native subtitles are not obscured. Native AVPlayer alone keeps
    // all timed text, system PiP and route-selection behavior intact.
    if(_legibleGroup&&[_item.currentMediaSelection selectedMediaOptionInMediaSelectionGroup:_legibleGroup]){
        if(_displayingEnhancedFrame)[self invalidateRenderedFrame];return;
    }
    if(!_videoOutput||_item.status!=AVPlayerItemStatusReadyToPlay)return;
    CAMetalLayer* layer=(CAMetalLayer*)_renderSurface.layer;
    CGSize drawSize=layer.drawableSize;
    if(drawSize.width<=1||drawSize.height<=1)return;
    if(!CGSizeEqualToSize(_lastDrawSize,drawSize)){
        _lastDrawSize=drawSize;_renderRevision++;_redraw=YES;_latestDepth=nil;_depthTime=-1;[self hideEnhanced];
    }
    double position=CMTimeGetSeconds(_player.currentTime);
    if(_displayingEnhancedFrame&&std::isfinite(position)&&_lastPixelTime>=0&&fabs(position-_lastPixelTime)>.5)
        [self invalidateRenderedFrame];
    if(_displayingEnhancedFrame&&_player.rate>0&&hostTime-_lastPresentedHostTime>.45){
        [self hideEnhanced]; // Never cover moving native playback with a stale frame.
    }
    if(_inFlight)return;
    BOOL colorDue=hostTime-_lastColorHostTime>=1.;
    if(!_requestedMode&&!colorDue&&_enhancementReady)return;
    CMTime desired=[_videoOutput itemTimeForHostTime:hostTime];
    if(!CMTIME_IS_NUMERIC(desired))desired=_player.currentTime;
    CMTime display= kCMTimeInvalid;
    CVPixelBufferRef buffer=nullptr;
    if([_videoOutput hasNewPixelBufferForItemTime:desired])
        buffer=[_videoOutput copyPixelBufferForItemTime:desired itemTimeForDisplay:&display];
    if(buffer){
        _enhancementReady=YES;_lastFrameHostTime=hostTime;
        [self releaseLastPixel];_lastPixelBuffer=buffer;
        double time=CMTimeGetSeconds(CMTIME_IS_NUMERIC(display)?display:desired);_lastPixelTime=std::isfinite(time)?time:position;
    }else if(!_redraw||!_lastPixelBuffer)return;
    if(!_lastPixelBuffer)return;
    if(_requestedMode&&_player.rate>0&&std::isfinite(position)&&_lastPixelTime>=0&&fabs(position-_lastPixelTime)>.25)return;
    if(!_requestedMode&&!colorDue)return;
    _redraw=NO;
    CVPixelBufferRef pixels=CVPixelBufferRetain(_lastPixelBuffer);
    _inFlight=YES;if(colorDue)_lastColorHostTime=hostTime;
    NSInteger mode=_requestedMode;NSUInteger rev=_renderRevision,gen=_generation;
    BOOL fill=_fillVideo;CGAffineTransform transform=_videoTransform;
    CIContext* context=_renderContext;id<MTLCommandQueue> queue=_commandQueue;
    AniDepthRelight* relight=_depthRelight;double pixelTime=_lastPixelTime;
    AniPiperSR* piper=_piperSR;AniAnime4K* anime=_animeSR;
    ani::cinema::SceneSignature currentSig;
    BOOL wantsDepth=(mode==5||mode==8)&&!hot;
    BOOL canScheduleDepth=wantsDepth&&(mode!=8||NSProcessInfo.processInfo.thermalState==NSProcessInfoThermalStateNominal);
    if(wantsDepth)currentSig=sceneSignatureFromBuffer(pixels);
    float confidence=_latestDepth?ani::cinema::sceneConfidence(currentSig,_depthSignature,pixelTime-_depthTime):0.f;
    AniDepthSnapshot* snapshot=wantsDepth&&confidence>.15f?_latestDepth:nil;
    __weak auto weakSelf=self;
    // One asynchronous prediction in flight; always use fresh native video on
    // the render queue. A scene cut discards the old map instead of smearing it.
    if(canScheduleDepth&&!_depthFailed&&currentSig.valid&&!_depthInFlight&&hostTime>=_nextDepthRequest&&(buffer||!_latestDepth)){
        _depthInFlight=YES;_nextDepthRequest=hostTime+.15;
        CVPixelBufferRef mlPixels=CVPixelBufferRetain(pixels);
        CIContext* inferenceContext=_depthContext;
        dispatch_async(_depthQueue,^{
            @autoreleasepool {
                CFTimeInterval elapsed=0.;NSError* error=nil;
                CIImage* input=normalizedImage(mlPixels,transform);
                AniDepthSnapshot* result=input?[relight estimateDepth:input context:inferenceContext inferenceTime:&elapsed error:&error]:nil;
                CVPixelBufferRelease(mlPixels);
                dispatch_async(dispatch_get_main_queue(),^{
                    AniCinemaProcessing* owner=weakSelf;if(!owner)return;
                    owner->_depthInFlight=NO;
                    if(owner->_generation!=gen||owner->_renderRevision!=rev||owner->_requestedMode!=mode||owner->_suspended)return;
                    owner->_nextDepthRequest=CACurrentMediaTime()+(mode==8?std::max(.55,ani::cinema::neuralInterval(elapsed)):ani::cinema::neuralInterval(elapsed));
                    if(!result){owner->_depthFailed=YES;owner->_latestDepth=nil;return;}
                    if(NSProcessInfo.processInfo.thermalState>=NSProcessInfoThermalStateSerious)return;
                    owner->_latestDepth=result;owner->_depthTime=pixelTime;owner->_depthSignature=currentSig;
                    if(owner->_player.rate==0)owner->_redraw=YES;
                });
            }
        });
    }
    dispatch_async(_workQueue,^{
        @autoreleasepool {
            UIColor* ambient=colorDue?ambientFromBuffer(pixels):nil;
            if(!mode){
                CVPixelBufferRelease(pixels);
                dispatch_async(dispatch_get_main_queue(),^{
                    AniCinemaProcessing* owner=weakSelf;if(!owner)return;
                    owner->_inFlight=NO;if(owner->_generation==gen&&ambient)owner->_ambientColor=ambient;
                });return;
            }
            if(mode>=6&&NSProcessInfo.processInfo.thermalState>=NSProcessInfoThermalStateSerious){
                CVPixelBufferRelease(pixels);
                dispatch_async(dispatch_get_main_queue(),^{AniCinemaProcessing* owner=weakSelf;if(!owner)return;owner->_inFlight=NO;if(owner->_generation==gen&&owner->_renderRevision==rev)[owner updateAdaptiveSRAtTime:CACurrentMediaTime()];});return;
            }
            CFTimeInterval spatialStart=CACurrentMediaTime();
            CIImage* source=normalizedImage(pixels,transform);
            BOOL usedDepth=NO;
            NSError* spatialError=nil;
            // Do not hold a drawable while the ANE model is loading/inferencing.
            // This work is already on the background serial queue with one frame in flight.
            if(mode==6&&source&&!hot)source=[piper upscale:source context:context error:&spatialError];
            if(source&&snapshot){
                CIImage* lit=[relight applySnapshot:snapshot toFrame:source confidence:(mode==8?std::min(1.f,confidence*1.35f):confidence) error:nil];
                if(lit){usedDepth=(lit!=source&&snapshot.inverseRange>0.f);source=lit;}
            }
            id<CAMetalDrawable> drawable=[layer nextDrawable];
            id<MTLCommandBuffer> command=drawable?[queue commandBuffer]:nil;
            CGSize actual=drawable?CGSizeMake(drawable.texture.width,drawable.texture.height):CGSizeZero;
            if((mode==7||mode==8)&&source&&command&&!hot)source=[anime upscale:source context:context command:command error:&spatialError];
            CIImage* image=source&&command?(mode>=6?placeSpatialImage(source,actual,fill):enhancedImage(source,mode>=4&&hot?1:(mode==5?4:mode),actual,fill)):nil;
            NSString* spatialFailure=mode>=6?(spatialError.localizedDescription?:@"CNN: кадр или GPU недоступны"):nil;
            if(!image){
                CVPixelBufferRelease(pixels);
                dispatch_async(dispatch_get_main_queue(),^{
                    AniCinemaProcessing* owner=weakSelf;if(!owner)return;
                    owner->_inFlight=NO;
                    if(owner->_generation==gen&&ambient)owner->_ambientColor=ambient;
                    if(owner->_renderRevision==rev){
                         if(mode>=6)[owner disableCinematicForBudget:spatialFailure];
                         else {[owner hideEnhanced];owner->_redraw=YES;}
                     }
                });return;
            }
            CGColorSpaceRef color=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
            [context render:image toMTLTexture:drawable.texture commandBuffer:command bounds:CGRectMake(0,0,actual.width,actual.height) colorSpace:color];
            CGColorSpaceRelease(color);
            [command presentDrawable:drawable];
            [command addCompletedHandler:^(id<MTLCommandBuffer> finished){
                BOOL success=finished.status==MTLCommandBufferStatusCompleted;
                CFTimeInterval gpuTime=finished.GPUEndTime-finished.GPUStartTime;
                 CFTimeInterval endToEnd=CACurrentMediaTime()-spatialStart;
                CVPixelBufferRelease(pixels);
                dispatch_async(dispatch_get_main_queue(),^{
                    AniCinemaProcessing* owner=weakSelf;if(!owner)return;
                    owner->_inFlight=NO;
                    if(owner->_generation==gen&&ambient)owner->_ambientColor=ambient;
                    if(owner->_generation!=gen||owner->_renderRevision!=rev||owner->_requestedMode!=mode||owner->_suspended)return;
                    if(!success){
                         if(mode>=6)[owner disableCinematicForBudget:@"CNN отключена: ошибка GPU"];
                         else {[owner hideEnhanced];owner->_redraw=YES;}
                         return;
                     }
                     if(mode>=6){
                         owner->_spatialSRMilliseconds=endToEnd*1000.;
                         owner->_spatialSRFrames++;owner->_spatialSRTotalMS+=owner->_spatialSRMilliseconds;
                         owner->_spatialSRMaxMS=MAX(owner->_spatialSRMaxMS,owner->_spatialSRMilliseconds);
                         if(owner->_spatialSRFrames%30==0)NSLog(@"Anidelux SR mode=%ld frames=%lu avg=%.1fms max=%.1fms",(long)mode,(unsigned long)owner->_spatialSRFrames,owner->_spatialSRTotalMS/owner->_spatialSRFrames,owner->_spatialSRMaxMS);
                     }
                    if(mode>=6&&NSProcessInfo.processInfo.thermalState>=NSProcessInfoThermalStateSerious){[owner updateAdaptiveSRAtTime:CACurrentMediaTime()];return;}
                    if(mode>=4){
                        // The SR budget includes packing, Core ML prediction and GPU presentation.
                         // Ignore initial model/pipeline compilation for the streak, not the stale-frame guard.
                         double measured=mode>=6&&owner->_spatialSRFrames>1?endToEnd:gpuTime;
                         double budget=mode>=6?.045:(mode==5?.045:.030);
                         owner->_cinematicSlowStreak=ani::cinema::cinematicSlowStreak(owner->_cinematicSlowStreak,measured,budget);
                        if(owner->_cinematicSlowStreak>=5){
                            if(mode>=6)[owner fallbackAdaptiveSR:[NSString stringWithFormat:@"%.1f мс, бюджет 45 мс",owner->_spatialSRMilliseconds]];
                            else [owner disableCinematicForBudget:@"Cinematic отключён: недостаточно GPU времени"];
                            return;
                        }
                    }
                    // Cold model load or a seek may make this frame obsolete.
                    // Keep the native layer visible rather than show delayed imagery.
                    double currentTime=CMTimeGetSeconds(owner->_player.currentTime);
                    if(owner->_player.rate>0&&std::isfinite(currentTime)&&pixelTime>=0&&fabs(currentTime-pixelTime)>.20){
                        [owner hideEnhanced];return;
                    }
                    owner->_lastPresentedHostTime=CACurrentMediaTime();
                    owner->_enhancementMode=mode;owner->_displayingEnhancedFrame=YES;owner->_neuralFrameApplied=usedDepth||mode>=6;owner->_hybridDepthApplied=(mode==8&&usedDepth);owner->_renderSurface.alpha=1;
                    NSString* message=mode==6?[NSString stringWithFormat:@"PiperSR ×2 · %.1f мс",owner->_spatialSRMilliseconds]:mode==7?[NSString stringWithFormat:@"Anime4K CNN ×2 · %.1f мс",owner->_spatialSRMilliseconds]:mode==8?[NSString stringWithFormat:@"Neural Cinema · %@ · %.1f мс",usedDepth?@"CNN + глубина":@"CNN, карта ожидается",owner->_spatialSRMilliseconds]:mode==5?@"Cinematic AI · адаптивный режим":mode==4?@"Cinematic · GPU-освещение и тон":@"FX · обработка кадров GPU";
                     [owner completePending:YES message:message];
                });
            }];
            [command commit];
        }
    });
}
@end

