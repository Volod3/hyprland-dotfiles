// Мамбо: модель GLB (уже чібі), вирази — зсув клітинок в атласах очей і рота
import * as T from 'three';
import {GLTFLoader} from 'three/examples/jsm/loaders/GLTFLoader.js';

const S = 8400;            // метри моделі → одиниці кадру (висота ≈ 10300 — під кадр у rig.js)
// клітинки атласів: очі — пара клітинок 1/8 ширини, рядки по 1/8; рот — 1/4 ширини, рядки по 1/8
const EYE = {open: [0, 0], half: [3, 0], shut: [0, 2], joy: [1, 2], x: [3, 1], star: [1, 3], spin: [2, 3], wide: [0, 3]};
const MOUTH = {none: [0, 0], smile: [1, 0], open: [2, 0], frown: [3, 0], oh: [1, 1], grin: [2, 1], wave: [3, 2], kiss: [2, 2], wide: [1, 2], cat: [3, 3]};
// вирази з анімацій: імена з rig.js
const ALIAS = {shut: ['shut', null], joy: ['joy', null], smile: [null, 'smile'], open: [null, 'open'], oh: [null, 'oh'], none: [null, null],
               dizzy: ['spin', 'wave'], x: ['x', null], star: ['star', null], grin: [null, 'grin'], half: ['half', null], wide: [null, 'wide'], cat: [null, 'cat'], ouch: ['x', 'wave']};
const PHYS = [  // префікс ланцюжка → жорсткість, вага, гальмування
    [/Hair/, .16, .03, .26], [/Ear/, .5, 0, .4], [/Ribbon/, .22, .04, .3], [/Skirt/, .55, 0, .45],
    [/Tail/, .12, .025, .22], [/Mantle|Hood/, .42, .02, .4], [/Sleeve/, .5, 0, .4]];

export async function doll() {
    const g = await new GLTFLoader().loadAsync('/models/mambo/mambo.glb');
    const m = new T.Group(), inner = g.scene; inner.scale.setScalar(S); m.add(inner); m.updateMatrixWorld(true);
    const B = {}; let eyes, mouth;
    const grad = new T.DataTexture(new Uint8Array([150,150,150,255, 226,226,226,255, 255,255,255,255]), 3, 1);
    grad.minFilter = grad.magFilter = T.NearestFilter; grad.needsUpdate = true;
    m.traverse(o => {
        if (o.isBone && !B[o.name]) B[o.name] = o;
        if (!o.isMesh) return;
        const x = o.material, name = x.name;
        const q = new T.MeshToonMaterial({name, gradientMap: grad, map: x.map, color: 0xffffff, side: T.DoubleSide,
                                         transparent: x.transparent || /Cheek|Eyes|Brows|Mouth/.test(name), alphaTest: x.transparent ? .01 : (x.alphaTest || .4),
                                         depthWrite: !/Cheek/.test(name)});
        if (q.map) { q.map = q.map.clone(); q.map.colorSpace = T.SRGBColorSpace; q.map.anisotropy = 8; q.map.needsUpdate = true; }
        q.visible = name !== 'Transparent';
        q.userData.outlineParameters = {thickness: .0042, color: /Hair/.test(name) ? [.22, .12, .1] : [.16, .1, .14], alpha: 1,
                                        visible: /Body|Hair|Tail/.test(name)};
        o.material = q; o.frustumCulled = false;
        if (name === 'Eyes') eyes = q; if (name === 'Mouth') mouth = q;
        if (name === 'Face' || name === 'Cheek') o.renderOrder = 0; if (/Eyes|Mouth|Brows/.test(name)) o.renderOrder = 2;
    });
    const rest = {}; for (const k in B) rest[k] = {q: B[k].quaternion.clone(), p: B[k].position.clone(), s: B[k].scale.clone()};
    const look = on => {
        let e = 'open', mo = 'none';
        for (const k of on) { const a = ALIAS[k]; if (!a) continue; if (a[0]) e = a[0]; if (a[1]) mo = a[1]; }
        const [ex, ey] = EYE[e], [mx, my] = MOUTH[mo];
        if (eyes?.map) eyes.map.offset.set(ex * .25, ey * .125);
        if (mouth?.map) mouth.map.offset.set(mx * .25, my * .125);
    };
    const ground = () => 0;
    // ланцюжки: Sp_..._00, _01, … — за префіксом
    const groups = {};
    for (const n in B) { const r = /^(Sp_.+)_(\d\d)$/.exec(n); if (r && !/Bust/.test(r[1])) (groups[r[1]] ??= []).push(n); }
    const chains = [];
    for (const [k, l] of Object.entries(groups)) { const p = PHYS.find(p => p[0].test(k)); if (p) chains.push([l.sort(), p[1], p[2], p[3]]); }
    for (const c of 'LR') chains.push([[`Ear_01_${c}`, `Ear_02_${c}`], .5, 0, .4]);
    chains.push([['しっぽ'], .12, .02, .22]);
    return {m, B, rest, look, ground, chains, tip: 300 / S, nod: .4};
}
