//
//  AppUIColor.m
//  iOSAnixart
//
//  Created by Toilettrauma on 18.08.2024.
//

#import <Foundation/Foundation.h>
#import "AppColor.h"
#import "AniDesign.h"

static UIColor* RGB(unsigned int hex) {return [UIColor colorWithRed:((hex>>16)&255)/255.0 green:((hex>>8)&255)/255.0 blue:(hex&255)/255.0 alpha:1.0];}
static BOOL deepBlack(){return [NSUserDefaults.standardUserDefaults boolForKey:@"ani.theme.deep"];}
@implementation AppDefaultDarkTheme
-(UIColor*)backgroundColor {
    return RGB(deepBlack()?0x000000:(AniWinterEnabled()?0x121419:0x121212));
}
-(UIColor*)foregroundColor1 {
    return RGB(deepBlack()?0x141418:(AniWinterEnabled()?0x23262E:0x242428));
}
-(UIColor*)foregroundColor2 {
    return RGB(deepBlack()?0x202026:(AniWinterEnabled()?0x303642:0x303037));
}
-(UIColor*)primaryColor {
    return RGB(AniWinterEnabled()?0xC5D9F6:0xD6C6F0);
}
-(UIColor*)secondaryColor {
    return [UIColor systemRedColor];
}
-(UIColor*)alertColor {
    return [UIColor systemRedColor];
}
-(UIColor*)successColor {
    return [UIColor systemGreenColor];
}
-(UIColor*)idleColor {
    return [UIColor systemOrangeColor];
}
-(UIColor*)textColor {
    return RGB(0xF5F5FA);
}
-(UIColor*)textSecondaryColor {
    return RGB(0xC1C3CD);
}
-(UIColor*)textShyColor {
    return RGB(0x909095);
}
@end

@implementation AppDefaultLightTheme
-(UIColor*)backgroundColor {
    return RGB(AniWinterEnabled()?0xF0F4FA:0xF5F5F9);
}
-(UIColor*)foregroundColor1 {
    return RGB(0xFFFFFF);
}
-(UIColor*)foregroundColor2 {
    return RGB(AniWinterEnabled()?0xE1E9F5:0xE9E9F2);
}
-(UIColor*)primaryColor {
    return RGB(AniWinterEnabled()?0x365D93:0x6453BA);
}
-(UIColor*)secondaryColor {
    return [UIColor systemRedColor];
}
-(UIColor*)alertColor {
    return [UIColor systemRedColor];
}
-(UIColor*)successColor {
    return [UIColor systemGreenColor];
}
-(UIColor*)idleColor {
    return [UIColor systemOrangeColor];
}
-(UIColor*)textColor {
    return RGB(0x242431);
}
-(UIColor*)textSecondaryColor {
    return RGB(0x626476);
}
-(UIColor*)textShyColor {
    return RGB(0x818397);
}
@end

struct AppThemes {
    id<AppColorTheme> light;
    id<AppColorTheme> dark;
};
@implementation AppColorProvider
static UIUserInterfaceStyle default_style = UIUserInterfaceStyleDark;
static AppThemes app_themes = {
    .light = [AppDefaultLightTheme new],
    .dark = [AppDefaultDarkTheme new]
};

+(id<AppColorTheme>)getThemeForStyle:(UIUserInterfaceStyle)style {
    auto getTheme = [](const UIUserInterfaceStyle style) -> id<AppColorTheme> {
        switch (style) {
            case UIUserInterfaceStyleLight:
                return app_themes.light;
            case UIUserInterfaceStyleDark:
                return app_themes.dark;
            default:
                return nil;
        }
    };
    id<AppColorTheme> theme = getTheme(style);
    if (!theme) {
        // Unspecified
        theme = getTheme(default_style);
    }
    return theme;
}
+(void)setTheme:(id<AppColorTheme>)theme forStyle:(UIUserInterfaceStyle)style {
    switch (style) {
        case UIUserInterfaceStyleLight:
            app_themes.light = theme;
            return;
        case UIUserInterfaceStyleDark:
            app_themes.dark = theme;
            return;
        default:
            return;
    }
}
+(UIColor*)colorFromThemeDynamic:(app_theme_color_getter_t)getter {
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* trait_collection) {
        id<AppColorTheme> theme = [self getThemeForStyle:trait_collection.userInterfaceStyle];
        return getter(theme);
    }];
}

+(UIColor*)backgroundColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme backgroundColor];
    }];
}
+(UIColor*)foregroundColor1 {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme foregroundColor1];
    }];
}
+(UIColor*)foregroundColor2 {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme foregroundColor2];
    }];
}
+(UIColor*)primaryColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme primaryColor];
    }];
}
+(UIColor*)secondaryColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme secondaryColor];
    }];
}
+(UIColor*)alertColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme alertColor];
    }];
}
+(UIColor*)successColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme successColor];
    }];
}
+(UIColor*)idleColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme idleColor];
    }];
}
+(UIColor*)textColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme textColor];
    }];
}
+(UIColor*)textSecondaryColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme textSecondaryColor];
    }];
}
+(UIColor*)textShyColor {
    return [AppColorProvider colorFromThemeDynamic:^UIColor*(id<AppColorTheme> theme){
        return [theme textShyColor];
    }];
}
@end
