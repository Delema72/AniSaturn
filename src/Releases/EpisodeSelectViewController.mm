//
//  EpisodeSelectViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 30.09.2024.
//

#import "EpisodeSelectViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "AniSelectionStyle.h"
#import "StringCvt.h"
#import "PlayerViewController.h"
#import "LoadableView.h"
#include <algorithm>

@interface EpisodeViewCell : UITableViewCell
@property(nonatomic, retain) UILabel* name_label;
@property(nonatomic,strong) UILabel* detail_label;
@property(nonatomic,strong) UIImageView* play_image;
@property(nonatomic, retain) UIImageView* watched_image_view;

+(NSString*)getIndentifier;

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier;

-(void)setName:(NSString*)name;
-(void)setDetail:(NSString*)detail;
-(void)setWatchedStatus:(BOOL)is_wached;
@end

@interface EpisodeSelectViewController () <LoadableViewDelegate> {
    anixart::ReleaseID _release_id;
    anixart::EpisodeTypeID _type_id;
    anixart::EpisodeSourceID _source_id;
    std::vector<anixart::Episode::Ptr> _episodes;
}
@property(nonatomic, retain) NSString* type_name;
@property(nonatomic, retain) NSString* source_name;
@property(nonatomic, retain) LibanixartApi* api_proxy;
@property(nonatomic, retain) UIView* header_view;
@property(nonatomic, retain) UILabel* type_name_label;
@property(nonatomic, retain) UITableView* table_view;
@property(nonatomic, retain) LoadableView* loadable_view;

@property(nonatomic, retain) PlayerController* player_controller;
@property(nonatomic,strong) NSNumber* requestedPosition;
@end

@implementation EpisodeViewCell

+(NSString*)getIndentifier {
    return @"EpisodeViewCell";
}
-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier {
    self = [super initWithStyle:style reuseIdentifier:reuse_identifier];
    
    [self setup];
    [self setupLayout];
    
    return self;
}
-(void)setup {
    AniSelectionCard(self);
    _name_label=AniSelectionLabel(UIFontTextStyleBody,UIFontWeightSemibold,NO);_name_label.numberOfLines=2;
    _detail_label=AniSelectionLabel(UIFontTextStyleCaption1,UIFontWeightMedium,YES);
    UIStackView* labels=AniSelectionStack(@[_name_label,_detail_label],UILayoutConstraintAxisVertical,4);labels.alignment=UIStackViewAlignmentFill;
    _play_image=AniSelectionIcon(@"play.fill");_play_image.translatesAutoresizingMaskIntoConstraints=NO;
    _watched_image_view=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"]];
    _watched_image_view.tintColor=[AppColorProvider primaryColor];_watched_image_view.contentMode=UIViewContentModeScaleAspectFit;
    _watched_image_view.translatesAutoresizingMaskIntoConstraints=NO;
    UIImageView* chevron=AniSelectionChevron();chevron.translatesAutoresizingMaskIntoConstraints=NO;
    [self.contentView addSubview:_play_image];[self.contentView addSubview:labels];[self.contentView addSubview:_watched_image_view];[self.contentView addSubview:chevron];
    [NSLayoutConstraint activateConstraints:@[
      [_play_image.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:27],[_play_image.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],[_play_image.widthAnchor constraintEqualToConstant:40],[_play_image.heightAnchor constraintEqualToConstant:40],
      [chevron.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-27],[chevron.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],[chevron.widthAnchor constraintEqualToConstant:20],
      [_watched_image_view.trailingAnchor constraintEqualToAnchor:chevron.leadingAnchor constant:-4],[_watched_image_view.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],[_watched_image_view.widthAnchor constraintEqualToConstant:20],[_watched_image_view.heightAnchor constraintEqualToConstant:20],
      [labels.leadingAnchor constraintEqualToAnchor:_play_image.trailingAnchor constant:12],[labels.trailingAnchor constraintEqualToAnchor:_watched_image_view.leadingAnchor constant:-6],[labels.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor]
    ]];
}
-(void)setupLayout{}
-(void)setName:(NSString*)name {_name_label.text=name;}
-(void)setDetail:(NSString*)detail {_detail_label.text=detail;}

-(void)setWatchedStatus:(BOOL)is_wached {
    _watched_image_view.hidden = !is_wached;
}

@end

@implementation EpisodeSelectViewController

-(instancetype)initWithReleaseID:(anixart::ReleaseID)release_id typeID:(anixart::EpisodeTypeID)type_id typeName:(NSString*)type_name sourceID:(anixart::EpisodeSourceID)source_id sourceName:(NSString*) source_name {
    self = [super init];
    
    _release_id = release_id;
    _type_id = type_id;
    _type_name = type_name;
    _source_id = source_id;
    _source_name = source_name;
    _api_proxy = [LibanixartApi sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self preSetup];
    [self preSetupLayout];
    [self loadEpisodes];
}

