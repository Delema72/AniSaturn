#pragma once
#import <UIKit/UIKit.h>
#import "LibanixartApi.h"
#import "ReleasesViewController.h"
#import "AniDesign.h"
#include "AniRecommendationPages.hpp"

FOUNDATION_EXPORT NSNotificationName const AniRecommendationPreferencesChanged;
anixart::requests::FilterRequest AniLoadRecommendationPreferences(void);
BOOL AniHasRecommendationFilters(const anixart::requests::FilterRequest& request);
void AniSaveRecommendationPreferences(const anixart::requests::FilterRequest& request);
NSString* AniRecommendationPreferenceSummary(void);
NSString* AniRecommendationSourceText(ani::recommendation::Source source,BOOL hasItems);
anixart::Pageable<anixart::Release>::UPtr AniMakeRecommendationPages(anixart::Api* api,void(^sourceChanged)(ani::recommendation::Source,BOOL));

@interface AniRecommendationsViewController : UIViewController
@end

@interface AniRecommendationHeader : AniGlassView
-(instancetype)initWithSettingsHandler:(void(^)(void))handler;
-(void)updateSource:(ani::recommendation::Source)source hasItems:(BOOL)hasItems;
-(void)updatePreferences;
@end
