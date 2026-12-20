import struct,math,wave,subprocess,tempfile,os
with tempfile.TemporaryDirectory() as t:
 src=t+'/24.wav'
 with wave.open(src,'wb') as f:
  f.setparams((2,3,48000,0,'NONE','not compressed'))
  f.writeframes(b''.join(b'\0\0\0'+int(6500000*math.sin(i*.077)).to_bytes(3,'little',signed=True) for i in range(96000)))
 files=[src]
 for ext,fmt,d in [('aiff','AIFF','BEI24'),('wav','WAVE','LEF32'),('m4a','m4af','aac '),('flac','flac','flac')]:
  out=t+'/converted.'+ext
  if ext in ('m4a','flac'):subprocess.run(['ffmpeg','-loglevel','error','-i',src,out],check=True)
  else:subprocess.run(['afconvert','-f',fmt,'-d',d,src,out],check=True)
  files.append(out)
 for path in files:
  dest=t+'/render.aiff'
  args=['/tmp/thtest',path,'7',dest]
  if path==src:args=['arch','-x86_64']+args
  subprocess.run(args,check=True)
  with open(dest,'rb') as f:
   h=f.read(54);assert h[:4]==b'FORM' and h[20:28]==struct.pack('>HIH',2,48000*60,16)
   assert h[28:38]==struct.pack('>HQ',16398,48000<<48)
   f.seek(48000*30*4);a=struct.unpack('>4096h',f.read(8192))
   print(path,max(a),min(a));assert any(a[::2]) and any(a[1::2])
