#import "AniFeedViewController.h"
#import "LibanixartApi.h"
#import "StringCvt.h"
#import "AppColor.h"
#import "AniCommunityLinks.h"
#import "TimeCvt.h"
#import "LoadableView.h"
#include <boost/variant/get.hpp>
#include <set>
#include <cmath>

static NSString* plain(NSString* s) {
    s=s?:@"";
    return [[s stringByReplacingOccurrencesOfString:@"<[^>]+>" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0,s.length)] stringByReplacingOccurrencesOfString:@"&amp;" withString:@"&"];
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
static NSString* channelTitle(const anixart::Article::Ptr& a) {
    NSString* title=a&&a->channel?TO_NSSTRING(a->channel->title):nil;
    if(!title.length&&a&&a->author)title=TO_NSSTRING(a->author->username);
    return title.length?title:@"Публикация";
}
static NSString* feedDate(anixart::TimestampPoint when) {
    return [NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(when)
                                          dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle];
}
static NSString* feedAuthor(const anixart::Article::Ptr& a) {
    NSString* author=a&&a->author?TO_NSSTRING(a->author->username):nil;
    return author.length?[NSString stringWithFormat:@"%@ · %@",author,feedDate(a->creation_date)]:feedDate(a->creation_date);
}
static NSArray<NSString*>* feedPreview(const anixart::Article::Ptr& a) {
    NSString* title=nil; NSMutableArray* text=[NSMutableArray array];
    NSInteger attachments=0;
    if(a&&a->payload)for(const auto& block:a->payload->blocks) {
        if(auto p=boost::get<anixart::ArticleHeaderBlock::Ptr>(&block)){if(*p){NSString* t=plain(TO_NSSTRING((*p)->text));if(!title.length)title=t;else if(t.length)[text addObject:t];}}
        else if(auto p=boost::get<anixart::ArticleParagraphBlock::Ptr>(&block)){if(*p){NSString* t=plain(TO_NSSTRING((*p)->text));if(t.length)[text addObject:t];}}
        else if(auto p=boost::get<anixart::ArticleQuoteBlock::Ptr>(&block)){if(*p)[text addObject:[NSString stringWithFormat:@"«%@»",plain(TO_NSSTRING((*p)->text))]];}
        else if(auto p=boost::get<anixart::ArticleListBlock::Ptr>(&block)){if(*p)for(auto& i:(*p)->items)[text addObject:[@"• " stringByAppendingString:plain(TO_NSSTRING(i))]];}
        else if(auto p=boost::get<anixart::ArticleEmbedBlock::Ptr>(&block)){if(*p){NSString* t=plain(TO_NSSTRING((*p)->title));if(t.length)[text addObject:t];attachments++;}}
        else if(auto p=boost::get<anixart::ArticleMediaBlock::Ptr>(&block)){if(*p)attachments+=(*p)->items.size();}
    }
    if(!title.length)title=@"";
    NSString* body=[text componentsJoinedByString:@"\n\n"];
    NSString* meta=attachments?[NSString stringWithFormat:@"Вложения: %ld",(long)attachments]:@"";
    if(a&&a->repost_article)meta=meta.length?[meta stringByAppendingString:@" · Репост"]:@"Репост";
    if(!title.length&&!body.length&&!meta.length)body=@"Открой запись целиком";
    return @[title,body,meta];
}
static UILabel* feedLabel(UIFontTextStyle style, UIColor* color, NSInteger lines) {
    UILabel* l=[UILabel new];l.font=[UIFont preferredFontForTextStyle:style];l.adjustsFontForContentSizeCategory=YES;
    l.textColor=color;l.numberOfLines=lines;l.lineBreakMode=NSLineBreakByTruncatingTail;return l;
}
static UIButton* feedButton(NSString* title, NSString* symbol) {
    UIButton* b=[UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];if(symbol.length)[b setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    b.tintColor=[AppColorProvider primaryColor];[b setTitleColor:[AppColorProvider textColor] forState:UIControlStateNormal];
    b.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline]; b.titleLabel.adjustsFontForContentSizeCategory=YES;
    b.contentEdgeInsets=UIEdgeInsetsMake(9,8,9,8);return b;
}
static UIStackView* feedStack(NSArray<UIView*>* views, UILayoutConstraintAxis axis, CGFloat spacing) {
    UIStackView* s=[[UIStackView alloc] initWithArrangedSubviews:views];s.axis=axis;s.spacing=spacing;return s;
}
static void feedError(UIViewController* owner,NSString* title) {
    if(!owner.view.window||owner.presentedViewController)return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:title message:@"Попробуй ещё раз." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[owner presentViewController:a animated:YES completion:nil];
}
@interface AniFeedCardCell : UITableViewCell
@property(nonatomic,strong) AniGlassView* card;
@property(nonatomic,strong) UIStackView* stack;
@end
@implementation AniFeedCardCell
-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString*)identifier {
    self=[super initWithStyle:style reuseIdentifier:identifier];if(!self)return nil;
    self.backgroundColor=UIColor.clearColor;self.contentView.backgroundColor=UIColor.clearColor;self.selectionStyle=UITableViewCellSelectionStyleNone;
    _card=[[AniGlassView alloc] initWithInteractive:NO];_card.translatesAutoresizingMaskIntoConstraints=NO;_card.layer.cornerRadius=24;_card.layer.masksToBounds=YES;
    [self.contentView addSubview:_card];
    _stack=feedStack(@[],UILayoutConstraintAxisVertical,9);_stack.translatesAutoresizingMaskIntoConstraints=NO;
    [_card.contentView addSubview:_stack];
    [NSLayoutConstraint activateConstraints:@[
        [_card.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:5],[_card.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-5],
        [_card.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:14],[_card.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-14],
        [_stack.topAnchor constraintEqualToAnchor:_card.contentView.topAnchor constant:14],[_stack.bottomAnchor constraintEqualToAnchor:_card.contentView.bottomAnchor constant:-12],
        [_stack.leadingAnchor constraintEqualToAnchor:_card.contentView.leadingAnchor constant:14],[_stack.trailingAnchor constraintEqualToAnchor:_card.contentView.trailingAnchor constant:-14]]];
    return self;
}
-(void)reset {
    for(UIView* v in _stack.arrangedSubviews){[_stack removeArrangedSubview:v];[v removeFromSuperview];}
}
@end

