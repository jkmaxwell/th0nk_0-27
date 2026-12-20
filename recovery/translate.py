from unpack import *
import re
ops={}
for line in open('ppc'):
 a,m,s=line.rstrip('\n').split(' ',2);ops[int(a,16)]=(m,s.split(', '))
for i in range(0x710,0xc5d0,4):
 x=int.from_bytes(b[i:i+4],'big')
 if x&0xfc0007ff==0xfc000040:ops[i]=('fcmpu',['cr0','f%d'%(x>>16&31),'f%d'%(x>>11&31)])
roots=[0x5ddc,0x5c34,0x809c,0x7640,0x9188,0x8b3c,0x71ac,0x94ec,0x9778,0x9a00,0x9ba4,0x7b58,0x85ac]
funcs={};ext=set()
def trace(start):
 if start in funcs:return
 if start>=0xa000 or start in [0x28cc,0x4710]:ext.add(start);return
 seen=funcs[start]=set();todo=[start]
 while todo:
  i=todo.pop()
  if i in seen:continue
  seen.add(i)
  if i not in ops:print('missing',hex(i),b[i:i+4].hex());continue
  m,args=ops[i]
  if m=='bl':trace(int(args[0],0))
  elif m.startswith('b') and m!='blr':todo.append(int(args[-1],0))
  if m not in ('blr','b'):todo.append(i+4)
for r in roots:trace(r)
print(*map(hex,ext));print(*sorted({ops[i][0] for s in funcs.values() for i in s if i in ops}))
# Compile only the reachable score, interpolation and scheduling functions.
calls={0xc31c:'r[3]=random16()',0xc2d4:'r[3]=allocate(r[3])',0xc364:'r[3]=0',0xc034:'r[3]=0',0xc274:'f[1]=log(f[1])',0xc334:'f[1]=exp(f[1])',0xc154:'f[1]=pow(f[1],f[2])',0xc34c:'f[1]=ceil(f[1])',0x4710:'r[3]=mix(r[3])'}
def emit(i):
 m,args=ops[i];a,b,c,e=(args+['']*4)[:4]
 if m in ['mflr','mtlr','nop','addze'] or a=='r2' and m=='lwz':return ''
 if m=='blr':return 'return'
 if m=='bl':
  x=int(a,0)
  return calls.get(x,'' if x in ext else 'sub%x()'%x)
 if m.startswith('b'):
  cond={'b':'','bdnz':'if(--ctr)','blt':'if(cc<0)','bgt':'if(cc>0)','ble':'if(cc<=0)','bge':'if(cc>=0)','beq':'if(!cc)','bne':'if(cc)'}[m]
  return cond+'goto L%x'%int(args[-1],0)
 if m=='cror':return 'if(cc%s0)cc=0'%('>' if b=='cr0gt' else '<')
 if m=='mtctr':return 'ctr='+a
 if m=='fcmpu':return f'cc=({b}>{c})-({b}<{c})'
 if m.startswith('cmp'):
  cast='(int32_t)' if 'l' not in m else '(uint32_t)'
  return f'cc=({cast}{a}>{cast}{b})-({cast}{a}<{cast}{b})'
 if '(' in b:
  off,base=b[:-1].split('(');addr=base+'+'+off
  if m in ['lmw','stmw']:
   return 'for(int j=%s;j<32;j++)'%a[1:]+('r[j]=W('+addr+'+4*(j-'+a[1:]+'))' if m=='lmw' else 'sw('+addr+'+4*(j-'+a[1:]+'),r[j])')
  if m.startswith('st'):s={'stfd':'sd','stw':'sw','stwu':'sw','sth':'sh','stb':'sb'}[m]+f'({addr},{a})'
  else:s=a+'='+{'lwz':'W','lwzu':'W','lfd':'D','lfs':'F','lbz':'B','lha':'H'}[m]+f'({addr})'
  return s+(f';{base}+={off}' if m.endswith('u') else '')
 if m in ('fmadd','fmadds','fmsub'):return a+'='+('(float)' if m=='fmadds' else '')+f'fma({b},{c},'+('-' if m=='fmsub' else '')+e+')'
 for op,sign in [('fadd','+'),('fsub','-'),('fmul','*'),('fdiv','/')]:
  if m.startswith(op):return a+'='+('(float)' if m.endswith('s') else '')+f'({b}{sign}{c})'
 return a+'='+dict(li=b,mr=b,fmr=b,lis=f'(uint32_t){b}<<16',addi=b+'+'+c,add=b+'+'+c,extsh='(int16_t)'+b,xoris=b+'^((uint32_t)'+c+'<<16)',mullw=b+'*'+c,divw=f'((int32_t){b}/(int32_t){c})',slwi=b+'<<'+c,clrlwi=b+'&(UINT32_MAX>>'+c+')',srawi=f'(int32_t){b}/(1<<{c})',subfc=c+'-'+b,subfic=c+'-'+b,lfsx=f'F({b}+{c})',frsp='(float)'+b,fneg='-'+b,fctiwz='integerBits('+b+')')[m]
with open('scores.inc','w') as out:
 print('static constexpr unsigned char initial[]={'+','.join(map(str,d[:0xf20]))+'};',file=out)
 for x,seen in funcs.items():
  print('void sub%x(){int cc=0; unsigned ctr=0;'%x,file=out)
  targets={int(ops[j][1][-1],0) for j in seen if ops[j][0].startswith('b') and ops[j][0] not in ('blr','bl')}
  for j in sorted(seen):
   s=re.sub(r'\b([rf])(\d+)\b',r'\1[\2]',emit(j))
   if j in targets:print('L%x:;'%j,file=out)
   if j==0x6084:print('  reading=true;',file=out)
   if j in (0x55cc,0x56b8):print('  if(reading)r[3]=resume(r[3],f[1]);',file=out)
   if j in (0x5604,0x56f0):print('  if(reading)remember(%s,r[3]);'%('r[5]' if j==0x5604 else 'W(r[2]+0x17dc)'),file=out)
   if s:print('  '+s+';',file=out)
  print('}',file=out)
 print('void score(int index){switch(index){',file=out)
 for j,x in enumerate(roots[2:]):print('case %d:sub%x();break;'%(j,x),file=out)
 print('}}',file=out)
