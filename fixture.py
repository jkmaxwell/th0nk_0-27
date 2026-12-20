import math,struct
with open('/tmp/th.aif','wb') as f:
 n=44100*5
 f.write(struct.pack('>4sI8sIHIHHQ4sIII',b'FORM',46+n*2,b'AIFFCOMM',18,1,n,16,16398,44100<<48,b'SSND',8+2*n,0,0))
 f.write(struct.pack('>'+str(n)+'h',*(int(7500*math.sin(.03*i+.0000002*i*i)) for i in range(n))))
