#import "SettingsPlaybackViewController.h"
#import "AppColor.h"
@implementation SettingsPlaybackViewController
-(void)viewDidLoad{
 [super viewDidLoad];self.title=@"Воспроизведение"; self.tableView.backgroundColor=[AppColorProvider backgroundColor];
 [NSUserDefaults.standardUserDefaults registerDefaults:@{@"selected_video_quality":@"720",@"player_skip_seconds":@10,@"player_opening_seconds":@90,@"player_speed":@1.0,@"player_auto_next":@YES,@"ani.resume.enabled":@YES,@"ani.continue.banner":@YES,@"ani.remember.voice":@YES,@"ani.episode.sort.desc":@NO}];
}
-(instancetype)init{ return [super initWithStyle:UITableViewStyleInsetGrouped]; }
-(NSInteger)numberOfSectionsInTableView:(UITableView*)t{return 2;}
-(NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s{return s==0?4:5;}
-(NSString*)tableView:(UITableView*)t titleForHeaderInSection:(NSInteger)s{return s==0?@"Плеер":@"Просмотр";}
-(NSArray*)settingsForSection:(NSInteger)s {
 if(s==0)return @[
 @[@"Качество видео",@"selected_video_quality",@[@"Авто",@"360",@"480",@"720",@"1080"]],
 @[@"Скорость",@"player_speed",@[@0.5,@0.75,@1.0,@1.25,@1.5,@2.0]],
 @[@"Двойной тап",@"player_skip_seconds",@[@5,@10,@15,@30]],
 @[@"Длина опенинга",@"player_opening_seconds",@[@30,@60,@75,@90,@105,@120,@150,@180]]
 ];
 return @[@[@"Автопереход",@"player_auto_next"],@[@"Продолжать с прошлого просмотра",@"ani.resume.enabled"],@[@"Плашка «Продолжить»",@"ani.continue.banner"],@[@"Запоминать озвучку и источник",@"ani.remember.voice"],@[@"Сначала новые серии",@"ani.episode.sort.desc"]];
}
-(NSString*)format:(id)value key:(NSString*)key{
 if([key isEqualToString:@"selected_video_quality"]) return [value isEqual:@"Авто"]?@"Авто":[NSString stringWithFormat:@"%@p",value];
 if([key isEqualToString:@"player_speed"])return [NSString stringWithFormat:@"%@×",value];
 return [NSString stringWithFormat:@"%@ сек.",value];
}
-(UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)i{
 NSArray* d=[self settingsForSection:i.section][i.row];NSString* key=d[1];
 UITableViewCell* cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
 cell.textLabel.text=d[0];cell.textLabel.numberOfLines=0;cell.textLabel.textColor=[AppColorProvider textColor];cell.backgroundColor=[AppColorProvider foregroundColor1];
 if(i.section==1){UISwitch* sw=[UISwitch new];sw.on=[NSUserDefaults.standardUserDefaults boolForKey:key];sw.accessibilityIdentifier=key;[sw addTarget:self action:@selector(toggled:) forControlEvents:UIControlEventValueChanged];cell.accessoryView=sw;cell.selectionStyle=UITableViewCellSelectionStyleNone;}
 else {cell.detailTextLabel.text=[self format:[NSUserDefaults.standardUserDefaults objectForKey:key] key:key];cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;}
 return cell;
}
-(void)toggled:(UISwitch*)sw { [NSUserDefaults.standardUserDefaults setBool:sw.on forKey:sw.accessibilityIdentifier];[[NSNotificationCenter defaultCenter] postNotificationName:@"AnideluxPlaybackSettingsChanged" object:nil]; }
-(void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)i{
 [t deselectRowAtIndexPath:i animated:YES];if(i.section!=0)return;NSArray* data=[self settingsForSection:0][i.row];NSString* key=data[1];
 UIAlertController* a=[UIAlertController alertControllerWithTitle:data[0] message:nil preferredStyle:UIAlertControllerStyleAlert];
 for(id val in data[2]){NSString* label=[self format:val key:key];if([val isEqual:[NSUserDefaults.standardUserDefaults objectForKey:key]])label=[label stringByAppendingString:@" ✓"];
 [a addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction* x){[NSUserDefaults.standardUserDefaults setObject:val forKey:key];[self.tableView reloadData];}]];}
 [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
@end
