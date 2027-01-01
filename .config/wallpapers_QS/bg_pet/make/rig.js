// Спільні рухи: обидві моделі мають MMD-кістки з тими самими іменами, тож пози однакові
import * as T from 'three';
import {OutlineEffect} from 'three/examples/jsm/effects/OutlineEffect.js';
import * as mambo from './mambo.js';
const CAST={mambo};  // нові персонажі: make/<хто>.js + запис у cast.json
function lights(s){ s.add(new T.AmbientLight(0xffffff,1.35)); const d=new T.DirectionalLight(0xffffff,1.9); d.position.set(1.2,2.2,3); s.add(d); }
const S=Math.sin,C=Math.cos,TAU=Math.PI*2,D=Math.PI/180, X=new T.Vector3(1,0,0),Y=new T.Vector3(0,1,0),Z=new T.Vector3(0,0,1);
let foot=0, r,fx,s,d,cam,wr={},chains=[]; const W=560,H=600, UN=10900; // кадр: UN одиниць на висоту H·0.92
export const px=H/ (UN*1.12);
async function init(who){
  r=new T.WebGLRenderer({antialias:true,alpha:true,preserveDrawingBuffer:true}); r.setPixelRatio(1); r.setSize(W,H); r.setClearColor(0,0); fx=new OutlineEffect(r); s=new T.Scene(); lights(s); d=await CAST[who].doll({line:.0042}); s.add(d.m); d.m.updateMatrixWorld(true); foot=d.ground();
  for(const n in d.B) wr[n]=d.B[n].parent.getWorldQuaternion(new T.Quaternion());
  const hw=W/px/2; cam=new T.OrthographicCamera(-hw,hw,H/px*.94,-H/px*.06,-99999,99999); cam.position.set(0,0,2e4); cam.lookAt(0,0,0);
  for(const [ns,k,g,dr] of d.chains){ const l=ns.filter(n=>d.B[n]); if(l.length) chains.push({l,k,g,dr}) }
  for(const c of chains) c.n=c.l.map(n=>{ const b=d.B[n], kid=b.children.find(o=>o.isBone); const t=kid?kid.position.clone():new T.Vector3(0,b.position.length()||d.tip,0); if(t.length()<d.tip/300)t.set(0,d.tip,0); return {b,tail:t,rq:b.quaternion.clone(),cur:null,prev:null} });
}
const q=new T.Quaternion(),q2=new T.Quaternion();
const turn=(n,x=0,y=0,z=0)=>{ const b=d.B[n]; if(!b)return; q.setFromEuler(new T.Euler(x*D,y*D,z*D,'YXZ')); q2.copy(wr[n]); b.quaternion.copy(q2.clone().invert().multiply(q).multiply(q2).multiply(b.quaternion)); };
const leg=(c,x,z=0,knee=0,foot=0)=>{ for(const s of ['','D']){ turn('足'+s+c,x,0,z); turn('ひざ'+s+c,knee,0,0); turn('足首'+s+c,foot,0,0) } };
const arm=(c,x,z,el=0,ez=0)=>{ const k=c==='L'?1:-1; turn('腕'+c,x,0,z*k); turn('ひじ'+c,el,0,ez*k) }; // z<0 — опустити
function reset(){ face=[]; for(const n in d.rest){ d.B[n].quaternion.copy(d.rest[n].q); d.B[n].position.copy(d.rest[n].p) } d.m.position.set(0,0,0); d.m.rotation.set(0,0,0); d.m.rotation.order='XYZ'; }
function physics(first){
  const w=new T.Vector3(),w1=new T.Vector3(),wq=new T.Quaternion(),dir=new T.Vector3(),to=new T.Vector3();
  for(const c of chains) for(const n of c.n){ const b=n.b; b.quaternion.copy(n.rq); b.updateMatrixWorld(true); w.setFromMatrixPosition(b.matrixWorld); const goal=n.tail.clone().applyMatrix4(b.matrixWorld), L=goal.distanceTo(w);
    if(!n.cur||first){ n.cur=goal.clone(); n.prev=goal.clone() }
    const nx=n.cur.clone().add(n.cur.clone().sub(n.prev).multiplyScalar(1-c.dr)).add(goal.clone().sub(n.cur).multiplyScalar(c.k)); nx.y-=L*c.g; nx.sub(w).setLength(L).add(w); n.prev=n.cur; n.cur=nx;
    b.parent.getWorldQuaternion(wq); dir.copy(goal).sub(w).normalize(); to.copy(nx).sub(w).normalize(); q.setFromUnitVectors(dir,to); b.quaternion.copy(wq.clone().invert().multiply(q).multiply(wq).multiply(n.rq)); b.updateMatrixWorld(true); }
}
let face=[]; const show=(...k)=>face.push(...k), stand=()=>{ arm('L',0,-36,-10,6); arm('R',0,-36,-10,6) };
// u — 0…1 по колу; кожна функція ставить позу
const A={
 idle:{sec:4,yaw:14,f:u=>{ const a=u*TAU; stand(); turn('上半身',S(a)*1.2,0,S(a)*1); turn('頭',-S(a+.6)*2,S(a)*5,-S(a)*3); arm('L',S(a)*2,-S(a)*2); arm('R',-S(a)*2,-S(a)*2); turn('下半身',0,0,-S(a)*1.2); d.m.position.y=S(a*2)*18; show('smile'); if(Math.abs(u-.30)<.018||Math.abs(u-.82)<.018)show('shut') }},
 walk:{sec:.8,yaw:46,f:u=>{ const a=u*TAU,k=S(a); for(const [c,g] of [['L',1],['R',-1]]){ const v=S(a)*g,w=C(a)*g; leg(c,-v*27+3,0,Math.max(0,w)*46+6,-Math.max(0,w)*14) } arm('L',k*30,-34,-22); arm('R',-k*30,-34,-22); turn('上半身',3,k*7,0); turn('頭',-2,-k*6,k*2); turn('下半身',0,-k*6,0); d.m.position.y=-60+Math.abs(C(a))*110; show('smile') }},
 held:{sec:1.2,yaw:10,f:u=>{ const a=u*TAU; arm('L',S(a)*8,62+S(a*2)*7,-12,14); arm('R',-S(a)*8,62-S(a*2)*7,-12,14); leg('L',-14+S(a)*16,4,24+S(a+1)*16,20); leg('R',-14-S(a)*16,-4,24-S(a+1)*16,20); turn('頭',-6,S(a)*7,S(a)*6); turn('上半身',0,0,S(a)*3); d.m.position.y=250; show('joy','oh','x') }},
 air:{sec:.7,yaw:22,f:u=>{ const a=u*TAU; arm('L',S(a)*14,48+C(a)*14,-14); arm('R',-S(a)*14,48-C(a)*14,-14); leg('L',-30+S(a)*12,8,34); leg('R',16-S(a)*12,-8,42); turn('頭',-10,0,S(a)*4); d.m.position.y=250; show('open') }},
 flit:{sec:1.6,yaw:42,f:u=>{ const a=u*TAU; d.m.rotation.x=0; turn('腰',24+S(a)*3,0,0); arm('L',38,-18+S(a)*8,-14); arm('R',38,-18-S(a)*8,-14); leg('L',14+S(a)*6,0,26,18); leg('R',26-S(a)*6,0,58,18); turn('頭',-20,0,0); d.m.position.y=430+S(a)*170; show('open') }},
 dance:{sec:4.16,yaw:0,f:u=>{ const b=u*TAU*4,a=u*TAU,k=S(b),h=Math.abs(k); d.m.rotation.y=S(a)*.5; d.m.position.y=-70+h*150; d.m.position.x=k*190; turn('下半身',0,k*10,k*8); turn('上半身',2,-k*8,-k*9); turn('頭',-3,k*6,k*11);
   const up=.5-.5*C(a*2); arm('L',-20*up+k*18*(1-up),-34+up*(96+k*16),-26-34*up,16*up); arm('R',-20*up-k*18*(1-up),-34+up*(96-k*16),-26-34*up,16*up);
   leg('L',-Math.max(0,k)*30,0,Math.max(0,k)*52+8,0); leg('R',-Math.max(0,-k)*30,0,Math.max(0,-k)*52+8,0); show(Math.floor(u*8)%4===3?'joy':'none','open') }},
 joy:{sec:.8,yaw:8,f:u=>{ const a=u*TAU,h=Math.abs(S(a)); d.m.position.y=h*620-40; arm('L',0,84+S(a*2)*10,-10); arm('R',0,84-S(a*2)*10,-10); leg('L',-h*10,h*7,h*44+6,h*14); leg('R',-h*10,-h*7,h*44+6,h*14); turn('頭',-7,0,S(a)*7); show('joy','open') }},
 wave:{sec:1,yaw:12,f:u=>{ const a=u*TAU; arm('L',-46,44,-20,30+S(a*2)*26); arm('R',0,-36,-12,6); turn('頭',-2,-4,8+S(a)*3); turn('上半身',0,0,-3+S(a)*1.5); leg('R',0,0,4); show('joy','open') }},
 talk:{sec:2.4,yaw:16,f:u=>{ const a=u*TAU; arm('L',-20+S(a)*9,-26+S(a*2)*7,-68+S(a*2)*16); arm('R',-3,-35,-16); turn('頭',S(a*2)*4,S(a)*6,S(a)*5); turn('上半身',1,S(a)*3,0); show(Math.floor(u*17)%3?'open':'smile') }},
 sleep:{sec:5,yaw:18,f:u=>{ const a=u*TAU; stand(); turn('上半身',7+S(a)*1.6,0,2); turn('頭',(21+S(a)*3)*(d.nod??1),6,9+S(a)*1.5); arm('L',-6,0,-10); arm('R',-6,0,-10); d.m.position.y=S(a)*14; show('shut',u<.5?'oh':'smile') }},
 dizzy:{sec:1.6,yaw:6,f:u=>{ const a=u*TAU; turn('上半身',C(a)*5,0,S(a)*8); turn('頭',C(a+.5)*9,0,S(a+.5)*14); arm('L',S(a)*12,-14+S(a)*10,-26); arm('R',-S(a)*12,-14-S(a)*10,-26); leg('L',0,3,5); leg('R',0,-3,5); d.m.position.x=S(a)*90; show('shut','oh','dizzy') }},

 // ── нові рухи Мамбо ──
 pat:{sec:2.4,yaw:10,f:u=>{ const a=u*TAU; arm('L',-38,-22,-74,10); arm('R',-38,-22,-74,10); turn('上半身',4,0,S(a)*3); turn('頭',8,S(a)*4,S(a)*11); turn('首',0,0,S(a)*3); d.m.position.y=Math.abs(S(a))*40; show('joy','cat') }},
 bonk:{sec:0.9,yaw:18,f:u=>{ const a=u*TAU; turn('上半身',-12+S(a*2)*3,0,S(a)*4); turn('頭',-12,0,S(a*2)*6); arm('L',S(a*2)*24,46+S(a*3)*26,-30); arm('R',-S(a*2)*24,46-S(a*3)*26,-30); leg('L',-12,5,14); leg('R',-6,-5,8); show('ouch') }},
 sit:{sec:4,yaw:48,f:u=>{ const a=u*TAU; leg('L',-84+S(a)*8,4,Math.max(0,S(a))*16,-20); leg('R',-84-S(a)*8,-4,Math.max(0,-S(a))*16,-20); turn('下半身',-6,0,0); turn('上半身',-4,0,0); arm('L',14,-58,-12); arm('R',14,-58,-12); turn('頭',-2+S(a*2)*2,S(a)*10,S(a)*4); d.m.position.y=-1060; show(Math.abs(u-.4)<.02?'shut':'smile') }},
 cheer:{sec:1.5,yaw:12,f:u=>{ const k=Math.floor(u*3), t=u*3-k, p=Math.pow(Math.sin(Math.min(1,t*1.6)*Math.PI/2),2)*(t<.62?1:1-(t-.62)/.38); arm('R',-16,-20+96*p,-70*(1-p),0); arm('L',-48,-12,-96,0); turn('上半身',-2*p,0,-4*p); turn('頭',-4*p,0,-3*p); d.m.position.y=k===2?Math.sin(Math.min(1,t*1.3)*Math.PI)*320:0; leg('L',0,2,0); leg('R',0,-2,0); show(k===2?'joy':'smile','open') }},
 trip:{sec:1.6,yaw:72,f:u=>{ const f=Math.min(1,Math.max(0,(u-.18)/.3)), e=f*f, lie=u>.48, a=u*TAU*3; d.m.rotation.order='YXZ'; d.m.rotation.x=e*Math.PI/2*.96; d.m.position.y=e*700; d.m.position.x=-e*4300; turn('上半身',14*(1-e),0,0); arm('L',-60-30*e,-10,-20); arm('R',-60-30*e,-10,-20); leg('L',u<.2?-30:(lie?0:-10),0,lie?30+S(a)*30:10); leg('R',u<.2?16:(lie?0:6),0,lie?30-S(a)*30:20); turn('頭',-10*e,0,0); show(lie?'ouch':'oh') }},
 look:{sec:3.4,yaw:10,f:u=>{ const a=u*TAU; arm('R',20,-30,-30,6); arm('L',20,-30,-30,6); turn('上半身',-3,0,0); turn('頭',-6,S(a)*34,S(a)*4); turn('上半身',0,S(a)*10,0); turn('下半身',0,S(a)*4,0); d.m.position.y=Math.abs(S(a*2))*20; show('smile') }},
 run:{sec:.52,yaw:52,f:u=>{ const a=u*TAU,k=S(a); for(const [c,g] of [['L',1],['R',-1]]){ const v=S(a)*g,w=C(a)*g; leg(c,-v*42+6,0,Math.max(0,w)*76+10,-Math.max(0,w)*20) } arm('L',k*48,-30,-84); arm('R',-k*48,-30,-84); turn('上半身',13,k*9,0); turn('頭',-8,-k*6,k*3); turn('下半身',0,-k*8,0); d.m.position.y=-40+Math.abs(C(a))*230; show('smile','open') }},
 yawn:{sec:2.4,yaw:14,f:u=>{ const p=Math.sin(Math.min(1,u*1.25)*Math.PI); arm('L',-8,-36+124*p,-14,0); arm('R',-8,-36+124*p,-14,0); turn('上半身',-8*p,0,0); turn('頭',-14*p,0,0); leg('L',0,2,0); leg('R',0,-2,0); d.m.position.y=p*60; show(p>.3?'shut':'smile',p>.3?'wide':'smile') }},
};
let ready={}; window.names=Object.keys(A);
window.render=async(who,name,only)=>{ ready[who]??=init(who); await ready[who]; const M=A[name], fps=30, n=Math.round(M.sec*fps), out=[], loops=Math.max(2,Math.ceil(4/M.sec));
  for(let i=0;i<n*(loops+1);i++){ const u=(i%n)/n; reset(); M.f(u); d.m.rotation.y+=M.yaw*D; d.m.position.y-=foot; d.look(face); d.m.updateMatrixWorld(true); physics(i===0);
    if(i>=n*loops && (!only||only.includes(i%n))){ fx.render(s,cam); out.push(r.domElement.toDataURL('image/png')) } }
  return out; };