-(void)setAutoPlayPosition:(long)position{_requestedPosition=@(position);}
-(void)applyEpisodeSorting{
 if([NSUserDefaults.standardUserDefaults boolForKey:@"ani.episode.sort.desc"]) std::sort(_episodes.begin(),_episodes.end(),[](auto& a,auto& b){return a->position>b->position;});
 else std::sort(_episodes.begin(),_episodes.end(),[](auto& a,auto& b){return a->position<b->position;});
}
-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [[PlayerController sharedInstance] flushHistory];
    if(!_table_view)return;
    [_table_view reloadData];
    __block std::vector<anixart::Episode::Ptr> refreshed;
    [_api_proxy asyncCall:^BOOL(anixart::Api* api){
        refreshed=api->episodes().get_release_episodes(self->_release_id,self->_type_id,self->_source_id,anixart::Episode::Sort::FromLeast);
        return NO;
    } completion:^(BOOL failed){
        if(!failed){self->_episodes=std::move(refreshed);[self applyEpisodeSorting];[self updateSelectionHeader];[self->_table_view reloadData];}
    }];
}

-(void)preSetup {
    self.navigationItem.title = NSLocalizedString(@"app.episode_select.nav_item.title", "");
    
    _loadable_view = [LoadableView new];_loadable_view.delegate=self;
    
    [self.view addSubview:_loadable_view];
    
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_loadable_view.widthAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.widthAnchor multiplier:.88],[_loadable_view.heightAnchor constraintEqualToConstant:140],
        [_loadable_view.centerYAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerYAnchor],
        [_loadable_view.centerXAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerXAnchor]
    ]];
}

-(void)setup {
    if(_table_view){[self updateSelectionHeader];[_table_view reloadData];return;}
    _table_view=[UITableView new];AniStyleSelectionTable(_table_view);
    [_table_view registerClass:EpisodeViewCell.class forCellReuseIdentifier:[EpisodeViewCell getIndentifier]];
    _table_view.dataSource=self;_table_view.delegate=self;
    [self.view addSubview:_table_view];_table_view.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        [_table_view.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_table_view.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [_table_view.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [_table_view.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];[self updateSelectionHeader];
}
-(void)updateSelectionHeader {
    _table_view.tableHeaderView=AniSelectionHeader(_type_name.length?_type_name:@"Выбери серию",[NSString stringWithFormat:@"%@ · Серий: %lu",_source_name?:@"Источник",(unsigned long)_episodes.size()],@"film",(_table_view.bounds.size.width>1?_table_view.bounds.size.width:self.view.bounds.size.width));
    AniSelectionSetEmpty(_table_view,_episodes.empty(),@"Пока нет доступных серий");
}
-(void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];if(_table_view&&_table_view.bounds.size.width>1&&fabs(_table_view.tableHeaderView.bounds.size.width-_table_view.bounds.size.width)>1)[self updateSelectionHeader];}
-(void)didReloadForLoadableView:(LoadableView*)view{[self loadEpisodes];}
-(void)preSetupLayout {self.view.backgroundColor=[AppColorProvider backgroundColor];}
-(void)setupLayout{}
-(void)loadEpisodes {
    [_loadable_view startLoading];
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        self->_episodes = api->episodes().get_release_episodes(self->_release_id, self->_type_id, self->_source_id, anixart::Episode::Sort::FromLeast);
        return NO;
    } completion:^(BOOL errored) {
        [self->_loadable_view endLoadingWithErrored:errored];
        if (!errored) {
            [self applyEpisodeSorting];[self setup];
            NSNumber* requested=self->_requestedPosition;self->_requestedPosition=nil;
            if(requested){
                for(NSUInteger i=0;i<self->_episodes.size();i++)if(self->_episodes[i]->position==requested.longValue){
                    NSIndexPath* path=[NSIndexPath indexPathForRow:i inSection:0];
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{if(self.navigationController.topViewController==self)[self tableView:self->_table_view didSelectRowAtIndexPath:path];});break;
                }
            }
        }
    }];
}

