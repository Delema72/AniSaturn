//
//  ReleasesHistoryTableViewCell.m
//  AniAnglia
//
//  Created by Toilettrauma on 11.06.2025.
//

#import <Foundation/Foundation.h>
#import "ReleaseHistoryTableViewCells.h"
#import "LoadableView.h"
#import "AppColor.h"
#import "AniDesign.h"

@interface ReleaseHistoryTableViewCell ()
@property(nonatomic,strong) UIView* card;
@property(nonatomic, retain) LoadableImageView* image_view;
@property(nonatomic, retain) UILabel* title_label;
@property(nonatomic, retain) UILabel* episode_label;
@property(nonatomic, retain) UILabel* time_label;

@end

@implementation ReleaseHistoryTableViewCell

+(NSString*)getIdentifier {
    return @"ReleaseHistoryTableViewCell";
}

-(instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuse_identifier {
    self = [super initWithStyle:style reuseIdentifier:reuse_identifier];
    
    [self setup];
    [self setupLayout];
    
    return self;
}
-(void)setup {
    _card=[UIView new];_card.translatesAutoresizingMaskIntoConstraints=NO;
    [self.contentView addSubview:_card];
    _image_view = [LoadableImageView new];
    _image_view.clipsToBounds = YES;
    _image_view.layer.cornerRadius = 13;
    _image_view.layer.cornerCurve=kCACornerCurveContinuous;
    _image_view.contentMode=UIViewContentModeScaleAspectFill;
    _title_label = [UILabel new];
    _title_label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    _title_label.adjustsFontForContentSizeCategory=YES;
    _title_label.numberOfLines=2;
    _episode_label = [UILabel new];
    _episode_label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    _episode_label.adjustsFontForContentSizeCategory=YES;
    _time_label = [UILabel new];
    _time_label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    _time_label.adjustsFontForContentSizeCategory=YES;
    UIStackView* info=[[UIStackView alloc] initWithArrangedSubviews:@[_title_label,_episode_label,_time_label]];
    info.axis=UILayoutConstraintAxisVertical;info.alignment=UIStackViewAlignmentFill;info.spacing=4;
    [_card addSubview:_image_view];[_card addSubview:info];
    _image_view.translatesAutoresizingMaskIntoConstraints = NO;
    info.translatesAutoresizingMaskIntoConstraints=NO;
    [NSLayoutConstraint activateConstraints:@[
        [_card.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:4],
        [_card.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4],
        [_card.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:12],
        [_card.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-12],
        [_image_view.topAnchor constraintEqualToAnchor:_card.topAnchor constant:8],
        [_image_view.leadingAnchor constraintEqualToAnchor:_card.leadingAnchor constant:8],
        [_image_view.bottomAnchor constraintEqualToAnchor:_card.bottomAnchor constant:-8],
        [_image_view.widthAnchor constraintEqualToConstant:62],
        [info.centerYAnchor constraintEqualToAnchor:_card.centerYAnchor],
        [info.topAnchor constraintGreaterThanOrEqualToAnchor:_card.topAnchor constant:8],
        [info.bottomAnchor constraintLessThanOrEqualToAnchor:_card.bottomAnchor constant:-8],
        [info.leadingAnchor constraintEqualToAnchor:_image_view.trailingAnchor constant:13],
        [info.trailingAnchor constraintEqualToAnchor:_card.trailingAnchor constant:-14]
    ]];
}
-(void)setupLayout {
    self.backgroundColor=UIColor.clearColor;
    self.contentView.backgroundColor=UIColor.clearColor;
    self.selectionStyle=UITableViewCellSelectionStyleNone;
    AniStyleCard(_card,20);
    _image_view.backgroundColor = [AppColorProvider foregroundColor2];
    _title_label.textColor = [AppColorProvider textColor];
    _episode_label.textColor = [AppColorProvider primaryColor];
    _time_label.textColor = [AppColorProvider textSecondaryColor];
}
-(void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    [super setHighlighted:highlighted animated:animated];
    _card.alpha=highlighted?.78:1;
}

-(void)setImageUrl:(NSURL*)url {
    [_image_view tryLoadImageWithURL:url];
}
-(void)setEpisode:(NSString*)episode {
    _episode_label.text = episode;_episode_label.hidden=episode.length==0;
}
-(void)setTitle:(NSString*)title {
    _title_label.text = title;
}
-(void)setTime:(NSString*)time {
    _time_label.text = time;
}

@end
