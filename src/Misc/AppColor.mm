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
static NSString* const PaletteKey=@"ani.theme.palette.v1";
struct AniPaletteColors {
    unsigned int background, surface, elevated, primary, glow, text, secondaryText, shyText;
};
static const AniPaletteColors Night[] = {
    {0x100B21,0x211432,0x34204D,0xD9B6F8,0x9160D8,0xFCF7FF,0xD6C6E2,0xC4AECE},
    {0x0B1426,0x132339,0x1E3651,0xAFD8FF,0x4C8FD0,0xF2F8FF,0xC4D8EC,0xB0C7E0},
    {0x141920,0x202832,0x303C49,0xD7E8FC,0x7991AE,0xF5F8FC,0xD1DEE9,0xB8C7D6},
    {0x1A1021,0x2F1B32,0x462745,0xF9B8DB,0xC6619F,0xFFF4FB,0xEFD0E3,0xDDB9D2},
    {0x0A191A,0x112A2A,0x1B3C38,0x9DEACA,0x32A788,0xF0FFFA,0xC1E2D6,0xA6CCBF},
};
static const AniPaletteColors Day[] = {
    {0xF4EEFA,0xFFFFFF,0xEBDEF7,0x5C318E,0x9B6CC9,0x251A32,0x50425E,0x625170},
    {0xEAF2FC,0xFFFFFF,0xDCEAF9,0x194A83,0x578FCB,0x12263D,0x364F6A,0x455F7B},
    {0xEFF3F7,0xFFFFFF,0xE1E9F1,0x344D68,0x849BB6,0x1D2935,0x415567,0x4F6276},
    {0xFCF0F6,0xFFFFFF,0xF8DFEC,0x802756,0xBF6496,0x351B2A,0x5E3E53,0x714A63},
    {0xE8F4F0,0xFFFFFF,0xD8EEE5,0x125644,0x398F76,0x142C29,0x345750,0x466960},
};
static NSArray<NSString*>* PaletteIDs(){return @[@"violet",@"midnight",@"frost",@"sakura",@"emerald"];}
AniColorPalette AniCurrentColorPalette(void){
    NSString* key=[NSUserDefaults.standardUserDefaults stringForKey:PaletteKey];
    NSUInteger index=key?[PaletteIDs() indexOfObject:key]:NSNotFound;
    return index<AniColorPaletteCount?(AniColorPalette)index:AniColorPaletteViolet;
}
void AniSetColorPalette(AniColorPalette palette){
    if(palette<0||palette>=AniColorPaletteCount)return;
    [NSUserDefaults.standardUserDefaults setObject:PaletteIDs()[palette] forKey:PaletteKey];
    AniDesignChanged();
}
NSString* AniColorPaletteName(AniColorPalette palette){
    NSArray* names=@[@"Космический фиолетовый",@"Полночный синий",@"Ледяное серебро",@"Цветение сакуры",@"Глубокий изумруд"];
    return names[palette>=0&&palette<AniColorPaletteCount?palette:0];
}
static AniPaletteColors Colors(AniColorPalette palette,BOOL light){
    if(palette<0||palette>=AniColorPaletteCount)palette=AniColorPaletteViolet;
    return light?Day[palette]:Night[palette];
}
NSArray<UIColor*>* AniColorPalettePreview(AniColorPalette palette,UIUserInterfaceStyle style){
    AniPaletteColors c=Colors(palette,style==UIUserInterfaceStyleLight);
    return @[RGB(c.background),RGB(c.surface),RGB(c.elevated),RGB(c.primary),RGB(c.glow)];
}
UIColor* AniColorPaletteGlow(void){
    return [UIColor colorWithDynamicProvider:^UIColor*(UITraitCollection* t){
       return RGB(Colors(AniCurrentColorPalette(),t.userInterfaceStyle==UIUserInterfaceStyleLight).glow);
    }];
}
static BOOL OLED(){
    return deepBlack() || ([NSUserDefaults.standardUserDefaults boolForKey:@"ani.theme.power"] &&
                           NSProcessInfo.processInfo.lowPowerModeEnabled);
}
@implementation AppDefaultDarkTheme
-(UIColor*)backgroundColor{return RGB(OLED()?0x000000:Colors(AniCurrentColorPalette(),NO).background);}
-(UIColor*)foregroundColor1{return RGB(OLED()?0x141418:Colors(AniCurrentColorPalette(),NO).surface);}
-(UIColor*)foregroundColor2{return RGB(OLED()?0x222228:Colors(AniCurrentColorPalette(),NO).elevated);}
-(UIColor*)primaryColor{return RGB(Colors(AniCurrentColorPalette(),NO).primary);}
-(UIColor*)secondaryColor{return [self alertColor];}
-(UIColor*)alertColor{return RGB(0xFFA8B5);}
-(UIColor*)successColor{return RGB(0x8DE4BA);}
-(UIColor*)idleColor{return RGB(0xFFCE8B);}
-(UIColor*)textColor{return RGB(Colors(AniCurrentColorPalette(),NO).text);}
-(UIColor*)textSecondaryColor{return RGB(Colors(AniCurrentColorPalette(),NO).secondaryText);}
-(UIColor*)textShyColor{return RGB(Colors(AniCurrentColorPalette(),NO).shyText);}
@end

@implementation AppDefaultLightTheme
-(UIColor*)backgroundColor{return RGB(Colors(AniCurrentColorPalette(),YES).background);}
-(UIColor*)foregroundColor1{return RGB(Colors(AniCurrentColorPalette(),YES).surface);}
-(UIColor*)foregroundColor2{return RGB(Colors(AniCurrentColorPalette(),YES).elevated);}
-(UIColor*)primaryColor{return RGB(Colors(AniCurrentColorPalette(),YES).primary);}
-(UIColor*)secondaryColor{return [self alertColor];}
-(UIColor*)alertColor{return RGB(0x9E213C);}
-(UIColor*)successColor{return RGB(0x176046);}
-(UIColor*)idleColor{return RGB(0x754715);}
-(UIColor*)textColor{return RGB(Colors(AniCurrentColorPalette(),YES).text);}
-(UIColor*)textSecondaryColor{return RGB(Colors(AniCurrentColorPalette(),YES).secondaryText);}
-(UIColor*)textShyColor{return RGB(Colors(AniCurrentColorPalette(),YES).shyText);}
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
