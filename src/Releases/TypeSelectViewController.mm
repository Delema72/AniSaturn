//
//  TypeSelectViewController.m
//  iOSAnixart
//
//  Created by Toilettrauma on 30.09.2024.
//

#import "TypeSelectViewController.h"
#import "LibanixartApi.h"
#import "AppColor.h"
#import "AniSelectionStyle.h"
#import "StringCvt.h"
#import "SourceSelectViewController.h"
#import "LoadableView.h"
#import "AppDataController.h"
#include <algorithm>

@interface TypeViewCell : UITableViewCell
@property(nonatomic, retain) UILabel* name_label;
@property(nonatomic, retain) UILabel* ep_count_label;
@property(nonatomic, retain) UILabel* view_count_label;
@property(nonatomic, retain) UIImageView* view_image_view;

+(NSString*)getIndentifier;

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier;

-(void)setName:(NSString*)name;
-(void)setEpCount:(NSString*)ep_count;
-(void)setViewCount:(NSString*)view_count;

@end

@interface TypeSelectViewController () <LoadableViewDelegate> {
    anixart::ReleaseID _release_id;
    std::vector<anixart::EpisodeType::Ptr> _types;
}
@property(nonatomic, retain) LibanixartApi* api_proxy;
@property(nonatomic, retain) UITableView* table_view;
@property(nonatomic, retain) LoadableView* loadable_view;
@end


@implementation TypeViewCell

+(NSString*)getIndentifier {
    return @"TypeViewCell";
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
    _ep_count_label=AniSelectionLabel(UIFontTextStyleCaption1,UIFontWeightMedium,YES);
    _view_count_label=AniSelectionLabel(UIFontTextStyleCaption1,UIFontWeightMedium,YES);[_view_count_label setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    _view_image_view=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"eye" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightMedium]]];
    _view_image_view.tintColor=[AppColorProvider primaryColor];_view_image_view.contentMode=UIViewContentModeCenter;
    UIStackView* meta=AniSelectionStack(@[_ep_count_label,_view_image_view,_view_count_label],UILayoutConstraintAxisHorizontal,5);
    UIStackView* labels=AniSelectionStack(@[_name_label,meta],UILayoutConstraintAxisVertical,4);labels.alignment=UIStackViewAlignmentLeading;
    UIImageView* icon=AniSelectionIcon(@"waveform");icon.translatesAutoresizingMaskIntoConstraints=NO;
    UIImageView* chevron=AniSelectionChevron();chevron.translatesAutoresizingMaskIntoConstraints=NO;
    [self.contentView addSubview:icon];[self.contentView addSubview:labels];[self.contentView addSubview:chevron];
    [NSLayoutConstraint activateConstraints:@[
      [icon.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:27],[icon.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],[icon.widthAnchor constraintEqualToConstant:40],[icon.heightAnchor constraintEqualToConstant:40],
      [chevron.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:27*-1],[chevron.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],[chevron.widthAnchor constraintEqualToConstant:20],
      [labels.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:12],[labels.trailingAnchor constraintEqualToAnchor:chevron.leadingAnchor constant:-9],[labels.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
      [_name_label.widthAnchor constraintLessThanOrEqualToAnchor:labels.widthAnchor],[meta.widthAnchor constraintLessThanOrEqualToAnchor:labels.widthAnchor],[_view_image_view.widthAnchor constraintEqualToConstant:16],[_view_image_view.heightAnchor constraintEqualToConstant:15]
    ]];
}
-(void)setupLayout{}
-(void)setName:(NSString*)name {
    _name_label.text = name;
}
-(void)setEpCount:(NSString*)ep_count {
    _ep_count_label.text = ep_count;
}
-(void)setViewCount:(NSString*)view_count {
    _view_count_label.text = view_count;
}

@end

@implementation TypeSelectViewController

-(instancetype)initWithReleaseID:(anixart::ReleaseID)release_id {
    self = [super init];
    
    _release_id = release_id;
    _api_proxy = [LibanixartApi sharedInstance];
    
    return self;
}

-(void)viewDidLoad {
    [super viewDidLoad];
    
    [self preSetup];
    [self preSetupLayout];
    [self loadTypes];
}

-(void)preSetup {
    self.navigationItem.title = NSLocalizedString(@"app.type_select.nav_item.title", "");
    
    _loadable_view = [LoadableView new];_loadable_view.delegate=self;
    
    [self.view addSubview:_loadable_view];
    
    _loadable_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_loadable_view.centerYAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerYAnchor],
        [_loadable_view.centerXAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.centerXAnchor]
    ]];
}

