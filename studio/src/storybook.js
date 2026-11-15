import {
  ACESFilmicToneMapping, CircleGeometry, Color, CylinderGeometry, DepthTexture, DoubleSide, Group,
  HalfFloatType, Mesh, MeshBasicMaterial, MeshPhongMaterial, OrthographicCamera, PlaneGeometry,
  RingGeometry, Scene, ShaderMaterial, UnsignedIntType, Vector2, WebGLRenderTarget
} from 'three';

export function storyMaterial(source) {
  const m = new MeshPhongMaterial({color:source.color, side:DoubleSide});
  m.name = source.name;
  const nap = source.name.includes('plush') ? 1 : 0;
  m.onBeforeCompile = shader => {
    shader.uniforms.nap = {value:nap};
    shader.fragmentShader = shader.fragmentShader.replace('void main() {', `
uniform float nap;
float paintBand(float facing) {
  return .14+.25*smoothstep(-.28,-.16,facing)+.42*smoothstep(.19,.29,facing)+.15*smoothstep(.76,.85,facing);
}
void main() {`).replace(/vec3 outgoingLight = [^;]+;/, `
  vec3 paint=max(mix(vec3(dot(diffuseColor.rgb,vec3(.2126,.7152,.0722))),diffuseColor.rgb,1.16),vec3(.001));
  vec3 eye=vec3(0.,0.,1.);
  vec3 key=mat3(viewMatrix)*normalize(vec3(-.89,.344,-.295));
  vec3 fill=mat3(viewMatrix)*normalize(vec3(.557,.5,-.664));
  float edge=pow(1.-max(dot(normal,eye),0.),3.);
  vec3 direct=vec3(1.,.896,.738)*1.78*paintBand(dot(normal,key))
        +vec3(.716,.815,.847)*.19*paintBand(dot(normal,fill));
  vec3 shine=vec3(1.,.896,.738)*.043*smoothstep(.962,.977,dot(normalize(eye+key),normal));
  vec3 outgoingLight=paint*(vec3(.34,.37,.43)+edge*nap*.18+direct)+shine;`);
  };
  return m;
}

export function createStage() {
  const group = new Group();
  const base = new Mesh(new CylinderGeometry(1.43,1.38,.12,80),new MeshBasicMaterial({color:0x897150}));
  base.position.y=-.12; group.add(base);
  const table = new Mesh(new CircleGeometry(1.41,80),new MeshBasicMaterial({color:0x5c756b}));
  table.rotation.x=-Math.PI/2;table.position.y=-.057;group.add(table);
  for (const radius of [1.28,1.32]) {
    const ring = new Mesh(new RingGeometry(radius,radius+.008,80),new MeshBasicMaterial({color:0xc6ab72}));
    ring.rotation.x=-Math.PI/2; ring.position.y=-.055; group.add(ring);
  }
  return group;
}

export function createInkPass(renderer,camera) {
  renderer.toneMapping=ACESFilmicToneMapping;
  renderer.toneMappingExposure=1.06;
  const target=new WebGLRenderTarget(1,1,{
    type:renderer.extensions.has('EXT_color_buffer_float') ? HalfFloatType : undefined,
    depthTexture:new DepthTexture(1,1,UnsignedIntType)
  });
  const material=new ShaderMaterial({
    depthTest:false,depthWrite:false,
    uniforms:{
      image:{value:target.texture}, depthMap:{value:target.depthTexture},
      stroke:{value:new Vector2()}, nearFar:{value:new Vector2(camera.near,camera.far)},
      ink:{value:new Color('#1d151d')}
    },
    vertexShader:`varying vec2 tex;void main(){tex=uv;gl_Position=vec4(position.xy,0.,1.);}`,
    fragmentShader:`
      uniform sampler2D image, depthMap;
      uniform vec2 stroke,nearFar;
      uniform vec3 ink;
      varying vec2 tex;
      float depthAt(vec2 uv){return mix(nearFar.x,nearFar.y,texture2D(depthMap,uv).x);}
      float cut(vec2 stepSize,float center){float bend=abs(2.*center-depthAt(tex+stepSize)-depthAt(tex-stepSize));
        return smoothstep(.0035,.011,bend/center);}
      void main(){
        float center=depthAt(tex);
        vec2 dx=vec2(stroke.x,0.),dy=vec2(0.,stroke.y);
        float line=.86*max(max(cut(dx,center),cut(dy,center)),.75*max(cut((dx+dy)*.73,center),cut((dx-dy)*.73,center)));
        vec4 color=texture2D(image,tex);
        float alpha=line+color.a*(1.-line);
        vec3 rgb=(ink*line+color.rgb*(1.-line))/max(.00001,alpha);
        gl_FragColor=vec4(rgb,alpha);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
        gl_FragColor.rgb*=alpha;
      }`
  });
  const screen=new Scene();
  const quad=new Mesh(new PlaneGeometry(2,2),material); screen.add(quad);
  const screenCamera=new OrthographicCamera(-1,1,1,-1,0,1);
  return {
    resize(w,h,ratio){target.setSize(Math.round(w*ratio),Math.round(h*ratio));material.uniforms.stroke.value.set(1.24/w,1.24/h);},
    render(scene){renderer.setRenderTarget(target);renderer.render(scene,camera);renderer.setRenderTarget(null);renderer.render(screen,screenCamera);},
    dispose(){quad.geometry.dispose();material.dispose();target.dispose();}
  };
}
