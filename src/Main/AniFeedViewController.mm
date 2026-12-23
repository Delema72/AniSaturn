#import "AniFeedViewController.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "AppColor.h"
#import "AniCommunityLinks.h"
#include <boost/variant/get.hpp>

static NSString* plain(NSString* s) {
    return [[s?:@"" stringByReplacingOccurrencesOfString:@"<[^>]+>" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0,s.length)] stringByReplacingOccurrencesOfString:@"&amp;" withString:@"&"];
}
static NSString* articleBody(const anixart::Article::Ptr& a) {
    NSMutableArray<NSString*>* parts=[NSMutableArray array];
    if(a && a->payload) for(const auto& block:a->payload->blocks){
        if(auto p=boost::get<anixart::ArticleHeaderBlock::Ptr>(&block)){if(*p)[parts addObject:plain(TO_NSSTRING((*p)->text))];}
        else if(auto p=boost::get<anixart::ArticleParagraphBlock::Ptr>(&block)){if(*p)[parts addObject:plain(TO_NSSTRING((*p)->text))];}
        else if(auto p=boost::get<anixart::ArticleQuoteBlock::Ptr>(&block)){if(*p)[parts addObject:[NSString stringWithFormat:@"«%@»\n%@",plain(TO_NSSTRING((*p)->text)),plain(TO_NSSTRING((*p)->caption))]];}
        else if(auto p=boost::get<anixart::ArticleListBlock::Ptr>(&block)){if(*p)for(auto& i:(*p)->items)[parts addObject:[@"• " stringByAppendingString:plain(TO_NSSTRING(i))]];}
        else if(auto p=boost::get<anixart::ArticleEmbedBlock::Ptr>(&block)){if(*p)[parts addObject:[NSString stringWithFormat:@"%@\n%@\n%@",plain(TO_NSSTRING((*p)->title)),plain(TO_NSSTRING((*p)->description)),TO_NSSTRING((*p)->url)?:@""]];}
        else if(auto p=boost::get<anixart::ArticleMediaBlock::Ptr>(&block)){if(*p)for(auto& m:(*p)->items)if(m)[parts addObject:TO_NSSTRING(m->url)?:@""];}
    }
    return parts.count?[parts componentsJoinedByString:@"\n\n"]:@"Запись без текста";
}
static NSString* channelTitle(const anixart::Article::Ptr& a){return a&&a->channel?TO_NSSTRING(a->channel->title):@"Лента";}
@interface AniArticleViewController : UIViewController {
    anixart::Article::Ptr _article;
}
@property(nonatomic,strong) UITextView* content;
-(instancetype)initWithArticle:(anixart::Article::Ptr)a;
@end
@implementation AniArticleViewController
-(instancetype)initWithArticle:(anixart::Article::Ptr)a{self=[super init];if(self)_article=a;return self;}
-(void)viewDidLoad{
    [super viewDidLoad];self.title=channelTitle(_article);self.view.backgroundColor=[AppColorProvider backgroundColor];
    _content=[UITextView new];_content.translatesAutoresizingMaskIntoConstraints=NO;_content.editable=NO;_content.selectable=YES;_content.dataDetectorTypes=UIDataDetectorTypeLink;_content.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];_content.backgroundColor=[AppColorProvider backgroundColor];_content.textColor=[AppColorProvider textColor];_content.textContainerInset=UIEdgeInsetsMake(20,16,24,16);
    [self.view addSubview:_content];[NSLayoutConstraint activateConstraints:@[[_content.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],[_content.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],[_content.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_content.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
    _content.text=articleBody(_article);[self reloadArticle];
}
-(void)reloadArticle{
    auto idValue=_article->id;__block anixart::Article::Ptr result;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){result=api->articles().get_article(idValue);return !result;} completion:^(BOOL failed){
        if(!failed){self->_article=result;self.title=channelTitle(result);self->_content.text=articleBody(result);[self updateSubscription];}
    }];
}
-(void)updateSubscription{
    if(!_article||!_article->channel)return;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:_article->channel->is_subscribed?@"Отписаться":@"Подписаться" style:UIBarButtonItemStylePlain target:self action:@selector(toggleSubscription)];
}
-(void)toggleSubscription{
    if(!_article||!_article->channel)return;
    auto channel=_article->channel->id;BOOL wasSubscribed=_article->channel->is_subscribed;self.navigationItem.rightBarButtonItem.enabled=NO;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){if(wasSubscribed)api->articles().unsubscribe_to_channel(channel);else api->articles().subscribe_to_channel(channel);return NO;} completion:^(BOOL failed){
        self.navigationItem.rightBarButtonItem.enabled=YES;
        if(!failed){self->_article->channel->is_subscribed=!wasSubscribed;[self updateSubscription];}
        else {UIAlertController* a=[UIAlertController alertControllerWithTitle:@"Не удалось изменить подписку" message:@"Попробуй ещё раз." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];}
    }];
}
@end
@interface AniFeedViewController () {
    std::vector<anixart::Article::Ptr> _articles;
    std::vector<anixart::Article::Ptr> _filtered;
    NSString* _filterQuery;
    int32_t _page;
    BOOL _loading;
    BOOL _ended;
}
@end
@implementation AniFeedViewController
-(instancetype)init{return [super initWithStyle:UITableViewStyleInsetGrouped];}
-(void)viewDidLoad{
    [super viewDidLoad];self.title=@"Лента";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.tableView.separatorColor=[[AppColorProvider textShyColor] colorWithAlphaComponent:.15];self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=140;
    UIView* header=[[UIView alloc] initWithFrame:CGRectMake(0,0,self.tableView.bounds.size.width,60)];
    UIButton* telegram=AniTelegramChannelButton();
    telegram.translatesAutoresizingMaskIntoConstraints=NO;
    [header addSubview:telegram];
    [NSLayoutConstraint activateConstraints:@[
        [telegram.leadingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.leadingAnchor],
        [telegram.trailingAnchor constraintEqualToAnchor:header.layoutMarginsGuide.trailingAnchor],
        [telegram.topAnchor constraintEqualToAnchor:header.topAnchor constant:8],
        [telegram.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8]
    ]];
    self.tableView.tableHeaderView=header;
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refreshFeed) forControlEvents:UIControlEventValueChanged];[self refreshFeed];
}
-(void)setFilterQuery:(NSString*)query{_filterQuery=[query copy];[self applyFilter];}
-(void)applyFilter{
    _filtered.clear();
    for(auto& a:_articles){if(!_filterQuery.length||[[articleBody(a) stringByAppendingString:channelTitle(a)] localizedCaseInsensitiveContainsString:_filterQuery])_filtered.push_back(a);}
    if(_filterQuery.length&&_filtered.empty()){UILabel* l=[UILabel new];l.text=@"Нет совпадений среди загруженных записей";l.numberOfLines=0;l.textAlignment=NSTextAlignmentCenter;l.textColor=[AppColorProvider textSecondaryColor];self.tableView.backgroundView=l;}
    else if(!_articles.empty())self.tableView.backgroundView=nil;
    [self.tableView reloadData];
}
-(void)refreshFeed{if(_loading){[self.refreshControl endRefreshing];return;}_page=0;_ended=NO;[self loadPage];}
-(void)loadPage{
    if(_loading||_ended)return;_loading=YES;int32_t page=_page;
    __block std::vector<anixart::Article::Ptr> results;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){results=api->articles().get_latest_articles(page)->get();return NO;} completion:^(BOOL failed){
        self->_loading=NO;[self.refreshControl endRefreshing];
        if(failed){UILabel* l=[UILabel new];l.text=@"Не удалось загрузить ленту.\nПотяни вниз для повтора.";l.textAlignment=NSTextAlignmentCenter;l.numberOfLines=0;l.textColor=[AppColorProvider textSecondaryColor];if(self->_articles.empty())self.tableView.backgroundView=l;return;}
        if(page==0)self->_articles.clear();
        for(auto& a:results)if(a&&!a->is_deleted)self->_articles.push_back(a);
        self->_ended=results.empty();self->_page=page+1;self.tableView.backgroundView=nil;
        if(self->_articles.empty()){UILabel* l=[UILabel new];l.text=@"Пока нет записей";l.textAlignment=NSTextAlignmentCenter;l.textColor=[AppColorProvider textSecondaryColor];self.tableView.backgroundView=l;}
        [self applyFilter];
    }];
}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return _filtered.size();}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p{
    UITableViewCell* c=[t dequeueReusableCellWithIdentifier:@"article"];if(!c)c=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"article"];
    auto a=_filtered[p.row];c.textLabel.text=channelTitle(a);c.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];c.textLabel.textColor=[AppColorProvider textColor];c.detailTextLabel.text=[NSString stringWithFormat:@"%@\n\n♡ %d",articleBody(a),a->vote_count];c.detailTextLabel.numberOfLines=5;c.detailTextLabel.textColor=[AppColorProvider textSecondaryColor];c.backgroundColor=[AppColorProvider foregroundColor1];c.accessoryType=UITableViewCellAccessoryDisclosureIndicator;return c;
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p{[t deselectRowAtIndexPath:p animated:YES];[self.navigationController pushViewController:[[AniArticleViewController alloc] initWithArticle:_filtered[p.row]] animated:YES];}
-(void)tableView:(UITableView*)t willDisplayCell:(UITableViewCell*)c forRowAtIndexPath:(NSIndexPath*)p{if(!_filterQuery.length&&p.row+1==_filtered.size())[self loadPage];}
@end
