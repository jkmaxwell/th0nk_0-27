#import <Foundation/Foundation.h>
@interface XADArchive:NSObject
+(id)archiveForFile:(NSString*)f;
-(int)numberOfEntries;
-(NSData*)contentsOfEntry:(int)i;
-(NSString*)nameOfEntry:(int)i;
-(BOOL)extractEntry:(int)i to:(NSString*)path overrideWritePermissions:(BOOL)y resourceFork:(BOOL)r;
@end
int main(){@autoreleasepool{
XADArchive*a=[XADArchive archiveForFile:@"original/Thonk.sit"];
for(int i=0;i<a.numberOfEntries;i++){
if(i==2)[a extractEntry:i to:@"original" overrideWritePermissions:YES resourceFork:YES];
NSData*d=[a contentsOfEntry:i];NSLog(@"%d %@ %lu",i,[a nameOfEntry:i],d.length);
[d writeToFile:[NSString stringWithFormat:@"original/%d",i] atomically:YES];}
}}
