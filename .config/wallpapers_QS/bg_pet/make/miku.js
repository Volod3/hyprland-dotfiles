// Міку: модель FBX (Tda-стиль), тулуб чібі масштабом кісток, обличчя — накладки на поверхні
import * as T from 'three';
import {FBXLoader} from 'three/examples/jsm/loaders/FBXLoader.js';
const MAP0={'肌':'k_Hada','おみあし':'k_huku1','face00':'k_face_MikuAp','face01':'k_face_MikuAp','eye_hi':'k_face_MikuAp','eye_hi2':'k_face_MikuAp','hairshadow':'k_face_MikuAp','body02':'k_huku1',
 'スカート腕ヘドフォン1':'k_huku1','スカート腕ヘドフォン':'k_huku1','ブラウス':'k_huku2','光る1':'k_hika','光る':'k_hika','lens':'k_hika','Other':'k_Hada','Material':'k_huku1'};
const MAP=MAP0;
export async function doll(opt={}){
  const m=await new FBXLoader().loadAsync('/models/miku/miku.fbx'); const B={}; let mesh; m.traverse(o=>{ if(o.isBone&&!B[o.name])B[o.name]=o; if(o.isSkinnedMesh)mesh=o; });
  m.updateMatrixWorld(true);
  const at=(c,p)=>{ if(B[c]&&B[p]) B[p].attach(B[c]) };
  at('肩R','上半身2'); at('足L','下半身'); at('足DL','下半身'); at('_shadow_足DL','下半身');
  const grad=new T.DataTexture(new Uint8Array([150,150,150,255, 226,226,226,255, 255,255,255,255]),3,1); grad.minFilter=grad.magFilter=T.NearestFilter; grad.needsUpdate=true;
  const tl=new T.TextureLoader(), tx={}; for(const n of new Set(Object.values(MAP))){ const t=await tl.loadAsync('/models/miku/'+n+'.webp'); t.colorSpace=T.SRGBColorSpace; t.wrapS=t.wrapT=T.RepeatWrapping; t.anisotropy=8; tx[n]=t; }
  mesh.material=[].concat(mesh.material).map(x=>{ const hair=/^hair0/.test(x.name), sock=x.name==='おみあし', glow=/光る/.test(x.name);
    const q=new T.MeshToonMaterial({name:x.name,gradientMap:grad,side:T.DoubleSide,color:hair?(x.name==='hair01'?0x2fa8a6:0x4fd0ca):sock?0x35303f:0xffffff,map:hair||sock?null:tx[MAP[x.name]],alphaTest:/eye_hi|face|hairshadow|lens|光/.test(x.name)?0.02:0.4,transparent:/eye_hi|face01|hairshadow|lens/.test(x.name)});
    if(glow){q.emissive=new T.Color(0x4ff0e8);q.emissiveIntensity=.55;q.emissiveMap=q.map} q.visible=x.name!=='Material'; q.userData.outlineParameters={thickness:opt.line??.0035,color:hair?[.05,.27,.32]:[.12,.1,.18],alpha:1,visible:x.name!=='Material'&&!/eye_hi|hairshadow|lens|光/.test(x.name)}; return q; });
  mesh.frustumCulled=false; const rest={}; for(const k in B) rest[k]={q:B[k].quaternion.clone(),p:B[k].position.clone(),s:B[k].scale.clone()};
  // чібі: велика голова, коротші ноги й тулуб (масштаб кістки — уздовж неї й упоперек)
  if(opt.chibi!==false){ const k=(n,v)=>{ if(B[n]) B[n].scale.setScalar(v) }; k('頭',opt.head??1.9); for(const c of 'LR') for(const n of ['髪１'+c]) k(n,opt.tail??.6);
    for(const c of 'LR') for(const n of ['足'+c,'足D'+c]) k(n,.66); for(const n of ['腕L','腕R']) k(n,.92); }
  face(m,B,mesh);
  for(const n in B) rest[n].s.copy(B[n].scale);
  const look=on=>{ for(const k in F) F[k].visible=on.includes(k); const eyes=!(F.shut.visible||F.joy.visible); for(const x of mesh.material) if(/face01|eye_hi/.test(x.name)) x.visible=eyes; };
  const ground=()=>{ const v=new T.Vector3(); let y=1e9; for(const c of 'LR'){ B['足首D'+c].getWorldPosition(v); y=Math.min(y,v.y) } return y-700*.66 };
  const chains=[]; for(const c of 'LR'){ chains.push([[1,2,3,4,5,6,7,8].map(i=>'髪'+'０１２３４５６７８'[i]+c),.15,.032,.26], [['もみあげ１'+c,'もみあげ２'+c],.3,.03,.35]) }
  for(let i=0;i<8;i++) chains.push([[0,1,2].map(j=>`スカート_${j}_${i}`),.55,0,.45]);
  chains.push([['ﾈｸﾀｲ０','ﾈｸﾀｲ１','ﾈｸﾀｲ２','ﾈｸﾀｲ３','ﾈｸﾀｲ４'],.4,.03,.4], [['アホ毛１','アホ毛２'],.35,0,.25]);
  return {m,B,rest,look,ground,chains,tip:300};
}
function lights_unused(s){ s.add(new T.AmbientLight(0xffffff,1.35)); const d=new T.DirectionalLight(0xffffff,1.9); d.position.set(1.2,2.2,3); s.add(d); }

