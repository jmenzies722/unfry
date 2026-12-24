// Drawing code for the laptop and the egg, shared with the promo video.
// T is the story time, CK is a free-running clock for idle motion.
let g,CK=0;
const CFG={cmd:'{{CMD}}'};
// The stages, in order: name, and what the laptop shows when each one finishes.
const STAGES=[['scan','34 processes'],['sort','7 jobs, 4 look forgotten'],['guard','your work is off limits'],['ask','Slow these down? yes'],['slow','moved to the slow lane'],['verify','macOS confirms it']];
let STEP=0; // 2.5 means two stages done and the third half way
const INK='#2B1631', WHITE='#FFF6E0', YOLK='#FFB617';
const HOT={bg:'#D9341E',st:'rgba(140,12,14,.24)',sh:'rgba(110,8,20,.35)',body:'#F1DFD3',edge:'#D3B5A6',key:INK,cap:'#C9A9B8',txt:WHITE,board:'#7C1428',tile:'#A3222E',pad:'#E3CBBE',pin:'#C2402F'};
const COOL={bg:'#BDE5F3',st:'rgba(60,150,200,.20)',sh:'rgba(25,80,140,.25)',body:'#F3F8FC',edge:'#BBCDDD',key:'#1D2F6F',cap:'#A9C1EE',txt:'#1D2F6F',board:'#1D3E93',tile:'#2C55B4',pad:'#DCE8F1',pin:'#6FA4E8'};
let W,H,S,P,T;
const cl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)), mix=(a,b,k)=>a+(b-a)*k;
const io=x=>x<.5?4*x*x*x:1-Math.pow(-2*x+2,3)/2, out=x=>1-Math.pow(1-x,3), inn=x=>x*x*x;
const back=x=>1+2.4*Math.pow(x-1,3)+1.4*Math.pow(x-1,2);
const el=x=>x<=0?0:x>=1?1:Math.pow(2,-9*x)*Math.sin((x*9-.75)*2*Math.PI/3)+1;
const sg=(a,b,e=io)=>e(cl((T-a)/(b-a)));
const rnd=i=>{const s=Math.sin(i*127.1+3.7)*43758.5;return s-Math.floor(s)};
function rr(x,y,w,h,r,f){g.beginPath();g.roundRect(x,y,w,h,Math.min(r,w/2,h/2));if(f){g.fillStyle=f;g.fill()}}
function circ(x,y,r,f){g.beginPath();g.arc(x,y,Math.max(0,r),0,7);g.fillStyle=f;g.fill()}
function at(x,y,s,r,fn,sy=s){g.save();g.translate(x,y);g.rotate(r);g.scale(s,sy);fn();g.restore()}
function tx(s,x,y,sz,f,font='Bri',al='left',wt=700){g.font=(font=='Bri'?wt+' ':'')+sz+'px '+font;g.textAlign=al;g.textBaseline='middle';g.fillStyle=f;g.fillText(s,x,y)}

// ---------- characters
function face(mood,s=1){ // drawn round 0,0
  const blink=((CK+1.1)%2.3)<.1?.15:1;
  g.fillStyle=g.strokeStyle=INK;g.lineWidth=6*s;g.lineCap='round';
  if(mood=='sleep'){for(const x of[-22,22]){g.beginPath();g.arc(x*s,-4*s,9*s,.2,Math.PI-.2);g.stroke()}}
  else for(const x of[-22,22]){g.fillStyle=INK;g.beginPath();g.ellipse(x*s,-6*s,7*s,(mood=='panic'?11:9)*s*blink,0,0,7);g.fill();if(blink==1)circ((x+2.5)*s,-10*s,2.6*s,'#fff')}
  g.strokeStyle=INK;g.beginPath();
  if(mood=='panic'){g.fillStyle=INK;g.ellipse(0,20*s,9*s,(11+3*Math.sin(CK*40))*s,0,0,7);g.fill()}
  else{g.arc(0,10*s,11*s,.25,Math.PI-.25);g.stroke()}
}
function eggPath(k=1){g.beginPath();g.moveTo(0,-135*k);g.bezierCurveTo(62*k,-135*k,102*k,-30*k,102*k,30*k);g.bezierCurveTo(102*k,92*k,58*k,122*k,0,122*k);g.bezierCurveTo(-58*k,122*k,-102*k,92*k,-102*k,30*k);g.bezierCurveTo(-102*k,-30*k,-62*k,-135*k,0,-135*k)}
const ZZ=[-120,-84,-50,-16,20,54,88,120];
function zig(){ZZ.forEach((x,i)=>g.lineTo(x,i%2?-14:16))}
function shell(part){g.save();
  if(part){g.beginPath();if(part=='top'){g.moveTo(-130,-160);zig();g.lineTo(130,-160)}else{g.moveTo(-130,150);zig();g.lineTo(130,150)}g.clip()}
  eggPath();g.fillStyle='#FFEFD2';g.fill();g.save();g.clip();g.translate(-26,-20);eggPath(1.02);g.globalCompositeOperation='source-atop';g.restore();
  g.save();eggPath();g.clip();g.beginPath();g.rect(-200,-200,400,400);g.translate(-24,-18);const p=new Path2D();p.ellipse(0,0,104,128,0,0,7);g.restore();
  g.save();eggPath();g.clip();g.lineWidth=34;g.strokeStyle='rgba(226,160,110,.38)';g.beginPath();g.arc(-30,-22,146,-.25,1.75);g.stroke();
  g.restore();at(-48,-62,1,.5,()=>{g.beginPath();g.ellipse(0,0,13,28,0,0,7);g.fillStyle='#fff';g.fill()});g.restore()}
