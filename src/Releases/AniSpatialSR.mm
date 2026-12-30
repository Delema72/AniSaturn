#import "AniSpatialSR.h"
#import <CoreML/CoreML.h>
#include <algorithm>
#include <cmath>

static CIImage* fail(NSError** error, NSString* message) {
    if(error)*error=[NSError errorWithDomain:@"Anidelux.SpatialSR" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];
    return nil;
}
static bool sane(CGRect e) {
    return !CGRectIsEmpty(e)&&!CGRectIsInfinite(e)&&std::isfinite(e.size.width)&&std::isfinite(e.size.height);
}
static NSURL* piperURL() {
    return [NSBundle.mainBundle URLForResource:@"PiperSR_2x_video_720p" withExtension:@"mlmodelc"];
}

// Select a documented full-frame shape near the decoded resolution. Never
// downsample 1080p into 360p and claim it is an improvement.
static bool piperShape(CGSize s, size_t& w, size_t& h) {
    struct Size {size_t w,h;};
    const Size shapes[]={{640,360},{854,480},{1280,720},{360,640},{480,854},{720,1280}};
    double best=1e9;
    for(const Size& t:shapes){
        double dw=fabs(s.width/t.w-1.),dh=fabs(s.height/t.h-1.);
        if(dw>.06||dh>.06||fabs(s.width/s.height-double(t.w)/t.h)>.045)continue;
        if(dw+dh<best){best=dw+dh;w=t.w;h=t.h;}
    }
    return best<1e9;
}
template<class T> static void packRGB(const uint8_t* src, T* dst, size_t w,size_t h,size_t sc,size_t sy,size_t sx) {
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++){
        const uint8_t* p=src+(y*w+x)*4;
        size_t k=y*sy+x*sx;
        dst[k]=T(p[0]*(1.f/255.f));dst[sc+k]=T(p[1]*(1.f/255.f));dst[2*sc+k]=T(p[2]*(1.f/255.f));
    }
}
static uint8_t toByte(float x) {return std::isfinite(x)?uint8_t(std::lround(std::clamp(x,0.f,1.f)*255.f)):0;}
template<class T> static void unpackRGB(const T* src,uint8_t* dst,size_t w,size_t h,size_t sc,size_t sy,size_t sx) {
    for(size_t y=0;y<h;y++)for(size_t x=0;x<w;x++){
        size_t k=y*sy+x*sx;
        uint8_t* p=dst+(y*w+x)*4;
        p[0]=toByte(float(src[k]));p[1]=toByte(float(src[sc+k]));p[2]=toByte(float(src[2*sc+k]));p[3]=255;
    }
}

