import tempfile,subprocess,struct,concurrent.futures,os
def test(i):
 with tempfile.TemporaryDirectory() as t:
  name=t+'/out.aif'
  subprocess.run(['/tmp/thtest','/tmp/th.aif',str(i),name],check=True,timeout=240)
  n=os.stat(name).st_size
  with open(name,'rb') as f:
   h=f.read(54);frames=struct.unpack_from('>I',h,22)[0]
   assert h[20:22]==b'\0\2' and n==frames*4+54
   if i!=11:assert frames==44100*([1200]*5+[60,300,60,300,1200,1200])[i]
   active=stereo=0
   for j in range(100):
    f.seek(54+(frames*j//100)*4);a=struct.unpack('>2048h',f.read(4096));active+=any(a);stereo+=a[::2]!=a[1::2]
   print(i,'active',active,'stereo',stereo,flush=True)
   assert active and stereo
with concurrent.futures.ThreadPoolExecutor(3) as pool:list(pool.map(test,range(12)))