function beanie(k){if(k<=0)return;at(0,-70-(1-k)*260,1,0,()=>{
  g.beginPath();g.moveTo(-86,4);g.bezierCurveTo(-84,-104,84,-104,86,4);g.closePath();g.fillStyle='#E8432C';g.fill();
  g.save();g.clip();g.fillStyle='#FF7A5C';for(let i=-3;i<4;i++)g.fillRect(i*30-5,-110,10,120);g.restore();
  circ(0,-88,25,WHITE);rr(-98,-14,196,40,20,WHITE);g.strokeStyle='rgba(43,22,49,.16)';g.lineWidth=5;for(let i=-4;i<5;i++){g.beginPath();g.moveTo(i*20,-4);g.lineTo(i*20,16);g.stroke()}})}
function friedPath(r,wob){g.beginPath();const n=90;for(let i=0;i<=n;i++){const a=i/n*Math.PI*2;
  const q=r*(1+.10*Math.sin(3*a+1)+.07*Math.sin(5*a+2.2)+.035*Math.sin(8*a)+wob*.02*Math.sin(11*a+CK*16));
  g.lineTo(Math.cos(a)*q*1.18,Math.sin(a)*q*.92)}g.closePath()}
function fried(s,crisp,mood){if(s<=0)return;const r=150*s;
  g.save();g.translate(9,13);friedPath(r,crisp);g.fillStyle='rgba(70,10,20,.22)';g.fill();g.restore();
  friedPath(r,crisp);g.fillStyle='#FFFDF6';g.fill();
  g.save();g.clip();g.lineWidth=30*crisp;g.strokeStyle='rgba(222,140,52,.55)';friedPath(r,crisp);g.stroke();g.lineWidth=13*crisp;g.strokeStyle='#B8641F';friedPath(r,crisp);g.stroke();g.restore();
  if(crisp>.05&&mood=='panic')for(let i=0;i<16;i++){const a=rnd(i)*6.28,ph=(CK*1.7+rnd(i+50))%1,q=r*(.72+.2*rnd(i+9));g.globalAlpha=(1-ph)*.9*crisp;g.lineWidth=4;g.strokeStyle='#E9A95A';g.beginPath();g.arc(Math.cos(a)*q*1.15,Math.sin(a)*q*.9,3+15*ph,0,7);g.stroke()}
  g.globalAlpha=1;yolk(1,mood)}
function yolk(k,mood){circ(4,8,72*k,'rgba(200,110,10,.35)');circ(0,0,70*k,YOLK);g.save();g.beginPath();g.arc(0,0,70*k,0,7);g.clip();g.strokeStyle='rgba(240,130,0,.5)';g.lineWidth=22;g.beginPath();g.arc(-14,-12,86*k,0,1.6);g.stroke();g.restore();
  at(-34*k,-36*k,k,-.7,()=>{g.beginPath();g.ellipse(0,0,17,8,0,0,7);g.fillStyle='#FFE9A8';g.fill()});g.save();g.translate(0,8);face(mood,.95*k);g.restore()}

