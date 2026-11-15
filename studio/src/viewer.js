import {
  AmbientLight, AnimationMixer, CanvasTexture, Color, DirectionalLight, Group,
  HemisphereLight, Mesh, MeshBasicMaterial, OrthographicCamera, PlaneGeometry,
  Scene, SRGBColorSpace, Vector3, WebGLRenderer
} from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

import {createPose} from './plush-pose.js';
import {storyMaterial,createStage,createInkPass} from './storybook.js';
const views = {
  game: new Vector3(.16,.73,.99),
  side: new Vector3(1, .045, 0),
  three: new Vector3(.88, .12, .55),
  front: new Vector3(.01, .06, 1)
};

async function loadPlush() {
  const url = new URL('./assets/yuanyuan.glb.gz', import.meta.url);
  const response = await fetch(url);
  if (!response.ok) throw new Error('無法讀取圓圓模型 (' + response.status + ')');
  let data = await response.arrayBuffer();
  const signature = new Uint8Array(data, 0, 2);
  // Some static hosts automatically decode precompressed responses.
  if (signature[0] === 0x1f && signature[1] === 0x8b) {
    const stream = new Blob([data]).stream().pipeThrough(new DecompressionStream('gzip'));
    data = await new Response(stream).arrayBuffer();
  }
  return new GLTFLoader().parseAsync(data, url.href);
}

function addShadow(scene) {
  const swatch = document.createElement('canvas');
  swatch.width = swatch.height = 256;
  const ctx = swatch.getContext('2d');
  const gradient = ctx.createRadialGradient(128, 128, 0, 128, 128, 125);
  gradient.addColorStop(0, 'rgba(74,44,65,.37)');
  gradient.addColorStop(.45, 'rgba(93,65,77,.20)');
  gradient.addColorStop(1, 'rgba(90,66,76,0)');
  ctx.fillStyle = gradient;
  ctx.fillRect(0, 0, 256, 256);
  const texture = new CanvasTexture(swatch);
  texture.colorSpace = SRGBColorSpace;
  const mesh = new Mesh(new PlaneGeometry(2.35, 2.7), new MeshBasicMaterial({
    map: texture, transparent: true, depthWrite: false, toneMapped: false
  }));
  mesh.rotation.x = -Math.PI/2;
  mesh.position.set(-.08, -.078, -.10);
  scene.add(mesh);
  return mesh;
}

export async function createViewer(container) {
  const asset = await loadPlush();
  const renderer = new WebGLRenderer({ antialias: true, alpha: true, powerPreference: 'high-performance' });
  renderer.outputColorSpace = SRGBColorSpace;
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.65));
  renderer.setClearColor(0x000000, 0);
  const canvas = renderer.domElement;
  Object.assign(canvas.style, {display:'block',width:'100%',height:'100%',touchAction:'none'});
  canvas.setAttribute('aria-label', '圓圓的即時 3D 模型，可拖曳旋轉、捲動縮放');
  container.appendChild(canvas);

  const scene = new Scene();
  const character = new Group();
  scene.add(character);
  character.add(asset.scene);
  const paints = new Map();
  asset.scene.traverse(node => {
    if (!node.isMesh) return;
    const apply = material => {
      if (!paints.has(material)) paints.set(material,storyMaterial(material));
      return paints.get(material);
    };
    node.material = Array.isArray(node.material) ? node.material.map(apply) : apply(node.material);
  });
  const pose = createPose(asset.scene,character);
  const mixer = new AnimationMixer(asset.scene);
  const actions = new Map(asset.animations.map(clip => [clip.name,mixer.clipAction(clip)]));
  let action = actions.get('idle');
  action.play();
  const plinth = createStage();
  scene.add(plinth);
  const shadow = addShadow(scene);
  const camera = new OrthographicCamera(-1.5,1.5,1.5,-1.5,.05,40);
  const ink = createInkPass(renderer,camera);
  const controls = new OrbitControls(camera, canvas);
  controls.target.set(0,.99,.04);
  controls.enablePan = false;
  controls.enableDamping = true;
  controls.dampingFactor = .14;
  controls.minZoom = .65;
  controls.maxZoom = 2.85;
  controls.minPolarAngle = .30;
  controls.maxPolarAngle = Math.PI*.545;
  function setView(view) {
    const direction = views[view] || views.side;
    controls.update();
    camera.position.copy(direction).normalize().multiplyScalar(6).add(controls.target);
    camera.zoom = 1;
    camera.updateProjectionMatrix();
    controls.update();
  }
  setView('side');
  function resize() {
    const width = Math.max(1, container.clientWidth);
    const height = Math.max(1, container.clientHeight);
    const aspect = width / height;
    // Keep the full side profile visible inside both a wide workbench and a portrait canvas.
    const span = Math.max(2.52, 2.08 / aspect);
    camera.left = -span*aspect/2;
    camera.right = span*aspect/2;
    camera.top = span/2;
    camera.bottom = -span/2;
    camera.updateProjectionMatrix();
    renderer.setSize(width,height,false);
    ink.resize(width,height,renderer.getPixelRatio());
  }
  const observer = new ResizeObserver(resize);
  observer.observe(container);
  resize();
  let playing = true;
  function setProfile(profile) {
    pose.setProfile(profile);
    shadow.scale.set(character.scale.x,character.scale.z,1);
  }
  function setClip(name) {
    const next = actions.get(name);
    if (!next || next===action) return;
    pose.restore(); action.stop(); action=next; action.reset().play();
    mixer.update(0); pose.capture(); pose.apply();
  }
  let previous = performance.now();
  renderer.setAnimationLoop(now => {
    const delta = Math.min(.06,Math.max(0,(now-previous)/1000));
    previous = now;
    pose.restore();
    if (playing) mixer.update(delta);
    pose.capture();pose.apply();
    controls.update();
    ink.render(scene);
  });
  return {
    setProfile, setView, setClip,
    setPlaying(value) { playing = Boolean(value); },
    dispose() {
      renderer.setAnimationLoop(null);
      observer.disconnect();
      controls.dispose();
      ink.dispose();
      scene.traverse(node => {
        if (!node.isMesh) return;
        node.geometry.dispose();
        for (const material of [].concat(node.material)) {
          material.map?.dispose();
          material.dispose();
        }
      });
      renderer.dispose();
      canvas.remove();
    }
  };
}
