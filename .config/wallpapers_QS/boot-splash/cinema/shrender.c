// shrender — малює шейдер у кадри без вікна (EGL). Кілька підкадрів на кадр: згладжування + розмиття руху, потім сяйво й тонова крива.
//   gcc -O2 -o shrender shrender.c -lEGL -lGLESv2 -lm
//   shrender scene.frag post.frag W H FPS T0 N SUB [shutter] > rgb24
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES3/gl31.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static char *rd(const char *p){FILE*f=fopen(p,"rb");if(!f){perror(p);exit(1);}fseek(f,0,2);long n=ftell(f);rewind(f);char*b=malloc(n+1);fread(b,1,n,f);b[n]=0;fclose(f);return b;}
static GLuint sh(GLenum t,const char*s){GLuint o=glCreateShader(t);glShaderSource(o,1,&s,0);glCompileShader(o);GLint k;glGetShaderiv(o,GL_COMPILE_STATUS,&k);if(!k){char l[4096];glGetShaderInfoLog(o,4096,0,l);fprintf(stderr,"%s\n",l);exit(1);}return o;}
static GLuint prog(const char*fs){const char*vs="#version 310 es\nvoid main(){vec2 p=vec2((gl_VertexID&1)*4-1,(gl_VertexID&2)*2-1);gl_Position=vec4(p,0,1);}";GLuint p=glCreateProgram();glAttachShader(p,sh(GL_VERTEX_SHADER,vs));glAttachShader(p,sh(GL_FRAGMENT_SHADER,fs));glLinkProgram(p);GLint k;glGetProgramiv(p,GL_LINK_STATUS,&k);if(!k){char l[4096];glGetProgramInfoLog(p,4096,0,l);fprintf(stderr,"%s\n",l);exit(1);}return p;}
static float hal(int i,int b){float f=1,r=0;while(i){f/=b;r+=f*(i%b);i/=b;}return r;}
int main(int c,char**a){
  if(c<9){fprintf(stderr,"args\n");return 2;}
  int W=atoi(a[3]),H=atoi(a[4]);float fps=atof(a[5]),t0=atof(a[6]);int N=atoi(a[7]),SUB=atoi(a[8]);float shut=c>9?atof(a[9]):0.5f;
  PFNEGLQUERYDEVICESEXTPROC qd=(void*)eglGetProcAddress("eglQueryDevicesEXT");PFNEGLGETPLATFORMDISPLAYEXTPROC gp=(void*)eglGetProcAddress("eglGetPlatformDisplayEXT");
  EGLDeviceEXT d[8];EGLint n=0;qd(8,d,&n);EGLDisplay D=0;EGLContext X=0;
  for(int i=0;i<n&&!X;i++){D=gp(EGL_PLATFORM_DEVICE_EXT,d[i],0);if(!D||!eglInitialize(D,0,0))continue;eglBindAPI(EGL_OPENGL_ES_API);EGLint ca[]={EGL_SURFACE_TYPE,EGL_PBUFFER_BIT,EGL_RENDERABLE_TYPE,EGL_OPENGL_ES3_BIT,EGL_NONE};EGLConfig cf;EGLint k=0;eglChooseConfig(D,ca,&cf,1,&k);EGLint xa[]={EGL_CONTEXT_MAJOR_VERSION,3,EGL_CONTEXT_MINOR_VERSION,1,EGL_NONE};if(k)X=eglCreateContext(D,cf,0,xa);}
  if(!X){fprintf(stderr,"no egl\n");return 1;}eglMakeCurrent(D,0,0,X);fprintf(stderr,"%s\n",glGetString(GL_RENDERER));
  GLuint v;glGenVertexArrays(1,&v);glBindVertexArray(v);GLuint P=prog(rd(a[1])),Q=prog(rd(a[2]));
  GLuint tx[2],fb[2];glGenTextures(2,tx);glGenFramebuffers(2,fb);int L=1;while((W>H?W:H)>>L)L++;
  for(int i=0;i<2;i++){glBindTexture(GL_TEXTURE_2D,tx[i]);glTexStorage2D(GL_TEXTURE_2D,i?1:L,i?GL_RGBA8:GL_RGBA16F,W,H);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,i?GL_LINEAR:GL_LINEAR_MIPMAP_LINEAR);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_S,GL_CLAMP_TO_EDGE);glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_WRAP_T,GL_CLAMP_TO_EDGE);glBindFramebuffer(GL_FRAMEBUFFER,fb[i]);glFramebufferTexture2D(GL_FRAMEBUFFER,GL_COLOR_ATTACHMENT0,GL_TEXTURE_2D,tx[i],0);}
  if(glCheckFramebufferStatus(GL_FRAMEBUFFER)!=GL_FRAMEBUFFER_COMPLETE){fprintf(stderr,"fbo\n");return 1;}
  unsigned char*b=malloc(W*H*4),*o=malloc(W*H*3);glViewport(0,0,W,H);
  for(int f=0;f<N;f++){float t=t0+f/fps;
    glBindFramebuffer(GL_FRAMEBUFFER,fb[0]);glClearColor(0,0,0,0);glClear(GL_COLOR_BUFFER_BIT);glEnable(GL_BLEND);glBlendFunc(GL_ONE,GL_ONE);glUseProgram(P);glUniform2f(glGetUniformLocation(P,"R"),W,H);glUniform1f(glGetUniformLocation(P,"W"),1.f/SUB);
    for(int s=0;s<SUB;s++){glUniform1f(glGetUniformLocation(P,"T"),t+shut*((s+hal(f*SUB+s+1,5))/SUB-.5f)/fps);glUniform2f(glGetUniformLocation(P,"J"),hal(s+1,2)-.5f,hal(s+1,3)-.5f);glDrawArrays(GL_TRIANGLES,0,3);glFinish();}
    glDisable(GL_BLEND);glBindTexture(GL_TEXTURE_2D,tx[0]);glGenerateMipmap(GL_TEXTURE_2D);
    glBindFramebuffer(GL_FRAMEBUFFER,fb[1]);glUseProgram(Q);glUniform2f(glGetUniformLocation(Q,"R"),W,H);glUniform1f(glGetUniformLocation(Q,"T"),t);glUniform1i(glGetUniformLocation(Q,"src"),0);glDrawArrays(GL_TRIANGLES,0,3);
    glReadPixels(0,0,W,H,GL_RGBA,GL_UNSIGNED_BYTE,b);
    for(int y=0;y<H;y++){unsigned char*s=b+(H-1-y)*W*4,*q=o+y*W*3;for(int x=0;x<W;x++){q[3*x]=s[4*x];q[3*x+1]=s[4*x+1];q[3*x+2]=s[4*x+2];}}
    fwrite(o,1,W*H*3,stdout);}
  return 0;}
