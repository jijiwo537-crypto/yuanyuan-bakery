"""Garden, architectural surround and tea terrace. Coordinates match Godot's Y-up space."""
from collections import defaultdict
from pathlib import Path
from math import sin, cos, pi, sqrt
import json, random, struct
rng = random.Random(381)
TAU = 2*pi
groups = defaultdict(lambda: [[], [], [], []])
zone = ''
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def add(a,b): return tuple(x+y for x,y in zip(a,b))
def mul(a,s): return tuple(x*s for x in a)
def unit(a): return mul(a,1/max(sqrt(sum(x*x for x in a)),1e-8))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def linear(c):
    c=int(c,16)/255
    return c/12.92 if c < .04045 else ((c+.055)/1.055)**2.4
def emit(verts, normals, faces, color, shade=None):
    p,n,c,ix=groups[zone]
    base=len(p); rgb=[linear(color[i:i+2]) for i in (0,2,4)]
    p.extend(verts); n.extend(normals)
    for i in range(len(verts)):
        f=shade[i] if shade else 1
        c.append(tuple(min(255,round(255*x*f)) for x in rgb)+(255,))
    for face in faces:
        for j in range(1,len(face)-1):ix.extend((base+face[0],base+face[j],base+face[j+1]))
def face(points,color):
    normal=unit(cross(sub(points[1],points[0]),sub(points[2],points[0])))
    emit(points,[normal]*len(points),[list(range(len(points)))],color)
