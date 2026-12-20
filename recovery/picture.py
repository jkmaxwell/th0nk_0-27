from pathlib import Path
import struct,subprocess
for p in Path('res').glob('PICT*'):
 b=p.read_bytes()
 j=b.find(b'\x00\x9a\x00\x00\x00\xff',512)
 if j<0:j=b.find(b'\x00\x9b\x00\x00\x00\xff',512)
 if j<0:continue
 u=lambda x:int.from_bytes(b[x:x+2],'big')
 rb=u(j+6)&16383;w=u(j+14)-u(j+10);h=u(j+12)-u(j+8)
 i=j+70
 if b[j+1]==155:i+=u(i)
 a=bytearray();unit=2 if u(j+18)==3 else 1
 for y in range(h):
  k=1 if rb<=250 else 2;end=i+k+int.from_bytes(b[i:i+k],'big');i+=k;row=bytearray()
  while i<end:
   n=b[i];i+=1
   if n<128:
    l=unit*(n+1);row+=b[i:i+l];i+=l
   elif n>128:row+=b[i:i+unit]*(257-n);i+=unit
  if unit==1:
   for x in range(w):a.extend(row[x::w][:3])
  else:
   for v, in struct.iter_unpack('>H',row):a.extend(((v>>s)&31)*255//31 for s in (10,5,0))
 print(p,w,h,len(a),len(b)-i)
 subprocess.run(['magick','-size',f'{w}x{h}','-depth','8','rgb:-','art/'+p.name+'.png'],input=a,check=True)
