#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>
#import <Metal/Metal.h>

// Optional image-only enhancement. Call these objects from one serial render
// queue; the AVPlayer never waits on model inference or on shader compilation.
@interface AniPiperSR : NSObject
+(BOOL)bundledModelAvailable;
-(instancetype)initWithModelURL:(NSURL*)url;
-(CIImage*)upscale:(CIImage*)frame context:(CIContext*)context error:(NSError**)error;
@end

@interface AniAnime4K : NSObject
-(instancetype)initWithDevice:(id<MTLDevice>)device sourceURL:(NSURL*)url;
-(CIImage*)upscale:(CIImage*)frame context:(CIContext*)context command:(id<MTLCommandBuffer>)command error:(NSError**)error;
@end
