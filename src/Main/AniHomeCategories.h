#pragma once
#import <Foundation/Foundation.h>

// Recommendations occupies the new first tab. Preserve a previously chosen
// default release category by shifting its old index once.
static inline NSString* AniHomeSelectionKey(void) {
    NSUserDefaults* d=NSUserDefaults.standardUserDefaults;
    NSString* key=@"ani.home.default.v2";
    if(![d objectForKey:key]){
        NSNumber* prior=[d objectForKey:@"ani.home.default"];
        NSInteger idx=prior?MAX(0,MIN(prior.integerValue,5))+1:1;
        [d setInteger:idx forKey:key];
    }
    return key;
}