-(void)setup {
    if(_table_view){[self updateSelectionHeader];[_table_view reloadData];return;}
    _table_view = [UITableView new];AniStyleSelectionTable(_table_view);
    [_table_view registerClass:TypeViewCell.class forCellReuseIdentifier:[TypeViewCell getIndentifier]];
    _table_view.dataSource = self;
    _table_view.delegate = self;
    
    [self.view addSubview:_table_view];
    
    _table_view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [_table_view.leftAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leftAnchor],
        [_table_view.rightAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.rightAnchor],
        [_table_view.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_table_view.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor]
    ]];
    [self updateSelectionHeader];
}
-(void)updateSelectionHeader {
    _table_view.tableHeaderView=AniSelectionHeader(@"Выбери озвучку",[NSString stringWithFormat:@"%lu вариантов · Свайп для закрепления",(unsigned long)_types.size()],@"headphones",(_table_view.bounds.size.width>1?_table_view.bounds.size.width:self.view.bounds.size.width));
    AniSelectionSetEmpty(_table_view,_types.empty(),@"Пока нет доступных озвучек");
}
-(void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];if(_table_view&&_table_view.bounds.size.width>1&&fabs(_table_view.tableHeaderView.bounds.size.width-_table_view.bounds.size.width)>1)[self updateSelectionHeader];}
-(void)didReloadForLoadableView:(LoadableView*)view{[self loadTypes];}


-(void)preSetupLayout {
    self.view.backgroundColor = [AppColorProvider backgroundColor];
}

-(void)setupLayout {
    _table_view.backgroundColor = [AppColorProvider backgroundColor];
}

-(NSString*)pinsKey { return [NSString stringWithFormat:@"ani.voice.pins.%lld",(long long)static_cast<int64_t>([[AppDataController sharedInstance] getMyProfileID])]; }
-(BOOL)isPinned:(anixart::EpisodeTypeID)type {return [[NSUserDefaults.standardUserDefaults arrayForKey:[self pinsKey]] containsObject:@(static_cast<int64_t>(type))];}
-(void)sortPinned {
    std::stable_partition(_types.begin(),_types.end(),[self](const anixart::EpisodeType::Ptr& t){return [self isPinned:t->id];});
}
-(void)loadTypes {
    [_loadable_view startLoading];
    
    [_api_proxy asyncCall:^BOOL(anixart::Api* api) {
        self->_types = api->episodes().get_release_types(self->_release_id);
        self->_types.erase(std::remove_if(self->_types.begin(),self->_types.end(),[](const anixart::EpisodeType::Ptr& t){return !t||t->episodes_count<=0;}),self->_types.end());
        return NO;
    } completion:^(BOOL errored) {
        [self->_loadable_view endLoadingWithErrored:errored];
        if (!errored) {
            [self sortPinned];
            [self setup];
        }
    }];
}

-(NSInteger)tableView:(UITableView *)table_view numberOfRowsInSection:(NSInteger)section {
    return _types.size();
}
-(CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return AniSelectionRowHeight();
}
-(UITableViewCell *)tableView:(UITableView *)table_view cellForRowAtIndexPath:(NSIndexPath *)index_path {
    TypeViewCell* cell = [table_view dequeueReusableCellWithIdentifier:[TypeViewCell getIndentifier] forIndexPath:index_path];
    NSInteger index = [index_path item];
    if(index<0||index>=_types.size())return cell;
    anixart::EpisodeType::Ptr& type = _types[index];
    
    [cell setName:[self isPinned:type->id]?[NSString stringWithFormat:@"📌 %@",TO_NSSTRING(type->name)]:TO_NSSTRING(type->name)];
    [cell setEpCount:[NSString stringWithFormat:@"%lld %@", type->episodes_count, NSLocalizedString(@"app.type_select.cell.ep_count.name", "")]];
    [cell setViewCount:[AbbreviateNumberFormatter stringFromNumber:type->view_count]];

    return cell;
}

-(UISwipeActionsConfiguration*)tableView:(UITableView*)table trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath*)index {
    if(index.row<0||index.row>=_types.size())return nil;
    anixart::EpisodeTypeID id_=_types[index.row]->id;BOOL pinned=[self isPinned:id_];
    UIContextualAction* action=[UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:pinned?@"Открепить":@"Закрепить" handler:^(UIContextualAction* a,UIView* view,void(^done)(BOOL)){
        NSString* key=[self pinsKey];
        NSMutableArray* pins=[[NSUserDefaults.standardUserDefaults arrayForKey:key] mutableCopy]?:[NSMutableArray array];
        NSNumber* val=@(static_cast<int64_t>(id_));if([pins containsObject:val])[pins removeObject:val];else [pins addObject:val];
        [NSUserDefaults.standardUserDefaults setObject:pins forKey:key];[self sortPinned];[table reloadData];done(YES);
    }];action.backgroundColor=[AppColorProvider primaryColor];
    return [UISwipeActionsConfiguration configurationWithActions:@[action]];
}
-(void)tableView:(UITableView *)table_view didSelectRowAtIndexPath:(NSIndexPath *)index_path {
    [table_view deselectRowAtIndexPath:index_path animated:YES];
    NSInteger index = [index_path item];
    if(index<0||index>=_types.size())return;
    anixart::EpisodeType::Ptr& type = _types[index];
    [self.navigationController pushViewController:[[SourceSelectViewController alloc] initWithReleaseID:_release_id typeID:type->id typeName:TO_NSSTRING(type->name)] animated:YES];
}

@end
