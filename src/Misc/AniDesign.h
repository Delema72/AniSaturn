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