def box(p,d,color):
    x,y,z=p; w,h,l=[a/2 for a in d]
    v=[(x+i*w,y+j*h,z+k*l) for i,j,k in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    for ids in [(0,3,2,1),(4,5,6,7),(0,4,7,3),(1,2,6,5),(3,7,6,2),(0,1,5,4)]: face([v[i] for i in ids],color)
def branch(a,b,r1,r2,color,seg=8):
    axis=unit(sub(b,a)); s=unit(cross(axis,(1,0,0) if abs(axis[0])<.9 else (0,0,1))); t=cross(axis,s)
    v=[]; n=[]; fs=[]
    for p,r in [(a,r1),(b,r2)]:
        for i in range(seg):
            norm=add(mul(s,cos(TAU*i/seg)),mul(t,sin(TAU*i/seg)))
            v.append(add(p,mul(norm,r)));n.append(norm)
    for i in range(seg):
        j=(i+1)%seg;fs.append((i,j,seg+j,seg+i))
    emit(v,n,fs,color)
    face(v[:seg][::-1],color);face(v[seg:],color)
def ellipse(p,d,color,rows=5,cols=9,rough=0):
    vs=[];ns=[];fs=[];sh=[]
    for j in range(rows+1):
        phi=pi*j/rows
        for i in range(cols):
            theta=TAU*(i+.25*(j%2))/cols
            q=(sin(phi)*cos(theta),cos(phi),sin(phi)*sin(theta))
            f=1+rng.uniform(-rough,rough)*sin(phi)
            vs.append(add(p,tuple(q[k]*d[k]*f for k in range(3))))
            ns.append(unit(tuple(q[k]/d[k] for k in range(3))))
            sh.append(.79+.21*(1+q[1])/2 if rough else 1)
    for j in range(rows):
        for i in range(cols):
            a=j*cols+i;b=j*cols+(i+1)%cols;fs.append((a,b,b+cols,a+cols))
    emit(vs,ns,fs,color,sh)
def leaf(p,angle,length,rise,width,color):
    along=(cos(angle),0,sin(angle)); side=(-sin(angle),0,cos(angle))
    tip=add(add(p,mul(along,length)),(0,rise,0))
    mid=add(add(p,mul(along,.46*length)),(0,rise*.56+.05,0))
    left=add(mid,mul(side,width));right=add(mid,mul(side,-width))
    ridge=add(mid,(0,width*.6,0))
    for a,b in [(p,left),(left,tip),(tip,right),(right,p)]: face([a,b,ridge],color)
def flowers(x,y,z,scale,color):
    for j in range(5):
        a=j*TAU/5
        ellipse((x+cos(a)*.07*scale,y+.015*scale,z+sin(a)*.07*scale),(.065*scale,.034*scale,.065*scale),color,3,6)
    ellipse((x,y+.035*scale,z),(.043*scale,.036*scale,.043*scale),'f0bd67',3,7)
def shrub(x,y,z,s):
    ellipse((x,y+.25*s,z),(.65*s,.42*s,.54*s),rng.choice(['528563','598b62','68965c']),5,10,.12)
    for i in range(17):
        a=rng.random()*TAU;rr=rng.uniform(.1,.49)*s
        p=(x+cos(a)*rr,y+(.52-.42*rr/s)*s,z+sin(a)*rr)
        leaf(p,a,rng.uniform(.13,.28)*s,rng.uniform(.08,.22)*s,.074*s,rng.choice(['81a559','739c65','a7b96e','578660']))
    for i in range(3):
        a=rng.random()*TAU;rr=rng.uniform(.18,.43)*s
        flowers(x+cos(a)*rr,y+(.7-rr/s*.6)*s,z+sin(a)*rr,.95*s,rng.choice(['f6dbbe','eaadaa','ece4a8']))
def tree(x,z,size,blossom=False):
    bark='86664e'; base=(x,-.14,z);fork=(x+.18*size,1.48*size,z)
    branch(base,fork,.19*size,.12*size,bark,10)
    for i in range(6):
        a=i*TAU/6+.23; rr=rng.uniform(.7,1.17)*size
        end=(x+cos(a)*rr,(2.45+rng.random()*.6)*size,z+sin(a)*rr)
        joint=add(fork,(cos(a)*.38*size,.47*size,sin(a)*.38*size))
        branch(fork,joint,.10*size,.07*size,bark);branch(joint,end,.07*size,.025*size,bark)
        for j in range(3):
            b=rng.random()*TAU
            q=add(end,(cos(b)*.42*size,(j*.16)*size,sin(b)*.42*size))
            ellipse(q,(.76*size,.54*size,.67*size),rng.choice(['c58e99','d9a7a9','e2b7bd'] if blossom else ['6a955d','85a35e','58906e','91ac6b']),5,11,.15)
            for k in range(7):
                aa=rng.random()*TAU
                pos=add(q,(cos(aa)*.61*size,.18*size,sin(aa)*.61*size))
                if blossom and k%3==0:flowers(*pos,1.15*size,'f3d5c9')
                else:leaf(pos,aa,.2*size,.08*size,.10*size,'aac077' if not blossom else 'dfaebe')
def fence(x,z,dx,dz,count):
    for i in range(count+1):
        a=x+dx*i; b=z+dz*i
        box((a,.38,b),(.11,.88,.11),'476f60');box((a,.85,b),(.17,.085,.17),'dccaa0')
        ellipse((a,.94,b),(.066,.09,.066),'c69e65',3,8)
        if i<count:
            for y in [.27,.65]:
                branch((a,y,b),(a+dx,y,b+dz),.042,.042,'678776')
            # crossed garden lattice
            branch((a,.27,b),(a+dx,.65,b+dz),.019,.019,'899d7e')
            branch((a,.65,b),(a+dx,.27,b+dz),.019,.019,'899d7e')
zone='Kitchen joinery'
# Complete rear wall on both ends around the actual window and menu shelf.
for x in [-5.88,5.88]:
    box((x,1.88,-5.66),(2.98,3.81,.21),'e4ceb1')
    for i in range(6):
        xx=x-1.25+.50*i
        box((xx,.68,-5.50),(.485,1.14,.11),'416c62')
        box((xx,.67,-5.43),(.37,.84,.035),'739083')
    box((x,1.30,-5.43),(3,.11,.22),'a98256')
    for i in range(7):
        for j in range(3):
            box((x-1.29+i*.43,1.52+j*.24,-5.52),(.413,.227,.085),rng.choice(['e5d9be','ddd6ba','e6dfc6']))
    for h in [2.53,3.20]:
        box((x,h,-5.38),(2.59,.095,.41),'936e50')
        for side in [-1,1]:branch((x+side*1.03,h-.25,-5.49),(x+side*1.03,h-.047,-5.23),.024,.024,'b09261')
        for j in range(7):
            px=x-1.05+j*.34
            r=rng.uniform(.09,.14); length=rng.uniform(.22,.39)
            branch((px,h+.06,-5.35),(px,h+.06+length,-5.35),r,r*.94,rng.choice(['ba816e','e0ba82','94b1a5','f2e4cc']),16)
            branch((px,h+.06+length,-5.35),(px,h+.095+length,-5.35),r*1.01,r*.99,'bc9b6b',16)
            box((px,h+.16,-5.35+r),(.10,.072,.012),'f3e3c9')
for y,d,c in [(3.7,.085,'618578'),(3.84,.14,'456b61'),(3.94,.07,'be9c69')]:
    box((0,y,-5.62),(14.86,d,.29),c)
# Narrow fluted posts at the back plus a real rail across the side window bays.
for x in [-7.29,-4.47,4.48,7.29]:
    box((x,1.94,-5.44),(.17,3.70,.19),'759186')
    box((x,3.57,-5.45),(.29,.22,.25),'cbb28b')
for y,h,c in [(3.7,.12,'648276'),(3.82,.095,'c7a878')]:
    box((-7.31,y,.10),(.26,h,11.75),c)
zone='Terrace masonry'
box((0,-.155,0),(95,.18,95),'85a36d')
# Broad running-bond stone terrace and doorway approach, with contrasting border.
for r in range(24):
    z=-8.3+r*.79
    for j in range(22):
        x=-13.9+j*1.33+(r%2)*.665
        if abs(x)<7.25 and -5.68<z<6.2:continue
        if not (-10.3<x<10.35 and -7.75<z<8.85 or abs(z-3.75)<1.35 and x<0):continue
        box((x,-.027,z),(1.31,.073,.766),rng.choice(['c1b39b','d1bfa4','ccc0a8','c8b8a1']))
for x in [-7.47,7.47]: box((x,.08,.26),(.17,.15,12.5),'b89e77')
box((0,.084,6.49),(14.97,.145,.17),'ba9c73')
zone='Garden parterres'
fence(-8.30,-6.2,0,1,8);fence(-8.30,5.00,0,1,2)
fence(8.42,-6.2,0,1,13)
for x in [-8.92,9.12]:
    for n in range(16):
        z=-6.8+n*.91
        if x<0 and abs(z-3.75)<1.48:continue
        shrub(x+rng.uniform(-.16,.16),0,z,rng.uniform(.78,1.16))
for x in [-6.8,-5.8,-4.8,-3.8,2.8,3.8,4.8,5.8,6.8]:
    shrub(x,0,7.07,.76)
for i in range(22):shrub(-10.4+i,-.03,-7.65+rng.uniform(-.4,.4),1.35)
zone='Orchard and meadow'
for x,z,s,pink in [(-10,-5,1.38,False),(-11,1.1,1.03,True),(9.9,-4.8,1.32,False),(11.2,1.7,1.10,True),(-7.4,-9.7,1.4,True),(1.0,-10,1.2,False),(6.2,-10.7,1.65,True),(-13.2,7.2,1.3,False),(13,7.5,1.25,False)]:
    tree(x,z,s,pink)
for i in range(240):
    x=rng.uniform(-24,24);z=rng.uniform(-23,17)
    if abs(x)<10.4 and -8.5<z<8.9 or x<0 and abs(z-3.75)<1.6:continue
    if i%6==0:shrub(x,-.08,z,rng.uniform(.7,1.2))
    else:
        for j in range(5): leaf((x,-.07,z),rng.random()*TAU,rng.uniform(.10,.25),rng.uniform(.10,.28),.045,'719459')
# Preserve the floor and greenery as true geometry even at maximum orbit.
root=Path(__file__).resolve().parents[1]
data=bytearray();views=[];access=[];meshes=[];nodes=[]
def acc(items,fmt,component,kind,bounds=False,normalized=False):
    while len(data)%4:data.append(0)
    start=len(data);pack=struct.Struct('<'+fmt)
    for val in items:data.extend(pack.pack(*val) if isinstance(val,(tuple,list)) else pack.pack(val))
    views.append(dict(buffer=0,byteOffset=start,byteLength=len(data)-start))
    a=dict(bufferView=len(views)-1,componentType=component,count=len(items),type=kind)
    if normalized:a['normalized']=True
    if bounds:a.update(min=list(map(min,zip(*items))),max=list(map(max,zip(*items))))
    access.append(a);return len(access)-1
for name,(p,n,c,ix) in groups.items():
    attrs=dict(POSITION=acc(p,'3f',5126,'VEC3',True),NORMAL=acc(n,'3f',5126,'VEC3'),COLOR_0=acc(c,'4B',5121,'VEC4',normalized=True))
    meshes.append(dict(name=name,primitives=[dict(attributes=attrs,indices=acc(ix,'I',5125,'SCALAR'),material=0)]))
    nodes.append(dict(name=name,mesh=len(meshes)-1))
g=dict(asset=dict(version='2.0',generator='Yuan Yuan garden workshop'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,materials=[dict(name='Painted garden',pbrMetallicRoughness=dict(roughnessFactor=.84,metallicFactor=0),doubleSided=True)],buffers=[dict(byteLength=len(data))],bufferViews=views,accessors=access)
js=json.dumps(g,separators=(',',':')).encode();js+=b' '*(-len(js)%4);data.extend(b'\0'*(-len(data)%4))
(root/'assets/models/conservatory.glb').write_bytes(b'glTF'+struct.pack('<II',2,28+len(js)+len(data))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(data),b'BIN\0')+data)
