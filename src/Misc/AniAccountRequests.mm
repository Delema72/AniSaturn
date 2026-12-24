#import "AniAccountRequests.h"
#import "AppDataController.h"
@interface AniNoRedirect : NSObject<NSURLSessionTaskDelegate>
@end
@implementation AniNoRedirect
-(void)URLSession:(NSURLSession*)session task:(NSURLSessionTask*)task willPerformHTTPRedirection:(NSHTTPURLResponse*)response newRequest:(NSURLRequest*)request completionHandler:(void (^)(NSURLRequest*))completionHandler{completionHandler(nil);}
@end
NSString* AniText(id value){if(![value isKindOfClass:NSString.class])return @"";NSString* s=[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];return s.length>500?[s substringToIndex:500]:s;}
NSDictionary* AniDict(id value){return [value isKindOfClass:NSDictionary.class]?value:@{};}
NSArray* AniArray(id value){return [value isKindOfClass:NSArray.class]?value:@[];}
BOOL AniBool(id value){return [value isKindOfClass:NSNumber.class]&&CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID();}
void AniAccountRequest(NSString* path,NSDictionary* body,AniAccountReply completion){
    AppDataController* data=[AppDataController sharedInstance];
    NSString* token=[data getToken];auto profile=[data getMyProfileID];BOOL alt=[[data getSettingsController] getAlternativeConnection];
    if(!token.length||static_cast<int64_t>(profile)<=0||![path hasPrefix:@"/"]||[path hasPrefix:@"//"]||[path containsString:@"?"]||[path containsString:@"#"]||[path containsString:@".."]){completion(nil);return;}
    NSURLComponents* c=[NSURLComponents componentsWithString:alt?@"https://api-s.anixsekai.com":@"https://api.anixsekai.com"];c.path=path;
    c.queryItems=@[[NSURLQueryItem queryItemWithName:@"token" value:token]];
    // '+' is legal URI syntax but form decoders interpret it as a space.
    c.percentEncodedQuery=[c.percentEncodedQuery stringByReplacingOccurrencesOfString:@"+" withString:@"%2B"];
    NSMutableURLRequest* request=[NSMutableURLRequest requestWithURL:c.URL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:16];
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];[request setValue:@"Anidelux-iOS/2.8.5" forHTTPHeaderField:@"User-Agent"];
    if(body){NSData* encoded=[NSJSONSerialization dataWithJSONObject:body options:0 error:nil];if(!encoded){completion(nil);return;}request.HTTPMethod=@"POST";request.HTTPBody=encoded;[request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];}
    NSURLSessionConfiguration* config=NSURLSessionConfiguration.ephemeralSessionConfiguration;config.URLCache=nil;config.HTTPCookieStorage=nil;config.HTTPShouldSetCookies=NO;config.timeoutIntervalForResource=22;
    NSURLSession* session=[NSURLSession sessionWithConfiguration:config delegate:[AniNoRedirect new] delegateQueue:nil];
    [[session dataTaskWithRequest:request completionHandler:^(NSData* bytes,NSURLResponse* response,NSError* error){
        NSDictionary* json=nil;NSInteger status=[response isKindOfClass:NSHTTPURLResponse.class]?[(NSHTTPURLResponse*)response statusCode]:0;
        if(!error&&status>=200&&status<300&&bytes.length<=2000000){
            id raw=[NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil];
            if([raw isKindOfClass:NSDictionary.class]&&[raw[@"code"] isKindOfClass:NSNumber.class]&&[raw[@"code"] integerValue]==0)json=raw;
        }
        dispatch_async(dispatch_get_main_queue(),^{AppDataController* current=[AppDataController sharedInstance];BOOL same=[[current getToken] isEqualToString:token]&&[current getMyProfileID]==profile&&[[current getSettingsController] getAlternativeConnection]==alt;completion(same?json:nil);});
        [session finishTasksAndInvalidate];
    }] resume];
}