@implementation AniPiperSR {
    NSURL* _url;
    MLModel* _model;
    MLMultiArray* _input;
    NSMutableData* _inputRGBA;
}
+(BOOL)bundledModelAvailable {
    if(@available(iOS 16.0, macOS 13.0,*)) return piperURL()!=nil;
    return NO;
}
-(instancetype)initWithModelURL:(NSURL*)url {
    if((self=[super init]))_url=url?:piperURL();
    return self;
}
-(CIImage*)upscale:(CIImage*)frame context:(CIContext*)context error:(NSError**)error {
    if(@available(iOS 16.0, macOS 13.0,*)){
        if(!_url||!frame||!sane(frame.extent))return fail(error,@"PiperSR: модель или кадр недоступны");
        size_t w=0,h=0;
        if(!piperShape(frame.extent.size,w,h))return fail(error,@"PiperSR: выберите 360p, 480p или 720p (16:9)");
        if(!_model){
            MLModelConfiguration* config=[MLModelConfiguration new];
            config.computeUnits=MLComputeUnitsCPUAndNeuralEngine;
            _model=[MLModel modelWithContentsOfURL:_url configuration:config error:error];
            if(!_model)return nil;
        }
        MLFeatureDescription* desc=_model.modelDescription.inputDescriptionsByName[@"input"];
        MLFeatureDescription* outDesc=_model.modelDescription.outputDescriptionsByName[@"clip_0"];
        if(desc.type!=MLFeatureTypeMultiArray||outDesc.type!=MLFeatureTypeMultiArray)
            return fail(error,@"PiperSR: несовместимый формат модели");
        NSArray<NSNumber*>* shape=@[@1,@3,@(h),@(w)];
        MLMultiArrayDataType type=desc.multiArrayConstraint.dataType;
        if(type!=MLMultiArrayDataTypeFloat16&&type!=MLMultiArrayDataTypeFloat32)
            return fail(error,@"PiperSR: неподдерживаемый тип тензора");
        if(!_input||![_input.shape isEqualToArray:shape]||_input.dataType!=type){
            _input=[[MLMultiArray alloc] initWithShape:shape dataType:type error:error];
            _inputRGBA=[NSMutableData dataWithLength:w*h*4];
        }
        if(!_input||_input.strides.count!=4)return nil;
        // Core Image and the model use sRGB. Render and recreate in the same
        // coordinate convention so both passes keep the original orientation.
        CIImage* normalized=[frame imageByApplyingTransform:CGAffineTransformMakeTranslation(-frame.extent.origin.x,-frame.extent.origin.y)];
        // Supported buckets differ by at most 6%; crop/pad with repeated edges,
        // never stretch the picture: fit uniformly inside the tensor.
        double scale=std::min(double(w)/normalized.extent.size.width,double(h)/normalized.extent.size.height);
        normalized=[normalized imageByApplyingTransform:CGAffineTransformMakeScale(scale,scale)];
        double dx=(w-normalized.extent.size.width)*.5,dy=(h-normalized.extent.size.height)*.5;
        normalized=[[normalized imageByClampingToExtent] imageByApplyingTransform:CGAffineTransformMakeTranslation(dx,dy)];
        CGColorSpaceRef cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        [context render:normalized toBitmap:_inputRGBA.mutableBytes rowBytes:w*4 bounds:CGRectMake(0,0,w,h) format:kCIFormatRGBA8 colorSpace:cs];
        CGColorSpaceRelease(cs);
        size_t sc=_input.strides[1].unsignedLongLongValue,sy=_input.strides[2].unsignedLongLongValue,sx=_input.strides[3].unsignedLongLongValue;
        const uint8_t* bytes=(const uint8_t*)_inputRGBA.bytes;
        if(type==MLMultiArrayDataTypeFloat16)packRGB(bytes,(_Float16*)_input.dataPointer,w,h,sc,sy,sx);
        else packRGB(bytes,(float*)_input.dataPointer,w,h,sc,sy,sx);
        MLDictionaryFeatureProvider* provider=[[MLDictionaryFeatureProvider alloc] initWithDictionary:@{@"input":[MLFeatureValue featureValueWithMultiArray:_input]} error:error];
        if(!provider)return nil;
        id<MLFeatureProvider> prediction=[_model predictionFromFeatures:provider error:error];
        MLMultiArray* output=[prediction featureValueForName:@"clip_0"].multiArrayValue;
        size_t ow=w*2,oh=h*2;
        if(!output||![output.shape isEqualToArray:@[@1,@3,@(oh),@(ow)]]||output.strides.count!=4)
            return fail(error,@"PiperSR: неверный размер выхода");
        NSMutableData* rgba=[NSMutableData dataWithLength:ow*oh*4];
        if(!rgba)return fail(error,@"PiperSR: недостаточно памяти");
        sc=output.strides[1].unsignedLongLongValue;sy=output.strides[2].unsignedLongLongValue;sx=output.strides[3].unsignedLongLongValue;
        if(output.dataType==MLMultiArrayDataTypeFloat16)
            unpackRGB((const _Float16*)output.dataPointer,(uint8_t*)rgba.mutableBytes,ow,oh,sc,sy,sx);
        else if(output.dataType==MLMultiArrayDataTypeFloat32)
            unpackRGB((const float*)output.dataPointer,(uint8_t*)rgba.mutableBytes,ow,oh,sc,sy,sx);
        else return fail(error,@"PiperSR: неподдерживаемый выход");
        cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        CIImage* result=[CIImage imageWithBitmapData:rgba bytesPerRow:ow*4 size:CGSizeMake(ow,oh) format:kCIFormatRGBA8 colorSpace:cs];
        CGColorSpaceRelease(cs);
        // Remove the edge padding and preserve the original aspect ratio.
        CGRect crop=CGRectMake(dx*2,dy*2,frame.extent.size.width*scale*2,frame.extent.size.height*scale*2);
        return [[result imageByCroppingToRect:crop] imageByApplyingTransform:CGAffineTransformMakeTranslation(-crop.origin.x,-crop.origin.y)];
    }
    return fail(error,@"PiperSR требует iOS 16 или новее");
}
@end

