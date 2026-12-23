#pragma once
#import <UIKit/UIKit.h>
#import "AniDesign.h"
#import "AppColor.h"
#include <cmath>

// Shared native glass treatment for the existing voice, source and episode lists.
static inline AniGlassView* AniSelectionCard(UITableViewCell* cell) {
    cell.backgroundColor=UIColor.clearColor;
    cell.contentView.backgroundColor=UIColor.clearColor;
    cell.selectionStyle=UITableViewCellSelectionStyleNone;
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:YES];
    glass.userInteractionEnabled=NO;
    glass.layer.cornerRadius=22;glass.translatesAutoresizingMaskIntoConstraints=NO;
    [cell.contentView insertSubview:glass atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [glass.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:14],
        [glass.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-14],
        [glass.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:4],
        [glass.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-4]
    ]];
    return glass;
}
static inline UILabel* AniSelectionLabel(UIFontTextStyle style, UIFontWeight weight, BOOL secondary) {
    UILabel* label=[UILabel new];
    CGFloat size=[UIFont preferredFontForTextStyle:style compatibleWithTraitCollection:[UITraitCollection traitCollectionWithPreferredContentSizeCategory:UIContentSizeCategoryLarge]].pointSize;
    label.font=[[UIFontMetrics metricsForTextStyle:style] scaledFontForFont:[UIFont systemFontOfSize:size weight:weight]];
    label.adjustsFontForContentSizeCategory=YES;label.numberOfLines=1;
    label.textColor=secondary?[AppColorProvider textSecondaryColor]:[AppColorProvider textColor];
    label.lineBreakMode=NSLineBreakByTruncatingTail;return label;
}
static inline UIImageView* AniSelectionIcon(NSString* symbol) {
    UIImageView* icon=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightSemibold]]];
    icon.contentMode=UIViewContentModeCenter;icon.tintColor=[AppColorProvider primaryColor];
    icon.backgroundColor=AniGlassSelectionColor();icon.layer.cornerRadius=15;
    icon.layer.cornerCurve=kCACornerCurveContinuous;icon.clipsToBounds=YES;return icon;
}
static inline UIImageView* AniSelectionChevron(void) {
    UIImageView* image=[[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold]]];
    image.tintColor=[AppColorProvider primaryColor];image.contentMode=UIViewContentModeCenter;return image;
}
static inline UIStackView* AniSelectionStack(NSArray<UIView*>* views,UILayoutConstraintAxis axis, CGFloat spacing) {
    UIStackView* stack=[[UIStackView alloc] initWithArrangedSubviews:views];stack.axis=axis;stack.spacing=spacing;stack.alignment=UIStackViewAlignmentCenter;
    stack.translatesAutoresizingMaskIntoConstraints=NO;return stack;
}
static inline void AniStyleSelectionTable(UITableView* table) {
    table.backgroundColor=UIColor.clearColor;table.separatorStyle=UITableViewCellSeparatorStyleNone;
    table.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    table.contentInset=UIEdgeInsetsMake(2,0,14,0);
    table.allowsSelection=YES;table.estimatedRowHeight=82;
}
static inline CGFloat AniSelectionRowHeight(void) {
    return MAX(82,[UIFont preferredFontForTextStyle:UIFontTextStyleBody].lineHeight*2+[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1].lineHeight+27);
}
static inline UIView* AniSelectionHeader(NSString* title, NSString* subtitle, NSString* symbol, CGFloat width) {
    UIView* header=[[UIView alloc] initWithFrame:CGRectMake(0,0,MAX(1,width),110)];
    AniGlassView* glass=[[AniGlassView alloc] initWithInteractive:NO];glass.layer.cornerRadius=26;
    glass.translatesAutoresizingMaskIntoConstraints=NO;
    [header addSubview:glass];
    UILabel* big=AniSelectionLabel(UIFontTextStyleTitle2,UIFontWeightBold,NO);big.text=title;big.numberOfLines=2;
    UILabel* sub=AniSelectionLabel(UIFontTextStyleSubheadline,UIFontWeightMedium,YES);sub.text=subtitle;sub.numberOfLines=2;
    UIStackView* labels=AniSelectionStack(@[big,sub],UILayoutConstraintAxisVertical,4);labels.alignment=UIStackViewAlignmentFill;
    UIImageView* icon=AniSelectionIcon(symbol);icon.translatesAutoresizingMaskIntoConstraints=NO;
    [glass.contentView addSubview:icon];[glass.contentView addSubview:labels];
    [NSLayoutConstraint activateConstraints:@[
      [glass.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:14],
      [glass.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-14],
      [glass.topAnchor constraintEqualToAnchor:header.topAnchor constant:8],
      [glass.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-8],
      [icon.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor constant:14],
      [icon.heightAnchor constraintEqualToConstant:44],[icon.widthAnchor constraintEqualToConstant:44],
      [icon.centerYAnchor constraintEqualToAnchor:glass.contentView.centerYAnchor],
      [labels.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:12],
      [labels.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor constant:-14],
      [labels.centerYAnchor constraintEqualToAnchor:glass.contentView.centerYAnchor],
      [labels.topAnchor constraintGreaterThanOrEqualToAnchor:glass.contentView.topAnchor constant:10],
      [labels.bottomAnchor constraintLessThanOrEqualToAnchor:glass.contentView.bottomAnchor constant:-10]
    ]];
    CGFloat available=MAX(160,width-112);
    CGSize b=[big sizeThatFits:CGSizeMake(available,CGFLOAT_MAX)],s=[sub sizeThatFits:CGSizeMake(available,CGFLOAT_MAX)];
    header.frame=CGRectMake(0,0,MAX(1,width),MAX(96,b.height+s.height+42));
    return header;
}
static inline void AniSelectionSetEmpty(UITableView* table, BOOL empty, NSString* message) {
    if(!empty){table.backgroundView=nil;return;}
    UILabel* label=AniSelectionLabel(UIFontTextStyleBody,UIFontWeightMedium,YES);label.text=message;label.numberOfLines=0;label.textAlignment=NSTextAlignmentCenter;
    UIView* container=[UIView new];[container addSubview:label];label.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
      [label.centerYAnchor constraintEqualToAnchor:container.centerYAnchor],
      [label.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:30],
      [label.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-30]
    ]];table.backgroundView=container;
}
