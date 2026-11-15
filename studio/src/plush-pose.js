import { Color, Matrix3, Quaternion, Vector3 } from 'three';

const axisX = new Vector3(1,0,0);
const area = {
  Head:'head', EarL:'ear', EarR:'ear', Bow:'bow', EyeL:'eye', EyeR:'eye',
  Trunk0:'trunk', Trunk1:'curl', Trunk2:'curl', Trunk3:'curl', Front:'front', Back:'back'
};
const scaleFields = [
  'bodyWidth','bodyHeight','bodyDepth','headSize','earSize','earLength','earWidth',
  'trunkLength','trunkWidth','legSize','frontLength','backLength','footWidth',
  'eyeSize','bowSize','furLength'
];
const offsetFields = [
  'earTilt','earForward','trunkCurl','footSpacing','eyeHeight','eyeForward',
  'bowHeight','bowForward','bowTilt'
];
const fabric = {
  'Rosewater plush':'furColor', 'Rose stitch':'furColor', 'Inner ear velvet':'furColor',
  'Cocoa embroidery':'eyeColor', 'Ivory ribbon linen':'bowColor'
};
const colorDefaults = {furColor:'#efbdc2', eyeColor:'#503937', bowColor:'#e5d8ad'};

export function createPose(model, outer) {
  const parts = [], fibers = [], colors = new Map();
  model.updateWorldMatrix(true,true);
  model.traverse(node => {
    if (node.isBone && node.name in area) {
      parts.push({
        bone:node, kind:area[node.name], parentInverse:new Matrix3().setFromMatrix4(node.parent.matrixWorld).invert(),
        basePosition:node.position.clone(), baseRotation:node.quaternion.clone(), baseScale:node.scale.clone(),
        offset:new Vector3(), turn:new Quaternion(), stretch:new Vector3(1,1,1)
      });
    }
    if (!node.isMesh) return;
    const nap = node.morphTargetDictionary?.Nap;
    if (nap != null) fibers.push({node,nap});
    for (const material of [].concat(node.material)) {
      const key = fabric[material.name];
      if (key) colors.set(material,{base:material.color.clone(),key});
    }
  });
  if (parts.length !== Object.keys(area).length || colors.size !== Object.keys(fabric).length || !fibers.length) {
    throw new Error('模型版本不相容，請重新整理載入新版造型室');
  }
  function capture() {
    for (const p of parts) {
      p.basePosition.copy(p.bone.position);
      p.baseRotation.copy(p.bone.quaternion);
      p.baseScale.copy(p.bone.scale);
    }
  }
  function restore() {
    for (const p of parts) {
      p.bone.position.copy(p.basePosition);
      p.bone.quaternion.copy(p.baseRotation);
      p.bone.scale.copy(p.baseScale);
    }
  }
  function apply() {
    for (const p of parts) {
      p.bone.position.copy(p.basePosition).add(p.offset);
      p.bone.quaternion.copy(p.baseRotation).multiply(p.turn);
      p.bone.scale.copy(p.baseScale).multiply(p.stretch);
    }
  }
  function setProfile(values = {}) {
    const profile = {};
    for (const field of scaleFields) profile[field] = Number.isFinite(values[field]) ? values[field] : 1;
    for (const field of offsetFields) profile[field] = Number.isFinite(values[field]) ? values[field] : 0;
    outer.scale.set(profile.bodyWidth,profile.bodyHeight,profile.bodyDepth);
    for (const p of parts) {
      const s=p.stretch, d=p.offset;
      let angle = 0;
      s.setScalar(1); d.setScalar(0);
      switch (p.kind) {
        case 'head': s.setScalar(profile.headSize); break;
        case 'ear':
          s.set(1,profile.earLength,profile.earWidth).multiplyScalar(profile.earSize);
          angle=profile.earTilt; d.z=profile.earForward; break;
        case 'trunk': s.set(profile.trunkWidth,1,profile.trunkWidth).multiplyScalar(profile.trunkLength); break;
        case 'curl': angle=profile.trunkCurl*.45; break;
        case 'front': case 'back':
          s.set(profile.footWidth,p.kind==='front'?profile.frontLength:profile.backLength,profile.footWidth).multiplyScalar(profile.legSize);
          d.z=profile.footSpacing*(p.kind==='front'?.5:-.5); break;
        case 'eye': s.setScalar(profile.eyeSize); d.y=profile.eyeHeight; d.z=profile.eyeForward; break;
        case 'bow': s.setScalar(profile.bowSize); angle=profile.bowTilt; d.y=profile.bowHeight; d.z=profile.bowForward; break;
      }
      d.applyMatrix3(p.parentInverse);
      p.turn.setFromAxisAngle(axisX,angle*Math.PI/180);
    }
    for (const {node,nap} of fibers) node.morphTargetInfluences[nap] = profile.furLength-1;
    for (const [material,{base,key}] of colors) {
      const reference = new Color(colorDefaults[key]);
      const tint = new Color(/^#[0-9a-f]{6}$/i.test(values[key]) ? values[key] : colorDefaults[key]);
      material.color.setRGB(base.r*tint.r/reference.r,base.g*tint.g/reference.g,base.b*tint.b/reference.b);
    }
    apply();
  }
  return {restore,capture,apply,setProfile};
}
