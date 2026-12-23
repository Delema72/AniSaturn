//
//  ReleasesHistoryTableViewController.m
//  AniAnglia
//
//  Created by Toilettrauma on 11.06.2025.
//

#import <Foundation/Foundation.h>
#import "ReleasesHistoryTableViewController.h"
#import "ReleaseHistoryTableViewCells.h"
#import "StringCvt.h"
#import "TimeCvt.h"
#import "PlayerViewController.h"
#import "AppColor.h"
#include <cmath>

@interface ReleasesHistoryTableViewController ()
@property(nonatomic) BOOL followsServerHistory;
@property(nonatomic) BOOL historyDirty;

@end

@implementation ReleasesHistoryTableViewController

-(instancetype)initWithTableView:(UITableView*)table_view pages:(anixart::Pageable<anixart::Release>::UPtr)pages {
    self=[super initWithTableView:table_view pages:std::move(pages)];
    if(self)_followsServerHistory=YES;
    return self;
}
-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if(_followsServerHistory){[[PlayerController sharedInstance] flushHistory];if(_historyDirty){_historyDirty=NO;[self refresh];}}
    [self reloadData];
}
-(void)historyChanged:(NSNotification*)notification {
    _historyDirty=YES;
    if(_followsServerHistory&&self.viewIfLoaded.window){_historyDirty=NO;[self refresh];}
    else [self reloadData];
}
-(void)tableViewDidLoad {
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(historyChanged:) name:AniHistoryDidChangeNotification object:nil];
    self.tableView.backgroundColor=[AppColorProvider backgroundColor];
    self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;
    self.tableView.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentAlways;
    self.tableView.automaticallyAdjustsScrollIndicatorInsets=YES;
    [self.tableView registerClass:ReleaseHistoryTableViewCell.class forCellReuseIdentifier:[ReleaseHistoryTableViewCell getIdentifier]];
}
-(CGFloat)tableView:(UITableView *)table_view heightForRowAtIndexPath:(NSIndexPath *)index_path {
    // Scale for large accessibility text without collapsing the poster or date.
    CGFloat title=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline].lineHeight;
    CGFloat episode=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline].lineHeight;
    CGFloat time=[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1].lineHeight;
    return MAX(116,std::ceil(2*title+episode+time+32));
}
-(UITableViewCell *)tableView:(UITableView *)table_view cellForRowAtIndexPath:(NSIndexPath *)index_path withRelease:(anixart::Release::Ptr)release {
    ReleaseHistoryTableViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[ReleaseHistoryTableViewCell getIdentifier] forIndexPath:index_path];

    NSURL* image_url = [NSURL URLWithString:TO_NSSTRING(release->image_url)];
    NSString* time = [NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(release->last_view_date) dateStyle:NSDateFormatterShortStyle timeStyle:NSDateFormatterShortStyle];
    
    [cell setImageUrl:image_url];
    [cell setTitle:TO_NSSTRING(release->title_ru)];
    NSString* episodeName=@"";
    if(release->last_view_episode){
        auto episode=release->last_view_episode;
        episodeName=TO_NSSTRING(episode->name)?:@"";
        NSTimeInterval resume=[PlayerController savedPositionForReleaseID:release->id sourceID:static_cast<anixart::EpisodeSourceID>(episode->source_id) position:episode->position];
        if(resume>2)episodeName=[episodeName stringByAppendingFormat:@" · %02ld:%02ld",(long)resume/60,(long)resume%60];
    }
    [cell setEpisode:episodeName];
    [cell setTime:time];
    
    return cell;
}

@end
