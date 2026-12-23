#import <UIKit/UIKit.h>
FOUNDATION_EXPORT BOOL AniAnimationsEnabled(void);
FOUNDATION_EXPORT BOOL AniWinterEnabled(void);
FOUNDATION_EXPORT void AniDesignChanged(void);
FOUNDATION_EXPORT BOOL AniReduceTransparency(void);
FOUNDATION_EXPORT BOOL AniNativeGlassAvailable(void);
FOUNDATION_EXPORT void AniStyleCard(UIView* view, CGFloat radius);
FOUNDATION_EXPORT UIColor* AniGlassSelectionColor(void);

/// Real UIGlassEffect when available on iOS 26, with soft material fallback.
@interface AniGlassView : UIVisualEffectView
-(instancetype)initWithInteractive:(BOOL)interactive;
-(void)refreshGlass;
@end
@interface AniSnowView : UIView
@end

typedef NS_ENUM(NSInteger, AniAmbientEffect) {
    AniAmbientEffectPalette, AniAmbientEffectOff, AniAmbientEffectStars, AniAmbientEffectSnow,
    AniAmbientEffectSeasonal, AniAmbientEffectMidnight, AniAmbientEffectPetals, AniAmbientEffectFireflies
};
typedef NS_ENUM(NSInteger, AniMotionStyle) {
    AniMotionStyleStandard, AniMotionStyleSoft, AniMotionStyleOff
};
FOUNDATION_EXPORT AniAmbientEffect AniCurrentAmbientEffect(void);
FOUNDATION_EXPORT void AniSetAmbientEffect(AniAmbientEffect effect);
FOUNDATION_EXPORT AniMotionStyle AniCurrentMotionStyle(void);
FOUNDATION_EXPORT void AniSetMotionStyle(AniMotionStyle style);
FOUNDATION_EXPORT NSTimeInterval AniMotionDuration(NSTimeInterval base);
