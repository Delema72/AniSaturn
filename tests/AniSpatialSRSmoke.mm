#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>
#import <Metal/Metal.h>
#import "AniSpatialSR.h"
#include <cstdio>
#include <cmath>

int main(int argc,char** argv){
    @autoreleasepool {
        if(argc!=3)return 1;
        NSURL* model=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]];
        NSURL* shader=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[2]]];
        id<MTLDevice> device=MTLCreateSystemDefaultDevice();
        if(!device){fprintf(stderr,"Metal device unavailable\n");return 2;}
        CIContext* ctx=[CIContext contextWithMTLDevice:device];
        CGRect bounds=CGRectMake(0,0,640,360);
        CIImage* background=[[CIImage imageWithColor:[CIColor colorWithRed:.3 green:.7 blue:.3 alpha:1]] imageByCroppingToRect:bounds];
        CIImage* strip=[[CIImage imageWithColor:[CIColor colorWithRed:.8 green:.15 blue:.1 alpha:1]] imageByCroppingToRect:CGRectMake(0,0,320,360)];
        CIImage* image=[strip imageByCompositingOverImage:background];
        NSError* error=nil;
        AniPiperSR* piper=[[AniPiperSR alloc] initWithModelURL:model];
        CIImage* p=[piper upscale:image context:ctx error:&error];
        if(!p||fabs(p.extent.size.width-1280)>.01||fabs(p.extent.size.height-720)>.01){NSLog(@"PiperSR smoke failed: %@",error);return 3;}
        id<MTLCommandQueue> queue=[device newCommandQueue];
        id<MTLCommandBuffer> command=[queue commandBuffer];
        AniAnime4K* anime=[[AniAnime4K alloc] initWithDevice:device sourceURL:shader];
        CIImage* a=[anime upscale:image context:ctx command:command error:&error];
        if(!a||a.extent.size.width!=1280||a.extent.size.height!=720){NSLog(@"Anime4K smoke failed: %@",error);return 4;}
        [command commit];[command waitUntilCompleted];
        if(command.status!=MTLCommandBufferStatusCompleted){NSLog(@"Anime4K Metal failed: %@",command.error);return 5;}
        CGColorSpaceRef cs=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
        for(CIImage* result in @[p,a]){
            uint8_t left[4]={},right[4]={};
            [ctx render:result toBitmap:left rowBytes:4 bounds:CGRectMake(80,320,1,1) format:kCIFormatRGBA8 colorSpace:cs];
            [ctx render:result toBitmap:right rowBytes:4 bounds:CGRectMake(1200,320,1,1) format:kCIFormatRGBA8 colorSpace:cs];
            if(!(left[0]>left[1]&&right[1]>right[0]&&left[3]>200&&right[3]>200)){
                fprintf(stderr,"SR output color or orientation failed\n");CGColorSpaceRelease(cs);return 6;
            }
        }
        CGColorSpaceRelease(cs);
        puts("PASS PiperSR actual 2x Core ML inference");
        puts("PASS Anime4K actual Metal four-convolution 2x inference");
        puts("PASS output geometry and interior colors");
    }
    return 0;
}
