#import "AniShowcaseView.h"
#import "AniAccountRequests.h"
#import "AniDesign.h"
#import "AppColor.h"
#import "TimeCvt.h"
#import "StringCvt.h"
#import "LoadableView.h"
#include <cmath>
static UILabel* SVLabel(NSString* text,CGFloat size,UIFontWeight weight,UIColor* tint,NSInteger lines){
    UILabel* l=[UILabel new];l.text=text;l.font=[[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody] scaledFontForFont:[UIFont systemFontOfSize:size weight:weight]];l.adjustsFontForContentSizeCategory=YES;l.textColor=tint;l.numberOfLines=lines;return l;
}
static UIStackView* SVStack(NSArray<UIView*>* children,UILayoutConstraintAxis axis,CGFloat spacing){
    UIStackView* s=[[UIStackView alloc] initWithArrangedSubviews:children];s.axis=axis;s.spacing=spacing;return s;
}
static UIStackView* SVCard(NSArray<UIView*>* children){UIStackView* s=SVStack(children,UILayoutConstraintAxisVertical,9);s.layoutMarginsRelativeArrangement=YES;s.layoutMargins=UIEdgeInsetsMake(15,15,15,15);AniStyleCard(s,23);return s;}
static UILabel* SVTitle(NSString* t){return SVLabel(t,17,UIFontWeightSemibold,[AppColorProvider textColor],0);}
static UILabel* SVMuted(NSString* t){return SVLabel(t,12,UIFontWeightMedium,[AppColorProvider textSecondaryColor],0);}
static UILabel* SVValue(NSString* t){UILabel* l=SVLabel(t,23,UIFontWeightBold,[AppColorProvider textColor],0);l.font=[UIFont monospacedDigitSystemFontOfSize:23 weight:UIFontWeightSemibold];l.adjustsFontSizeToFitWidth=YES;l.minimumScaleFactor=.65;return l;}
static NSString* SVDate(anixart::TimestampPoint when){NSDate* d=anix_time_point_to_nsdate(when);return d.timeIntervalSince1970>0?[NSDateFormatter localizedStringFromDate:d dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterNoStyle]:@"";}
static NSString* SVNumber(id val){if(![val isKindOfClass:NSNumber.class])return @"—";NSNumberFormatter* f=[NSNumberFormatter new];f.numberStyle=NSNumberFormatterDecimalStyle;return [f stringFromNumber:@(MAX(0,[val longLongValue]))]?:@"—";}
static NSArray* SVColors(){return @[[AppColorProvider primaryColor],UIColor.systemBlueColor,UIColor.systemGreenColor,UIColor.systemOrangeColor,UIColor.systemRedColor];}
static NSArray* SVStatusNames(){return @[@"Смотрю",@"В планах",@"Просмотрено",@"Отложено",@"Брошено"];}
static NSString* SVImageURL(NSDictionary* d){for(NSString* key in @[@"image_small_url",@"badge_url",@"image_url",@"image"]){NSString* s=AniText(d[key]);NSURL* u=[NSURL URLWithString:s];if([u.scheme.lowercaseString isEqual:@"https"]&&u.host.length)return s;}return @"";}
static LoadableImageView* SVImage(NSString* url,CGFloat height,CGFloat width,CGFloat radius){
    LoadableImageView* image=[LoadableImageView new];image.clipsToBounds=YES;image.layer.cornerRadius=radius;image.contentMode=UIViewContentModeScaleAspectFill;image.backgroundColor=[AppColorProvider foregroundColor2];image.translatesAutoresizingMaskIntoConstraints=NO;[image.heightAnchor constraintEqualToConstant:height].active=YES;if(width>0)[image.widthAnchor constraintEqualToConstant:width].active=YES;
    NSURL* u=[NSURL URLWithString:url];if([u.scheme.lowercaseString isEqual:@"https"]&&u.host.length)[image tryLoadImageWithURL:u];return image;
}
@interface SVArc : UIView
@property(nonatomic,strong) NSArray* values;
@end
@implementation SVArc
-(void)drawRect:(CGRect)r{
    [super drawRect:r];CGFloat width=self.bounds.size.width,height=self.bounds.size.height;CGFloat thickness=18;CGFloat radius=MIN(width*.5-thickness-10,height-42);if(radius<10)return;
    CGPoint center=CGPointMake(width*.5,radius+thickness*.5+4);
    UIBezierPath* base=[UIBezierPath bezierPathWithArcCenter:center radius:radius startAngle:M_PI endAngle:2*M_PI clockwise:YES];base.lineWidth=thickness;base.lineCapStyle=kCGLineCapRound;[[AppColorProvider foregroundColor2] setStroke];[base stroke];
    double total=0;BOOL known=_values.count==5;for(id n in _values){if(![n isKindOfClass:NSNumber.class])known=NO;else total+=MAX(0,[n doubleValue]);}
    if(known&&total>0){CGFloat start=M_PI;NSArray* colors=SVColors();for(NSUInteger i=0;i<5;i++){double v=MAX(0,[_values[i] doubleValue]);if(v<=0)continue;CGFloat end=start+M_PI*v/total;CGFloat gap=MIN(.025,(end-start)*.20);UIBezierPath* arc=[UIBezierPath bezierPathWithArcCenter:center radius:radius startAngle:start+gap endAngle:end-gap clockwise:YES];arc.lineWidth=thickness;arc.lineCapStyle=kCGLineCapButt;[colors[i] setStroke];[arc stroke];start=end;}}
    NSString* totalText=known?SVNumber(@(total)):@"—";UIFont* font=[UIFont monospacedDigitSystemFontOfSize:32 weight:UIFontWeightBold];NSDictionary* attrs=@{NSFontAttributeName:font,NSForegroundColorAttributeName:[AppColorProvider textColor]};CGSize size=[totalText sizeWithAttributes:attrs];[totalText drawAtPoint:CGPointMake(center.x-size.width/2,center.y-41) withAttributes:attrs];
    NSString* caption=@"В списках";NSDictionary* attr=@{NSFontAttributeName:[UIFont systemFontOfSize:13 weight:UIFontWeightMedium],NSForegroundColorAttributeName:[AppColorProvider textSecondaryColor]};CGSize cap=[caption sizeWithAttributes:attr];[caption drawAtPoint:CGPointMake(center.x-cap.width/2,center.y-1) withAttributes:attr];
    self.isAccessibilityElement=YES;self.accessibilityLabel=@"Всего в списках";self.accessibilityValue=totalText;
}
@end
static UIView* SVLegend(NSArray* values){
    UIStackView* col=SVStack(@[],UILayoutConstraintAxisVertical,8);NSArray* labels=SVStatusNames(),*colors=SVColors();
    for(NSInteger n=0;n<3;n++){UIStackView* row=SVStack(@[],UILayoutConstraintAxisHorizontal,8);row.distribution=UIStackViewDistributionFillEqually;
        for(NSInteger j=0;j<2;j++){NSInteger i=n*2+j;if(i>=5){[row addArrangedSubview:[UIView new]];continue;}UIView* dot=[UIView new];dot.backgroundColor=colors[i];dot.layer.cornerRadius=4;[dot.widthAnchor constraintEqualToConstant:8].active=YES;[dot.heightAnchor constraintEqualToConstant:8].active=YES;
            UILabel* name=SVMuted(labels[i]);UILabel* value=SVLabel(SVNumber(values[i]),14,UIFontWeightSemibold,[AppColorProvider textColor],1);UIStackView* item=SVStack(@[dot,name,value],UILayoutConstraintAxisHorizontal,6);item.alignment=UIStackViewAlignmentCenter;[row addArrangedSubview:item];}
        [col addArrangedSubview:row];}return col;
}
static UIStackView* SVMetric(NSString* symbol,NSString* val,NSString* title){UIImageView* icon=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];icon.tintColor=[AppColorProvider primaryColor];icon.contentMode=UIViewContentModeScaleAspectFit;[icon.widthAnchor constraintEqualToConstant:22].active=YES;[icon.heightAnchor constraintEqualToConstant:22].active=YES;UIStackView* s=SVCard(@[SVStack(@[icon,SVMuted(title)],UILayoutConstraintAxisHorizontal,6),SVValue(val)]);return s;}
@interface AniShowcaseView ()
@property(nonatomic,strong) NSDictionary* dynamicRaw;
@property(nonatomic,strong) UIStackView* dynamicBars;
@property(nonatomic,strong) UISegmentedControl* dynamicPeriod;
@end
@implementation AniShowcaseView
-(instancetype)init{if((self=[super initWithFrame:CGRectZero])){self.axis=UILayoutConstraintAxisVertical;self.spacing=10;self.alignment=UIStackViewAlignmentFill;}return self;}
-(void)clearStack:(UIStackView*)stack{for(UIView* v in [stack.arrangedSubviews copy]){[stack removeArrangedSubview:v];[v removeFromSuperview];}}
-(void)openAllButton:(NSString*)title action:(void(^)(void))action {UIButton* b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setImage:[UIImage systemImageNamed:@"chevron.right"] forState:UIControlStateNormal];b.semanticContentAttribute=UISemanticContentAttributeForceRightToLeft;b.tintColor=[AppColorProvider primaryColor];b.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];AniStyleCard(b,19);[b.heightAnchor constraintGreaterThanOrEqualToConstant:47].active=YES;if(action)[b addAction:[UIAction actionWithHandler:^(UIAction* x){action();}] forControlEvents:UIControlEventTouchUpInside];[self addArrangedSubview:b];}
-(void)dynamicChanged:(UISegmentedControl*)sender{
    [self clearStack:_dynamicBars];NSArray* rows=AniArray(_dynamicRaw[@"watch_dynamics"]);NSMutableDictionary<NSString*,NSNumber*>* groups=[NSMutableDictionary dictionary];NSDateFormatter* dateFormatter=[NSDateFormatter new];dateFormatter.dateFormat=sender.selectedSegmentIndex==2?@"yyyy":sender.selectedSegmentIndex==1?@"yyyy-MM":@"yyyy-MM-dd";dateFormatter.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    for(id item in rows){NSDictionary* row=AniDict(item);id timestamp=row[@"timestamp"],count=row[@"count"];if(![timestamp isKindOfClass:NSNumber.class]||![count isKindOfClass:NSNumber.class]||[timestamp doubleValue]<=0)continue;double stamp=[timestamp doubleValue];NSDate* date=[NSDate dateWithTimeIntervalSince1970:stamp>100000000000.0?stamp/1000.:stamp];NSString* key=[dateFormatter stringFromDate:date];groups[key]=@([groups[key] longLongValue]+MAX(0,[count longLongValue]));}
    NSArray* keys=[[groups allKeys] sortedArrayUsingSelector:@selector(compare:)];if(keys.count>10)keys=[keys subarrayWithRange:NSMakeRange(keys.count-10,10)];
    if(!keys.count){[_dynamicBars addArrangedSubview:SVMuted(@"Данные о просмотрах не предоставлены")];return;}
    double max=1;for(NSString* key in keys)max=MAX(max,[groups[key] doubleValue]);for(NSString* key in keys){UILabel* name=SVMuted(key);[name.widthAnchor constraintEqualToConstant:88].active=YES;UIProgressView* bar=[[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];bar.progressTintColor=[AppColorProvider primaryColor];bar.trackTintColor=[AppColorProvider foregroundColor2];bar.progress=[groups[key] doubleValue]/max;[bar.heightAnchor constraintEqualToConstant:5].active=YES;UILabel* count=SVMuted(SVNumber(groups[key]));[count.widthAnchor constraintGreaterThanOrEqualToConstant:24].active=YES;UIStackView* line=SVStack(@[name,bar,count],UILayoutConstraintAxisHorizontal,8);line.alignment=UIStackViewAlignmentCenter;[_dynamicBars addArrangedSubview:line];}
}
-(void)showStats:(anixart::Profile::Ptr)p raw:(NSDictionary*)raw own:(BOOL)own{
    BOOL hidden=!own&&(p->is_stats_hidden||[AniDict(raw)[@"is_stats_hidden"] respondsToSelector:@selector(boolValue)]&&[raw[@"is_stats_hidden"] boolValue]);
    BOOL countsHidden=!own&&(p->is_counts_hidden||[AniDict(raw)[@"is_counts_hidden"] respondsToSelector:@selector(boolValue)]&&[raw[@"is_counts_hidden"] boolValue]);
    if(hidden){[self addArrangedSubview:SVCard(@[SVTitle(@"Статистика"),SVMuted(@"Скрыта владельцем профиля.")])];return;}
    NSArray* keys=@[@"watching_count",@"plan_count",@"completed_count",@"hold_on_count",@"dropped_count"];NSMutableArray* values=[NSMutableArray array];
    NSArray* fallback=@[@(p->watching_count),@(p->plan_count),@(p->watched_count),@(p->hold_on_count),@(p->dropped_count)];
    for(NSUInteger i=0;i<keys.count;i++){id n=raw[keys[i]];if(![n isKindOfClass:NSNumber.class]&&[fallback[i] longLongValue]>0)n=fallback[i];[values addObject:!countsHidden&&[n isKindOfClass:NSNumber.class]?n:NSNull.null];}
    SVArc* arc=[SVArc new];arc.backgroundColor=UIColor.clearColor;arc.opaque=NO;arc.values=values;[arc.heightAnchor constraintEqualToConstant:155].active=YES;
    if(!countsHidden)[self addArrangedSubview:SVCard(@[arc,SVLegend(values)])];else [self addArrangedSubview:SVCard(@[SVMuted(@"Списки скрыты владельцем профиля")])];
    id episodeCount=raw[@"watched_episode_count"], minutes=raw[@"watched_time"];if(![episodeCount isKindOfClass:NSNumber.class]&&p->watched_episode_count>0)episodeCount=@(p->watched_episode_count);if(![minutes isKindOfClass:NSNumber.class]&&p->watched_time.count()>0)minutes=@(p->watched_time.count());NSString* time=@"—";if([minutes isKindOfClass:NSNumber.class]){long long m=MAX(0,[minutes longLongValue]);time=[NSString stringWithFormat:@"%lld д. %lld ч.",m/1440,(m%1440)/60];}
    UIStackView* metrics=SVStack(@[SVMetric(@"play.rectangle",SVNumber(episodeCount),@"Серий просмотрено"),SVMetric(@"clock",time,@"Время просмотра")],UILayoutConstraintAxisHorizontal,8);metrics.distribution=UIStackViewDistributionFillEqually;[self addArrangedSubview:metrics];
    NSMutableArray* tastes=[NSMutableArray array];for(NSArray* item in @[@[@"Жанры",@"preferred_genres"],@[@"Аудитория",@"preferred_audiences"],@[@"Тематика",@"preferred_themes"]]){[tastes addObject:SVTitle(item[0])];NSMutableArray* names=[NSMutableArray array];for(id value in AniArray(raw[item[1]])){if(names.count>=5)break;NSDictionary* d=AniDict(value);NSString* name=AniText(d[@"name"]);id pct=d[@"percentage"];if(name.length)[names addObject:[pct isKindOfClass:NSNumber.class]&&std::isfinite([pct doubleValue])?[name stringByAppendingFormat:@" %.1f%%",[pct doubleValue]]:name];}[tastes addObject:SVMuted(names.count?[names componentsJoinedByString:@" · "]:@"Нет данных")];}
    [self addArrangedSubview:SVCard(tastes)];
    NSMutableDictionary* dynamic=[NSMutableDictionary dictionaryWithDictionary:raw?:@{}];
    if(!AniArray(dynamic[@"watch_dynamics"]).count&&!p->watch_dynamics.empty()){NSMutableArray* days=[NSMutableArray array];for(auto& d:p->watch_dynamics)if(d){NSDate* stamp=anix_time_point_to_nsdate(d->date);if(stamp.timeIntervalSince1970>0)[days addObject:@{@"timestamp":@(stamp.timeIntervalSince1970),@"count":@(d->watched_count)}];}dynamic[@"watch_dynamics"]=days;}
    _dynamicRaw=dynamic;_dynamicPeriod=[[UISegmentedControl alloc] initWithItems:@[@"Дни",@"Месяцы",@"Годы"]];_dynamicPeriod.selectedSegmentIndex=0;[_dynamicPeriod addTarget:self action:@selector(dynamicChanged:) forControlEvents:UIControlEventValueChanged];_dynamicBars=SVStack(@[],UILayoutConstraintAxisVertical,7);[self dynamicChanged:_dynamicPeriod];[self addArrangedSubview:SVCard(@[SVTitle(@"Динамика просмотра"),_dynamicPeriod,_dynamicBars])];
}
-(void)showProfile:(anixart::Profile::Ptr)p raw:(NSDictionary*)raw badges:(NSDictionary*)badges section:(NSInteger)section own:(BOOL)own openRelease:(void(^)(anixart::Release::Ptr))openRelease openAll:(void(^)(void))openAll{
    [self clearStack:self];if(!p)return;
    BOOL statsHidden=!own&&(p->is_stats_hidden||[AniDict(raw)[@"is_stats_hidden"] respondsToSelector:@selector(boolValue)]&&[raw[@"is_stats_hidden"] boolValue]);
    if(section==0){[self showStats:p raw:raw own:own];return;}
    if(section==1){
        if(statsHidden){[self addArrangedSubview:SVCard(@[SVTitle(@"Оценки"),SVMuted(@"Скрыты владельцем профиля")])];return;}
        for(auto& r:p->votes){if(!r||self.arrangedSubviews.count>=8)continue;LoadableImageView* image=SVImage(TO_NSSTRING(r->image_url),91,61,11);NSString* title=TO_NSSTRING(r->title_ru);if(!title.length)title=TO_NSSTRING(r->title_original);int vote=r->my_vote?r->my_vote:r->your_vote;UILabel* grade=SVLabel(vote>0&&vote<=5?[NSString stringWithFormat:@"★ %d / 5",vote]:@"Оценка не предоставлена",14,UIFontWeightSemibold,[AppColorProvider primaryColor],0);
            UIStackView* text=SVStack(@[SVTitle(title),grade,SVMuted(SVDate(r->voted_date))],UILayoutConstraintAxisVertical,5);UIStackView* row=SVStack(@[image,text],UILayoutConstraintAxisHorizontal,12);row.alignment=UIStackViewAlignmentCenter;UIStackView* card=SVCard(@[row]);UIButton* b=[UIButton buttonWithType:UIButtonTypeSystem];b.accessibilityLabel=title;[b setTitle:@"Открыть аниме" forState:UIControlStateNormal];auto selected=r;if(openRelease)[b addAction:[UIAction actionWithHandler:^(UIAction* x){openRelease(selected);}] forControlEvents:UIControlEventTouchUpInside];[card addArrangedSubview:b];[self addArrangedSubview:card];}
        if(!self.arrangedSubviews.count)[self addArrangedSubview:SVCard(@[SVMuted(@"Оценок в предпросмотре нет")])];[self openAllButton:@"Все оценки" action:openAll];return;
    }
    if(section==2){
        for(auto& c:p->collections_preview){if(!c||self.arrangedSubviews.count>=6||(!own&&c->is_private))continue;LoadableImageView* image=SVImage(TO_NSSTRING(c->image_url),112,0,15);NSString* name=TO_NSSTRING(c->title);NSString* detail=TO_NSSTRING(c->description);UIStackView* card=SVCard(@[image,SVTitle(name)]);for(id v in AniArray(raw[@"collections_preview"])){NSDictionary* d=AniDict(v);if([d[@"id"] isKindOfClass:NSNumber.class]&&[d[@"id"] longLongValue]==static_cast<int64_t>(c->id)){id count=d[@"release_count"];if([count isKindOfClass:NSNumber.class])[card addArrangedSubview:SVMuted([NSString stringWithFormat:@"Релизов: %@",SVNumber(count)])];break;}}if(detail.length)[card addArrangedSubview:SVLabel(detail,13,UIFontWeightRegular,[AppColorProvider textSecondaryColor],2)];[self addArrangedSubview:card];}if(!self.arrangedSubviews.count)[self addArrangedSubview:SVCard(@[SVMuted(@"Нет доступных коллекций")])];[self openAllButton:@"Все коллекции" action:openAll];return;
    }
    if(section==3){
        auto comments=p->release_comments_preview.empty()?p->comments_preview:p->release_comments_preview;
        for(auto& c:comments){if(!c||c->is_deleted||self.arrangedSubviews.count>=6)continue;NSString* name=c->release?TO_NSSTRING(c->release->title_ru):c->collection?TO_NSSTRING(c->collection->title):@"Комментарий";NSString* body=TO_NSSTRING(c->message);BOOL spoiler=c->is_spoiler||[body rangeOfString:@"[spoiler" options:NSCaseInsensitiveSearch].location!=NSNotFound;if(spoiler)body=@"Спойлер — откройте комментарии";else body=[body stringByReplacingOccurrencesOfString:@"<[^>]+>" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0,body.length)];UIStackView* row=SVStack(@[SVMuted(SVDate(c->date)),SVLabel([NSString stringWithFormat:@"♡ %d",c->vote_count],13,UIFontWeightSemibold,[AppColorProvider primaryColor],1)],UILayoutConstraintAxisHorizontal,8);row.distribution=UIStackViewDistributionEqualSpacing;[self addArrangedSubview:SVCard(@[SVTitle(name),SVLabel(body,15,UIFontWeightRegular,[AppColorProvider textColor],4),row])];}if(!self.arrangedSubviews.count)[self addArrangedSubview:SVCard(@[SVMuted(@"Нет доступных комментариев")])];[self openAllButton:@"Все комментарии" action:openAll];return;
    }
    if(section==4){
        for(auto& v:p->release_videos_preview){if(!v||self.arrangedSubviews.count>=6)continue;LoadableImageView* image=SVImage(TO_NSSTRING(v->image_url),120,0,14);NSString* host=v->hosting?TO_NSSTRING(v->hosting->name):@"";[self addArrangedSubview:SVCard(@[image,SVTitle(TO_NSSTRING(v->title)),SVMuted(host)])];}if(!self.arrangedSubviews.count)[self addArrangedSubview:SVCard(@[SVMuted(@"Нет доступных видео")])];[self openAllButton:@"Все видео" action:openAll];return;
    }
    NSMutableArray* rows=[NSMutableArray array],*titles=[NSMutableArray array];for(NSString* key in @[@"showcased",@"recent"]){NSArray* list=AniArray(badges[key]);if(list.count){[titles addObject:key];[rows addObject:list];}}
    for(NSUInteger i=0;i<rows.count;i++){NSMutableArray* cells=[NSMutableArray array];for(id v in rows[i]){NSDictionary* d=AniDict(v);if(!AniText(d[@"name"]).length||cells.count>=9)continue;LoadableImageView* img=SVImage(SVImageURL(d),55,55,14);UILabel* name=SVMuted(AniText(d[@"name"]));name.textAlignment=NSTextAlignmentCenter;name.numberOfLines=2;UIStackView* cell=SVStack(@[img,name],UILayoutConstraintAxisVertical,6);cell.alignment=UIStackViewAlignmentCenter;[cells addObject:cell];}UIStackView* grid=SVCard(@[SVTitle([titles[i] isEqual:@"showcased"]?@"На витрине":@"Недавние значки")]);for(NSUInteger j=0;j<cells.count;j+=3){UIStackView* row=SVStack(@[],UILayoutConstraintAxisHorizontal,7);row.distribution=UIStackViewDistributionFillEqually;for(NSUInteger k=0;k<3;k++)[row addArrangedSubview:j+k<cells.count?cells[j+k]:[UIView new]];[grid addArrangedSubview:row];}[self addArrangedSubview:grid];}
    if(!self.arrangedSubviews.count){NSString* badge=TO_NSSTRING(p->badge.name);[self addArrangedSubview:SVCard(@[SVMuted(badge.length?badge:@"Значки не предоставлены")])];}[self openAllButton:own?@"Все значки и порядок":@"Все значки" action:openAll];
}
@end