// ---------- laptop. hinge at y=0, screen above, deck below
const KU=57,rows=[['`1234567890-=',0],['\tqwertyuiop[]',0],['\fasdfghjkl;\'\n',0],['\vzxcvbnm,./\r',0]];
const keys=[];(()=>{
  const rw=[[...'1234567890-='].map(c=>[c,1]).concat([['del',2]]),[['tab',1.5]].concat([...'qwertyuiop[]'].map(c=>[c,1]),[['\\',.5]]),[['caps',1.75]].concat([..."asdfghjkl;'"].map(c=>[c,1]),[['enter',1.25]]),[['shift',2.25]].concat([...'zxcvbnm,./'].map(c=>[c,1]),[['shift',1.75]]),[['fn',1],['ctrl',1],['opt',1],['cmd',1.25],[' ',5.25],['cmd',1.25],['opt',1],['ctrl',1],['fn',1.25]]];
  rw.forEach((r,j)=>{let x=-7*KU;r.forEach(([c,w])=>{keys.push({c,x,y:44+j*KU,w:w*KU});x+=w*KU})})})();
const ENTER=keys.find(k=>k.c=='enter'),EX=ENTER.x+ENTER.w/2,EY=ENTER.y+25;
const T0=10.35,TE=12,cmdT=i=>T0+i*(1.35/Math.max(1,CFG.cmd.length));
function pressed(k){if(k.c=='enter')return cl(1-Math.abs(T-TE-.05)/.16);
  let m=0;[...CFG.cmd.toLowerCase()].forEach((c,i)=>{if(c==k.c)m=Math.max(m,cl(1-Math.abs(T-cmdT(i)-.03)/.1))});return m}
const WIN=[['iOS Simulator',-405,-505,300,190,'#FF9A6B'],['Dev server :3000',110,-535,290,180,'#FFCB52'],['Test watcher',-395,-250,280,180,'#F77FA0'],['Photo analysis',130,-265,290,190,'#8E6BD8'],['Old build',-130,-545,270,150,'#5FC3B0'],['Another dev server',-110,-185,320,140,'#FF7657'],['Cloud sync',-430,-370,270,150,'#FFCB52']];
function win(name,x,y,w,h,c,k){if(k<=0)return;at(x+w/2,y+h/2,k,0,()=>{g.translate(-w/2,-h/2);rr(6,9,w,h,14,'rgba(20,5,25,.35)');rr(0,0,w,h,14,WHITE);g.save();rr(0,0,w,h,14);g.clip();g.fillStyle=c;g.fillRect(0,0,w,46);g.restore();
  tx(name,18,25,25,INK);for(let i=0;i<3;i++){const q=(CK*(.5+.3*i)+rnd(i+w))%1;rr(18,66+i*28,w-36,13,7,'rgba(43,22,49,.12)');rr(18,66+i*28,(w-36)*q,13,7,c)}})}
function work(x,y,w,h){rr(x+6,y+9,w,h,16,'rgba(20,5,25,.35)');rr(x,y,w,h,16,WHITE);tx('Your work',x+24,y+36,32,INK,'Bri','left',800);
  const q=(.12+CK*.036)%1;rr(x+24,y+h-46,w-48,22,11,'rgba(43,22,49,.13)');rr(x+24,y+h-46,(w-48)*q,22,11,YOLK);
  const n=6,bw=(w-48-10*(n-1))/n;for(let i=0;i<n;i++)rr(x+24+i*(bw+10),y+64,bw,h-126,9,['#FFB617','#8E6BD8','#5FC3B0','#F77FA0','#5B8DEF','#FF7657'][i])}
