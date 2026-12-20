import plistlib,subprocess,itertools
from pathlib import Path
data=Path('data').read_bytes()
def line(offset):return data[offset+1:offset+1+data[offset]].decode('macroman')
menu=Path('res/MENU1000').read_bytes();i=28;names=[]
while menu[i]:
 n=menu[i];s=menu[i+1:i+n+1].decode('macroman');i+=n+5
 if s!='-':names.append(s)
offsets=[(0x914,0x963),(0x9a6,0x9f2),(0xa3a,0xa82),(0xac3,0xb09),(0xb30,0xb77),(0xbb8,0xbf9),(0xc3c,0xbf9),(0xc7e,0xcca),(0xd08,0xcca),(0xd57,0xd9c),(0xdc6,0xdeb),(0xe3b,0xe55)]
labels=data[0x7f8:0x880].decode().strip('\0').split('\0');labels.insert(4,'Dis')
intro=Path('res/PICT8571').read_bytes()[-292:].split(b'\0*')[1:]
info=dict(names=names,labels=labels,lines=[[line(a),line(b)] for a,b in offsets],intro=[s[2:2+s[1]].decode('macroman') for s in intro])
print(info)
Path('art/Score.plist').write_bytes(plistlib.dumps(info))
palette=list(itertools.product(range(255,-1,-51),repeat=3))[:-1]
for mask in [4,2,1,7]:
 for v in range(238,0,-17):
  if v%51:palette.append(tuple(v if mask&k else 0 for k in [4,2,1]))
palette.append((0,0,0))
mask=Path('res/ICN#128').read_bytes()[128:]
rgba=b''.join(bytes((*palette[v],255 if mask[j//8]&(128>>(j%8)) else 0)) for j,v in enumerate(Path('res/icl8128').read_bytes()))
folder=Path('tmp.iconset');folder.mkdir(exist_ok=True)
for n in [16,32,128,256,512]:
 for scale in [1,2]:
  name=folder/('icon_%dx%d%s.png'%(n,n,'@2x' if scale==2 else ''))
  subprocess.run(['magick','-size','32x32','-depth','8','rgba:-','-sample',str(n*scale)+'x',str(name)],input=rgba,check=True)
import struct
def chunk(kind,b):return kind.encode()+struct.pack('>I',8+len(b))+b
Path('art/Thonk.icns').write_bytes(chunk('icns',b''.join(chunk(k,(folder/f'icon_{n}x{n}{s}.png').read_bytes()) for n,k,s in [(16,'icp4',''),(32,'icp5',''),(32,'icp6','@2x'),(128,'ic07',''),(256,'ic08',''),(512,'ic09',''),(512,'ic10','@2x')])))
