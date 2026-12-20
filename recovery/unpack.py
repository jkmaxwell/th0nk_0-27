from pathlib import Path
import struct
b=Path('original/2').read_bytes(); i=0xc5d0; d=bytearray()
def take(n):
 global i
 i+=n
 return b[i-n:i]
def count():
 n=0
 while True:
  c=take(1)[0];n=n*128+(c&127)
  if c<128:return n
while i<len(b):
 op,n=divmod(take(1)[0],32);n=n or count()
 if op==0:d+=bytes(n)
 elif op==1:d+=take(n)
 elif op==2:
  k=count();d+=take(n)*(k+1)
 elif op in (3,4):
  size=count();k=count();pat=take(n) if op==3 else bytes(n)
  for _ in range(k):d+=pat+take(size)
  d+=pat
 else:raise ValueError
assert len(d)==0x1508
Path('data').write_bytes(d)
if __name__=='__main__':
 for p in [0x418,0x428,0x430,0x438,0x440,0x540,0x550,0x558,0x560,0x568,0x570,0x578,0x590,0x7e0]:print(hex(p),struct.unpack_from('>d',d,p)[0])
 for j in range(103):
  o=struct.unpack_from('>I',b,0xe8+4*j)[0]&0xffffff;print(hex(j*4),b[0x2b4+o:].split(b'\0')[0].decode(),end=' ')