function screen(){rr(-450,-580,900,570,34,INK);g.save();rr(-430,-560,860,530,18);g.clip();
  g.fillStyle=P==HOT?'#58203F':'#5B8DEF';g.fillRect(-430,-560,860,530);
  circ(260,-90,330,P==HOT?'#7B2A48':'#82AEF6');circ(-250,-30,260,P==HOT?'#9A3447':'#A9CBFA');
  const tm=sg(9.7,10.2,back);
  if(tm<1)WIN.forEach((w,i)=>win(...w,sg(3+i*.25,3.3+i*.25,back)));
  work(-215,-430,430,230);
  if(tm>0){at(0,-295,tm,0,()=>{rr(-392,-212,800,440,20,'rgba(20,5,25,.4)');rr(-400,-222,800,440,20,INK);
    ['#FF7657','#FFB617','#5FC3B0'].forEach((c,i)=>circ(-368+i*28,-194,8,c));
    let n=0;while(n<CFG.cmd.length&&T>=cmdT(n))n++;const s=CFG.cmd.slice(0,n),sz=STEP>0?46:Math.min(88,640/(CFG.cmd.length*.6)),cy=-105;
    tx('>',-365,cy-(STEP>0?28:0),sz,'#F77FA0','JB');tx(s,-365+sz*.95,cy-(STEP>0?28:0),sz,WHITE,'JB');
    if(T<TE&&(CK*2.2%1<.6))g.fillRect(-365+sz*(.95+n*.6)+4,-105-sz*.5,sz*.5,sz);
    STAGES.forEach(([n,r],i)=>{if(STEP<=i)return;const y=-42+i*46,d=STEP>=i+1;
      if(i<5&&STEP>i+.5){g.fillStyle='#6B4A74';g.fillRect(-359,y+14,4,18)}
      if(d){circ(-357,y,13,i<4?'#FFB617':'#7FE0C8');tx('✓',-357,y+1,18,INK,'Bri','center',800)}
      else{g.lineWidth=5;g.strokeStyle='#FFB617';g.lineCap='round';g.beginPath();const q=CK*9;g.arc(-357,y,10,q,q+4.2);g.stroke()}
      tx(n,-326,y,34,d?WHITE:'#FFB617','JB');if(d||(n=='ask'&&STEP>i+.25))tx(d?r:r.replace(/ yes$/,''),-182,y,34,d?'#CFE4FF':WHITE,'Bri','left',600)})})}
  g.restore()}
function laptop(){
  const hot=P==HOT,h=hot?cl(sg(1.6,6)):0;
  rr(-440,-556,920,1190,44,P.sh);
  screen();
  rr(-450,-8,900,618,36,P.edge);rr(-450,-8,900,606,36,P.body);
  if(h>0){g.save();rr(-450,-8,900,606,36);g.clip();const gr=g.createRadialGradient(0,300,20,0,300,520);gr.addColorStop(0,`rgba(255,96,30,${.85*h})`);gr.addColorStop(.6,`rgba(255,140,60,${.45*h})`);gr.addColorStop(1,'rgba(255,150,80,0)');g.fillStyle=gr;g.fillRect(-450,-8,900,606);g.restore()}
  rr(-190,-14,380,14,6,P.edge);rr(-7*KU-9,35,14*KU+13,5*KU+13,16,P.edge);
  keys.forEach(k=>{const p=pressed(k),y=k.y+p*5;rr(k.x+3,k.y+4,k.w-6,KU-6,9,'rgba(10,0,20,.45)');rr(k.x+3,y,k.w-6,KU-7,9,p>.1?YOLK:P.key);
    if(k.c!=' ')tx(k.c.toUpperCase().length>1?k.c:k.c.toUpperCase(),k.x+k.w/2,y+25,k.c.length>1?15:22,p>.1?INK:P.cap,'Bri','center',600)});
  rr(-185,350,370,228,20,P.edge);rr(-182,353,364,222,18,P.pad)}
const EGG=[0,462];
function eggAct(){
  if(P==HOT){
    if(T<1.5){const bob=Math.sin(CK*6)*8,x=0,y=300+bob,sc=1.25;
      const c=sg(1.0,1.5,out),sq=T>.9&&T<1.05?.93:1;
      g.globalAlpha=.28*(1-c);g.beginPath();g.ellipse(30,480,120*sc,80*sc,0,0,7);g.fillStyle='#5A0A14';g.fill();g.globalAlpha=1;
      if(T>=1){const f=inn(cl((T-1)/.5));at(0,mix(y,EGG[1],f),mix(1.35,1,f),0,()=>yolk(1,'panic'))}
      const wb=Math.sin(CK*22)*.05*(T>.4?1:0);
      if(c<1){at(x-c*60,y-c*620,sc,wb-c*1.1,()=>{shell('top');},sc*sq);at(x+c*560,y-c*140,sc,wb+c*1.7,()=>{shell('bot');if(T<1){g.translate(0,42);face(T>.55?'panic':'calm',1.1)}},sc*sq)}
      if(T>.55&&T<1){at(x,y,sc,wb,()=>{g.beginPath();g.lineWidth=6;g.strokeStyle=INK;g.lineJoin='round';const n=Math.ceil(cl((T-.55)/.3)*7);for(let i=0;i<=n;i++)g.lineTo(ZZ[i]*.83,i%2?-14:16);g.stroke()})}
    }else{const s=el(cl((T-1.5)/.9)),j=sg(3,6);at(EGG[0]+Math.sin(CK*47)*2.2*j,EGG[1]+Math.cos(CK*53)*2*j,1,.04*Math.sin(CK*2),()=>fried(.35+.65*s,sg(1.8,6),'panic'))}
  }else if(T<21){const b=sg(18.7,19.3),up=sg(19.25,19.7,back);
    if(up<=0)at(EGG[0],EGG[1],1,0,()=>fried(1-.62*b,(1-sg(12.2,18.6))*.9,b>0?'calm':T>12.6?'calm':'panic'));
    else wholeEgg(EGG[0],EGG[1]-Math.sin(up*Math.PI)*0-40*cl(up),1)
  }else wholeEgg(EGG[0],EGG[1]-40,1)}