// Обличчя: заплющені очі й рот накладками, що лежать на поверхні обличчя (у моделі виразів немає)
const F={};
function face(m,B,mesh){
  const keep={}; for(const n in B) keep[n]=B[n].scale.clone(); for(const n in B) B[n].scale.setScalar(1); m.updateMatrixWorld(true);
  const src=mesh.geometry, idx=[]; for(const g of src.groups) if(g.materialIndex===2||g.materialIndex===3) for(let i=g.start;i<g.start+g.count;i++) idx.push(i);
  const g2=new T.BufferGeometry(), P=new Float32Array(idx.length*3), v=new T.Vector3(); idx.forEach((i,k)=>{ mesh.getVertexPosition(i,v); v.applyMatrix4(mesh.matrixWorld); v.toArray(P,k*3) }); g2.setAttribute('position',new T.BufferAttribute(P,3));
  const surf=new T.Mesh(g2,new T.MeshBasicMaterial({side:T.DoubleSide})), ray=new T.Raycaster();
  const z=(x,y)=>{ ray.set(new T.Vector3(x,y,9000),new T.Vector3(0,0,-1)); const h=ray.intersectObject(surf); return h.length?h[0].point.z:900 };
  const flat=(pts,color,lift,name)=>{ // випукла пляма: віяло з кільцями, кожна точка — на поверхні
    const n=pts.length, c=pts.reduce((a,p)=>[a[0]+p[0]/n,a[1]+p[1]/n],[0,0]), V=[], I=[], R=4; V.push(c[0],c[1],z(...c)+lift);
    for(let r=1;r<=R;r++) for(const p of pts){ const x=c[0]+(p[0]-c[0])*r/R,y=c[1]+(p[1]-c[1])*r/R; V.push(x,y,z(x,y)+lift) }
    for(let i=0;i<n;i++){ I.push(0,1+i,1+(i+1)%n); for(let r=1;r<R;r++){ const a=1+(r-1)*n+i,b=1+(r-1)*n+(i+1)%n,e=a+n,f=b+n; I.push(a,e,b,b,e,f) } }
    const g=new T.BufferGeometry(); g.setAttribute('position',new T.Float32BufferAttribute(V,3)); g.setIndex(I); const q=new T.MeshBasicMaterial({color,side:T.DoubleSide}); q.userData.outlineParameters={visible:false}; const o=new T.Mesh(g,q); return o; };
  const line=(f,x0,x1,w,color,lift)=>{ const n=18,V=[],I=[]; for(let i=0;i<=n;i++){ const t=i/n,x=x0+(x1-x0)*t,y=f(t),k=w*(.35+.65*Math.sin(Math.PI*Math.min(1,Math.max(0,t)))); for(const s of [k,-k*.55]) V.push(x,y+s,z(x,y+s)+lift); if(i<n) I.push(i*2,i*2+1,i*2+2,i*2+1,i*2+3,i*2+2) }
    const g=new T.BufferGeometry(); g.setAttribute('position',new T.Float32BufferAttribute(V,3)); g.setIndex(I); const q=new T.MeshBasicMaterial({color,side:T.DoubleSide}); q.userData.outlineParameters={visible:false}; return new T.Mesh(g,q); };
  const oval=(x,y,a,b,n=26)=>Array.from({length:n},(_,i)=>[x+Math.cos(i/n*6.2832)*a,y+Math.sin(i/n*6.2832)*b]);
  const SKIN=0xfde3d6, INK=0x2b2336, add=(k,...o)=>{ const g=new T.Group(); g.add(...o); g.visible=false; m.add(g); g.updateMatrixWorld(true); F[k]=g; B['頭'].attach(g); };
  const E=290, Y=10305, lids=up=>[-1,1].flatMap(s=>[flat(oval(s*E,Y,196,178),SKIN,14), line(t=>Y-30+(up?95:-80)*Math.sin(Math.PI*t)-(up?20:-30),s*E-165,s*E+165,30,INK,24)]);
  const mInv=new T.Matrix4().copy(m.matrixWorld).invert();
  const fix=l=>l.map(o=>{ o.geometry.applyMatrix4(mInv); return o });
  add('shut',...fix(lids(false))); add('joy',...fix(lids(true)));
  const M=9915, cover=()=>flat(oval(0,M,150,62),SKIN,10);
  const lipD=(w,h)=>{ const p=[]; for(let i=0;i<=12;i++){const t=i/12; p.push([-w+2*w*t,M+34+14*Math.pow(2*t-1,2)])} for(let i=1;i<14;i++){const a=Math.PI*i/14; p.push([w*Math.cos(a),M+38-h*Math.sin(a)])} return p };
  add('smile',...fix([cover(), line(t=>M+18-46*Math.sin(Math.PI*t),-105,105,17,0x8a3b46,20)]));
  add('open',...fix([cover(), flat(lipD(98,120),0xa63a4a,20), flat(oval(0,M-46,50,28),0xff8f96,30)]));
  add('oh',...fix([cover(), flat(oval(0,M-8,44,54),0xa63a4a,20)]));
  for(const n in B) B[n].scale.copy(keep[n]);
}
