//
//  SourceSelectViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 30.09.2024.
//

#import "SourceSelectViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "AniSelectionStyle.h"
#import "StringCvt.h"
#import "EpisodeSelectViewController.h"
#import "LoadableView.h"
#include <algorithm>

@interface SourceViewCell : UITableViewCell
@property(nonatomic, retain) UILabel* name_label;
@property(nonatomic,strong) UILabel* detail_label;

+(NSString*)getIndentifier;

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier;

-(void)setName:(NSString*)name;
-(void)setDetail:(NSString*)detail;
@end

@interface SourceSelectViewController () <LoadableViewDelegate> {
    anixart::ReleaseID _release_id;
    anixart::EpisodeTypeID _type_id;
    std::vector<anixart::EpisodeSource::Ptr> _sources;
}
@property(nonatomic, retain) NSString* type_name;
@property(nonatomic, retain) LibanixartApi* api_proxy;
@property(nonatomic, retain) UIView* header_view;
@property(nonatomic, retain) UILabel* type_name_label;
@property(nonatomic, retain) UITableView* table_view;
@property(nonatomic, retain) LoadableView* loadable_view;
@end

@implementation SourceViewCell

+(NSString*)getIndentifier {
    return @"SourceViewCell";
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
    UIImageView* icon=AniSelectionIcon(@"play.rectangle");icon.translatesAutoresizingMaskIntoConstraints=NO;
    UIImageView* chevron=AniSelectionChevron();chevron.translatesAutoresizingMaskIntoConstraints=NO;
    [self.contentView addSubview:icon];[self.contentView addSubview:labels];[self.contentView addSubview:chevron];
    [NSLayoutConstraint activateConstraints:@[
      [icon.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:27],[icon.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],[icon.widthAnchor constraintEqualToConstant:40],[icon.heightAnchor constraintEqualToConstant:40],
      [chevron.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-27],[chevron.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],[chevron.widthAnchor constraintEqualToConstant:20],
      [labels.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:12],[labels.trailingAnchor constraintEqualToAnchor:chevron.leadingAnchor constant:-9],[labels.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor]
    ]];
}
-(void)setupLayout{}
-(void)setName:(NSString*)name {_name_label.text=name;}
-(void)setDetail:(NSString*)detail {_detail_label.text=detail;}

@end

@implementation SourceSelectViewController

-(instancetype)initWithReleaseID:(anixart::ReleaseID)release_id typeID:(anixart::EpisodeTypeID)type_id typeName:(NSString*)type_name {
    self = [super init];
    
    _release_id = release_id;
    _type_id = type_id;
    _type_name = type_name;
    _api_proxy = [LibanixartApi sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self preSetup];
    [self preSetupLayout];
    [self loadSources];
}

-(void)preSetup {
    self.navigationItem.title = NSLocalizedString(@"app.source_select.nav_item.title", "");
    
    _loadable_view = [LoadableView new];_loadable_view.delegate=self;
    
    [self.view addSubview:_loadable_view];
    
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_loadable_view.widthAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.widthAnchor multiplier:.88],[_loadable_view.heightAnchor constraintEqualToConstant:140],
        [_loadable_view.centerYAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.centerYAnchor],
        [_loadable_view.centerXAnchor constraintEqualToAnchor:self.view.layoutMarginsGuide.centerXAnchor]
    ]];
}

-(void)setup {
    if(_table_view){[self updateSelectionHeader];[_table_view reloadData];return;}
    _table_view=[UITableView new];AniStyleSelectionTable(_table_view);
    [_table_view registerClass:SourceViewCell.class forCellReuseIdentifier:[SourceViewCell getIndentifier]];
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
    _table_view.tableHeaderView=AniSelectionHeader(_type_name.length?_type_name:@"Источник",[NSString stringWithFormat:@"Выбери источник · %lu",(unsigned long)_sources.size()],@"rectangle.stack",(_table_view.bounds.size.width>1?_table_view.bounds.size.width:self.view.bounds.size.width));
    AniSelectionSetEmpty(_table_view,_sources.empty(),@"Пока нет доступных источников");
}
-(void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];if(_table_view&&_table_view.bounds.size.width>1&&fabs(_table_view.tableHeaderView.bounds.size.width-_table_view.bounds.size.width)>1)[self updateSelectionHeader];}
-(void)didReloadForLoadableView:(LoadableView*)view{[self loadSources];}
-(void)preSetupLayout {self.view.backgroundColor=[AppColorProvider backgroundColor];}
-(void)setupLayout{}
-(void)loadSources {
    [_loadable_view startLoading];
    
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        self->_sources = api->episodes().get_release_sources(self->_release_id, self->_type_id);
        self->_sources.erase(std::remove_if(self->_sources.begin(),self->_sources.end(),[](const anixart::EpisodeSource::Ptr& source){return !source||source->episodes_count<=0;}),self->_sources.end());
        return NO;
    } completion:^(BOOL errored) {
        [self->_loadable_view endLoadingWithErrored:errored];
        if (!errored) {
            [self setup];
        }
    }];
}


-(NSInteger)tableView:(UITableView *)table_view numberOfRowsInSection:(NSInteger)section {
    return _sources.size();
}
-(CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return AniSelectionRowHeight();
}
-(UITableViewCell *)tableView:(UITableView *)table_view cellForRowAtIndexPath:(NSIndexPath *)index_path {
    SourceViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[SourceViewCell getIndentifier] forIndexPath:index_path];
    NSInteger index = [index_path item];
    if(index<0||index>=_sources.size())return cell;
    anixart::EpisodeSource::Ptr& source = _sources[index];
    
    [cell setName:TO_NSSTRING(source->name)];
    [cell setDetail:[NSString stringWithFormat:@"Доступно серий: %lld",(long long)source->episodes_count]];

    return cell;
}

-(void)tableView:(UITableView *)table_view didSelectRowAtIndexPath:(NSIndexPath *)index_path {
    [table_view deselectRowAtIndexPath:index_path animated:YES];
    NSInteger index = [index_path item];if(index<0||index>=_sources.size())return;
    anixart::EpisodeSource::Ptr& source = _sources[index];
    
    [self.navigationController pushViewController:[[EpisodeSelectViewController alloc] initWithReleaseID:_release_id typeID:_type_id typeName:_type_name sourceID:source->id sourceName:TO_NSSTRING(source->name)] animated:YES];
}

@end
