// Real materials for the object themes. Each object is a height, a colour and a
// finish; one small room of lamps lights them all, so iron, blood, lacquer and
// water answer the same light. The same drawing makes the closed bar, the open
// bar and the page, because every shape is given its reach.
// Units are those of objects.js: the bar is 37 tall and x is 0 in the middle of the
// notch. On a lower menu bar the notch is wider than 185 units: uCam is half of it.
const Forge=(()=>{
const HEAD=`#version 300 es
precision highp float;
uniform vec2 uReach; uniform vec2 uSize; uniform float uScale,uT,uNear,uBat,uAlerts,uOpen,uMode,uHour,uTop,uCam,uBare; uniform sampler2D uTex;
out vec4 O;
struct M{float a;float h;vec3 c;float rough;float metal;vec3 glow;float coat;};
float hash(vec2 p){p=fract(p*vec2(.1031,.1030));p+=dot(p,p.yx+33.33);return fract((p.x+p.y)*p.x);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float s=0.,a=.5;for(int i=0;i<5;i++){s+=a*vn(p);p=mat2(1.6,1.2,-1.2,1.6)*p+7.3;a*=.5;}return s;}
float sat(float x){return clamp(x,0.,1.);}
float fb2(vec2 p){return .66*vn(p)+.34*vn(p*2.1+5.);}
float ss(float a,float b,float x){float t=clamp((x-a)/(b-a),0.,1.);return t*t*(3.-2.*t);}
float sq(float x){return x*x;}
float box(vec2 p,vec2 c,vec2 b,float r){vec2 d=abs(p-c)-b+r;return length(max(d,0.))+min(max(d.x,d.y),0.)-r;}
float seg(vec2 p,vec2 a,vec2 b){vec2 q=p-a,d=b-a;return length(q-d*sat(dot(q,d)/dot(d,d)));}
float cover(float d){return 1.-ss(-.45,.45,d);}
float bevel(float d,float w){float k=sat(-d/w);return w*(1.-(1.-k)*(1.-k))*.62;}
float tube(float y,float r){float k=y/r;return r*sqrt(max(0.,1.-k*k));}
M none(){return M(0.,0.,vec3(0),1.,0.,vec3(0),0.);}
M over(M b,M t){M m;m.a=t.a+b.a*(1.-t.a);m.h=mix(b.h,t.h,t.a);m.c=mix(b.c,t.c,t.a);m.rough=mix(b.rough,t.rough,t.a);m.metal=mix(b.metal,t.metal,t.a);m.glow=b.glow*(1.-t.a)+t.glow*t.a;m.coat=mix(b.coat,t.coat,t.a);return m;}
/* Wet blood: thick where it pools, dried to a dark rim where it thins. */
M blood(M m,float k,float thick){float a=ss(.0,.10,k),rim=1.-ss(.08,.3,k);
  m.h+=a*thick*ss(.0,.5,k);m.c=mix(m.c,mix(vec3(.30,.004,.006),vec3(.075,.004,.004),rim),a*.97);m.rough=mix(m.rough,mix(.09,.5,rim),a);m.metal*=1.-a;m.coat=mix(m.coat,1.-rim*.7,a);return m;}
/* A run of liquid: a thin trail with a heavy drop at its end. */
float run(vec2 p,float x,float top,float len,float w){float y=p.y-top,q=sat(y/max(len,.01)),d=abs(p.x-x-.5*sin(p.y*.35+x))-w*mix(1.1,.55,q);
  float t=(1.-ss(-w*.7,w*.5,d))*step(0.,y)*step(y,len),e=1.-length((p-vec2(x+.5*sin((top+len)*.35+x),top+len))/vec2(w*1.25,w*1.7));return max(t*.55,sat(e*1.4));}
`;
const TAIL=`
/* The room: nearly black, with a tall window, a long lamp above and a warm lamp behind. */
vec3 room(vec3 r,float k){
  float b=mix(.09,.66,k); vec3 c=mix(vec3(.030,.034,.042),vec3(.11,.095,.085),ss(-.6,.9,r.y));
  float lamp=ss(.62+b,.62-b*.4,abs(r.y+.62)*2.4)*ss(1.05+b,.8-b,abs(r.x));
  float w=ss(.27+b,.27-b*.3,abs(r.x+.52)),bars=mix(ss(.02,.06,abs(fract(r.x*5.)-.5)),1.,ss(.05,.3,k));
  c+=vec3(2.7,2.62,2.5)*lamp*(1.-k*.55);
  c+=vec3(1.5,1.85,2.5)*w*bars*ss(.35+b,-.2,r.y)*(1.-k*.6);
  c+=vec3(1.9,1.0,.5)*ss(.24+b,.24-b*.3,abs(r.x-.68))*(1.-k*.6)*.38;
  return c;
}
vec3 film(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
vec3 shade(M m,vec2 p,vec2 e){
  vec2 d=vec2(map(p+vec2(e.x,0)).h-map(p-vec2(e.x,0)).h,map(p+vec2(0,e.x)).h-map(p-vec2(0,e.x)).h)/(2.*e.x);
  vec3 n=normalize(vec3(-d*1.15,1.)),v=normalize(vec3(p.x*.0009,.12,1.)),r=reflect(-v,n);
  float nv=sat(dot(n,v)),f5=(1.-nv);f5=f5*f5*f5*f5*f5;
  vec3 F0=mix(vec3(.04),m.c,m.metal),F=F0+(max(vec3(1.-m.rough),F0)-F0)*f5;if(m.rough>.99)F=vec3(0);
  vec3 L=normalize(vec3(-.45,-.85,.62)),H=normalize(L+v);float nl=sat(dot(n,L)),nh=sat(dot(n,H)),a=max(.02,m.rough*m.rough),q=nh*nh*(a*a-1.)+1.;
  float D=a*a/(3.1416*q*q),G=1./(4.*mix(max(nl*nv,.05),1.,a));
  vec3 L2=normalize(vec3(.8,.3,.45));
  vec3 diff=m.c*(1.-m.metal)*(vec3(1.35,1.28,1.2)*nl+vec3(.5,.28,.16)*sat(dot(n,L2))+.16);
  float hollow=sat(1.-max(0.,(map(p+vec2(0,-2.6)).h-m.h))*.17); /* soft shadow from what stands above */
  vec3 c=diff+F*room(r,m.rough)+F*min(D*G,9.)*nl*1.2;
  c+=m.coat*(.028+.6*f5)*room(r,.16)+m.coat*pow(nh,420.)*2.6*nl;
  return c*hollow+m.glow;
}
void main(){
  vec2 px=vec2(gl_FragCoord.x,uSize.y-gl_FragCoord.y)/uScale,p=vec2(px.x-uReach.x-92.5,px.y+uTop);
  M m=map(p);vec3 c=m.a>.002?shade(m,p,vec2(.38)):m.glow;
  c=film(c*1.05)*calm(p);c=pow(c,vec3(1./2.2));c+=(hash(gl_FragCoord.xy)-.5)/140.;
  float a=max(m.a,sat(max(m.glow.r,max(m.glow.g,m.glow.b))*1.15)*(1.-m.a));
  O=vec4(c*mix(1.,1.,m.a),1.)*1.;O=vec4(clamp(c,0.,1.)*(m.a>.002?a:1.),a);if(m.a<=.002)O.rgb=min(O.rgb,vec3(1))*sat(a*1.6);
}`;

const parts={
/* Raw forged iron, taller than a man. Blood dries on it and runs along the edge. */
dragonslayer:`
M map(vec2 p){
  float L=-92.5-uReach.x,R=92.5+uReach.y,y=p.y-18.5,g0=L+3.,b0=L+94.;M m=none();
  /* grip: worn linen over a steel tang */
  if(p.x<b0){
    float w=p.x-g0,d=box(p,vec2(g0+36.,18.5),vec2(30.,6.6),2.5),turn=fract((w+y*.55)/6.8);
    float cloth=fbm(p*vec2(1.6,2.8)),stain=ss(.52,.75,fbm(p*.13+3.));
    M s=M(cover(d),tube(y,7.4)+1.5*ss(0.,.35,turn)*ss(1.,.82,turn)+cloth*.5,mix(vec3(.36,.29,.21),vec3(.12,.07,.05),stain*.8+.25*cloth),.9,0.,vec3(0),0.);
    m=over(m,s);
    float pd=box(p,vec2(g0+4.,18.5),vec2(5.,8.),2.);m=over(m,M(cover(pd),bevel(pd,3.)+2.+fbm(p*.9)*.5,vec3(.30,.30,.31),.42,1.,vec3(0),0.));
    float gd=box(p,vec2(b0-17.,18.5),vec2(16.,17.6),4.);
    M gm=M(cover(gd),bevel(gd,4.)+3.+fb2(p*.16)*1.5,vec3(.15,.15,.16)*(.65+.6*fbm(p*.8)),.46+.2*fbm(p*2.),1.,vec3(0),0.);
    for(int i=0;i<3;i++){float r=length(p-vec2(b0-17.,8.+float(i)*10.5));gm.h+=1.9*sqrt(max(0.,1.-r*r/9.));gm.c*=1.-.6*ss(3.9,3.,r)*ss(2.6,3.2,r);}
    m=over(m,blood(gm,ss(.56,.9,fbm(p*.16+9.)),1.1));
  }
  /* blade */
  float tip=R-34.,k=sat((p.x-tip)/34.),half_=18.6*(1.-k),nick=sq(ss(.62,1.,vn(vec2(p.x*.23,step(0.,y)*9.))))*4.2*ss(R-6.,R-40.,p.x);
  float d=max(abs(y)-half_+nick,max(b0-2.-p.x,p.x-R));
  if(d<1.){
    float edge=ss(9.4,8.4,-d),grain=vn(vec2(p.x*.05,p.y*3.4)),pit=fbm(p*vec2(.35,.6)),scr=0.;
    for(int i=0;i<3;i++){float f=float(i),a=.35+f*.5;vec2 q=mat2(cos(a),-sin(a),sin(a),cos(a))*p;scr+=ss(.965,1.,vn(vec2(q.x*.045+f*7.,q.y*2.3)));}
    float h=min(-d,9.)*.62+ss(8.6,10.,-d)*-.9+fb2(p*vec2(.07,.13))*1.5+pit*.26+grain*.07-scr*.3;
    vec3 c=mix(vec3(.080,.081,.087)*(.62+.5*pit),vec3(.36,.37,.38)*(.5+.6*grain),edge);
    float rust=ss(.56,.78,fbm(p*vec2(.09,.22)+20.))*(1.-edge*.6);c=mix(c,vec3(.115,.045,.02),rust*.28);
    M b=M(cover(d),h,c,mix(.60+.2*pit,.30+.22*grain,edge)+rust*.2,mix(1.,.45,rust),vec3(0),0.);
    /* blood */
    float far=ss(b0+10.,R,p.x),n=fbm(p*vec2(.055,.10)+vec2(4.,1.)),pool=n+far*.24-.05*edge+(uNear*.14)-.66-.20*ss(15.,3.,abs(y))*(1.-far*.5);
    float k1=sat(pool*4.2);
    for(int i=0;i<18;i++){float f=float(i),x=mix(b0+14.,R-26.,fract(f*.618+.13)),l=(6.+15.*hash(vec2(f,2.)))*(.72+.28*sin(uT*.35+f)),w=.7+1.2*hash(vec2(f,5.));
      if(abs(p.x-x)<6.)k1=max(k1,run(p,x,-1.,l*(.45+.7*ss(b0,R,x)),w));}
    vec2 cell=floor(p/6.5);vec2 o=vec2(hash(cell),hash(cell+9.));float sp=hash(cell+3.);k1=max(k1,step(.84-.26*far,sp)*sat(1.3-length(fract(p/6.5)-.2-.6*o)*6.5/(.25+1.5*sq(hash(cell+5.)))));
    m=over(m,blood(b,k1,1.1));
  }
  /* drops under the edge, at rest only */
  if(p.y>36.){for(int i=0;i<9;i++){float f=float(i),x=mix(b0+30.,R-40.,fract(f*.618+.4)),l=4.+16.*fract(hash(vec2(f,8.))+uT*.05);float q=run(p,x,36.,l,1.05);if(q>.02&&abs(x)>0.){M z=M(ss(.02,.2,q),tube(p.x-x,1.9)+1.,vec3(.27,.004,.006),.07,0.,vec3(0),1.);m=over(m,z);}}}
  return m;
}`,
/* A machined hilt and a blade of light. */
lightblade:`
M map(vec2 p){
  float L=-92.5-uReach.x,R=92.5+uReach.y,y=p.y-18.5,o_=uOpen,h1=mix(-86.,L+68.,o_);M m=none(); /* open: a short hilt, and blade behind every key */
  float hl=max(L+10.,-92.5-uReach.x*.98),d=box(p,vec2((hl+h1)*.5,18.5),vec2((h1-hl)*.5,12.8),3.);
  if(d<1.){
    float u=p.x-hl,len=h1-hl,pom=ss(9.,7.5,u),g0=mix(len*.10,12.,o_),g1=mix(len*.32,46.,o_),grip=ss(g0,g0+1.,u)*ss(g1,g1-1.,u),rib=fract(u/7.6);
    float dark=box(p,vec2(mix(hl,h1,.58),18.5),vec2(len*.22,9.2),2.5)+99.*o_,in_=ss(.6,-.6,dark);
    float ring=ss(1.4,.0,abs(u-mix(len*.355,49.,o_)))+ss(1.4,0.,abs(u-len*mix(.83,.90,o_)))+ss(1.,0.,abs(u-len*.95));
    float brush=vn(vec2(p.x*7.,p.y*.18));
    vec3 c=vec3(.60,.61,.63)*(.82+.25*brush);float ro=.20+.18*brush,me=1.;float h=tube(y,14.5)*.92;
    h+=ring*1.2+pom*1.;
    if(grip>.5){float t=ss(.1,.24,rib)*ss(.9,.76,rib);h+=t*2.;c=mix(vec3(.16,.16,.17),vec3(.012),t);ro=mix(.4,.62,t);me=1.-t;}
    c=mix(c,vec3(.018,.02,.024),in_);ro=mix(ro,.34,in_);me=mix(me,0.,in_);h=mix(h,6.,in_);h-=ss(1.2,0.,abs(dark))*1.3;
    float b=length(p-vec2(mix(hl,h1,.875),18.5+90.*o_));if(b<5.){h+=ss(4.6,3.8,b)*1.6;c=mix(c,vec3(.5,.02,.015),ss(3.9,3.4,b));ro=mix(ro,.14,ss(3.9,3.4,b));me*=1.-ss(3.9,3.4,b);}
    float spill=ss(-62.,0.,p.x-mix(-88.,h1,o_));vec3 bl=uBat<.2?vec3(1.,.06,.05):vec3(.10,.42,1.);
    m=M(cover(d),h,c,ro,me,bl*spill*spill*.10,.35*in_);
  }
  /* Closed, the blade keeps room for the note. Open, it is the charge along all you can see of it, and the spent end stays pale. */
  float r1=90.+max(uReach.y*(.42+.50*uBat),70.),e1=90.+uReach.y*.97;
  if(o_>.5){float a=-uCam-h1,lit=uBat*(a+e1-uCam);r1=max(h1+16.,lit<a?h1+lit:uCam+lit-a);}
  float s=seg(p,vec2(mix(-96.,h1-4.,o_),18.5),vec2(r1-10.,18.5)),fl=.95+.05*vn(vec2(p.x*.05-uT*14.,uT*8.));
  if(p.x>-90.||o_>.5){
    float cut=mix(1.,1.-m.a,o_);
    vec3 bl=uBat<.2?vec3(1.,.05,.04):vec3(.07,.36,1.);
    float core=ss(8.6,5.4,s),halo=exp(-max(0.,s-7.)*.17)*.85+exp(-max(0.,s-7.)*.06)*.22;
    vec3 beam=(bl*halo*1.5+vec3(5.)*core+bl*2.*ss(11.,7.,s))*fl*ss(uSize.y/uScale+uTop+2.,uSize.y/uScale+uTop-6.,p.y+4.*step(40.,p.y));
    if(o_>.5){float spent=ss(8.6,7.4,seg(p,vec2(h1-4.,18.5),vec2(e1-10.,18.5)));beam+=vec3(.40,.47,.58)*spent*(1.-core);core=max(core,spent);}
    m.glow+=beam*cut;m.a=max(m.a,core*cut);m.c*=1.-cut;
  }
  return m;
}`,
/* Lacquered carbon at 300 km/h: paint under clear coat, woven floor, soft tyres. */
racer:`
M tyre(vec2 p,vec2 c,float r){vec2 q=p-c;float l=length(q),a=atan(q.y,q.x);M m=none();if(l>r+1.)return m;
  float wall=l/r;m=M(cover(l-r),tube(l-r*.72,r*.36)*.8+2.,vec3(.020)+.012*vn(q*2.),.82,0.,vec3(0),0.);
  float band=ss(.05,.02,abs(wall-.80));float txt=step(.32,abs(fract(a/6.2832*3.)-.5)*2.);m.c=mix(m.c,vec3(.95,.58,.02),band*txt);m.rough=mix(m.rough,.55,band);
  float rim=ss(r*.60,r*.57,l);if(rim>0.){float sp=cos(a*5.)*.5+.5;M w=M(rim,3.+sp*2.6*ss(r*.58,r*.2,l)+ss(1.2,0.,abs(l-r*.55))*1.6,vec3(.16,.165,.17),.24,1.,vec3(0),.2);w.c*=.35+.9*sp;
    float hot=ss(r*.5,r*.25,l)*(1.-sp);w.glow=vec3(1.5,.28,.03)*hot*(.25+uNear*.9);float n=ss(2.7,2.1,l);w.c=mix(w.c,vec3(.75,.05,.04),n);w.h+=n*2.;m=over(m,w);}
  return m;}
M weave(vec2 p){vec2 q=p/2.1;float c=mod(floor(q.x)+floor(q.y),2.);vec2 f=fract(q)-.5;float h=c>.5?.5-f.x*f.x*2.:.5-f.y*f.y*2.;return M(1.,h*.7,vec3(.022,.023,.026)*(c>.5?1.7:.8),.32,.2,vec3(0),1.);}
M map(vec2 p){
  float L=-92.5-uReach.x,R=92.5+uReach.y;M m=none();
  float t=sat((p.x-R+uReach.y*.98)/(uReach.y*.98)),lt=sat((-92.5-p.x)/(uReach.x*.92));
  float topR=mix(3.,26.5,t*t*.95+t*.05),topL=mix(2.,17.,ss(.05,1.,lt)),top=p.x>0.?topR:p.x<-92.5?topL:2.;
  float bot=32.5-ss(R-18.,R,p.x)*2.;
  float d=max(max(top-p.y,p.y-bot),max(L+22.-p.x,p.x-(R-12.)));
  if(d<1.){float e=-d;vec3 red=vec3(.52,.008,.012);float h=bevel(d,9.)*1.5+ss(4.,0.,abs(p.y-(top+9.)))*1.3;
    float sw=ss(.8,-.2,abs(p.y-(top+5.4+2.*sin(p.x*.012)))-1.1);M b=M(cover(d),h,mix(red,vec3(.82),sw),.30,0.,vec3(0),1.);
    float fl=ss(-.4,.6,p.y-26.5-1.5*sin(p.x*.02));M w=weave(p);w.h+=h*.4;b.c=mix(b.c,w.c,fl);b.h=mix(b.h,w.h,fl);b.rough=mix(b.rough,w.rough,fl);
    float gap=ss(.5,.0,abs(p.x-(p.x>0.?128.:-128.)-(p.y-18.)*.4));b.h-=gap*1.2;b.c*=1.-gap*.7;
    m=over(m,b);}
  /* wings */
  float w1=box(p,vec2(L+17.,7.),vec2(16.,3.4),1.4),w2=box(p,vec2(L+17.,15.),vec2(14.,1.9),1.),pl=box(p,vec2(L+8.,17.),vec2(5.,14.5),2.);
  M c=weave(p);c.a=cover(pl);c.h+=bevel(pl,2.5)+1.;m=over(m,c);
  M wr=M(cover(min(w1,w2)),bevel(min(w1,w2),3.)+4.,vec3(.52,.008,.012),.28,0.,vec3(0),1.);m=over(m,wr);
  float f1=box(p,vec2(R-18.,32.5),vec2(19.,2.8),1.2),f2=box(p,vec2(R-6.,27.),vec2(4.6,8.),1.5);c=weave(p);c.a=cover(f1);c.h+=bevel(f1,2.)+3.;m=over(m,c);
  wr=M(cover(f2),bevel(f2,2.4)+4.,vec3(.52,.008,.012),.28,0.,vec3(0),1.);m=over(m,wr);
  float r=15.6;m=over(m,tyre(p,vec2(uOpen>.5?L+44.:L+75.,21.),r));m=over(m,tyre(p,vec2(uOpen>.5?R-58.:R-77.,21.),r));
  float lamp=length((p-vec2(L+11.,29.))/vec2(1.6,3.2)),on=.45+uNear*(1.4+sin(uT*9.));m.glow+=vec3(2.6,.10,.05)*(ss(1.4,.6,lamp)+.35*exp(-lamp*.7))*on;
  return m;
}`,
/* Minced lamb on a flat steel skewer: char, fat and salt over coals. */
koobideh:`
M meat(vec2 p,float x0,float x1,float cool){
  float u=(p.x-x0)/(x1-x0),lump=vn(vec2(p.x*.075,1.))*3.6+vn(vec2(p.x*.21,5.))*1.4,y=p.y-18.5,pr=fract((p.x-x0)/15.5);
  float ends=ss(0.,7.,p.x-x0)*ss(0.,7.,x1-p.x),r=(12.8+lump-2.2*exp(-sq((pr-.5)*5.2)))*mix(.45,1.,sqrt(ends)),d=max(abs(y)-r,max(x0-p.x,p.x-x1));
  if(d>1.)return none();float mince=fbm(p*vec2(.62,.7)),fine=fbm(p*1.7+9.),grill=ss(.55,.92,sin(p.x*.40+y*.10)*.5+.5);
  float ch=sat(ss(.42,.78,fbm(p*vec2(.13,.2)+2.))*.75+grill*.62*ss(.3,.6,mince)+ss(r*.55,r,abs(y))*.38);
  vec3 c=mix(vec3(.20,.062,.022),vec3(.33,.125,.045),fine);c=mix(c,vec3(.20,.055,.022),ss(.4,.7,mince)*.55);c=mix(c,vec3(.018,.010,.007),ch*.92);
  float herb=step(.955,vn(p*1.45+30.));c=mix(c,vec3(.07,.13,.02),herb*.7*(1.-ch));
  float fat=ss(.52,.72,vn(p*.42+4.))*(1.-ch*.6);
  return M(cover(d),tube(y,r+.6)*.86+fb2(p*vec2(.30,.36))*3.+mince*1.3-grill*.8,c,mix(.62,.17,fat),0.,vec3(1.1,.16,.02)*.12*ss(4.,r,y)*(.7+.3*sin(uT*1.7+p.x*.1))*(1.-cool),fat*.95);
}
M map(vec2 p){
  float L=-92.5-uReach.x,R=92.5+uReach.y,y=p.y-18.5;M m=none();
  float tip=sat((R-2.-p.x)/20.),sd=max(abs(y)-5.6*tip,max(L+60.-p.x,p.x-R+2.)),gr=vn(vec2(p.x*.07,p.y*5.));
  if(sd<1.)m=M(cover(sd),bevel(sd,2.6)*1.2+(1.-abs(y)/6.)*1.2,vec3(.57,.55,.53)*(.6+.5*gr)*mix(1.,.45,ss(.5,.8,fbm(p*.11))),.22+.24*gr,1.,vec3(0),0.);
  float hd=box(p,vec2(L+45.,18.5),vec2(41.,9.8+1.4*sin((p.x-L)*.075)),7.),wood=fbm(vec2(p.x*.045,p.y*.75+2.*vn(p*.05)));
  if(hd<1.){M w=M(cover(hd),tube(y,12.5)*.95+wood*.7,mix(vec3(.21,.075,.024),vec3(.065,.022,.009),ss(.35,.65,wood)),.34,0.,vec3(0),.65);float f=ss(L+80.,L+81.,p.x);w.c=mix(w.c,vec3(.80,.56,.24),f);w.metal=f;w.rough=mix(w.rough,.22,f);
    float rv=min(length(p-vec2(L+12.,18.5)),length(p-vec2(L+75.,18.5)));w.h+=1.3*ss(3.,1.6,rv);w.c=mix(w.c,vec3(.8,.58,.28),ss(2.8,2.4,rv));w.metal=max(w.metal,ss(2.8,2.4,rv));m=over(m,w);}
  m=over(m,meat(p,L+(uOpen>.5?92.:97.),uOpen>.5?R-106.:R-132.5,0.));
  for(int i=0;i<3;i++){float f=float(i),x=uOpen>.5?R-90.+f*28.:R-120.5+f*30.;if(f>=uAlerts)break;vec2 q=p-vec2(x,18.5);float l=length(q*vec2(1.,1.03));if(l>15.)continue;float n=fbm(p*.22+f*5.),bl=ss(.5,.72,n+.18*ss(5.,14.,l));
    float wr=fbm(vec2(atan(q.y,q.x)*3.,l*.35)+f);vec3 c=mix(vec3(.52,.018,.008),vec3(.60,.075,.012),ss(.3,.8,fb2(p*.12+f)));float cr=ss(.62,.86,fb2(p*vec2(.5,.16)+f*3.)+.2*ss(6.,14.,l));bl=cr;c=mix(c,vec3(.022,.008,.006),bl*.9);
    m=over(m,M(cover(l-13.8),13.*sqrt(max(0.,1.-l*l/196.))+wr*.5*ss(4.,12.,l),c,mix(.16,.6,bl),0.,vec3(0),1.-bl*.8));}
  return m;
}`,
/* A black suit with a raised red web, and silk threads that hold the notch. */
slinger:`
M map(vec2 p){
  float X=abs(p.x)-92.5,reach=p.x<0.?uReach.x:uReach.y,W=uOpen>.5?reach-3.:reach-41.;M m=none();
  float fl=uOpen>.5?0.:8.*exp(-p.y*.42),d=max(max(X-W-fl,p.y-37.),-p.y-1.);vec2 c=vec2(X-W+12.,p.y-25.);if(c.x>0.&&c.y>0.)d=max(d,length(c)-12.);
  /* uMode 1 leaves the figure out, 2 draws only the figure, so it can swing. */
  if(uMode<1.5&&d<1.&&p.y<37.6){
    vec2 q=vec2(X+14.,p.y-2.);float a=atan(q.y,q.x),l=length(q),k=a/.196,ray=abs(fract(k)-.5)*.196*l*2.;ray=.196*l*.5-ray*.5;
    float bow=l+3.4*(1.-pow(abs(fract(k)-.5)*2.,2.))*-1.,ring=abs(fract(bow/15.)-.5)*15.;ring=7.5-ring;
    float web=max(ss(1.05,.25,ray),ss(1.05,.25,ring)),hex=sin(p.x*3.6)*sin(p.y*3.6+p.x*2.);
    float fade=ss(W+8.,W*.12,X);
    m=M(cover(d),bevel(d,4.)+web*1.15+hex*.16,mix(vec3(.010,.010,.014),vec3(.56,.008,.035),web*mix(.35,.95,1.-fade*.55)),mix(.50,.24,web),0.,vec3(.5,.0,.04)*web*.05,web*.6);
  }
  /* silk */
  float s=9.;float e=W;
  s=min(s,seg(vec2(X,p.y),vec2(e-2.,30.),vec2(e+26.,16.)));s=min(s,seg(vec2(X,p.y),vec2(e-6.,35.),vec2(e+30.,45.)));s=min(s,seg(vec2(X,p.y),vec2(e-16.,37.),vec2(e+8.,66.)));s=min(s,seg(vec2(X,p.y),vec2(e+13.,22.),vec2(e+15.,41.)));s=min(s,seg(vec2(X,p.y),vec2(e+15.,41.),vec2(e-3.,51.)));s=min(s,seg(vec2(X,p.y),vec2(e+21.,18.),vec2(e+24.,43.)));s=min(s,seg(vec2(X,p.y),vec2(e+24.,43.),vec2(e+4.,60.)));
  float bead=ss(.75,.95,vn(p*.9));float th=.42+bead*.55;M w=M(ss(th+.45,th-.1,s)*.9,tube(s,th+.4),vec3(.86,.89,.95),.25,0.,vec3(.10,.11,.14),1.);if(uOpen<.5&&uMode<1.5)m=over(m,w);
  /* the figure on its thread */
  if((uTop>30.||p.y>37.)&&abs(uMode-1.)>.5){vec2 u=vec2(p.x+92.5,p.y-37.)/vec2(185.,97.);if(u.x>0.&&u.x<1.&&u.y>0.&&u.y<1.){vec4 t=texture(uTex,u);M f=M(t.a,0.,t.rgb*t.rgb,.33,0.,t.rgb*t.rgb*.10,.55);float h=0.;for(int i=0;i<8;i++){float g=float(i)*.785;h+=texture(uTex,u+vec2(cos(g)/185.,sin(g)/97.)*2.2).a;}f.h=h*.55+dot(t.rgb,vec3(.4));m=over(m,f);}}
  return m;
}`,
/* Living tar. It crawls, it shines, and it has teeth. */
ink:`
float goo(vec2 p){ /* distance to the mass */
  float X=abs(p.x),reach=p.x<0.?uReach.x:uReach.y,E=92.5+reach,s=sign(p.x);
  float y=37.+3.2*vn(vec2(p.x*.06,uT*.22))*step(.5,1.-uOpen);
  float hang=uOpen>.5?0.:60.*exp(-pow(X/62.,4.));
  float d=max(p.y-y-hang,X-E+6.+14.*ss(2.,34.,p.y)*(uOpen>.5?.6:1.)+3.*sin(p.y*.28+s+uT*.4));
  if(uOpen<.5)for(int i=0;i<7;i++){float f=float(i),x=s*(70.+f*21.+5.*sin(f*2.3+s)),l=6.+24.*hash(vec2(f,s+3.))*(.8+.2*sin(uT*.6+f));if(x*s>E-14.)continue;
    float w=2.4+3.8*hash(vec2(f,s+7.)),q=seg(p,vec2(x,30.),vec2(x+1.4*sin(uT*.5+f),37.+l));float r=w*mix(1.,.62,sat((p.y-37.)/l))+1.3*exp(-sq((p.y-37.-l)/3.));d=-log(exp(-d*.42)+exp(-(q-r)*.42))/.42;}
  return d;}
M map(vec2 p){
  float d=goo(p);if(d>1.)return none();
  float vein=fbm(p*vec2(.055,.10)+vec2(uT*.03,0.)),rid=1.-abs(vein*2.-1.);
  float v2=fb2(p*vec2(.050,.10)+vec2(uT*.03,2.));rid=1.-abs(v2*2.-1.);float h=bevel(d,13.)*1.25+rid*rid*rid*2.2+vn(p*vec2(.045,.07))*1.6;
  M m=M(cover(d),h,vec3(.004,.0045,.007),.30,0.,vec3(0),.7);
  if(p.y>38.&&abs(p.x)<92.){ /* face */
    vec2 u=vec2(p.x+92.5,p.y-37.)/vec2(185.,83.);vec4 t=texture(uTex,u);float g=0.;for(int i=0;i<8;i++){float a=float(i)*.785;g+=texture(uTex,u+vec2(cos(a)/185.,sin(a)/83.)*1.5).a;}
    float wet=ss(.4,.7,vn(p*.4));M f=M(t.a,h+2.+g*.32,t.rgb*t.rgb*.92,mix(.34,.12,wet),0.,vec3(0),.9);m=over(m,f);}
  return m;
}`,
/* A lensed disc of hot gas. The side turning towards you is brighter. */
blackhole:`
M map(vec2 p){
  M m=none();float E=92.5+min(uReach.x,uReach.y),y=p.y-19.,pw=(.55+.45*uBat)*(1.+uNear*.7);
  vec2 q=vec2(p.x/E,y/18.);float r=sqrt(q.x*q.x+q.y*q.y*.55),u=abs(p.x)/E;
  float th=mix(9.5,1.2,ss(.25,1.,u))*(uOpen>.5?1.35:1.),swirl=p.x*.010-uT*.55;
  float st=fbm(vec2(swirl+y*.02,y*.55+3.))*.65+fbm(vec2(swirl*2.4,y*1.9))*.55,dens=exp(-sq((y+1.2*sin(p.x*.012))/th))*ss(1.,.55,u)*ss(.25,.8,st+.28);
  float dop=mix(1.45,.55,ss(-1.,1.,p.x/E));vec3 hot=mix(vec3(1.,.20,.035),vec3(1.,.62,.26),sat(dens*1.35));hot=mix(hot,vec3(1.,.95,.86),ss(.55,1.05,dens*dop*(1.35-u)));
  m.glow=hot*dens*2.5*pw*dop;
  /* the light bent round the shadow */
  float hh=37.+8.;vec2 b=vec2(abs(p.x)-uCam+18.5,p.y-(hh-28.));float s=abs(length(max(b,vec2(0.)))-30.+min(max(b.x,b.y),0.));if(p.y<hh-28.)s=abs(abs(p.x)-uCam-11.5);
  float tw=.78+.35*fbm(vec2(atan(p.y-8.,p.x)*5.-uT*.7,s*.12));
  m.glow+=(vec3(1.,.93,.82)*exp(-s*s*.55)*2.7+vec3(1.,.55,.18)*exp(-s*.42)*.95+vec3(1.,.25,.06)*exp(-s*.13)*.30)*pw*tw*dop;
  float in_=min(hh+2.-p.y,uCam+11.5-abs(p.x));if(b.x>0.&&b.y>0.)in_=30.-length(b);m.glow*=ss(4.,-1.5,in_-1.5);m.a=max(m.a,uBare*ss(0.,3.,in_)); /* no camera, so the shadow itself is drawn */
  if(uAlerts>0.&&p.y<37.)for(int i=0;i<5;i++){if(float(i)>=uAlerts)break;float a=uT*.25+float(i)*1.3;vec2 c=vec2(cos(a)*E*.86,19.+sin(a)*9.);float l=length(p-c);m.glow+=vec3(1.)*exp(-l*l*.9)*1.6+vec3(1.,.8,.5)*exp(-l*.7)*.3;}
  return m;
}`,
/* A wave of ki: white core, cyan body, dust pulled in at the edge. */
blast:`
M map(vec2 p){
  float L=-92.5-uReach.x,R=92.5+uReach.y,y=p.y-18.5;M m=none();float fx=uOpen>.5?L+62.:L+63.,hx=fx+20.;
  float g=1.+uNear*.3,fl=fbm(vec2(p.x*.035-uT*4.2,y*.16+uT*.3)),f2=fbm(vec2(p.x*.09-uT*7.,y*.32));
  float open_=ss(-92.,92.,p.x),rad=mix(4.6,13.8,open_)*g+(fl-.5)*mix(3.,7.5,open_);float endc=R-19.;
  float d=p.x<hx?length(p-vec2(hx,18.5))-3.:p.x>endc?length(vec2((p.x-endc)*.95,y))-rad:abs(y)-rad;
  float core=ss(.5,-5.5,d+f2*4.5-1.),body=ss(1.8,-2.2,d),halo=exp(-max(0.,d)*.24);
  vec3 c=vec3(.03,.34,1.)*halo*1.0+vec3(.06,.62,1.25)*body*1.2+vec3(3.4)*core;
  float streak=ss(.60,.92,vn(vec2(p.x*.018-uT*5.,y*.9)));c+=vec3(.5,1.,1.3)*streak*body*.8;
  float ball=length(p-vec2(hx,18.5));c+=vec3(3.6)*exp(-ball*ball*.022)+vec3(.12,.62,1.4)*exp(-ball*.13)*1.3;
  for(int i=0;i<7;i++){float f=float(i),a=f*.9+uT*.2,q=fract(uT*.6+f*.143),l=mix(27.,4.,q);vec2 e=vec2(hx,18.5)+vec2(cos(a)*1.3,sin(a))*l;c+=vec3(.5,.95,1.3)*exp(-length(p-e)*1.7)*q*1.5;}
  m.glow=c;m.a=max(body*.0,core*.0);
  vec2 u=(p-vec2(L+22.,-3.))/vec2(58.,43.);if(u.x>0.&&u.x<1.&&u.y>0.&&u.y<1.){vec4 t=texture(uTex,u);float h=0.;for(int i=0;i<8;i++){float a=float(i)*.785;h+=texture(uTex,u+vec2(cos(a)/58.,sin(a)/43.)*1.3).a;}
    vec3 rim=vec3(.10,.60,1.3)*ss(7.4,3.,h)*ss(L+24.,hx,p.x)*1.3;M f=M(t.a,h*.75+dot(t.rgb,vec3(.5)),t.rgb*t.rgb,.62,0.,rim*t.a,0.);m.glow*=1.-t.a*.93;m=over(m,f);}
  return m;
}`,
/* Folded steel, wrapped silk and lacquer. uMode 1 is the water and flame blade. */
katana:`
float arcs(vec2 a,vec2 b,vec2 p,float amp,float sd){ /* a crooked line of lightning */
  float q=sat((p.x-a.x)/(b.x-a.x)),y=mix(a.y,b.y,q)+amp*((vn(vec2(p.x*.085,sd))-.5)*2.+(vn(vec2(p.x*.31,sd+4.))-.5)*.9)*sqrt(sat(q*(1.-q)*4.)+.02);
  return length(vec2(max(0.,max(a.x-p.x,p.x-b.x)),(p.y-y)*.82));}
M map(vec2 p){
  float L=-92.5-uReach.x,R=92.5+uReach.y,W=uMode,oL=uOpen>.5?-92.5-uReach.x*.72:-170.,oR=uOpen>.5?92.5+uReach.y*.79:167.,y=p.y-18.5;M m=none();
  vec3 cord=W>.5?vec3(.055,.012,.014):vec3(.020,.013,.050);
  /* handle: ray skin under a silk wrap */
  float cy=18.8+2.2*pow(sat((oL-p.x)/110.),2.),yy=p.y-cy,hd=max(abs(yy)-7.9,max(L+3.-p.x,p.x-oL+4.));
  if(hd<1.){vec2 g=vec2((p.x-L)/14.6,yy/7.9);float s=fract(g.x),a=abs(s-.5)*2.,dia=a+abs(g.y)*.98;float open_=ss(.80,.66,dia),skin=ss(.62,.2,length(fract(p*vec2(.62,.62)+vec2(floor(p.y*.62)*.5,0.))-.5));
    float th=vn(vec2((p.x+yy*sign(s-.5)*1.6)*2.6,yy*.6));
    M h=M(cover(hd),tube(yy,9.)*.85+mix(2.7+.5*th,skin*.8,open_)+1.1*ss(.2,0.,abs(dia-.92)),mix(cord*(1.+2.2*th),vec3(.66,.62,.53)*(.7+.4*skin),open_),mix(.72,.34,open_),0.,vec3(0),.3*open_);
    m=over(m,h);}
  float pd=box(p,vec2(L+7.,20.4),vec2(6.,8.8),4.);m=over(m,M(cover(pd),bevel(pd,4.)*1.5+2.,vec3(.74,.50,.20)*(.75+.4*fbm(p*.7)),.24,1.,vec3(0),0.));
  /* sheath in the notch */
  float X=abs(p.x),end=p.x<0.?-oL-9.:oR-5.,sh=max(X-end,abs(y)-19.);
  if(sh<1.){float fk=step(.987,vn(p*2.6)),wv=fbm(p*.045+8.);vec3 c=mix(vec3(.006,.005,.012),W>.5?vec3(.05,.006,.008):vec3(.022,.010,.055),wv);m=over(m,M(cover(sh),tube(y,22.)*.85,mix(c,vec3(.9,.65,.28),fk*.8),.2,fk*.7,vec3(0),1.));}
  /* guard and collar */
  float gd=length((p-vec2(oL-4.,18.5))/vec2(5.4,18.2));if(gd<1.1){float hole=ss(.30,.22,length((p-vec2(oL-4.,8.))/vec2(8.,12.)))+ss(.30,.22,length((p-vec2(oL-4.,29.))/vec2(8.,12.)));m=over(m,M(ss(1.03,.97,gd),(1.-gd*gd)*3.+3.,mix(vec3(.10,.095,.10),vec3(.78,.54,.22),ss(.74,.84,gd)),.28+.2*fbm(p*.9),1.,vec3(0),0.));m.c*=1.-hole*.8;}
  float c1=box(p,vec2(oL+5.5,18.5),vec2(3.8,17.),1.5),c2=box(p,vec2(oR-1.,18.5),vec2(4.2,16.8),1.5);float cd=min(c1,c2);m=over(m,M(cover(cd),bevel(cd,2.2)+4.,vec3(.80,.56,.23)*(.7+.5*vn(p*vec2(2.,.2))),.22,1.,vec3(0),0.));
  /* blade, with the wave of its temper line */
  if(p.x>oR+1.){float q=(p.x-oR)/(R-oR),cv=-9.5*q*q,top=10.6+cv+1.2*q,bt=27.2+cv+.6*q,tp=ss(.86,1.,q);bt=mix(bt,top+1.,tp*tp);float bd=max(max(top-p.y,p.y-bt),p.x-R+2.);
    if(bd<1.){float v=(p.y-top)/max(bt-top,1.),ham=.66+.075*sin(p.x*.31)+.05*sin(p.x*.73+1.)+.06*(vn(vec2(p.x*.17,2.))-.5),t=ss(ham-.035,ham+.03,v),gr=fbm(vec2(p.x*.05+2.*vn(p*.12),p.y*.9));
      float ridge=ss(.34,.36,v);vec3 st=W>.5?mix(vec3(.035,.045,.075),vec3(.10,.16,.30),gr):vec3(.52,.54,.58)*(.65+.5*gr);st=mix(st,vec3(.92,.94,.97),t*.9);
      float h=v<.35?v*7.:2.45-(v-.35)*4.6;M b=M(cover(bd),h+4.,st,mix(.15+.1*gr,.33,t),1.,vec3(0),0.);
      if(W>.5&&v<.33)b.c=mix(b.c,vec3(.02),.4);m=over(m,b);}}
  if(W<.5){ /* storm */
    float fl=step(.32,hash(vec2(floor(uT*11.),3.))),s1=arcs(vec2(oR-8.,16.),vec2(R-6.,8.),p,12.,floor(uT*11.)*3.+1.),s2=arcs(vec2(oL+4.,33.),vec2(-94.,31.),p,4.,floor(uT*9.)+9.),s3=arcs(vec2(oR+18.,24.),vec2(R-30.,20.),p,15.,floor(uT*8.)*2.+20.);
    vec3 c=vec3(0);float s=min(s1,s2);c+=vec3(2.6,2.4,3.4)*exp(-s*s*2.6)+vec3(.55,.28,1.7)*exp(-s*.62)*.95+vec3(.26,.10,.9)*exp(-s*.20)*.34;c+=(vec3(2.,1.7,3.)*exp(-s3*s3*3.8)+vec3(.45,.2,1.5)*exp(-s3*.7)*.7)*min(1.7,.55*uAlerts+uNear);m.glow+=c*(.55+.45*fl);
    float l=length(p-vec2(oL-60.,18.));m.glow+=vec3(.10,.04,.3)*exp(-l*.05)*.0;
  }else{ /* one painted wave round the blade, drawn at twelve frames a second */
    float t=floor(uT*12.)/12.,fire=step(17.,uHour)+step(uHour,5.);vec3 c0=mix(vec3(.004,.020,.085),vec3(.10,.004,.004),fire),c1=mix(vec3(.010,.13,.46),vec3(.62,.035,.004),fire),c2=mix(vec3(.05,.46,.86),vec3(1.,.27,.015),fire),c3=mix(vec3(.90,.97,1.),vec3(1.,.90,.52),fire);
    for(int k=0;k<2;k++){float f=float(k),s0=k==0?oR-12.:L+16.,s1=k==0?R-4.:oL+22.,q=(p.x-s0)/(s1-s0);if(q<0.||q>1.)continue;
      float ph=p.x*(k==0?.050:.060)-t*2.6+f*2.,mid=19.+sin(ph)*(k==0?10.5:8.5),dy=(p.y-mid),wd=(k==0?8.6:6.2)*sqrt(sat(q*7.))*sqrt(sat((1.-q)*5.))*(.72+.28*cos(ph))+.01,front=step(0.,cos(ph)+.25);
      float w=dy/wd+(vn(vec2(p.x*.11-t*3.,f*9.))-.5)*.55;float body=ss(1.05,.95,abs(w));if(front<.5&&m.a>.5)continue;
      float line=vn(vec2(p.x*.030-t*2.2+w*.6,w*4.6+f*5.)),band=ss(.50,.54,line);vec3 c=mix(c1,c2,band);c=mix(c,c0,ss(.62,.68,vn(vec2(p.x*.045-t*2.5,w*6.4+20.)))*.92);c=mix(c,c3,ss(.70,.73,vn(vec2(p.x*.026-t*2.,w*7.+40.))));
      float crest=ss(-.60,-.70,w);float claw=ss(.42,.5,vn(vec2(p.x*.34-t*4.,w*3.)));c=mix(c,c3,crest*claw);c=mix(c,c0,ss(.86,.93,abs(w))*(1.-crest*claw));
      M wv=M(body,m.h,vec3(0),1.,0.,c*(1.25+fire*.7),0.);m=over(m,wv);m.glow+=c2*exp(-max(0.,abs(dy)-wd)*.30)*(1.-body)*.20;}
    for(int i=0;i<16;i++){float f=float(i),q=fract(t*.5+hash(vec2(f,2.))),x=mix(oR,R,hash(vec2(f,3.)))+q*16.,yq=mix(16.,-4.+42.*hash(vec2(f,6.)),q),r=(1.-q)*(.7+1.6*hash(vec2(f,9.)));float l=length(p-vec2(x,yq));m.glow+=c3*ss(r,r-.6,l)*1.1;}
  }
  return m;
}`};

// Pages: a slab of the same stuff, calm in the middle so text stays easy to read.
const PAGE=`
float calm(vec2 p0){vec2 S=uSize/uScale,p=p0+vec2(uReach.x+92.5,-uTop);float e=min(min(p.x,S.x-p.x),min(p.y,S.y-p.y));return mix(1.,CALM,ss(2.,30.,e));}
float frame(vec2 p){return box(p,uSize/uScale*.5,uSize/uScale*.5-.5,uReach.x);}
M map(vec2 p0){
  vec2 S=uSize/uScale,p=p0+vec2(uReach.x+92.5,-uTop);float d=frame(p),mid=ss(0.,46.,-d);M m=none();m.a=cover(d);
  float top=p.y,low=S.y-p.y;STUFF
  return m;
}`;
const stuff={
dragonslayer:`float pit=fbm(p*.075),gr=vn(vec2(p.x*.02,p.y*1.6)),e=ss(8.5,7.2,-d);float sc=ss(.972,1.,vn(vec2(dot(p,vec2(.92,.38))*.02,dot(p,vec2(-.38,.92))*1.1)));
  m.h=min(-d,8.)*.6+fb2(p*.03)*4.+pit*1.+gr*.12-sc*.4;m.c=mix(vec3(.052,.050,.053)*(.6+.7*pit),vec3(.36,.36,.37),e*.9);m.rough=mix(.60+.2*pit,.3,e);m.metal=.9;
  float rust=ss(.55,.8,fbm(p*.022+5.));m.c=mix(m.c,vec3(.055,.018,.010),rust*.6);
  float side=ss(S.x*.30,S.x*.02,min(p.x,S.x-p.x)),k=sat((fbm(p*vec2(.03,.016))-.86+.42*side*ss(S.y*.9,0.,top)+.24*ss(26.,0.,top))*4.);
  for(int i=0;i<26;i++){float f=float(i),x=S.x*fract(f*.618+.07),q=abs(x/S.x-.5)*2.,l=(8.+150.*hash(vec2(f,2.)))*mix(.10,1.,q*q*q*q);if(abs(p.x-x)<8.)k=max(k,run(p,x,-2.,l,1.1+1.7*hash(vec2(f,4.))));}
  vec2 cl=floor(p/11.);float sp=step(.93-.12*side,hash(cl))*sat(1.35-length(fract(p/11.)-.25-.5*vec2(hash(cl+2.),hash(cl+3.)))*11./(.4+2.6*hash(cl+5.)))*side;k=max(k,sp);m=blood(m,k,1.7);`,
lightblade:`float br=vn(vec2(p.x*.012,p.y*2.6));float e=ss(5.,4.,-d);float line=min(abs(p.x-S.x*.02-6.),abs(S.x*.98-6.-p.x));m.h=min(-d,5.)*.7+br*.10;m.c=mix(vec3(.020,.024,.032),vec3(.34,.36,.40),e);m.rough=.42+.18*br;m.metal=mix(.55,1.,e);
  float l=exp(-top*.034),x=(p.x/S.x-.5)*2.;m.glow=(uBat<.2?vec3(.9,.05,.04):vec3(.035,.17,.62))*l*(.30+.25*x)*1.0;`,
racer:`vec2 q=p/3.1;float c=mod(floor(q.x)+floor(q.y),2.);vec2 f=fract(q)-.5;m.h=min(-d,4.)*.9+(c>.5?.5-f.x*f.x*2.:.5-f.y*f.y*2.)*.55;m.c=vec3(.013,.014,.016)*(c>.5?1.75:.8);m.rough=.44;m.coat=.42;
  float s=low-7.-26.*ss(S.x*.52,S.x*.98,p.x),r=ss(.6,-.6,s),w=ss(.6,-.6,abs(s-3.6)-1.);m.c=mix(m.c,vec3(.46,.007,.011),r);m.c=mix(m.c,vec3(.7),w);m.h=mix(m.h,min(-d,4.)*.9+1.4,max(r,w));m.coat=mix(m.coat,1.,max(r,w));m.rough=mix(m.rough,.3,r);`,
koobideh:`float coal=fbm(p*vec2(.05,.07)),hot=ss(76.,0.,low),br=.65+.35*sin(uT*1.3+coal*14.);m.h=min(-d,5.)*.7+fbm(p*vec2(.012,.32))*1.2;m.c=mix(vec3(.060,.026,.012),vec3(.026,.011,.006),fbm(vec2(p.x*.010,p.y*.22+vn(p*.02)*3.)));m.rough=.6;m.coat=.10;
  vec2 g=p*vec2(.052,.062);vec2 id=floor(g);float near=9.,n2=9.;vec2 best=id;for(int j=-1;j<2;j++)for(int i=-1;i<2;i++){vec2 c=id+vec2(i,j),o=c+vec2(hash(c),hash(c+7.))*.8+.1;float l=length(g-o);if(l<near){n2=near;near=l;best=c;}else n2=min(n2,l);}
  float k=ss(0.,1.,hot*1.5-.35+.2*(hash(best)-.5)),ed=ss(.02,.20,n2-near);if(k>.01){m.h=mix(m.h,(1.-near)*13.+fbm(p*.3)*3.,k);m.c=mix(m.c,mix(vec3(.02),vec3(.16,.15,.14),ss(.5,.8,fbm(p*.21))),k);m.rough=mix(m.rough,.95,k);m.coat*=1.-k;m.glow=mix(vec3(1.5,.16,.01),vec3(2.4,.85,.12),1.-ed)*(1.-ed*.93)*k*br*1.15+vec3(.7,.06,.0)*k*ss(.55,.8,coal)*.5*br;}
  m.glow+=vec3(.30,.05,.006)*exp(-low*.022)*.30;`,
slinger:`vec2 o=vec2(S.x*.5,-34.),q=p-o;float a=atan(q.x,q.y),l=length(q),k=a/.1257,rr=abs(fract(k)-.5)*.1257*l,ray=.1257*l*.5-rr;float bow=l+l*.045*(pow(abs(fract(k)-.5)*2.,2.)-1.),n=log(max(bow,1.)/30.)/.205,ring=(.5-abs(fract(n)-.5))*bow*.2;
  float web=max(ss(1.1,.35,ray),ss(1.1,.35,ring)),v=ss(.25,1.,length((p/S-vec2(.5,.45))*vec2(1.5,1.25)));m.h=min(-d,5.)*.7+web*1.1+sin(p.x*2.4)*sin(p.y*2.4)*.13;m.c=mix(vec3(.011,.011,.015),mix(vec3(.040,.004,.012),vec3(.42,.006,.026),v),web);m.rough=mix(.56,.3,web);m.coat=web*.5*v;
  float hx=ss(.75,1.,(p.x/S.x+p.y/S.y)*.5+.1*vn(p*.03));vec2 dg=fract(p/6.)-.5;m.glow=vec3(.0,.25,.32)*ss(.10+.26*hx,.02+.2*hx,length(dg))*hx*.5+vec3(.45,.0,.09)*ss(.36,.2,length(dg))*ss(.78,1.,(1.-p.x/S.x+p.y/S.y)*.5)*.4;`,
ink:`float v=fbm(p*vec2(.013,.018)+uT*.01),rd=1.-abs(v*2.-1.),sd=ss(S.x*.24,0.,min(p.x,S.x-p.x));float dr=0.;for(int i=0;i<22;i++){float f=float(i),x=S.x*fract(f*.618+.21),w=3.+8.*hash(vec2(f,4.)),l=(10.+64.*hash(vec2(f,2.)))*mix(.35,1.,abs(x/S.x-.5)*2.)*(.94+.06*sin(uT*.7+f)),q=seg(p,vec2(x,-9.),vec2(x,l));dr=max(dr,ss(w,w*.25,q*mix(.85,1.3,sat(p.y/l))));}
  float tn=pow(rd,7.)*sd;m.h=min(-d,7.)*.8+max(dr*6.5,tn*7.)+fb2(p*.045)*3.*(.3+sd);m.c=vec3(.0055,.006,.010);m.rough=mix(.50,.14,max(dr,max(tn,sd*.7)));m.coat=max(dr,max(sd*.55,tn));`,
blackhole:`m.c=vec3(.003,.0025,.006);m.rough=1.;vec2 q=(p-vec2(S.x*.5,S.y+S.x*.36));float R=S.x*.46,l=length(q),a=atan(q.x,-q.y);float bend=R*R*.05/max(24.,l-R*.96);vec2 z=p+normalize(q+1e-4)*bend;
  float neb=fbm(z*.008+3.);m.glow=vec3(.045,.016,.075)*ss(.42,.8,neb)*.7+vec3(.10,.03,.02)*ss(.5,.8,fbm(z*.011+20.))*.4;
  vec2 c=floor(z/15.),o=vec2(hash(c),hash(c+4.))*.8+.1;float st=step(.80,hash(c+8.)),r=length(fract(z/15.)-o)*15.;m.glow+=mix(vec3(.75,.84,1.),vec3(1.,.72,.45),hash(c+2.))*st*exp(-r*r*2.6)*(.35+.6*hash(c+6.));
  float k=l-R,fl=fbm(vec2(a*9.-uT*.25,k*.055)),ds=exp(-max(k,0.)*.075)*step(0.,k)*ss(.22,.75,fl+.2);vec3 h=mix(vec3(1.,.20,.04),vec3(1.,.80,.50),exp(-max(k,0.)*.09));m.glow+=h*ds*1.7*(.45+.55*uBat)*mix(1.4,.6,ss(-.7,.7,a));m.glow+=vec3(1.,.95,.86)*exp(-k*k*.7)*1.9;if(k<-1.)m.glow=vec3(0);`,
blast:`float y=low/S.y;float cl=fbm(vec2(p.x*.0065-uT*.02,p.y*.018)+fbm(p*.011)*1.1);m.c=vec3(.004,.010,.028);m.rough=1.;m.glow=mix(vec3(.004,.016,.055),vec3(.010,.055,.17),ss(.35,.8,cl))*.85;vec2 q=vec2((p.x-S.x*.5)/S.x,top/S.y);
  float ray=vn(vec2(atan(q.x,q.y+.08)*16.,uT*.4));m.glow+=vec3(.03,.32,.85)*ss(.55,1.,ray)*exp(-top*.012)*.26;m.glow+=vec3(.05,.45,1.)*exp(-top*.055)*.55;
  float gd=low-10.-9.*fbm(vec2(p.x*.02,2.))-15.*pow(abs(q.x)*2.,3.);if(gd<0.){m.c=vec3(.018,.022,.034)*(.6+fbm(p*.1));m.h=fbm(p*.06)*12.;m.rough=.9;m.glow=vec3(.02,.2,.5)*exp(gd*.35)*.5;}
  for(int i=0;i<14;i++){float f=float(i),x=S.x*hash(vec2(f,1.)),up=fract(uT*.05+hash(vec2(f,3.))),yy=S.y-12.-up*S.y*.42,s=1.5+4.*hash(vec2(f,5.));vec2 w=p-vec2(x,yy);float l=max(abs(w.x+w.y*.4),abs(w.y-w.x*.3))+vn(p*.6)*1.4;float r=ss(s,s-.9,l)*(1.-up);m.glow=mix(m.glow,vec3(.014,.020,.034)+vec3(.05,.35,.8)*ss(s*.2,-s,w.y)*.55,r);}`,
katana:`float cl=fbm(vec2(p.x*.0062+uT*.01,p.y*.017)+fbm(p*.009)*1.4);m.h=min(-d,4.)*.8;m.c=mix(vec3(.007,.005,.016),vec3(.026,.014,.060),ss(.3,.8,cl));m.rough=.34;m.coat=.32;
  float fk=step(.993,vn(p*1.15));m.c=mix(m.c,vec3(.75,.52,.22),fk*.7);m.metal=fk*.8;float e=ss(1.1,.4,abs(-d-5.5));m.c=mix(m.c,vec3(.62,.43,.18),e*.85);m.metal=max(m.metal,e);m.h+=e*.9;
  float s=9e3;for(int k=0;k<2;k++){float f=float(k),x=(k==0?13.:S.x-13.)+ (vn(vec2(p.y*.045,f+floor(uT*7.)*3.))-.5)*16.+(vn(vec2(p.y*.17,f+9.+floor(uT*7.)))-.5)*9.;s=min(s,abs(p.x-x));}m.glow=(vec3(1.4,1.2,2.4)*exp(-s*s*1.1)+vec3(.30,.13,1.)*exp(-s*.22)*.45)*ss(S.y*.95,S.y*.1,p.y)*.85+vec3(.03,.012,.09)*ss(.55,.85,cl);`,
nichirin:`float t=floor(uT*12.)/12.,fire=step(17.,uHour)+step(uHour,5.);vec3 c0=mix(vec3(.004,.016,.060),vec3(.055,.006,.006),fire),c1=mix(vec3(.008,.085,.31),vec3(.46,.028,.004),fire),c2=mix(vec3(.035,.36,.70),vec3(.95,.24,.012),fire),c3=mix(vec3(.86,.95,1.),vec3(1.,.86,.46),fire);
  m.c=vec3(.004,.007,.022);m.rough=1.;float fg=fbm(vec2(p.x*.006-uT*.012,p.y*.02));m.glow=mix(vec3(.0022,.0045,.018),vec3(.006,.013,.040),fg);
  vec2 mo=p-vec2(S.x*.86,S.y-63.);float ml=length(mo);m.glow+=vec3(.62,.70,.88)*ss(9.5,8.6,ml)*(.45+.55*fbm(p*.09))*1.1+vec3(.10,.13,.24)*exp(-ml*.03)*.22;
  for(int k=0;k<3;k++){float f=float(k),sp=1.7-f*.35,b=52.-f*16.,x=p.x*(.0125+f*.0032)+t*(.55+f*.3)*(k==1?-1.:1.),h0=low-(b+17.*sin(x*1.)+9.*sin(x*2.3+f)+8.*pow(abs(fract(x*.42+f*.3)-.5)*2.,2.));
    if(h0<0.){float w=-h0/40.,ln=vn(vec2(x*1.9+w*2.2,w*13.+f*7.)),l2=vn(vec2(x*2.6-w,w*19.+f*3.));vec3 c=mix(c1,c2,ss(.50,.53,ln)*.75);c=mix(c,c0,ss(.60,.64,l2)*.95);c=mix(c,c3,ss(.735,.755,vn(vec2(x*1.5+w*2.,w*22.+50.))));float claw=ss(.40,.46,vn(vec2(p.x*.16-t*2.,w*18.))),cr=ss(.15,.11,w);c=mix(c,c3,cr*claw);c=mix(c,c0,ss(.20,.18,w)*ss(.13,.16,w)+ss(.03,.0,w)*(1.-claw));m.glow=c*mix(.30,.62,f/2.)*mix(1.,1.25,fire);}
    else m.glow+=c2*exp(-h0*.10)*.035;}
  for(int i=0;i<34;i++){float f=float(i),q=fract(t*.10+hash(vec2(f,2.))),x=S.x*hash(vec2(f,3.))+12.*sin(q*6.+f),yy=S.y-20.-q*70.,r=(1.-q)*(.8+1.8*hash(vec2(f,9.)));m.glow+=c3*ss(r,r-.7,length(p-vec2(x,yy)))*.75;}`};

let gl,canvas,quad,parallel;const programs={},making={},textures={};
function start(){
  if(gl!==undefined)return gl;
  canvas=document.createElement("canvas");gl=canvas.getContext("webgl2",{alpha:true,premultipliedAlpha:true,preserveDrawingBuffer:true,antialias:false})||null;
  // The Mac can drop the context in sleep. Start again at the next picture.
  canvas.addEventListener("webglcontextlost",()=>{gl=undefined;for(const o of [programs,making,textures])for(const k in o)delete o[k]});
  parallel=gl?.getExtension("KHR_parallel_shader_compile");
  if(gl){quad=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,quad);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),gl.STATIC_DRAW)}
  return gl;
}
// Compiling can take a second. begin starts it and program waits for it, so a caller
// with time can ask warm first, again and again, until drawing these would not wait.
function begin(id){
  if(making[id]!==undefined)return making[id];
  const [kind,name]=id.split(":"),body=kind==="page"?PAGE.replace("STUFF",stuff[name]).replace("CALM",(({dragonslayer:.24,lightblade:.55,racer:.30,koobideh:.36,slinger:.34,ink:.34,katana:.50,blast:.62})[name]||1).toFixed(2)):parts[name]&&"float calm(vec2 p){return 1.;}"+parts[name];
  if(!body||body==="undefined")return making[id]=null;
  const make=(type,src)=>{const s=gl.createShader(type);gl.shaderSource(s,src);gl.compileShader(s);return s};
  const p=gl.createProgram();gl.attachShader(p,make(gl.VERTEX_SHADER,"#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0,1);}"));const f=make(gl.FRAGMENT_SHADER,HEAD+body+TAIL);gl.attachShader(p,f);gl.linkProgram(p);
  return making[id]={p,f};
}
function program(id){
  if(programs[id]!==undefined)return programs[id];
  const m=begin(id);
  if(!m)return programs[id]=null;
  const ok=gl.getProgramParameter(m.p,gl.LINK_STATUS);
  if(!ok)console.error("Error "+id+" "+gl.getShaderInfoLog(m.f));
  return programs[id]=ok?m.p:null;
}
function warm(ids){
  if(!start())return true;
  // One at a time: a driver that cannot compile on the side makes this wait after all.
  const next=ids.find(id=>programs[id]===undefined);
  if(!next)return true;
  if(!begin(next)||!parallel||gl.getProgramParameter(making[next].p,parallel.COMPLETION_STATUS_KHR))program(next);
  return false;
}
// The figures are drawn as SVG, then lit like everything else.
function picture(id,svg,w,h,done){
  if(!start())return null;
  const now=textures[id];if(now?.svg===svg){if(!now.ready)now.wait.push(done);return now.ready?now.tex:null}
  const slot=textures[id]={svg,ready:false,wait:[done]},i=new Image();
  i.onload=()=>{if(!start())return;gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);slot.tex=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,slot.tex);
    const c=document.createElement("canvas");c.width=w*6;c.height=h*6;c.getContext("2d").drawImage(i,0,0,c.width,c.height);
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,c);for(const [k,v] of [[gl.TEXTURE_MIN_FILTER,gl.LINEAR],[gl.TEXTURE_MAG_FILTER,gl.LINEAR],[gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE],[gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE]])gl.texParameteri(gl.TEXTURE_2D,k,v);
    slot.ready=true;slot.wait.forEach(f=>f())};
  i.src="data:image/svg+xml,"+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="'+w*6+'" height="'+h*6+'" '+svg);
  return null;
}
// o: {id, kind, w, h, cam (points), unit, reach:[left,right], top, open, t, state}
function draw(target,o){
  if(!start())return false;
  const p=program((o.kind||"bar")+":"+o.id);if(!p)return false;
  const k=(o.dpr||devicePixelRatio||1),W=Math.max(1,Math.round(o.w*k)),H=Math.max(1,Math.round(o.h*k)),s=o.state||{};
  canvas.width=W;canvas.height=H;gl.viewport(0,0,W,H);gl.clearColor(0,0,0,0);gl.clear(gl.COLOR_BUFFER_BIT);gl.useProgram(p);
  const a=gl.getAttribLocation(p,"a");gl.bindBuffer(gl.ARRAY_BUFFER,quad);gl.enableVertexAttribArray(a);gl.vertexAttribPointer(a,2,gl.FLOAT,false,0,0);
  const u=(n,...v)=>gl["uniform"+v.length+"f"](gl.getUniformLocation(p,n),...v);
  u("uReach",...(o.reach||[0,0]));u("uSize",W,H);u("uScale",k*(o.unit||1));u("uT",o.t??4);u("uNear",s.near||0);u("uBat",(s.battery??80)/100);u("uAlerts",s.alerts||0);u("uOpen",o.open?1:0);u("uMode",o.mode||0);u("uHour",o.hour??12);u("uTop",o.top||0);u("uCam",o.cam?o.cam/o.unit/2:92.5);u("uBare",o.cam===0?1:0);
  if(o.tex){gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,o.tex)}
  gl.drawArrays(gl.TRIANGLES,0,3);
  if(target.width!==W||target.height!==H){target.width=W;target.height=H}
  const g=target.getContext("2d");g.clearRect(0,0,W,H);g.drawImage(canvas,0,0);
  return true;
}
return {draw,warm,picture,ready:()=>!!start()};
})();
