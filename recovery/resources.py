import struct,pathlib
b=next(pathlib.Path('original').glob('*ƒ/thOnk*')).joinpath('..namedfork/rsrc').read_bytes()
u=lambda i:struct.unpack_from('>H',b,i)[0]
l=lambda i:struct.unpack_from('>I',b,i)[0]
m=l(4);t=m+u(m+24)
out=pathlib.Path('res');out.mkdir(exist_ok=True)
for i in range(u(t)+1):
 p=t+2+i*8;typ=b[p:p+4].decode('macroman');print(typ,end=' ')
 for j in range(u(p+4)+1):
  q=t+u(p+6)+12*j;k=l(0)+(l(q+4)&0xffffff);d=b[k+4:k+4+l(k)];name=str(u(q));print(name,len(d),end=';')
  (out/(typ.strip()+name)).write_bytes((bytes(512) if typ=='PICT' else b'')+d)
 print()
