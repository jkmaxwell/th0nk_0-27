#include "Engine.hpp"
using namespace thonk;
int main(int argc,char**argv){
 Input input;if(argc<4||!input.openFile(argv[1]))return 2;
 int i=atoi(argv[2]);Progress p;
 Engine engine(input,p);
 int frames=engine.render(i,argv[3]);
 fprintf(stderr,"%d frames %d position %d source %d length %d pitch %g\n",i,frames,int(p.position),int(p.source),int(p.length),double(p.pitch));
}
