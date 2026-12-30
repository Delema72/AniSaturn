#import <Foundation/Foundation.h>
#import <CoreImage/CoreImage.h>
#import <CoreGraphics/CoreGraphics.h>
#import "AniDepthRelight.h"
#include <cstdio>
#include <cmath>

int main(int argc,char** argv){
    @autoreleasepool {
        if(argc!=2){fprintf(stderr,"usage: depth-smoke MODEL.mlmodelc\n");return 2;}
        CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
        CGContextRef cg=CGBitmapContextCreate(nullptr,640,360,8,640*4,cs,kCGImageAlphaPremultipliedLast);
        CGColorSpaceRelease(cs);
        if(!cg)return 3;
        CGContextSetRGBFillColor(cg,.25,.36,.63,1);CGContextFillRect(cg,CGRectMake(0,0,640,360));
        CGContextSetRGBFillColor(cg,.12,.17,.22,1);CGContextFillRect(cg,CGRectMake(0,0,640,85));
        CGContextSetRGBFillColor(cg,.76,.62,.40,1);CGContextFillRect(cg,CGRectMake(120,85,155,210));
        CGContextSetRGBFillColor(cg,.45,.24,.13,1);CGContextFillRect(cg,CGRectMake(135,85,55,96));
        CGContextSetRGBFillColor(cg,.62,.33,.23,1);CGContextFillEllipseInRect(cg,CGRectMake(320,70,200,200));
        CGImageRef frame=CGBitmapContextCreateImage(cg);CGContextRelease(cg);
        if(!frame)return 4;
        CIImage* input=[CIImage imageWithCGImage:frame];CGImageRelease(frame);
        CIContext* context=[CIContext context];
        AniDepthRelight* model=[[AniDepthRelight alloc] initWithModelURL:[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]]];
        NSError* error=nil;CFTimeInterval elapsed=0;
        AniDepthSnapshot* snapshot=[model estimateDepth:input context:context inferenceTime:&elapsed error:&error];
        CIImage* processed=snapshot?[model applySnapshot:snapshot toFrame:input confidence:1.f error:&error]:nil;
        if(!processed||!std::isfinite(elapsed)||elapsed<=0||!CGRectEqualToRect(input.extent,processed.extent)){
            fprintf(stderr,"inference failed: %s\n",error.localizedDescription.UTF8String?: "invalid output");return 5;
        }
        CGImageRef output=[context createCGImage:processed fromRect:processed.extent];
        if(!output)return 6;
        if(CGImageGetWidth(output)!=640||CGImageGetHeight(output)!=360){CGImageRelease(output);return 7;}
        CGImageRelease(output);
        // Reuse a snapshot without invoking the model again; ordinary rendering may continue.
        CIImage* reused=[model applySnapshot:snapshot toFrame:input confidence:.65f error:&error];
        CGImageRef reuseOutput=reused?[context createCGImage:reused fromRect:reused.extent]:nullptr;
        if(!reuseOutput)return 8;
        CGImageRelease(reuseOutput);
        printf("PASS: real Core ML inference, independent depth snapshot reuse and CI render; %0.3f ms model preprocessing/inference/sample on build Mac. No iPhone performance claim.\n",elapsed*1000.);
    }
    return 0;
}