-(NSInteger)tableView:(UITableView *)table_view numberOfRowsInSection:(NSInteger)section {
    return _episodes.size();
}
-(CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return AniSelectionRowHeight();
}
-(UITableViewCell *)tableView:(UITableView *)table_view cellForRowAtIndexPath:(NSIndexPath *)index_path {
    EpisodeViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[EpisodeViewCell getIndentifier] forIndexPath:index_path];
    NSInteger index = [index_path item];
    if(index<0||index>=_episodes.size())return cell;
    anixart::Episode::Ptr episode = _episodes[index];
    NSString* name=TO_NSSTRING(episode->name);
    NSTimeInterval resume=[PlayerController savedPositionForReleaseID:_release_id sourceID:_source_id position:episode->position];
    NSString* detail=resume>2?[NSString stringWithFormat:@"Продолжить · %02ld:%02ld",(long)resume/60,(long)resume%60]:(episode->is_watched?@"Просмотрено":@"Смотреть серию");
    if(episode->is_filler)detail=[detail stringByAppendingString:@" · Филлер"];
    [cell setName:name.length?name:[NSString stringWithFormat:@"Серия %d",episode->position]];[cell setDetail:detail];
    [cell setWatchedStatus:episode->is_watched];

    return cell;
}

-(UISwipeActionsConfiguration *)tableView:(UITableView *)table_view trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = [index_path item];if(index<0||index>=_episodes.size())return nil;
    UIContextualAction* download_action = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:nil handler:^(UIContextualAction *action, UIView *source_view, void (^completion_handler)(BOOL actionPerformed)) {
        [self cellDownloadButtonActionPressed:index_path];
        completion_handler(true);
    }];
    download_action.backgroundColor = [UIColor colorWithRed:0.37 green:0.62 blue:0.63 alpha:1.0];
    download_action.image = [UIImage systemImageNamed:@"arrow.down.to.line"];
    UIContextualAction* change_viewed_action = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:nil handler:^(UIContextualAction *action, UIView *source_view, void (^completion_handler)(BOOL actionPerformed)) {
        [self cellChangeViewedActionPressed:index_path];
        completion_handler(true);
    }];
    if (!_episodes[index]->is_watched) {
        change_viewed_action.image = [UIImage systemImageNamed:@"eye"];
    } else {
        change_viewed_action.image = [UIImage systemImageNamed:@"eye.slash"];
    }
    
    return [UISwipeActionsConfiguration configurationWithActions:@[
        download_action,
        change_viewed_action
    ]];
}

-(void)tableView:(UITableView *)table_view didSelectRowAtIndexPath:(NSIndexPath *)index_path {
    NSInteger index = [index_path item];
    [table_view deselectRowAtIndexPath:index_path animated:YES];
    if(index<0||index>=_episodes.size())return;
    anixart::Episode::Ptr episode=_episodes[index];
    NSMutableArray<NSNumber*>* positions=[NSMutableArray arrayWithCapacity:_episodes.size()];
    NSMutableDictionary<NSNumber*,NSString*>* names=[NSMutableDictionary dictionary];
    for(const auto& candidate:_episodes){
        [positions addObject:@(candidate->position)];
        std::string name=candidate->name;names[@(candidate->position)]=TO_NSSTRING(name)?:@"";
    }
    PlayerController* player=[PlayerController sharedInstance];
    [positions sortUsingSelector:@selector(compare:)];
    [player setPlaybackType:_type_id typeName:_type_name sourceName:_source_name];
    [player setEpisodePositions:positions];[player setEpisodeNames:names];
    [player playWithReleaseID:_release_id sourceID:_source_id position:episode->position autoShow:YES completion:nil];
}

-(void)cellDownloadButtonActionPressed:(NSIndexPath*)index_path {
    NSLog(@"cellDownloadButtonActionPressed:%@", index_path);
}
-(void)cellChangeViewedActionPressed:(NSIndexPath*)index_path {
    NSInteger index = [index_path item];if(index<0||index>=_episodes.size())return;
    EpisodeViewCell* cell = [_table_view cellForRowAtIndexPath:index_path];
    anixart::Episode::Ptr episode = _episodes[index];
    
    BOOL to_set_watched = !_episodes[index]->is_watched;
    /* pre set just for instant UI update. Then update to real state */
    episode->is_watched = to_set_watched;
    [cell setWatchedStatus:to_set_watched];NSTimeInterval resume=[PlayerController savedPositionForReleaseID:_release_id sourceID:_source_id position:episode->position];
    NSString* detail=resume>2?[NSString stringWithFormat:@"Продолжить · %02ld:%02ld",(long)resume/60,(long)resume%60]:(to_set_watched?@"Просмотрено":@"Смотреть серию");
    if(episode->is_filler)detail=[detail stringByAppendingString:@" · Филлер"];[cell setDetail:detail];
    
    [_api_proxy performAsyncBlock:^BOOL(anixart::Api* api) {
        if (to_set_watched) {
            api->episodes().add_watched_episode(self->_release_id, self->_source_id, episode->position);
        } else {
            api->episodes().remove_watched_episode(self->_release_id, self->_source_id, episode->position);
        }
        return YES;
    } withUICompletion:^{
        episode->is_watched = to_set_watched;
        [cell setWatchedStatus:to_set_watched];
    }];
}

@end
