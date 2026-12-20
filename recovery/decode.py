from pathlib import Path
s=(Path.home()/'Downloads/thonk_02.sit_.hqx').read_bytes().split(b':')[1]
a=b"""!"#$%&'()*+,-012345689@ABCDEFGHIJKLMNPQRSTUVXYZ[`abcdefhijklmpqr"""
b=bytearray();x=n=0;r=False
for c in b''.join(s.split()):
 x=(x<<6)|a.index(c);n+=6
 if n>=8:
  n-=8;v=x>>n;x&=(1<<n)-1
  if r:
   if v:b.extend([b[-1]]*(v-1))
   else:b.append(144)
   r=False
  elif v==144:r=True
  else:b.append(v)
p=b[0]+22
print(b[:p+120]);Path('original/Thonk.sit').write_bytes(b[p:p+int.from_bytes(b[p-10:p-6],'big')])
