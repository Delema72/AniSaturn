#import "AniDepthRelight.h"
#import <CoreML/CoreML.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#include <algorithm>
#include <array>
#include <cmath>

static BOOL depthError(NSError** error, NSInteger code, NSString* message) {
    if(error)*error=[NSError errorWithDomain:@"tg.anidelux.cinematic" code:code userInfo:@{NSLocalizedDescriptionKey:message}];
    return NO;
}

@implementation AniDepthSnapshot
-(instancetype)initWithImage:(CIImage*)depth inverseRange:(float)inverseRange {
    if((self=[super init])){_depthImage=depth;_inverseRange=inverseRange;}
    return self;
}
@end

@implementation AniDepthRelight {
    NSURL* _modelURL;
    MLModel* _model;
    CVPixelBufferRef _modelInput;
    CIColorKernel* _kernel;
    BOOL _loadAttempted;
}
+ (BOOL)bundledModelAvailable {
    if(@available(iOS 17.0, macOS 14.0, *))
        return [NSBundle.mainBundle URLForResource:@"DepthAnythingV2SmallF16" withExtension:@"mlmodelc"]!=nil;
    return NO;
}
- (instancetype)initWithModelURL:(NSURL*)url {
    if((self=[super init]))_modelURL=url?:[NSBundle.mainBundle URLForResource:@"DepthAnythingV2SmallF16" withExtension:@"mlmodelc"];
    return self;
}
- (void)dealloc {
    if(_modelInput)CVPixelBufferRelease(_modelInput);
}
- (BOOL)load:(NSError**)error {
    if(_model&&_modelInput&&_kernel)return YES;
    if(_loadAttempted)return depthError(error,1,@"Нейросеть не инициализировалась");
    _loadAttempted=YES;
    if(!_modelURL)return depthError(error,2,@"Модель глубины не включена в сборку");
    if(@available(iOS 17.0,macOS 14.0,*)) {
        MLModelConfiguration* config=[MLModelConfiguration new];
        // Prefer ANE for prediction so Metal remains available for presentation.
        config.computeUnits=MLComputeUnitsCPUAndNeuralEngine;
        _model=[MLModel modelWithContentsOfURL:_modelURL configuration:config error:error];
        if(!_model)return NO;
    } else return depthError(error,3,@"Cinematic AI требует iOS 17 или новее");
    MLImageConstraint* input=_model.modelDescription.inputDescriptionsByName[@"image"].imageConstraint;
    MLFeatureDescription* output=_model.modelDescription.outputDescriptionsByName[@"depth"];
    if(!input||!output||output.type!=MLFeatureTypeImage)return depthError(error,4,@"Неизвестный формат модели глубины");
    // This is the tested input shape in Apple's Depth Anything V2 example.
    // Flexible model input is allowed; do not upscale the original movie to
    // this size, only resize this private input buffer for inference.
    const size_t width=518,height=392;
    CVReturn status=CVPixelBufferCreate(kCFAllocatorDefault,width,height,kCVPixelFormatType_32ARGB,nil,&_modelInput);
    if(status!=kCVReturnSuccess||!_modelInput)return depthError(error,5,@"Не удалось выделить вход Core ML");

    // Gradient of predicted relative depth approximates local surface normals.
    // Bounded relighting preserves line art and skin hue; it is not inpainting.
    NSString* source=@"kernel vec4 depthLight(__sample c, __sample l, __sample r, __sample u, __sample d, float invRange, float confidence) {"
       @"  float gx=clamp((r.r-l.r)*invRange,-0.30,0.30);"
       @"  float gy=clamp((u.r-d.r)*invRange,-0.30,0.30);"
       @"  vec3 n=normalize(vec3(-gx*4.6,-gy*4.6,1.0));"
       @"  vec3 sun=normalize(vec3(-0.45,0.54,0.72));"
       @"  float delta=clamp(dot(n,sun)-sun.z,-0.46,0.28);"
       @"  float lum=dot(c.rgb,vec3(0.2126,0.7152,0.0722));"
       @"  float protect=smoothstep(0.035,0.13,lum)*(1.0-smoothstep(0.78,1.0,lum));"
       @"  float light=1.0+delta*0.90*protect*confidence;"
       @"  vec3 tint=vec3(1.0)+vec3(0.032,0.014,-0.025)*max(delta,0.0)*protect*confidence;"
       @"  return vec4(clamp(c.rgb*light*tint,0.0,1.0),c.a);"
       @"}";
    _kernel=[CIColorKernel kernelWithString:source];
    if(!_kernel)return depthError(error,6,@"Не удалось создать GPU-эффект освещения");
    return YES;
}
- (AniDepthSnapshot*)estimateDepth:(CIImage*)source context:(CIContext*)context inferenceTime:(CFTimeInterval*)elapsed error:(NSError**)error {
    if(elapsed)*elapsed=0.;
    CGRect extent=source.extent;
    if(CGRectIsEmpty(extent)||CGRectIsInfinite(extent)||!context||![self load:error])return nil;
    CFTimeInterval start=CACurrentMediaTime();
    const CGFloat iw=CVPixelBufferGetWidth(_modelInput),ih=CVPixelBufferGetHeight(_modelInput);
    CIImage* normalized=[source imageByApplyingTransform:CGAffineTransformMakeTranslation(-extent.origin.x,-extent.origin.y)];
    normalized=[normalized imageByApplyingTransform:CGAffineTransformMakeScale(iw/extent.size.width,ih/extent.size.height)];
    CGColorSpaceRef cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    [context render:normalized toCVPixelBuffer:_modelInput bounds:CGRectMake(0,0,iw,ih) colorSpace:cs];
    CGColorSpaceRelease(cs);
    MLDictionaryFeatureProvider* features=[[MLDictionaryFeatureProvider alloc] initWithDictionary:@{@"image":[MLFeatureValue featureValueWithPixelBuffer:_modelInput]} error:error];
    if(!features)return nil;
    id<MLFeatureProvider> result=[_model predictionFromFeatures:features error:error];
    if(!result)return nil;
    CVPixelBufferRef prediction=[result featureValueForName:@"depth"].imageBufferValue;
    if(!prediction){depthError(error,7,@"Модель не вернула карту глубины");return nil;}
    CIImage* raw=[CIImage imageWithCVPixelBuffer:prediction options:@{kCIImageColorSpace:NSNull.null}];
    CGRect de=raw.extent;
    if(CGRectIsEmpty(de)||CGRectIsInfinite(de)){depthError(error,8,@"Карта глубины пуста");return nil;}

    // Robust per-frame range: ignore outliers and don't invent geometry in
    // flat, near-constant model output. At most 256 floats read back.
    CIImage* sample=[raw imageByApplyingTransform:CGAffineTransformMakeTranslation(-de.origin.x,-de.origin.y)];
    sample=[sample imageByApplyingTransform:CGAffineTransformMakeScale(16./de.size.width,16./de.size.height)];
    std::array<float,256> stats{};
    [context render:sample toBitmap:stats.data() rowBytes:16*sizeof(float) bounds:CGRectMake(0,0,16,16) format:kCIFormatRf colorSpace:nil];
    for(float f:stats)if(!std::isfinite(f)){depthError(error,9,@"Некорректная глубина объекта");return nil;}
    std::sort(stats.begin(),stats.end());
    float range=stats[230]-stats[25];
    if(elapsed)*elapsed=CACurrentMediaTime()-start;
    float invRange=range<=.003f?0.f:std::min(16.f,1.f/range);
    // CIImage retains its immutable decoded model output independently of the input buffer.
    return [[AniDepthSnapshot alloc] initWithImage:raw inverseRange:invRange];
}
- (CIImage*)applySnapshot:(AniDepthSnapshot*)snapshot toFrame:(CIImage*)source confidence:(float)confidence error:(NSError**)error {
    if(!snapshot||!source||!_kernel||!std::isfinite(confidence)){depthError(error,10,@"Карта глубины недоступна");return nil;}
    float invRange=snapshot.inverseRange;
    if(invRange<=0.f)return source;
    CIImage* raw=snapshot.depthImage;CGRect de=raw.extent,extent=source.extent;
    if(CGRectIsEmpty(de)||CGRectIsInfinite(de)||CGRectIsEmpty(extent)||CGRectIsInfinite(extent))return nil;
    CIImage* depth=[raw imageByApplyingTransform:CGAffineTransformMakeTranslation(-de.origin.x,-de.origin.y)];
    depth=[depth imageByApplyingTransform:CGAffineTransformMakeScale(extent.size.width/de.size.width,extent.size.height/de.size.height)];
    depth=[depth imageByApplyingTransform:CGAffineTransformMakeTranslation(extent.origin.x,extent.origin.y)];
    // Smooth by approximately two network pixels, reducing high-frequency noise.
    CIFilter* smooth=[CIFilter filterWithName:@"CIGaussianBlur"];
    [smooth setValue:[depth imageByClampingToExtent] forKey:kCIInputImageKey];
    [smooth setValue:@(std::max(1.,extent.size.width/de.size.width*1.5)) forKey:kCIInputRadiusKey];
    depth=[(smooth.outputImage?:depth) imageByCroppingToRect:extent];
    depth=[depth imageByClampingToExtent];
    CGFloat stepX=2.*extent.size.width/de.size.width,stepY=2.*extent.size.height/de.size.height;
    CIImage* left=[depth imageByApplyingTransform:CGAffineTransformMakeTranslation(stepX,0)];
    CIImage* right=[depth imageByApplyingTransform:CGAffineTransformMakeTranslation(-stepX,0)];
    CIImage* up=[depth imageByApplyingTransform:CGAffineTransformMakeTranslation(0,-stepY)];
    CIImage* down=[depth imageByApplyingTransform:CGAffineTransformMakeTranslation(0,stepY)];
    CIImage* lit=[_kernel applyWithExtent:extent arguments:@[source,left,right,up,down,@(invRange),@(std::clamp(confidence,0.f,1.f))]];
    if(!lit)depthError(error,10,@"Не удалось построить свет по карте глубины");
    return lit;
}
- (CIImage*)relightFrame:(CIImage*)source context:(CIContext*)context inferenceTime:(CFTimeInterval*)elapsed error:(NSError**)error {
    AniDepthSnapshot* snapshot=[self estimateDepth:source context:context inferenceTime:elapsed error:error];
    return snapshot?[self applySnapshot:snapshot toFrame:source confidence:1.f error:error]:nil;
}
@end
