#include <capstone/capstone.h>
#include <stdio.h>
int main(){unsigned char b[60000];fread(b,1,sizeof b,stdin);csh h;cs_open(CS_ARCH_PPC,CS_MODE_32|CS_MODE_BIG_ENDIAN,&h);for(int i=0x710;i<0xc5d0;i+=4){cs_insn*x;if(cs_disasm(h,b+i,4,i,1,&x)){printf("%04x %s %s\n",i,x->mnemonic,x->op_str);cs_free(x,1);}}}
