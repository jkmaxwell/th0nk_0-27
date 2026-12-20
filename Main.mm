#import <Cocoa/Cocoa.h>
#import <AVFoundation/AVFoundation.h>
#include "Engine.hpp"
using namespace thonk;

@interface Panel:NSWindow
@end
@implementation Panel
-(BOOL)canBecomeKeyWindow{return YES;}
-(BOOL)canBecomeMainWindow{return YES;}
@end

enum Page {Main,Console,About};
static NSDictionary *info;
static NSMutableDictionary *pictures;
static void picture(int key,CGFloat x,CGFloat y){
 NSImage *im=pictures[@(key)];
 if(!im){
  NSString *name=[NSString stringWithFormat:@"PICT%d",key];
  im=[[NSImage alloc]initWithContentsOfFile:[NSBundle.mainBundle pathForResource:name ofType:@"png"]];
  pictures[@(key)]=im;
 }
 [im drawInRect:NSMakeRect(x,y,im.size.width,im.size.height) fromRect:NSZeroRect operation:NSCompositingOperationCopy fraction:1 respectFlipped:YES hints:nil];
}
static void fill(CGFloat x,CGFloat y,CGFloat w,CGFloat h,int gray){
 [[NSColor colorWithDeviceWhite:gray/255. alpha:1]setFill];NSRectFill(NSMakeRect(x,y,w,h));
}
static void label(NSString*s,CGFloat x,CGFloat baseline,CGFloat width,CGFloat size,BOOL center=NO,BOOL bold=NO){
 NSFont *font=bold?[NSFont boldSystemFontOfSize:size]:[NSFont fontWithName:@"Geneva" size:size];
 NSDictionary *attr=@{NSFontAttributeName:font,NSForegroundColorAttributeName:NSColor.blackColor};
 CGFloat sw=[s sizeWithAttributes:attr].width;
 [NSGraphicsContext saveGraphicsState];
 NSAffineTransform *tr=[NSAffineTransform transform];
 [tr translateXBy:x+(center?floor(MAX(0,width-sw)/2):0) yBy:baseline];
 [tr scaleXBy:MIN(1,width/MAX(1,sw)) yBy:1];[tr concat];
 [s drawAtPoint:NSMakePoint(0,-ceil(font.ascender)) withAttributes:attr];
 [NSGraphicsContext restoreGraphicsState];
}
static NSString *clockText(double t){
 int ms=round(t*1000);
 return [NSString stringWithFormat:@"%d:%02d.%03d",ms/60000,(ms/1000)%60,ms%1000];
}
enum Action { ThonkButton=1,Play,Save,Stop,Load,AboutButton=1002,Quit=1000 };
struct Button {int key,x,y,width=59,height=21;};
static const Button buttons[][6]={
 {{Quit,19,219},{Play,94,219},{AboutButton,169,219},{Load,323,219},
  {Save,324,95},{ThonkButton,324,123}},
 {{Stop,232,169}},{{0}}
};
static const NSRect scrubBox=NSMakeRect(18,95,298,21);
static const NSRect scoreBox=NSMakeRect(117,123,198,20);
static NSRect rect(Button b){return NSMakeRect(b.x,b.y,b.width,b.height);}
// Six-dot letterforms matching the nine-pixel capitals in the PICT buttons.
static const char *letters="LPadelopStuvsyAbQi";
static const uint8_t glyph[][11]={
 {48,48,48,48,48,48,48,48,63}, // L
 {62,51,51,51,62,48,48,48,48}, // P
 {0,0,30,3,31,51,51,51,31},
 {3,3,31,51,51,51,51,51,31},
 {0,0,30,51,51,63,48,48,31},
 {12,12,12,12,12,12,12,12,12},
 {0,0,30,51,51,51,51,51,30},
 {0,0,62,51,51,51,51,51,62,48,48},
 {30,51,48,48,30,3,3,51,30},
 {12,12,30,12,12,12,12,12,6},
 {0,0,51,51,51,51,51,51,31},
 {0,0,51,51,51,51,30,30,12},
 {0,0,31,48,48,30,3,3,62},
 {0,0,51,51,51,51,51,51,31,3,30},
 {30,51,51,51,63,51,51,51,51}, // A
 {48,48,62,51,51,51,51,51,62}, // b
 {30,51,51,51,51,51,51,51,30,3}, // Q
 {12,0,12,12,12,12,12,12,12} // i
};
// Copy the frame from the original Quit picture, excluding the interior
// and the outside corners. Coordinates are in the 59 x 21 source grid.
static void keySurface(Button b,BOOL down){
 if(b.key==Load){
  // The original Thonk lettering is baked into both button pictures.
  // Replace only ink pixels, following the diagonal texture behind them.
  static NSImage *faces[2];
  if(!faces[down]){
   NSString *name=[NSString stringWithFormat:@"PICT%d",1004+down];
   NSString *path=[NSBundle.mainBundle pathForResource:name ofType:@"png"];
   NSBitmapImageRep *src=[[NSBitmapImageRep alloc]initWithData:[NSData dataWithContentsOfFile:path]];
   NSBitmapImageRep *face=[src copy];
   auto ink=[&](int x,int y){
    return [[src colorAtX:x y:y]colorUsingColorSpace:NSColorSpace.deviceRGBColorSpace].greenComponent<0.1;
   };
   for(int y=5;y<=13;y++)for(int x=10;x<=46;x++){
    int u=x+down,v=y+down;
    if(!ink(u,v))continue;
    int d=1;
    while(ink(u+d,v+d)&&ink(u-d,v-d))++d;
    if(ink(u+d,v+d))d=-d;
    [face setColor:[src colorAtX:u+d y:v+d] atX:u y:v];
   }
   faces[down]=[[NSImage alloc]initWithSize:src.size];
   [faces[down] addRepresentation:face];
  }
  [faces[down] drawInRect:rect(b) fromRect:NSZeroRect operation:NSCompositingOperationCopy
      fraction:1 respectFlipped:YES hints:nil];
  return;
 }
 if(b.key==Stop){
  // Console PICT 129 already includes the word Quit. Reuse the console
  // control and its blank inter-letter column for the flat text area.
  int key=1102+down;
  picture(key,b.x,b.y);
  [(NSImage *)pictures[@(key)] drawInRect:NSMakeRect(b.x+17+down,b.y+5+down,24,10)
      fromRect:NSMakeRect(24+down,6-down,1,10) operation:NSCompositingOperationCopy
      fraction:1 respectFlipped:YES hints:nil];
  return;
 }
 [NSGraphicsContext saveGraphicsState];
 NSBezierPath *frame=[NSBezierPath bezierPath];
 auto strip=[&](int x,int y,int width,int height){
  [frame appendBezierPathWithRect:NSMakeRect(b.x+x,b.y+y,width,height)];
 };
 if(down){
  strip(4,1,52,1);strip(2,2,56,1);strip(2,3,2,1);strip(56,3,2,1);
  strip(1,4,2,14);strip(57,4,2,14);
  strip(2,18,2,1);strip(56,18,2,1);strip(2,19,56,1);strip(4,20,52,1);
 }else{
  strip(3,0,52,1);strip(2,1,54,1);strip(1,2,2,1);strip(55,2,2,1);
  strip(0,3,2,15);strip(56,3,2,1);strip(56,4,3,14);
  strip(1,18,2,1);strip(55,18,3,1);strip(2,19,56,1);strip(4,20,52,1);
 }
 [frame addClip];
 if(down)picture(1001,b.x,b.y);
 else picture(8571,b.x-19,b.y-220);
 [NSGraphicsContext restoreGraphicsState];
}
static void drawKey(Button b,BOOL down,BOOL playing){
 if(b.key==Quit||b.key==AboutButton){
  if(down)picture(b.key+1,b.x,b.y);
  return;
 }
 if(b.key==ThonkButton){picture(1004+down,b.x,b.y);return;}
 keySurface(b,down);
 const char *word=b.key==Load?"Load":b.key==Save?"Save":b.key==Stop?"Stop":playing?"Pause":"Play";
 // Play uses a two-pixel l. Keep two clear columns on each side
 // and one between a and y, as in the original About lettering.
 const bool playLabel=b.key==Play&&!playing;
 constexpr int playOrigins[]={0,6,12,19}; // l has two blank leading columns
 int width=playLabel?25:int(strlen(word))*8-2;
 int start=b.x+(b.width-width)/2+down;
 int top=b.y+(b.height-10)/2+down;
 for(int i=0;*word;word++,i++){
  int left=start+(playLabel?playOrigins[i]:i*8);
  auto rows=glyph[strchr(letters,*word)-letters];
  for(int y=0;y<11;y++)for(int x=0;x<6;x++)
   if(rows[y]&(32>>x))fill(left+x,top+y,1,1,0);
 }
}
@interface Thonk:NSView <NSApplicationDelegate,AVAudioPlayerDelegate,NSMenuItemValidation>{
 Panel *panel;
 Page page,previous;
 NSInteger selected;
 int pressed;
 NSString *outputName;
 double rate,playheads[2];
 Progress progress;
 BOOL running,listeningToResult,saved;
 AVAudioPlayer *player;
 NSURL *source,*result;
 NSTimer *timer;
}
-(void)show:(Page)next;
-(void)begin;
-(BOOL)enabled:(int)key;
@end
@implementation Thonk
-(BOOL)isFlipped{return YES;}
-(BOOL)acceptsFirstResponder{return YES;}
-(BOOL)acceptsFirstMouse:(NSEvent*)event{return YES;}
-(NSPoint)origin{return page==Main||page==Console?NSMakePoint(3,21):NSMakePoint(3,3);}
-(void)show:(Page)next{
 page=next;pressed=0;
 NSSize sizes[]={{410,254},{308,201},{269,184}};
 NSSize size=sizes[page];size.width+=6;size.height+=[self origin].y+3;
 NSRect old=panel.frame;
 [panel setFrame:NSMakeRect(round(NSMidX(old)-size.width/2),round(NSMidY(old)-size.height/2),size.width,size.height) display:NO];
 panel.title=page==Console?outputName:@"thOnk_0+2";
 [panel makeFirstResponder:self];[self setNeedsDisplay:YES];
}
-(void)drawRect:(NSRect)dirty{
 NSGraphicsContext.currentContext.imageInterpolation=NSImageInterpolationNone;
 CGFloat w=self.bounds.size.width,h=self.bounds.size.height;NSPoint origin=[self origin];
 fill(0,0,w,h,0);fill(1,1,w-2,h-2,255);fill(2,2,w-3,h-3,105);
 if(origin.y==21){
  fill(2,2,w-4,18,204);
  NSString *name=panel.title;
  CGFloat tw=MIN(w-32,ceil([name sizeWithAttributes:@{NSFontAttributeName:[NSFont boldSystemFontOfSize:12]}].width)+12);
  for(int y=5;y<=15;y+=2){fill(5,y,w-10,1,255);fill(5,y+1,w-10,1,125);}
  fill(floor((w-tw)/2),3,tw,16,204);
  label(name,0,15,w,12,YES,YES);fill(2,20,w-4,1,0);
 }
 [NSGraphicsContext saveGraphicsState];
 NSAffineTransform *tr=[NSAffineTransform transform];[tr translateXBy:origin.x yBy:origin.y];[tr concat];
 NSRectClip(NSMakeRect(0,0,w-6,h-origin.y-3));
 switch(page){
  case Main:{
   picture(8571,0,-1);picture(128,19,181);fill(18,213,365,1,0);
   if(!source){
    for(int i=0;i<4;i++)label(info[@"intro"][i],19,77+12*i,243,9);
   }else{
    label(listeningToResult?@"   In file":@"-> In file",19,73,57,9);
    label(listeningToResult?@"-> Out file":@"   Out file",19,88,57,9);
    label(source.lastPathComponent,79,73,298,9);
    label(result?outputName:@"—",79,88,298,9);
    fill(NSMinX(scrubBox),NSMinY(scrubBox),NSWidth(scrubBox),NSHeight(scrubBox),0);
    [NSGraphicsContext saveGraphicsState];
    NSRectClip(NSInsetRect(scrubBox,1,1));picture(128,19,96);
    [NSGraphicsContext restoreGraphicsState];
    if(player.duration>0){
     CGFloat pos=floor((NSWidth(scrubBox)-4)*player.currentTime/player.duration);
     fill(19,114,pos,1,0);fill(19+pos,111,2,4,0);fill(19+pos,96,2,4,0);
    }
    label([NSString stringWithFormat:@"%@   /   %@",clockText(player.currentTime),clockText(player.duration)],22,109,NSWidth(scrubBox)-8,9,YES);
   }
   label(info[@"intro"][4],19,137,96,9);
   NSString *hint=!source?@"_+ Load a sound file (⌘O)":!result?@"_+ Press Thonk":saved?@"_+ Saved":@"_+ Play or Save";
   label(hint,19,161,179,9);
   CGFloat x=NSMinX(scoreBox),y=NSMinY(scoreBox),width=NSWidth(scoreBox);
   fill(x+1,y+1,width,20,0);fill(x,y,width,20,0);fill(x+1,y+1,width-2,18,255);
   fill(x+2,y+2,width-3,17,125);fill(x+2,y+2,width-4,16,210);
   label(info[@"names"][selected],x+7,y+14,width-29,12,NO,YES);
   for(int j=0;j<5;j++)fill(x+width-17+j,y+8+j,9-2*j,1,0);
   label(info[@"lines"][selected][0],25,193,351,9);
   label(info[@"lines"][selected][1],25,205,351,9);
   break;
  }
  case Console:{
   picture(129,0,0);
   label(outputName,100,67,191,9);
   label(clockText(progress.position/rate),100,92,48,9);
   label(clockText(progress.source/rate),100,112,48,9);
   label([NSString stringWithFormat:@"%d",int(progress.length)],100,132,48,9);
   label([NSString stringWithFormat:@"%.2f",12*log2(progress.pitch.load())],100,152,48,9);
   label(@" m:s.msec",150,92,98,9);label(@" m:s.msec",150,112,98,9);
   label(@" samples",150,132,98,9);label(@" semitones",150,152,98,9);
   break;
  }
  case About:picture(131,-1,-1);break;
 }
 for(auto b:buttons[page])if(b.key)drawKey(b,pressed==b.key,player.isPlaying);
 [NSGraphicsContext restoreGraphicsState];
}
-(void)choose:(NSMenuItem*)item{selected=item.tag;[self setNeedsDisplay:YES];}
-(void)popup{
 NSMenu *menu=[NSMenu new];NSMenuItem *current=nil;
 for(int i=0;i<12;i++){
  if(i==2||i==5||i==7||i==9||i==11)[menu addItem:NSMenuItem.separatorItem];
  NSMenuItem *item=[menu addItemWithTitle:info[@"names"][i] action:@selector(choose:) keyEquivalent:@""];
  item.target=self;item.tag=i;if(selected==i){current=item;item.state=NSControlStateValueOn;}
 }
 [menu popUpMenuPositioningItem:current atLocation:NSMakePoint(NSMinX(scoreBox)+3,NSMaxY(scoreBox)+1) inView:self];
}
-(NSPoint)local:(NSEvent*)e{
 NSPoint p=[self convertPoint:e.locationInWindow fromView:nil],o=[self origin];
 return NSMakePoint(p.x-o.x,p.y-o.y);
}
-(BOOL)enabled:(int)key{
 if(key==Save)return result!=nil;
 if(key==Play)return player!=nil;

 return YES;
}
-(void)mouseDown:(NSEvent*)e{
 NSPoint p=[self local:e];
 if(p.y<0){[panel performWindowDragWithEvent:e];return;}
 if(page==About){[self show:previous];return;}
 if(page==Main){
  if(!source&&NSPointInRect(p,NSMakeRect(18,148,176,22))){[self load:nil];return;}
  if(NSPointInRect(p,scoreBox)){[self popup];return;}
  if(source&&p.x>=18&&p.x<=383){
   if(p.y>=60&&p.y<76){[self listen:NO];return;}
   if(p.y>=76&&p.y<92&&result){[self listen:YES];return;}
   if(player&&NSPointInRect(p,scrubBox)){
    do{
     double fraction=std::clamp(([self local:e].x-NSMinX(scrubBox)-1)/(NSWidth(scrubBox)-3),0.,1.);
     player.currentTime=MAX(0,MIN(fraction*player.duration,player.duration-.01));
     [self display];
     if(e.type==NSEventTypeLeftMouseUp)break;
     e=[panel nextEventMatchingMask:NSEventMaskLeftMouseDragged|NSEventMaskLeftMouseUp];
    }while(e);
    return;
   }
  }
 }
 for(auto b:buttons[page]){
  if(!b.key||!NSPointInRect(p,rect(b))||![self enabled:b.key])continue;
  do{
   pressed=NSPointInRect([self local:e],rect(b))?b.key:0;[self display];
   e=[panel nextEventMatchingMask:NSEventMaskLeftMouseDragged|NSEventMaskLeftMouseUp];
  }while(e.type!=NSEventTypeLeftMouseUp);
  pressed=0;[self setNeedsDisplay:YES];if(!NSPointInRect([self local:e],rect(b)))return;
  switch(b.key){
   case AboutButton:[self about:nil];break;
   case Load:[self load:nil];break;
   case ThonkButton:if(source)[self begin];else [self load:nil];break;
   case Play:[self toggle];break;
   case Stop:progress.stop=true;break;
   case Save:[self save:nil];break;
   case Quit:[NSApp terminate:nil];break;
  }
  return;
 }
}
-(void)keyDown:(NSEvent*)e{
 if(page==About){[self show:previous];return;}
 if(running){if(e.keyCode==53)progress.stop=true;return;}
 if(e.keyCode==36||e.keyCode==76){
  if(source)[self begin];else [self load:nil];
 }else if([e.characters isEqual:@" "])[self toggle];
 else if(e.keyCode==53){[player pause];player.currentTime=0;}
 else if(e.keyCode==123||e.keyCode==124)
  player.currentTime=MAX(0,MIN(player.duration-.01,player.currentTime+(e.keyCode==123?-10:10)));
 [self setNeedsDisplay:YES];
}
-(void)about:(id)sender{
 if(page!=Main)return;
 previous=page;[self show:About];
}
-(void)clearResult{
 #ifndef SNAPSHOT
 if(result)[NSFileManager.defaultManager removeItemAtURL:result error:nil];
#endif
 playheads[1]=0;
 result=nil;saved=NO;
}
-(NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication*)sender{
 if(running){progress.stop=true;return NSTerminateCancel;}
 [player stop];[self clearResult];return NSTerminateNow;
}
-(void)audioPlayerDidFinishPlaying:(AVAudioPlayer*)finished successfully:(BOOL)ok{
 if(finished==player){player.currentTime=0;[self setNeedsDisplay:YES];}
}
-(void)toggle{
 if(!player)return;
 if(player.isPlaying)[player pause];
 else if(![player play])NSBeep();
 [self setNeedsDisplay:YES];
}
-(void)listen:(BOOL)output{
 NSURL *url=output?result:source;if(!url)return;
 if(player&&output==listeningToResult)return;
 NSError *error=nil;
 AVAudioPlayer *next=[[AVAudioPlayer alloc]initWithContentsOfURL:url error:&error];
 if(!next){if(error)[NSApp presentError:error];return;}
 BOOL resume=player.isPlaying;
 if(player)playheads[listeningToResult?1:0]=player.currentTime;
 [player stop];
 player=next;player.delegate=self;listeningToResult=output;
 player.currentTime=playheads[output?1:0];
#ifdef INTEGRATION
 player.volume=0;
#endif
 if(resume)[player play];
 [self setNeedsDisplay:YES];
}
-(BOOL)loadURL:(NSURL*)url{
 Input input;
 if(!input.openFile(url.fileSystemRepresentation)){
  [NSApp presentError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadCorruptFileError userInfo:@{NSURLErrorKey:url,NSLocalizedDescriptionKey:@"macOS could not decode this audio file."}]];return NO;
 }
 [player stop];player=nil;[self clearResult];
 playheads[0]=0;source=url;rate=input.rate;listeningToResult=NO;
 [self listen:NO];[self setNeedsDisplay:YES];return YES;
}
-(void)load:(id)sender{
 if(page!=Main)return;
 NSOpenPanel *open=[NSOpenPanel openPanel];open.allowsMultipleSelection=NO;
 if([open runModal]==NSModalResponseOK)[self loadURL:open.URL];
}
-(BOOL)exportTo:(NSURL*)url{
 if(!result)return NO;
 struct stat a,b;
 if(!stat(source.fileSystemRepresentation,&a)&&!stat(url.fileSystemRepresentation,&b)&&a.st_dev==b.st_dev&&a.st_ino==b.st_ino){
  [NSApp presentError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteFileExistsError userInfo:@{NSLocalizedDescriptionKey:@"Choose a different name to keep the input file intact."}]];return NO;
 }
 NSURL *temp=[url.URLByDeletingLastPathComponent URLByAppendingPathComponent:[@"." stringByAppendingString:NSUUID.UUID.UUIDString]];
 NSError *error=nil;
 if(![NSFileManager.defaultManager copyItemAtURL:result toURL:temp error:&error]){
  [NSApp presentError:error];return NO;
 }
 if(rename(temp.fileSystemRepresentation,url.fileSystemRepresentation)){
  error=[NSError errorWithDomain:NSPOSIXErrorDomain code:errno userInfo:@{NSURLErrorKey:url}];
  unlink(temp.fileSystemRepresentation);[NSApp presentError:error];return NO;
 }
 saved=YES;[self setNeedsDisplay:YES];return YES;
}
-(void)save:(id)sender{
 if(page!=Main||!result)return;
 NSSavePanel *save=[NSSavePanel savePanel];save.title=@"Thonk Outputfile:";
 save.nameFieldStringValue=outputName;
 if([save runModal]==NSModalResponseOK)[self exportTo:save.URL];
}
-(BOOL)validateMenuItem:(NSMenuItem*)item{
 if(item.action==@selector(save:))return page==Main&&result;
 if(item.action==@selector(load:)||item.action==@selector(about:))return page==Main;
 return YES;
}
-(void)begin{
 if(running||!source)return;
 auto input=std::make_shared<Input>();
 if(!input->openFile(source.fileSystemRepresentation)){
  [NSApp presentError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadUnknownError userInfo:@{NSURLErrorKey:source}]];return;
 }
 [player pause];rate=input->rate;
 NSInteger index=selected;
 NSString *name=[NSString stringWithFormat:@"%@-%@.aiff",source.lastPathComponent.stringByDeletingPathExtension,info[@"labels"][index]];
 NSString *oldName=outputName;outputName=name;
 progress.stop=false;progress.position=0;progress.source=0;progress.length=0;progress.pitch=1;
 running=YES;[self show:Console];
 NSURL *temp=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingPathExtension:@"aiff"]]];
 dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
  @autoreleasepool{
   int frames=-1;
   try{
    Engine engine(*input,self->progress);
    frames=engine.render((int)index,temp.fileSystemRepresentation);
   }catch(const std::exception&ex){NSLog(@"%s",ex.what());}
   dispatch_async(dispatch_get_main_queue(),^{
    self->running=NO;
    if(frames>0){
     [self->player stop];self->player=nil;
     [self clearResult];self->result=temp;
     [self listen:YES];
    }else{
     self->outputName=oldName;unlink(temp.fileSystemRepresentation);
    }
    [self show:Main];
    if(frames<0)[NSApp presentError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteUnknownError userInfo:@{NSLocalizedDescriptionKey:@"Could not render the audio. Check the input file and available disk space."}]];
   });
  }
 });
}
-(void)applicationDidFinishLaunching:(NSNotification*)note{
 info=[NSDictionary dictionaryWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"Score" ofType:@"plist"]];
 pictures=[NSMutableDictionary dictionary];
 NSMenu *bar=[NSMenu new];
 for(NSString *name in @[@"thOnk_0+2",@"File",@"Edit"]){
  NSMenu *sub=[[NSMenu alloc]initWithTitle:name];
  [bar addItemWithTitle:name action:nil keyEquivalent:@""].submenu=sub;
  if([name isEqual:@"Edit"]){
   [sub addItemWithTitle:@"Undo" action:@selector(undo:) keyEquivalent:@"z"];
   [sub addItem:NSMenuItem.separatorItem];
   [sub addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@"x"];
   [sub addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
   [sub addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
  }else if([name isEqual:@"File"]){
   [sub addItemWithTitle:@"Load…" action:@selector(load:) keyEquivalent:@"o"].target=self;
   [sub addItemWithTitle:@"Save…" action:@selector(save:) keyEquivalent:@"s"].target=self;
   [sub addItem:NSMenuItem.separatorItem];
   [sub addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"];
  }
  else [sub addItemWithTitle:@"About ThOnk_0+2" action:@selector(about:) keyEquivalent:@""].target=self;
 }
 NSApp.mainMenu=bar;
 panel=[[Panel alloc]initWithContentRect:NSMakeRect(0,0,416,278) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
 panel.contentView=self;panel.hasShadow=YES;panel.releasedWhenClosed=NO;
 [self show:Main];[panel center];[panel makeKeyAndOrderFront:nil];[NSApp activateIgnoringOtherApps:YES];
 timer=[NSTimer scheduledTimerWithTimeInterval:1./20 repeats:YES block:^(NSTimer*t){
  if(self->running||self->player.isPlaying)[self setNeedsDisplay:YES];
 }];
#ifdef INTEGRATION
 if([self enabled:Play]||[self enabled:Save]||![self enabled:ThonkButton]||![self enabled:Load])abort();
 [self about:nil];if(page!=About)abort();[self show:Main];
 if(![self loadURL:[NSURL fileURLWithPath:@(getenv("TH_INPUT"))]]||!player||result)abort();
 selected=7;[self begin];
 __block int stage=0, ticks=0;
 [NSTimer scheduledTimerWithTimeInterval:0.05 repeats:YES block:^(NSTimer *t){
  if(++ticks%100==0)NSLog(@"test stage %d running %d player %d time %.3f",stage,self->running,self->player.isPlaying,self->player.currentTime);
  if(ticks>1200)abort();
  if(self->running){
   if(stage==2&&self->progress.position>self->rate)self->progress.stop=true;
   return;
  }
  if(!self->result||!self->listeningToResult||!self->player)abort();
  if(stage==0){
   if(fabs(self->player.duration-60)>.01)abort();
   if(!getenv("TH_OFFLINE"))[self toggle];
   stage=1;
  }else if(stage==1){
   if(!getenv("TH_OFFLINE")){
    if(self->player.currentTime<.15)return;
    [self toggle];if(self->player.isPlaying)abort();
    NSLog(@"Playback and pause passed");
   }
   self->player.currentTime=30;
   if(fabs(self->player.currentTime-30)>.1)abort();
   [self listen:NO];if(self->listeningToResult)abort();
   [self listen:YES];if(!self->listeningToResult||fabs(self->player.currentTime-30)>.1)abort();
   NSURL *url=[NSURL fileURLWithPath:@(getenv("TH_OUTPUT"))];
   if(![self exportTo:url]||![NSFileManager.defaultManager contentsEqualAtPath:url.path andPath:self->result.path])abort();
   NSLog(@"Seek, source switching, exact save passed");
   self->selected=0;stage=2;[self begin];
  }else{
   if(self->player.duration>=1200||self->player.duration<1||self->saved)abort();
   NSLog(@"Repeat render and early Stop passed, result %.2f seconds",self->player.duration);
   NSURL *second=[NSURL fileURLWithPath:@(getenv("TH_OUTPUT"))];
   if(![self enabled:Load]||![self loadURL:second]||self->result||self->listeningToResult||
      !self->player||fabs(self->player.duration-60)>.01||[self enabled:Save])abort();
   NSLog(@"Reload after rendering passed");
   [t invalidate];[NSApp terminate:nil];
  }
 }];
#endif
#ifdef SNAPSHOT
 for(int i=0;i<6;i++){
  if(i==4)selected=6;
  if(i==3){
   source=[NSURL fileURLWithPath:@"/tmp/Thonk24Test.wav"];
   result=[NSURL fileURLWithPath:@"/tmp/ThonkAuditionTest.aiff"];selected=7;
   [self listen:YES];player.currentTime=24.5;
  }
  outputName=@"Thonk24Test-Plain str. to 1.aiff";rate=48000;[self show:i>=3?Main:(Page)i];if(i==5)pressed=Play;[self display];
  NSBitmapImageRep *rep=[self bitmapImageRepForCachingDisplayInRect:self.bounds];
  [self cacheDisplayInRect:self.bounds toBitmapImageRep:rep];
  [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]writeToFile:[NSString stringWithFormat:@"/tmp/Thonk%d.png",i] atomically:YES];
 }
 result=nil;[NSApp terminate:nil];
#endif
}
@end
int main(){@autoreleasepool{
 NSApplication *app=NSApplication.sharedApplication;
 [app setActivationPolicy:NSApplicationActivationPolicyRegular];
 __attribute__((objc_precise_lifetime)) Thonk *delegate=[[Thonk alloc]initWithFrame:NSMakeRect(0,0,416,278)];
 app.delegate=delegate;[app run];(void)delegate;
}return 0;}
