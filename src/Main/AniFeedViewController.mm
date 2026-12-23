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
#include <exception>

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

@interface AniArticleCommentsController : UITableViewController <UISearchBarDelegate> {
    anixart::Article::Ptr _article;
    anixart::Comment::Ptr _parent;
    std::vector<anixart::Comment::Ptr> _comments,_shownComments;
    NSString* _commentQuery;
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
    UISearchBar* search=[UISearchBar new];search.placeholder=@"Поиск в обсуждении";search.searchBarStyle=UISearchBarStyleMinimal;search.delegate=self;search.frame=CGRectMake(0,0,self.tableView.bounds.size.width,52);self.tableView.tableHeaderView=search;self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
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
            self->_page=page+1;self->_ended=parent||result.empty();[self applyCommentSearch];}
        UIButton* footer=feedButton(failed?@"Повторить загрузку":(self->_shownComments.empty()?(self->_commentQuery.length?@"Искать дальше":@"Пока нет комментариев"):@"Ещё комментарии"),failed?@"arrow.clockwise":nil);
        footer.frame=CGRectMake(0,0,320,54);footer.enabled=failed||!self->_ended;
        [footer addTarget:self action:@selector(loadPage) forControlEvents:UIControlEventTouchUpInside];
        self.tableView.tableFooterView=(!failed&&self->_ended&&!self->_shownComments.empty())?[UIView new]:footer;
        if(!failed&&self->_ended&&self->_shownComments.empty()&&self->_commentQuery.length)[footer setTitle:@"Совпадений нет" forState:UIControlStateNormal];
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
-(void)applyCommentSearch {
    _shownComments.clear();
    for(auto& comment:_comments) {
        NSString* author=comment->author?TO_NSSTRING(comment->author->username):@"";
        NSString* message=comment->is_spoiler?@"":TO_NSSTRING(comment->message);
        NSString* haystack=[NSString stringWithFormat:@"%@ %@",author,message];
        if(!_commentQuery.length||[haystack localizedCaseInsensitiveContainsString:_commentQuery])_shownComments.push_back(comment);
    }
    [self.tableView reloadData];
}
-(void)searchBar:(UISearchBar*)bar textDidChange:(NSString*)text {
    _commentQuery=[[text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] copy];
    [self applyCommentSearch];
    if(_ended&&!_shownComments.empty()){self.tableView.tableFooterView=[UIView new];return;}
    if(_loading)return;
    UIButton* b=feedButton(_ended?(_commentQuery.length?@"Совпадений нет":@"Пока нет комментариев"):(_commentQuery.length?@"Искать дальше":@"Ещё комментарии"),nil);
    b.enabled=!_ended;b.frame=CGRectMake(0,0,self.tableView.bounds.size.width,54);[b addTarget:self action:@selector(loadPage) forControlEvents:UIControlEventTouchUpInside];self.tableView.tableFooterView=b;
}
-(void)searchBarSearchButtonClicked:(UISearchBar*)bar {[bar resignFirstResponder];}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)section{return _shownComments.size();}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p {
    AniFeedCardCell* c=[t dequeueReusableCellWithIdentifier:@"comment"];if(!c)c=[[AniFeedCardCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"comment"];[c reset];
    auto item=_shownComments[p.row];UILabel* name=feedLabel(UIFontTextStyleHeadline,[AppColorProvider textColor],0);name.text=item->author?TO_NSSTRING(item->author->username):@"Комментарий";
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
@property(nonatomic) BOOL subscriptionBusy;
@property(nonatomic,strong) UIButton* subscriptionButton;
@property(nonatomic,copy) void(^updated)(anixart::Article::Ptr);
-(instancetype)initWithArticle:(anixart::Article::Ptr)a;
@end
@implementation AniArticleViewController
-(instancetype)initWithArticle:(anixart::Article::Ptr)a{self=[super init];if(self)_article=a;return self;}
-(void)viewDidLoad {
    [super viewDidLoad];self.title=channelTitle(_article);self.view.backgroundColor=[AppColorProvider backgroundColor];
    _content=[UITextView new];_content.translatesAutoresizingMaskIntoConstraints=NO;_content.editable=NO;_content.selectable=YES;_content.dataDetectorTypes=UIDataDetectorTypeLink;_content.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];_content.adjustsFontForContentSizeCategory=YES;_content.backgroundColor=[AppColorProvider backgroundColor];_content.textColor=[AppColorProvider textColor];_content.textContainerInset=UIEdgeInsetsMake(20,16,24,16);
    UIButton* comments=feedButton(@"Обсуждение",@"bubble.left.and.bubble.right");[comments addTarget:self action:@selector(openComments) forControlEvents:UIControlEventTouchUpInside];comments.translatesAutoresizingMaskIntoConstraints=NO;
    _subscriptionButton=feedButton(@"Проверка подписки…",@"bell");_subscriptionButton.enabled=NO;[_subscriptionButton addTarget:self action:@selector(toggleSubscription) forControlEvents:UIControlEventTouchUpInside];
    UIStackView* toolbar=feedStack(@[_subscriptionButton,comments],UILayoutConstraintAxisHorizontal,8);toolbar.distribution=UIStackViewDistributionFillEqually;toolbar.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:toolbar];[self.view addSubview:_content];
    [NSLayoutConstraint activateConstraints:@[[_content.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],[_content.bottomAnchor constraintEqualToAnchor:toolbar.topAnchor],[_content.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[_content.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[toolbar.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],[toolbar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],[toolbar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],[toolbar.heightAnchor constraintGreaterThanOrEqualToConstant:48]]];
    _subscriptionBusy=YES;[self renderArticle];[self reloadArticle];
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
        self.subscriptionBusy=NO;
        if(!failed){self->_article=result;self.title=channelTitle(result);if(self.updated)self.updated(result);}
        [self renderArticle];[self verifySubscription];
    }];
}
-(void)updateSubscription {
    BOOL available=_article&&_article->channel&&!_article->channel->is_deleted&&!_article->channel->is_blocked;
    _subscriptionButton.hidden=!available;_subscriptionButton.enabled=available&&!_subscriptionBusy;
    [_subscriptionButton setTitle:_subscriptionBusy?@"Проверка…":(available&&_article->channel->is_subscribed?@"Отписаться":@"Подписаться") forState:UIControlStateNormal];
    _subscriptionButton.accessibilityHint=@"Подписка на канал публикаций";
}
-(void)verifySubscription {
    if(_subscriptionBusy||!_article||!_article->channel)return;
    const auto channelID=_article->channel->id;_subscriptionBusy=YES;[self updateSubscription];
    __block anixart::Channel::Ptr actual;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){actual=api->articles().get_channel(channelID);return !actual;} completion:^(BOOL failed){
        self.subscriptionBusy=NO;
        if(!failed&&self->_article&&self->_article->channel&&self->_article->channel->id==channelID){self->_article->channel=actual;if(self.updated)self.updated(self->_article);}
        [self updateSubscription];
    }];
}
-(void)toggleSubscription {
    if(_subscriptionBusy||!_article||!_article->channel)return;
    const auto channelID=_article->channel->id;const BOOL desired=!_article->channel->is_subscribed;
    _subscriptionBusy=YES;[self updateSubscription];
    __block BOOL accepted=NO;__block anixart::Channel::Ptr confirmed;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){
        // Read actual state before mutation: feed article may contain stale metadata.
        auto current=api->articles().get_channel(channelID);
        if(!current)return YES;
        if(current->is_subscribed!=desired){
            try {if(desired)api->articles().subscribe_to_channel(channelID);else api->articles().unsubscribe_to_channel(channelID);}
            catch(const std::exception&) {
                // Already subscribed/unsubscribed can be a stale race; confirm below.
            }
        }
        confirmed=api->articles().get_channel(channelID);
        accepted=confirmed&&confirmed->is_subscribed==desired;
        return !accepted;
    } completion:^(BOOL failed){
        self.subscriptionBusy=NO;
        if(confirmed&&self->_article&&self->_article->channel&&self->_article->channel->id==channelID){self->_article->channel=confirmed;if(self.updated)self.updated(self->_article);}
        [self updateSubscription];
        if(failed||!accepted)feedError(self,@"Сервер не подтвердил подписку");
    }];
}
@end
@interface AniFeedViewController () <UISearchBarDelegate> {
    std::vector<anixart::Article::Ptr> _articles,_filtered;
    std::vector<anixart::Channel::Ptr> _channels,_filteredChannels;
    anixart::Channel::Ptr _channel;
    int32_t _subPage;
    BOOL _subLoading,_subEnded,_subFailed;
    NSInteger _searchBudget;
    UISearchBar* _feedQuery;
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
-(instancetype)initWithChannel:(anixart::Channel::Ptr)channel {self=[self init];if(self)_channel=channel;return self;}
-(void)viewDidLoad {
    [super viewDidLoad];self.title=_channel?TO_NSSTRING(_channel->title):@"Лента";self.tableView.backgroundColor=[AppColorProvider backgroundColor];self.tableView.separatorStyle=UITableViewCellSeparatorStyleNone;self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=220;
    if(@available(iOS 15.0,*))self.tableView.sectionHeaderTopPadding=0;
    UIView* header=[[UIView alloc] initWithFrame:CGRectMake(0,0,self.tableView.bounds.size.width,140)];
    UIButton* telegram=AniTelegramChannelButton();
    _scope=[[UISegmentedControl alloc] initWithItems:@[@"Все записи",@"Подписки"]];_scope.selectedSegmentIndex=0;
    _scope.selectedSegmentTintColor=AniGlassSelectionColor();[_scope addTarget:self action:@selector(scopeChanged) forControlEvents:UIControlEventValueChanged];
    _scope.accessibilityHint=@"Все публикации или список каналов, на которые ты подписан";
    _summary=feedLabel(UIFontTextStyleCaption1,[AppColorProvider textSecondaryColor],0);
    _feedQuery=[UISearchBar new];_feedQuery.delegate=self;_feedQuery.placeholder=@"Поиск публикаций";_feedQuery.searchBarStyle=UISearchBarStyleMinimal;_feedQuery.autocapitalizationType=UITextAutocapitalizationTypeNone;_feedQuery.text=_filterQuery;
    _headerStack=feedStack(@[telegram,_scope,_feedQuery,_summary],UILayoutConstraintAxisVertical,9);if(_channel){telegram.hidden=YES;_scope.hidden=YES;}
    self.tableView.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;_headerStack.translatesAutoresizingMaskIntoConstraints=NO;[header addSubview:_headerStack];
    [NSLayoutConstraint activateConstraints:@[[_headerStack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:14],[_headerStack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-14],[_headerStack.topAnchor constraintEqualToAnchor:header.topAnchor constant:10],[_headerStack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8]]];if(!_channel)[_scope.heightAnchor constraintGreaterThanOrEqualToConstant:34].active=YES;[_feedQuery.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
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
-(void)scopeChanged {
    _subscribedOnly=_scope.selectedSegmentIndex==1;_feedQuery.placeholder=_subscribedOnly?@"Поиск в подписках":@"Поиск публикаций";
    [self setFilterQuery:@""];
    if(_subscribedOnly&&!_subLoading){_subPage=0;_subEnded=NO;_subFailed=NO;[self loadSubscriptions];}
}
-(void)searchBar:(UISearchBar*)searchBar textDidChange:(NSString*)text {[self setFilterQuery:text];}
-(void)searchBarSearchButtonClicked:(UISearchBar*)searchBar {[searchBar resignFirstResponder];}
-(void)setFilterQuery:(NSString*)query {
    NSString* normalized=[[query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] copy];
    if(![_filterQuery isEqualToString:normalized?:@""])_searchBudget=6;
    _filterQuery=normalized;
    if(self.isViewLoaded){
        if(![_feedQuery.text isEqualToString:query?:@""])_feedQuery.text=query;
        [self applyFilter];[self continueSearchIfNeeded];
    }
}
-(void)continueSearchIfNeeded {
    if(!_filterQuery.length||_searchBudget<=0)return;
    if(_subscribedOnly){
        if(_subLoading||_subFailed||_subEnded||!_filteredChannels.empty())return;
        --_searchBudget;[self loadSubscriptions];
    }else{
        if(_loading||_failed||_ended||!_filtered.empty())return;
        --_searchBudget;[self loadPage];
    }
}
-(void)loadSubscriptions {
    if(_subLoading||_subEnded)return;_subLoading=YES;_subFailed=NO;int page=_subPage;[self updateFooter];
    __block std::vector<anixart::Channel::Ptr> results;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){results=api->articles().get_my_subscriptions(page)->get();return NO;} completion:^(BOOL failed){
        self->_subLoading=NO;self->_subFailed=failed;[self.refreshControl endRefreshing];
        if(!failed){
            if(page==0)self->_channels.clear();
            std::set<anixart::ChannelID> seen;for(auto& channel:self->_channels)seen.insert(channel->id);
            size_t distinct=0;for(auto& channel:results)if(channel&&seen.insert(channel->id).second){++distinct;if(!channel->is_deleted)self->_channels.push_back(channel);}
            self->_subEnded=results.empty()||distinct==0;self->_subPage=page+1;
        }
        [self applyFilter];[self continueSearchIfNeeded];
    }];
}
-(void)loadCurrentPage {if(_subscribedOnly)[self loadSubscriptions];else [self loadPage];}
-(void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if(_subscribedOnly&&!_subLoading){_subPage=0;_subEnded=NO;_subFailed=NO;[self loadSubscriptions];}
}
-(void)applyFilter {
    _filtered.clear();_filteredChannels.clear();
    if(_subscribedOnly){
        for(auto& channel:_channels){
            NSString* haystack=[NSString stringWithFormat:@"%@ %@",TO_NSSTRING(channel->title),TO_NSSTRING(channel->description)];
            if(!_filterQuery.length||[haystack localizedCaseInsensitiveContainsString:_filterQuery])_filteredChannels.push_back(channel);
        }
        _summary.text=[NSString stringWithFormat:@"Каналы · %lu",(unsigned long)_filteredChannels.size()];
        [self.tableView reloadData];[self updateFooter];[self fitHeader];return;
    }
    for(auto& a:_articles){
        NSString* haystack=[NSString stringWithFormat:@"%@ %@ %@",channelTitle(a),feedAuthor(a),articleBody(a)];
        if(!_filterQuery.length||[haystack localizedCaseInsensitiveContainsString:_filterQuery])_filtered.push_back(a);
    }
    _summary.text=_filterQuery.length?[NSString stringWithFormat:@"«%@» · Найдено: %lu%@",_filterQuery,(unsigned long)_filtered.size(),_ended?@"":@" · По загруженным записям"]:@"Свежие публикации";
    [self.tableView reloadData];[self updateFooter];[self fitHeader];
}
-(void)updateFooter {
    BOOL loading=_subscribedOnly?_subLoading:_loading,failed=_subscribedOnly?_subFailed:_failed,ended=_subscribedOnly?_subEnded:_ended;
    BOOL empty=_subscribedOnly?_filteredChannels.empty():_filtered.empty();
    NSString* state=nil;
    if(loading)state=_filterQuery.length?@"Ищем дальше…":@"Загрузка…";
    else if(failed)state=@"Не удалось загрузить. Повторить";
    else if(!ended)state=_filterQuery.length?@"Искать дальше":@"Загрузить ещё";
    else if(empty)state=_filterQuery.length?@"Совпадений нет":(_subscribedOnly?@"У тебя пока нет подписок":@"Пока нет записей");
    if(!state.length){self.tableView.tableFooterView=[UIView new];return;}
    UIButton* b=feedButton(state,failed?@"arrow.clockwise":nil);
    b.titleLabel.numberOfLines=0;b.titleLabel.textAlignment=NSTextAlignmentCenter;b.frame=CGRectMake(0,0,self.tableView.bounds.size.width,60);
    b.enabled=!loading&&(failed||!ended);[b addTarget:self action:@selector(loadCurrentPage) forControlEvents:UIControlEventTouchUpInside];self.tableView.tableFooterView=b;
}
-(void)refreshFeed {
    if(_subscribedOnly){if(_subLoading){[self.refreshControl endRefreshing];return;}_subPage=0;_subEnded=NO;_subFailed=NO;[self loadSubscriptions];return;}
    if(_loading){[self.refreshControl endRefreshing];return;}_page=0;_ended=NO;_failed=NO;[self loadPage];
}
-(void)loadPage {
    if(_loading||_ended)return;_loading=YES;_failed=NO;int page=_page;[self updateFooter];
    __block std::vector<anixart::Article::Ptr> results;
    const auto channel=_channel;
    [[LibanixartApi sharedInstance] asyncCall:^BOOL(anixart::Api* api){if(channel){anixart::requests::ArticlesFilterRequest request{};request.channel_id=channel->id;request.date_filter=anixart::requests::ArticlesFilterRequest::DateFilter::AllTime;results=api->articles().get_articles(request,page)->get();}else results=api->articles().get_latest_articles(page)->get();return NO;} completion:^(BOOL failed){
        self->_loading=NO;[self.refreshControl endRefreshing];self->_failed=failed;
        if(failed){[self updateFooter];return;}
        if(page==0)self->_articles.clear();
        std::set<anixart::ArticleID> seen;for(auto& a:self->_articles)seen.insert(a->id);
        size_t distinct=0;for(auto& a:results)if(a&&seen.insert(a->id).second){distinct++;if(!a->is_deleted)self->_articles.push_back(a);}
        self->_ended=results.empty()||distinct==0;self->_page=page+1;[self applyFilter];[self continueSearchIfNeeded];
    }];
}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return _subscribedOnly?_filteredChannels.size():_filtered.size();}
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
    if(_subscribedOnly){
        auto channel=_filteredChannels[p.row];
        UILabel* title=feedLabel(UIFontTextStyleTitle3,[AppColorProvider textColor],0);title.text=TO_NSSTRING(channel->title);
        UILabel* detail=feedLabel(UIFontTextStyleCaption1,[AppColorProvider textSecondaryColor],0);detail.text=[NSString stringWithFormat:@"%d подписчиков",channel->subscriber_count];
        UILabel* body=feedLabel(UIFontTextStyleBody,[AppColorProvider textSecondaryColor],3);body.text=plain(TO_NSSTRING(channel->description));
        [c.stack addArrangedSubview:title];[c.stack addArrangedSubview:detail];if(body.text.length)[c.stack addArrangedSubview:body];
        UIButton* open=feedButton(@"Открыть канал",@"arrow.right");
        __weak typeof(self) weakSelf=self;[open addAction:[UIAction actionWithHandler:^(__kindof UIAction* ac){[weakSelf.navigationController pushViewController:[[AniFeedViewController alloc] initWithChannel:channel] animated:YES];}] forControlEvents:UIControlEventTouchUpInside];[c.stack addArrangedSubview:open];return c;
    }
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
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p {if(_subscribedOnly){if(p.row>=0&&(size_t)p.row<_filteredChannels.size())[self.navigationController pushViewController:[[AniFeedViewController alloc] initWithChannel:_filteredChannels[p.row]] animated:YES];}else if(p.row>=0&&(size_t)p.row<_filtered.size())[self openArticle:_filtered[p.row]];}
-(void)tableView:(UITableView*)t willDisplayCell:(UITableViewCell*)c forRowAtIndexPath:(NSIndexPath*)p {
    if(_filterQuery.length)return;
    if(_subscribedOnly){if(!_subLoading&&!_subFailed&&!_subEnded&&(size_t)(p.row+2)>=_filteredChannels.size())[self loadSubscriptions];}
    else if(!_loading&&!_failed&&!_ended&&(size_t)(p.row+2)>=_filtered.size())[self loadPage];
}
@end