@interface AniArticleCommentsController : UITableViewController {
    anixart::Article::Ptr _article;
    anixart::Comment::Ptr _parent;
    std::vector<anixart::Comment::Ptr> _comments;
    int32_t _page;
    BOOL _loading,_ended,_sending;
}
-(instancetype)initWithArticle:(anixart::Article::Ptr)a parent:(anixart::Comment::Ptr)p;
@end
@implementation AniArticleCommentsController
-(instancetype)initWithArticle:(anixart::Article::Ptr)a parent:(anixart::Comment::Ptr)p {
    self=[super initWithStyle:UITableViewStylePlain];if(self){_article=a;_parent=p;}return self;
}
-(void)viewDidLoad {
    [super viewDidLoad];self.title=_parent?@"Ответы":@"Комментарии";
    self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=115;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"square.and.pencil"] style:UIBarButtonItemStylePlain target:self action:@selector(compose)];
    self.navigationItem.rightBarButtonItem.accessibilityLabel=@"Написать комментарий";
    if(_article&&_article->channel&&!_article->channel->is_commenting_enabled)self.navigationItem.rightBarButtonItem.enabled=NO;
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];[self refresh];
}
-(void)refresh {if(_loading){[self.refreshControl endRefreshing];return;}_page=0;_ended=NO;[self loadPage];}
-(void)loadPage {
    if(_loading||_ended)return;_loading=YES;int page=_page;
    UIButton* loading=feedButton(@"Загрузка…",nil);loading.enabled=NO;loading.frame=CGRectMake(0,0,320,54);self.tableView.tableFooterView=loading;
    auto article=_article;auto parent=_parent;__block std::vector<anixart::Comment::Ptr> result;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){
        if(parent)result=api->articles().get_article_comment_replies(parent->id,anixart::Comment::Sort::Oldest,page)->get();
        else result=api->articles().get_article_comments(article->id,anixart::Comment::Sort::Newest,page)->get();return NO;
    } completion:^(BOOL failed){
        self->_loading=NO;[self.refreshControl endRefreshing];
        if(!failed){if(page==0)self->_comments.clear();std::set<anixart::CommentID> seen;for(auto& c:self->_comments)seen.insert(c->id);
            for(auto& c:result)if(c&&!c->is_deleted&&seen.insert(c->id).second)self->_comments.push_back(c);
            self->_page=page+1;self->_ended=parent||result.empty();[self.tableView reloadData];}
        UIButton* footer=feedButton(failed?@"Повторить загрузку":(self->_comments.empty()?@"Пока нет комментариев":@"Ещё комментарии"),failed?@"arrow.clockwise":nil);
        footer.frame=CGRectMake(0,0,320,54);footer.enabled=failed||!self->_ended;
        [footer addTarget:self action:@selector(loadPage) forControlEvents:UIControlEventTouchUpInside];
        self.tableView.tableFooterView=(!failed&&self->_ended&&!self->_comments.empty())?[UIView new]:footer;
    }];
}
-(void)compose { [self composeText:@""]; }
-(void)composeText:(NSString*)draft {
    if(_sending||(_article&&_article->channel&&!_article->channel->is_commenting_enabled))return;
    UIAlertController* a=[UIAlertController alertControllerWithTitle:_parent?@"Ответить":@"Комментарий" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField* f){f.placeholder=@"Твой комментарий";f.text=draft;}];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Отправить" style:UIAlertActionStyleDefault handler:^(UIAlertAction* action){
        NSString* message=[a.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(message.length)[weakSelf post:message];
    }]];[self presentViewController:a animated:YES completion:nil];
}
-(void)post:(NSString*)message {
    if(_sending)return;_sending=YES;self.navigationItem.rightBarButtonItem.enabled=NO;
    auto article=_article;auto parent=_parent;anixart::requests::CommentAddRequest req{};req.message=TO_STDSTRING(message);req.is_spoiler=false;
    if(parent){req.parent_comment_id=parent->id;if(parent->author)req.reply_to_profile_id=parent->author->id;}
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){return !api->articles().add_article_comments(article->id,req);} completion:^(BOOL failed){
        self->_sending=NO;self.navigationItem.rightBarButtonItem.enabled=YES;
        if(!failed){[self refresh];return;}
        UIAlertController* error=[UIAlertController alertControllerWithTitle:@"Комментарий не отправлен" message:@"Текст сохранён. Можно повторить." preferredStyle:UIAlertControllerStyleAlert];
        [error addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        [error addAction:[UIAlertAction actionWithTitle:@"Вернуться к тексту" style:UIAlertActionStyleDefault handler:^(UIAlertAction* a){[self composeText:message];}]];
        if(self.view.window)[self presentViewController:error animated:YES completion:nil];
    }];
}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)section{return _comments.size();}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p {
    AniFeedCardCell* c=[t dequeueReusableCellWithIdentifier:@"comment"];if(!c)c=[[AniFeedCardCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"comment"];[c reset];
    auto item=_comments[p.row];UILabel* name=feedLabel(UIFontTextStyleHeadline,[AppColorProvider textColor],0);name.text=item->author?TO_NSSTRING(item->author->username):@"Комментарий";
    UILabel* date=feedLabel(UIFontTextStyleCaption1,[AppColorProvider textSecondaryColor],0);date.text=feedDate(item->date);
    UILabel* body=feedLabel(UIFontTextStyleBody,[AppColorProvider textColor],0);body.text=item->is_spoiler?@"Спойлер — нажми, чтобы показать":TO_NSSTRING(item->message);
    for(UIView* v in @[name,date,body])[c.stack addArrangedSubview:v];
    if(item->is_spoiler){UIButton* reveal=feedButton(@"Показать спойлер",@"eye");__weak UIButton* weakReveal=reveal;__weak UITableView* weakTable=t;[reveal addAction:[UIAction actionWithHandler:^(__kindof UIAction* a){body.text=TO_NSSTRING(item->message);weakReveal.hidden=YES;[weakTable beginUpdates];[weakTable endUpdates];}] forControlEvents:UIControlEventTouchUpInside];[c.stack addArrangedSubview:reveal];}
    __weak typeof(self) weakSelf=self;
    if(!_parent){UIButton* reply=feedButton(item->reply_count?[NSString stringWithFormat:@"Ответы · %lld",(long long)item->reply_count]:@"Ответить",@"arrowshape.turn.up.left");[reply addAction:[UIAction actionWithHandler:^(__kindof UIAction* a){AniArticleCommentsController* owner=weakSelf;if(owner)[owner.navigationController pushViewController:[[AniArticleCommentsController alloc] initWithArticle:owner->_article parent:item] animated:YES];}] forControlEvents:UIControlEventTouchUpInside];[c.stack addArrangedSubview:reply];}
    return c;
}
@end

@interface AniArticleViewController : UIViewController {
    anixart::Article::Ptr _article;
}
@property(nonatomic,strong) UITextView* content;
@property(nonatomic,copy) void(^updated)(anixart::Article::Ptr);
-(instancetype)initWithArticle:(anixart::Article::Ptr)a;
@end
@implementation AniArticleViewController
-(instancetype)initWithArticle:(anixart::Article::Ptr)a{self=[super init];if(self)_article=a;return self;}
-(void)viewDidLoad {
    [super viewDidLoad];self.title=channelTitle(_article);self.view.backgroundColor=[AppColorProvider backgroundColor];
    _content=[UITextView new];_content.translatesAutoresizingMaskIntoConstraints=NO;_content.editable=NO;_content.selectable=YES;_content.dataDetectorTypes=UIDataDetectorTypeLink;_content.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];_content.adjustsFontForContentSizeCategory=YES;_content.backgroundColor=[AppColorProvider backgroundColor];_content.textColor=[AppColorProvider textColor];_content.textContainerInset=UIEdgeInsetsMake(20,16,24,16);
    UIButton* comments=feedButton(@"Обсуждение",@"bubble.left.and.bubble.right");[comments addTarget:self action:@selector(openComments) forControlEvents:UIControlEventTouchUpInside];comments.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:comments];[self.view addSubview:_content];
    [NSLayoutConstraint activateConstraints:@[[_content.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],[_content.bottomAnchor constraintEqualToAnchor:comments.topAnchor],[_content.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_content.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[comments.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],[comments.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],[comments.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],[comments.heightAnchor constraintGreaterThanOrEqualToConstant:48]]];
    [self renderArticle];[self reloadArticle];
}
-(void)openComments {[self.navigationController pushViewController:[[AniArticleCommentsController alloc] initWithArticle:_article parent:nullptr] animated:YES];}
-(void)renderArticle {
    NSString* body=articleBody(_article);
    if(_article->repost_article)body=[NSString stringWithFormat:@"%@\n\nРепост · %@\n%@",body,channelTitle(_article->repost_article),articleBody(_article->repost_article)];
    _content.text=[NSString stringWithFormat:@"%@\n%@\n\n%@",channelTitle(_article),feedAuthor(_article),body];[self updateSubscription];
}
-(void)reloadArticle {
    auto idValue=_article->id;__block anixart::Article::Ptr result;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){result=api->articles().get_article(idValue);return !result;} completion:^(BOOL failed){
        if(!failed){self->_article=result;self.title=channelTitle(result);[self renderArticle];if(self.updated)self.updated(result);}
    }];
}
-(void)updateSubscription {
    if(!_article||!_article->channel)return;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:_article->channel->is_subscribed?@"Отписаться":@"Подписаться" style:UIBarButtonItemStylePlain target:self action:@selector(toggleSubscription)];
}
-(void)toggleSubscription {
    if(!_article||!_article->channel)return;
    auto channel=_article->channel->id;BOOL wasSubscribed=_article->channel->is_subscribed;self.navigationItem.rightBarButtonItem.enabled=NO;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){if(wasSubscribed)api->articles().unsubscribe_to_channel(channel);else api->articles().subscribe_to_channel(channel);return NO;} completion:^(BOOL failed){
        self.navigationItem.rightBarButtonItem.enabled=YES;
        if(!failed){self->_article->channel->is_subscribed=!wasSubscribed;[self updateSubscription];if(self.updated)self.updated(self->_article);}
        else feedError(self,@"Не удалось изменить подписку");
    }];
}
@end
@interface AniFeedViewController () {
    std::vector<anixart::Article::Ptr> _articles,_filtered;
    NSString* _filterQuery;
    int32_t _page;
    BOOL _loading,_ended,_failed,_subscribedOnly;
    UISegmentedControl* _scope;
    UILabel* _summary;
    UIStackView* _headerStack;
}
@end
@implementation AniFeedViewController
-(instancetype)init{return [super initWithStyle:UITableViewStylePlain];}
-(void)viewDidLoad {
    [super viewDidLoad];self.title=@"Лента";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=220;
    if(@available(iOS 15.0,*))self.tableView.sectionHeaderTopPadding=0;
    UIView* header=[[UIView alloc] initWithFrame:CGRectMake(0,0,self.tableView.bounds.size.width,140)];
    UIButton* telegram=AniTelegramChannelButton();
    _scope=[[UISegmentedControl alloc] initWithItems:@[@"Все записи",@"Подписки"]];_scope.selectedSegmentIndex=0;
    _scope.selectedSegmentTintColor=AniGlassSelectionColor();[_scope addTarget:self action:@selector(scopeChanged) forControlEvents:UIControlEventValueChanged];
    _scope.accessibilityHint=@"Фильтр загруженных публикаций";
    _summary=feedLabel(UIFontTextStyleCaption1,[AppColorProvider textSecondaryColor],0);
    _headerStack=feedStack(@[telegram,_scope,_summary],UILayoutConstraintAxisVertical,9);_headerStack.translatesAutoresizingMaskIntoConstraints=NO;[header addSubview:_headerStack];
    [NSLayoutConstraint activateConstraints:@[[_headerStack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:14],[_headerStack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-14],[_headerStack.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],[_headerStack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8],[_scope.heightAnchor constraintGreaterThanOrEqualToConstant:34]]];
    self.tableView.tableHeaderView=header;
    self.refreshControl=[UIRefreshControl new];[self.refreshControl addTarget:self action:@selector(refreshFeed) forControlEvents:UIControlEventValueChanged];[self refreshFeed];
}
-(void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];[self fitHeader];
}
-(void)fitHeader {
    UIView* header=self.tableView.tableHeaderView;
    if(!header||self.tableView.bounds.size.width<=0)return;
    CGFloat width=self.tableView.bounds.size.width;
    CGFloat height=ceil([_headerStack systemLayoutSizeFittingSize:CGSizeMake(width-28,UILayoutFittingCompressedSize.height) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel].height)+18;
    if(fabs(header.frame.size.height-height)>1||fabs(header.frame.size.width-width)>1){header.frame=CGRectMake(0,0,width,height);self.tableView.tableHeaderView=header;}
}
-(void)scopeChanged {_subscribedOnly=_scope.selectedSegmentIndex==1;[self applyFilter];}
-(void)setFilterQuery:(NSString*)query {_filterQuery=[[query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] copy];if(self.isViewLoaded)[self applyFilter];}
-(void)applyFilter {
    _filtered.clear();
    for(auto& a:_articles){
        if(_subscribedOnly&&(!a->channel||!a->channel->is_subscribed))continue;
        NSString* haystack=[NSString stringWithFormat:@"%@ %@ %@",channelTitle(a),feedAuthor(a),articleBody(a)];
        if(!_filterQuery.length||[haystack localizedCaseInsensitiveContainsString:_filterQuery])_filtered.push_back(a);
    }
    _summary.text=(_subscribedOnly||_filterQuery.length)?[NSString stringWithFormat:@"Среди загруженных · %lu",(unsigned long)_filtered.size()]:@"Свежие публикации";
    [self.tableView reloadData];[self updateFooter];[self fitHeader];
}
-(void)updateFooter {
    NSString* state=nil;
    if(_loading)state=@"Загрузка публикаций…";
    else if(_failed)state=@"Не удалось загрузить. Повторить";
    else if(!_ended)state=_filtered.empty()?@"Поискать в следующих записях":@"Загрузить ещё";
    else if(_filtered.empty())state=_filterQuery.length?@"Совпадений нет":(_subscribedOnly?@"Нет публикаций из подписок":@"Пока нет записей");
    if(!state.length){self.tableView.tableFooterView=[UIView new];return;}
    UIButton* b=feedButton(state,_failed?@"arrow.clockwise":nil);
    b.titleLabel.numberOfLines=0;b.titleLabel.textAlignment=NSTextAlignmentCenter;b.frame=CGRectMake(0,0,self.tableView.bounds.size.width,60);
    b.enabled=!_loading&&(_failed||!_ended);[b addTarget:self action:@selector(loadPage) forControlEvents:UIControlEventTouchUpInside];self.tableView.tableFooterView=b;
}
-(void)refreshFeed {if(_loading){[self.refreshControl endRefreshing];return;}_page=0;_ended=NO;_failed=NO;[self loadPage];}
-(void)loadPage {
    if(_loading||_ended)return;_loading=YES;_failed=NO;int page=_page;[self updateFooter];
    __block std::vector<anixart::Article::Ptr> results;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){results=api->articles().get_latest_articles(page)->get();return NO;} completion:^(BOOL failed){
        self->_loading=NO;[self.refreshControl endRefreshing];self->_failed=failed;
        if(failed){[self updateFooter];return;}
        if(page==0)self->_articles.clear();
        std::set<anixart::ArticleID> seen;for(auto& a:self->_articles)seen.insert(a->id);
        size_t distinct=0;for(auto& a:results)if(a&&seen.insert(a->id).second){distinct++;if(!a->is_deleted)self->_articles.push_back(a);}
        self->_ended=results.empty()||distinct==0;self->_page=page+1;[self applyFilter];
    }];
}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return _filtered.size();}
-(void)openArticle:(anixart::Article::Ptr)a {
    AniArticleViewController* screen=[[AniArticleViewController alloc] initWithArticle:a];
    __weak typeof(self) weakSelf=self;
    screen.updated=^(anixart::Article::Ptr updated){
        AniFeedViewController* owner=weakSelf;if(!owner||!updated)return;
        for(auto& entry:owner->_articles){
            if(entry->id==updated->id)entry=updated;
            else if(entry->channel&&updated->channel&&entry->channel->id==updated->channel->id)entry->channel->is_subscribed=updated->channel->is_subscribed;
        }[owner applyFilter];
    };
    [self.navigationController pushViewController:screen animated:YES];
}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p {
    AniFeedCardCell* c=[t dequeueReusableCellWithIdentifier:@"article"];if(!c)c=[[AniFeedCardCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"article"];[c reset];
    auto a=_filtered[p.row];NSArray<NSString*>* preview=feedPreview(a);
    UILabel* name=feedLabel(UIFontTextStyleHeadline,[AppColorProvider textColor],2);name.text=channelTitle(a);
    UILabel* meta=feedLabel(UIFontTextStyleCaption1,[AppColorProvider textSecondaryColor],2);meta.text=feedAuthor(a);
    LoadableImageView* avatar=[LoadableImageView new];avatar.contentMode=UIViewContentModeScaleAspectFill;avatar.layer.cornerRadius=20;avatar.clipsToBounds=YES;avatar.tintColor=[AppColorProvider primaryColor];avatar.image=[UIImage systemImageNamed:@"person.crop.circle.fill"];avatar.backgroundColor=[AppColorProvider foregroundColor2];
    [NSLayoutConstraint activateConstraints:@[[avatar.heightAnchor constraintEqualToConstant:40],[avatar.widthAnchor constraintEqualToConstant:40]]];
    NSString* avatarURL=a->channel?TO_NSSTRING(a->channel->avatar_url):(a->author?TO_NSSTRING(a->author->avatar_url):@"");
    if(avatarURL.length){NSURL* u=[NSURL URLWithString:avatarURL];if([u.scheme.lowercaseString isEqualToString:@"https"])[avatar tryLoadImageWithURL:u];}
    UIStackView* labels=feedStack(@[name,meta],UILayoutConstraintAxisVertical,3);
    UIStackView* head=feedStack(@[avatar,labels],UILayoutConstraintAxisHorizontal,10);head.alignment=UIStackViewAlignmentCenter;[c.stack addArrangedSubview:head];
    if(preview[0].length){UILabel* title=feedLabel(UIFontTextStyleTitle3,[AppColorProvider textColor],3);title.font=[UIFont preferredFontForTextStyle:UIFontTextStyleTitle3];title.text=preview[0];[c.stack addArrangedSubview:title];}
    if(preview[1].length){UILabel* body=feedLabel(UIFontTextStyleBody,[AppColorProvider textColor],6);body.text=preview[1];[c.stack addArrangedSubview:body];}
    if(a->payload) {
        NSURL* mediaURL=nil;CGFloat ratio=0;
        for(const auto& block:a->payload->blocks) {
            if(auto p=boost::get<anixart::ArticleMediaBlock::Ptr>(&block))if(*p)for(auto& media:(*p)->items)if(media&&media->width>0&&media->height>0) {
                NSURL* candidate=[NSURL URLWithString:TO_NSSTRING(media->url)];
                if([candidate.scheme.lowercaseString isEqualToString:@"https"]){mediaURL=candidate;ratio=(CGFloat)media->height/media->width;break;}
            }
            if(mediaURL)break;
        }
        if(mediaURL) {
            LoadableImageView* cover=[LoadableImageView new];cover.contentMode=UIViewContentModeScaleAspectFill;cover.clipsToBounds=YES;cover.layer.cornerRadius=16;cover.backgroundColor=[AppColorProvider foregroundColor2];
            [cover.heightAnchor constraintEqualToConstant:MIN(210,MAX(100,ratio*290))].active=YES;[c.stack addArrangedSubview:cover];[cover tryLoadImageWithURL:mediaURL];
        }
    }
    if(preview[2].length){UILabel* attachment=feedLabel(UIFontTextStyleCaption1,[AppColorProvider primaryColor],0);attachment.text=preview[2];[c.stack addArrangedSubview:attachment];}
    UILabel* votes=feedLabel(UIFontTextStyleCaption1,[AppColorProvider textSecondaryColor],1);votes.text=[NSString stringWithFormat:@"♡ %d · репостов %lld",a->vote_count,(long long)a->repost_count];[c.stack addArrangedSubview:votes];
    UIButton* read=feedButton(@"Читать",@"arrow.right");UIButton* comments=feedButton(@"Обсудить",@"bubble.left");
    UIStackView* actions=feedStack(@[read,comments],UILayoutConstraintAxisHorizontal,9);actions.distribution=UIStackViewDistributionFillEqually;
    AniStyleCard(read,16);AniStyleCard(comments,16);[c.stack addArrangedSubview:actions];
    __weak typeof(self) weakSelf=self;
    [read addAction:[UIAction actionWithHandler:^(__kindof UIAction* ac){[weakSelf openArticle:a];}] forControlEvents:UIControlEventTouchUpInside];
    [comments addAction:[UIAction actionWithHandler:^(__kindof UIAction* ac){[weakSelf.navigationController pushViewController:[[AniArticleCommentsController alloc] initWithArticle:a parent:nullptr] animated:YES];}] forControlEvents:UIControlEventTouchUpInside];
    return c;
}
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p {if(p.row>=0&&(size_t)p.row<_filtered.size())[self openArticle:_filtered[p.row]];}
-(void)tableView:(UITableView*)t willDisplayCell:(UITableViewCell*)c forRowAtIndexPath:(NSIndexPath*)p {
    if(!_filterQuery.length&&!_subscribedOnly&&!_loading&&!_failed&&!_ended&&(size_t)(p.row+2)>=_filtered.size())[self loadPage];
}
@end