function wholeEgg(x,y,s){ // halves arrive & close at 19.75
  const c=1-sg(19.3,19.75,inn),pop=T>19.75?1+.12*Math.exp(-(T-19.75)*7)*Math.cos((T-19.75)*28):1,hop=Math.abs(Math.sin(cl((T-20.25)/.9)*Math.PI*2))*46;
  if(c<=0){g.beginPath();g.ellipse(x+22,y+112,100-hop*.5,30,0,0,7);g.fillStyle='rgba(25,60,110,.25)';g.fill()}
  at(x,y-hop,s*pop,.05*Math.sin(CK*5),()=>{if(c>0)yolk(1,'calm');at(-c*60,-c*620,1,-c*1.1,()=>shell('top'));at(c*560,c*140,1,c*1.7,()=>shell('bot'));if(c<=0){g.save();g.translate(0,30);face('calm',1.1);g.restore();beanie(sg(20.9,21.25,out))}},s*(2-pop))}
function steam(k){if(k<=0||P!=HOT)return;g.lineCap='round';for(let i=0;i<9;i++){const ph=(CK*.55+rnd(i))%1,x=-300+i*75,y0=410-ph*430;g.globalAlpha=k*.5*Math.sin(ph*Math.PI);g.strokeStyle='#FFE3C2';g.lineWidth=15;g.beginPath();for(let q=0;q<=14;q++)g.lineTo(x+Math.sin(q*.55+CK*5+i)*17,y0-q*9);g.stroke()}g.globalAlpha=1}

function snow(){if(P!=COOL||T<TE)return;for(let i=0;i<46;i++){const sp=90+rnd(i)*150,y=(CK*sp+rnd(i+7)*H*1.1)%(H+40)-20,x=rnd(i+31)*W+Math.sin(CK*1.2+i)*30;g.globalAlpha=.9*cl((T-TE)*2);circ(x,y,4+rnd(i+3)*8,'#fff')}g.globalAlpha=1}

// ---------- one frame
function pass(p){P=p;g.fillStyle=P.bg;g.fillRect(0,0,W,H);
  g.save();g.translate(S.x,S.y);g.scale(S.s,S.s);g.translate(0,-15);
  const n=Math.ceil((W+H)/S.s/150)+2;g.fillStyle=P.st;for(let i=-n;i<n;i++){g.fillRect(i*150,-n*150,75,n*300);g.fillRect(-n*150,i*150,n*300,75)}
  laptop();eggAct();steam(1);g.restore();snow()}
// hot and cool are story times, k is how far the cold circle has spread (0 to 1)
function frame(ctx,w,h,stage,clock,hot,cool,k,step){STEP=step;g=ctx;W=w;H=h;S=stage;CK=clock;
  if(k<1){T=hot;pass(HOT)}
  if(k<=0)return;
  T=cool;if(k>=1){pass(COOL);return}
  const x=S.x+EX*S.s,y=S.y+(EY-15)*S.s,r=k*Math.hypot(W,H)*1.02;g.save();circ(x,y,r+Math.min(34,r),'#fff');g.beginPath();g.arc(x,y,r,0,7);g.clip();pass(COOL);g.restore()}
// the egg on its own, for the install section
function mascot(ctx,w,h,cold){g=ctx;W=w;H=h;CK=1;g.clearRect(0,0,w,h);const s=Math.min(w/340,h/390);
  g.save();g.translate(w/2,h/2);g.scale(s,s);
  if(cold){g.beginPath();g.ellipse(18,158,104,24,0,0,7);g.fillStyle='rgba(25,60,110,.25)';g.fill();at(0,45,1,.04,()=>{shell();g.save();g.translate(0,30);face('calm',1.1);g.restore();beanie(1)})}
  else at(-8,20,.76,.05,()=>fried(1,.9,'panic'));
  g.restore()}
