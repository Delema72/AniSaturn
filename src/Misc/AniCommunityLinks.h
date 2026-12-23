#pragma once
#import <UIKit/UIKit.h>
#import "AppColor.h"
#import "AniDesign.h"

static inline void AniOpenTelegramChannel(void) {
    // Official Anidelux community. Open only after the user taps.
    NSURL* url=[NSURL URLWithString:@"https://t.me/anidelux"];
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

static inline UIButton* AniTelegramChannelButton(void) {
    UIButton* b=[UIButton buttonWithType:UIButtonTypeSystem];
    [b setImage:[UIImage systemImageNamed:@"paperplane.fill"] forState:UIControlStateNormal];
    [b setTitle:@"  Anidelux · Telegram" forState:UIControlStateNormal];
    [b setTitleColor:[AppColorProvider textColor] forState:UIControlStateNormal];
    b.tintColor=[AppColorProvider primaryColor];
    b.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    b.titleLabel.adjustsFontForContentSizeCategory=YES;
    b.titleLabel.adjustsFontSizeToFitWidth=YES;
    b.titleLabel.minimumScaleFactor=.75;
    b.contentEdgeInsets=UIEdgeInsetsMake(9,12,9,12);
    b.accessibilityLabel=@"Официальный канал Anidelux в Telegram";
    b.accessibilityHint=@"Открыть канал с новостями и обновлениями";
    AniStyleCard(b,18);
    [b addAction:[UIAction actionWithHandler:^(__kindof UIAction* action){AniOpenTelegramChannel();}] forControlEvents:UIControlEventTouchUpInside];
    return b;
}
