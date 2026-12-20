#pragma once
#include <AudioToolbox/AudioToolbox.h>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <vector>
#include <stdexcept>
#include <memory>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/mman.h>
#include <fcntl.h>

namespace thonk {
using U=uint32_t;
template<class T> T readBE(const void*p){
 T t; std::reverse_copy((const uint8_t*)p,(const uint8_t*)p+sizeof t,(uint8_t*)&t); return t;
}
template<class T> void writeBE(void*p,T v){
 std::reverse_copy((uint8_t*)&v,(uint8_t*)&v+sizeof v,(uint8_t*)p);
}
struct Input {
 ExtAudioFileRef reader=nullptr;
 FILE *scratch=nullptr;
 float *samples=nullptr;
 int frames=0;double rate=0;U channels=0;
 uint8_t extended[10]={};
 struct stat identity{};
 ~Input(){
  if(samples)munmap(samples,size_t(frames)*sizeof(float));
  if(scratch)fclose(scratch);
  if(reader)ExtAudioFileDispose(reader);
 }
 bool openFile(const char*path){
  if(stat(path,&identity)||!S_ISREG(identity.st_mode))return false;
  auto url=CFURLCreateFromFileSystemRepresentation(nullptr,(const UInt8*)path,strlen(path),false);
  if(!url)return false;
  OSStatus result=ExtAudioFileOpenURL(url,&reader);CFRelease(url);
  if(result)return false;
  AudioStreamBasicDescription src={};UInt32 size=sizeof src;
  if(ExtAudioFileGetProperty(reader,kExtAudioFileProperty_FileDataFormat,&size,&src))return false;
  rate=src.mSampleRate;channels=src.mChannelsPerFrame;
  if(!(rate>=1&&rate<890000)||!channels||channels>128)return false;
  int exponent;
  double fraction=frexp(rate,&exponent);
  writeBE<uint16_t>(extended,exponent+16382);
  writeBE<uint64_t>(extended+2,uint64_t(ldexp(fraction,64)));
  AudioStreamBasicDescription pcm={rate,kAudioFormatLinearPCM,kAudioFormatFlagsNativeFloatPacked,
    4*channels,1,4*channels,channels,32,0};
  return !ExtAudioFileSetProperty(reader,kExtAudioFileProperty_ClientDataFormat,sizeof pcm,&pcm);
 }
 // Decode on the render worker. The anonymous backing file keeps RAM bounded.
 bool decode(std::atomic<bool>&stop,std::atomic<bool>&pause){
  scratch=tmpfile();if(!scratch)return false;
  constexpr U block=8192;
  std::vector<float> buffer(block*channels);
  while(!stop){
   while(pause&&!stop)usleep(10000);
   U count=block;
   AudioBufferList list={1,{{channels,U(buffer.size()*sizeof(float)),buffer.data()}}};
   if(ExtAudioFileRead(reader,&count,&list))return false;
   if(!count)break;
   if(count>U(INT_MAX-frames))return false;
   for(U i=0;i<count;i++){
    double sum=0;
    for(U ch=0;ch<channels;ch++)sum+=buffer[i*channels+ch];
    double v=sum/channels;
    buffer[i]=std::isfinite(v)?std::clamp(v,-1.,1.-1./16777216.)*32768.:0;
   }
   if(fwrite(buffer.data(),sizeof(float),count,scratch)!=count)return false;
   frames+=count;
  }
  if(stop)return true;
  if(!frames||fflush(scratch))return false;
  void *mapped=mmap(nullptr,size_t(frames)*sizeof(float),PROT_READ,MAP_PRIVATE,fileno(scratch),0);
  if(mapped==MAP_FAILED)return false;
  samples=static_cast<float*>(mapped);
  return true;
 }
 double sample(int i)const{return i>=0&&i<frames?samples[i]:0;}
};
struct Progress {
 std::atomic<bool> stop{false},pause{false};
 std::atomic<int> position{0},source{0},length{0};
 std::atomic<double> pitch{1};
};
// Accumulate in 16-bit stereo, retaining the original wraparound behavior.
struct Output {
 FILE *file=nullptr;
 static constexpr int capacity=1<<20;
 std::vector<uint16_t> buf=std::vector<uint16_t>(capacity*2);
 int start=0,end=0,used=0;
 ~Output(){if(file)fclose(file);}
 void header(Input& in){
  unsigned char h[54]="FORM    AIFFCOMM    ";
  writeBE<U>(h+4,46+4*end);writeBE<U>(h+16,18);h[21]=2;
  writeBE<U>(h+22,end);h[27]=16;memcpy(h+28,in.extended,10);
  memcpy(h+38,"SSND",4);writeBE<U>(h+42,8+4*end);
  if(fseeko(file,0,SEEK_SET)||fwrite(h,1,54,file)!=54||fflush(file))throw std::runtime_error("AIFF header");
 }
 void flush(){
  if(!used)return;
  for(int i=0;i<2*used;i++)buf[i]=__builtin_bswap16(buf[i]);
  if(fseeko(file,54+4LL*start,SEEK_SET)||fwrite(buf.data(),4,used,file)!=size_t(used)||fflush(file))throw std::runtime_error("AIFF write");
  used=0;
 }
 uint16_t* region(int pos,int n){
  if(pos<start||pos+n>start+capacity){
   flush();start=std::max(0,pos-32768);std::fill(buf.begin(),buf.end(),0);
   int count=std::clamp(end-start,0,capacity);
   if(count){
    if(fseeko(file,54+4LL*start,SEEK_SET)||fread(buf.data(),4,count,file)!=size_t(count))throw std::runtime_error("AIFF read");
    for(int i=0;i<count*2;i++)buf[i]=__builtin_bswap16(buf[i]);
   }
  }
  end=std::max(end,pos+n);used=std::max(used,pos+n-start);
  return buf.data()+2*(pos-start);
 }
};
class Engine {
 Input &in;Progress &progress;Output out;
 U r[32]={},heap=65536,seed;double f[32]={};
 std::vector<uint8_t> mem=std::vector<uint8_t>(16<<20);
 int target,attack[1000],decay[1000];
 uint8_t *at(U x){if(x>mem.size()-8)throw std::runtime_error("Score bounds");return mem.data()+x;}
 U W(U x){return readBE<U>(at(x));}
 double D(U x){return readBE<double>(at(x));}
 float F(U x){return readBE<float>(at(x));}
 int H(U x){return readBE<int16_t>(at(x));}
 U B(U x){return *at(x);}
 void sw(U x,U v){writeBE(at(x),v);}
 void sd(U x,double v){writeBE(at(x),v);}
 void sh(U x,uint16_t v){writeBE(at(x),v);}
 void sb(U x,uint8_t v){*at(x)=v;}
 static double integerBits(double v){
  uint64_t bits=uint32_t(v>=INT32_MAX?INT32_MAX:v>INT32_MIN?int32_t(v):INT32_MIN);
  double value;memcpy(&value,&bits,8);return value;
 }
 U allocate(U n){
  if(n==68)return 8192; // reusable PutGrain record
  if(n>mem.size()-heap)throw std::runtime_error("Score allocation");
  heap+=n;return heap-n;
 }
 U random16(){seed=uint64_t(seed)*16807%2147483647;return (seed&65535)==32768?0:seed&65535;}
 int mix(U g){
  while(progress.pause&&!progress.stop)usleep(10000);
  if(progress.stop)return 1;
  int pos=std::max(0,int(W(g+56))),len=std::clamp(int(W(g)),0,441000);
  if(pos>=target||!len)return 0;
  double a=std::clamp(D(g+4),0.,1.),d=std::clamp(D(g+12),0.,1.-a);
  double gain=std::clamp(D(g+20),0.,10000.),pitch=std::clamp(D(g+28),.00001,10000.);
  double pan=std::clamp(D(g+36),0.,2.)*.5;
  if(!std::isfinite(a+d+gain+pitch+pan))return 0;
  int source=std::clamp(int(W(g+48)),0,std::max(0,in.frames-int(std::min(double(in.frames),len*pitch))));
  int na=int(a*len),nd=int(d*len),count=std::min(len,target-pos);
  double left=sqrt(1-pan),right=sqrt(pan),cursor=0,ea=0,ed=0;
  double da=1000./std::max(1,na),dd=1000./std::max(1,nd);
  auto dest=out.region(pos,count);
  for(int i=0;i<count;i++,cursor+=pitch){
   double env=1;
   if(i<na){env=attack[std::min(999,int(ea))]/32767.;ea+=da;}
   else if(i>=len-nd){env=decay[std::min(999,int(ed))]/32767.;ed+=dd;}
   double x=source+cursor;
   if(x>=in.frames)break;
   int k=int(x);double v=in.sample(k);
   if(pitch!=1)v=fma(cursor-int(cursor),in.sample(k+1)-v,v);
   int16_t sample=int(v*(env*gain));
   dest[2*i]+=int(sample*left);dest[2*i+1]+=int(sample*right);
  }
  progress.position=pos;progress.source=source;progress.length=len;progress.pitch=pitch;
  return 0;
 }
 // During playback the lists are immutable. Resume strictly before
 // the query time to preserve the original tie ordering at breakpoints.
 bool reading=false;
 struct Cursor {U head,node;} cache[128]={};
 U resume(U head,double time){
  auto c=cache[(head>>3)%128];
  return c.head==head && c.node && D(c.node)<time ? c.node : head;
 }
 void remember(U head,U node){cache[(head>>3)%128]={head,node};}
 #include "scores.inc"
public:
 Engine(Input&i,Progress&p):in(i),progress(p),seed(1+arc4random_uniform(2147483646)){
  r[1]=60000;r[2]=16384;
  memcpy(at(r[2]),initial,sizeof initial);

  for(int j=0;j<1000;j++){
   double c=cos(j/1000.*D(r[2]+0x7f0));
   attack[j]=int(fma(-16384.,c,16384.));decay[j]=int(fma(16383.,c,16384.));
  }
 }
 int render(int index,const char*path){
  if(!in.decode(progress.stop,progress.pause))throw std::runtime_error("Decode audio");
  if(progress.stop)return 0;
  writeBE<float>(at(r[2]+0x17a0),in.rate);sw(r[2]+0x17a8,in.frames);
  sd(r[2]+0x1790,float(in.frames)/float(in.rate));
  if(index==11)index=arc4random_uniform(11);
  target=llround(in.rate*((index==5||index==7)?60:(index==6||index==8)?300:1200));
  sub5ddc();sub5c34();
  out.file=fopen(path,"w+b");if(!out.file)throw std::runtime_error("Create output");
  out.header(in);score(index);out.flush();
  if(!progress.stop)out.end=target;
  if(ftruncate(fileno(out.file),54+4LL*out.end))throw std::runtime_error("Finalize output");
  out.header(in);return out.end;
 }
};
}