static id<MTLTexture> texture(id<MTLDevice> device,MTLPixelFormat format,size_t w,size_t h) {
    MTLTextureDescriptor* d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format width:w height:h mipmapped:NO];
    d.storageMode=MTLStorageModePrivate;d.usage=MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite|MTLTextureUsageRenderTarget;
    return [device newTextureWithDescriptor:d];
}
static BOOL encode(id<MTLCommandBuffer> command,id<MTLComputePipelineState> pipeline,NSArray<id<MTLTexture>>* inputs,id<MTLTexture> target) {
    id<MTLComputeCommandEncoder> encoder=[command computeCommandEncoder];if(!encoder)return NO;
    [encoder setComputePipelineState:pipeline];
    [inputs enumerateObjectsUsingBlock:^(id<MTLTexture> t,NSUInteger i,BOOL* stop){(void)stop;[encoder setTexture:t atIndex:i];}];
    NSUInteger x=pipeline.threadExecutionWidth,y=MAX(1,MIN(8,pipeline.maxTotalThreadsPerThreadgroup/x));
    [encoder dispatchThreads:MTLSizeMake(target.width,target.height,1) threadsPerThreadgroup:MTLSizeMake(x,y,1)];
    [encoder endEncoding];return YES;
}
@implementation AniAnime4K {
    id<MTLDevice> _device;
    NSURL* _url;
    NSArray<id<MTLComputePipelineState>>* _convolutions;
    id<MTLComputePipelineState> _shuffle;
    id<MTLTexture> _input,_a,_b,_result;
}
-(instancetype)initWithDevice:(id<MTLDevice>)device sourceURL:(NSURL*)url {
    if((self=[super init])){_device=device;_url=url?:[NSBundle.mainBundle URLForResource:@"AniAnime4KShader" withExtension:@"txt"];}
    return self;
}
-(CIImage*)upscale:(CIImage*)frame context:(CIContext*)context command:(id<MTLCommandBuffer>)command error:(NSError**)error {
    if(!frame||!sane(frame.extent)||!command||!_device||!_url)return fail(error,@"Anime4K: кадр или модель недоступны");
    size_t w=std::lround(frame.extent.size.width),h=std::lround(frame.extent.size.height);
    if(!w||!h||w>1920||h>1920||w*h>2073600)return fail(error,@"Anime4K: выберите источник до 1080p");
    if(!_shuffle){
        NSString* code=[NSString stringWithContentsOfURL:_url encoding:NSUTF8StringEncoding error:error];if(!code)return nil;
        id<MTLLibrary> library=[_device newLibraryWithSource:code options:nil error:error];if(!library)return nil;
        NSMutableArray* array=[NSMutableArray array];
        for(int i=1;i<=4;i++){
            id<MTLFunction> f=[library newFunctionWithName:[NSString stringWithFormat:@"neural_conv_%d",i]];
            if(!f)return fail(error,@"Anime4K: отсутствует сверточный слой");
            id<MTLComputePipelineState> p=[_device newComputePipelineStateWithFunction:f error:error];if(!p)return nil;
            [array addObject:p];
        }
        id<MTLFunction> f=[library newFunctionWithName:@"neural_shuffle"];if(!f)return fail(error,@"Anime4K: отсутствует реконструкция");
        _shuffle=[_device newComputePipelineStateWithFunction:f error:error];if(!_shuffle)return nil;
        _convolutions=[array copy];
    }
    if(!_input||_input.width!=w||_input.height!=h){
        _input=nil;_a=nil;_b=nil;_result=nil;
        _input=texture(_device,MTLPixelFormatRGBA8Unorm,w,h);
        _a=texture(_device,MTLPixelFormatRGBA16Float,w,h);
        _b=texture(_device,MTLPixelFormatRGBA16Float,w,h);
        _result=texture(_device,MTLPixelFormatRGBA8Unorm,w*2,h*2);
    }
    if(!_input||!_a||!_b||!_result){_input=nil;return fail(error,@"Anime4K: недостаточно видеопамяти");}
    CGColorSpaceRef cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CIImage* normalized=[frame imageByApplyingTransform:CGAffineTransformMakeTranslation(-frame.extent.origin.x,-frame.extent.origin.y)];
    [context render:normalized toMTLTexture:_input commandBuffer:command bounds:CGRectMake(0,0,w,h) colorSpace:cs];
    NSArray* inputs=@[_input,_a,_b,_a],*targets=@[_a,_b,_a,_b];
    for(int i=0;i<4;i++)if(!encode(command,_convolutions[i],@[inputs[i],targets[i]],targets[i])){
        CGColorSpaceRelease(cs);return fail(error,@"Anime4K: ошибка Metal");
    }
    if(!encode(command,_shuffle,@[_input,_b,_result],_result)){
        CGColorSpaceRelease(cs);return fail(error,@"Anime4K: ошибка реконструкции");
    }
    CIImage* image=[CIImage imageWithMTLTexture:_result options:@{kCIImageColorSpace:(__bridge id)cs}];
    CGColorSpaceRelease(cs);
    return image;
}
@end
