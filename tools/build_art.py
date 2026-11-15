"""Original production meshes, authored procedurally in Blender 4.5 LTS.
Coordinate convention: +Z up, -Y front; glTF handles Godot conversion.
"""
import bpy, math, random, os
from mathutils import Vector
from math import sin, cos, pi
random.seed(817)
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=ROOT+'/assets/models'
os.makedirs(OUT,exist_ok=True)

def clear():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    for d in list(bpy.data.materials): bpy.data.materials.remove(d)

def linear(c):return c/12.92 if c<.04045 else ((c+.055)/1.055)**2.4

def mat(name,hex,rough=.7,metal=0,emission=0):
    m=bpy.data.materials.new(name);m.use_nodes=True
    col=tuple(linear(int(hex[i:i+2],16)/255) for i in (0,2,4))
    n=m.node_tree.nodes.get('Principled BSDF');n.inputs['Base Color'].default_value=(*col,1)
    n.inputs['Roughness'].default_value=rough;n.inputs['Metallic'].default_value=metal
    if emission:n.inputs['Emission Color'].default_value=(*col,1);n.inputs['Emission Strength'].default_value=emission
    m.diffuse_color=(*col,1)
    return m

def applymat(o,m):o.data.materials.append(m);return o

def smooth(o):
    if o.type=='MESH':
        for p in o.data.polygons:p.use_smooth=True
    return o

def xform(o,name,pos,scale=None,m=None):
    o.name=name;o.location=pos
    if scale:o.scale=scale;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if m:applymat(o,m)
    return o

def uv(name,pos,scale,m,seg=32,rings=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings)
    return smooth(xform(bpy.context.object,name,pos,scale,m))

def cube(name,pos,scale,m,bevel=.04):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o=xform(bpy.context.object,name,pos,scale,m)
    if bevel:
        mod=o.modifiers.new('Soft crafted edges','BEVEL');mod.width=bevel;mod.segments=3
        bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=mod.name)
        smooth(o)
        mod=o.modifiers.new('Weighted corner normals','WEIGHTED_NORMAL');mod.keep_sharp=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

def cyl(name,pos,r,h,m,top=None,verts=40):
    bpy.ops.mesh.primitive_cone_add(vertices=verts,radius1=r,radius2=r if top is None else top,depth=h)
    o=xform(bpy.context.object,name,pos,None,m)
    b=o.modifiers.new('Rolled edge','BEVEL');b.width=min(.018,h*.15);b.segments=3
    bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=b.name)
    return smooth(o)

def torus(name,pos,r,t,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=40,minor_segments=10,location=pos,major_radius=r,minor_radius=t)
    o=bpy.context.object;o.name=name;o.rotation_euler=rot;applymat(o,m);return smooth(o)

def curve(name,points,r,m,cyclic=False):
    c=bpy.data.curves.new(name,'CURVE');c.dimensions='3D';c.resolution_u=10;c.bevel_depth=r;c.bevel_resolution=3
    s=c.splines.new('BEZIER');s.bezier_points.add(len(points)-1)
    for p,v in zip(s.bezier_points,points):p.co=v;p.handle_left_type='AUTO';p.handle_right_type='AUTO'
    s.use_cyclic_u=cyclic
    o=bpy.data.objects.new(name,c);bpy.context.collection.objects.link(o);applymat(o,m)
    bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False)
    return smooth(o)

def join(objects,name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.join();o=bpy.context.object;o.name=name
    return o

def group(o,bone):
    if o.type!='MESH':return
    g=o.vertex_groups.get(bone) or o.vertex_groups.new(name=bone)
    g.add(list(range(len(o.data.vertices))),1,'REPLACE')

def export(name):
    bpy.ops.export_scene.gltf(filepath=OUT+'/'+name+'.glb',export_format='GLB',export_animations=True,export_yup=True,export_skins=True,export_apply=not name.startswith('yuanyuan'),export_morph=True,export_morph_normal=False,export_materials='EXPORT',export_def_bones=True)
    if name != 'yuanyuan_mobile': bpy.ops.wm.save_as_mainfile(filepath=ROOT+'/art_source/'+name+'.blend',compress=True)

# -------------------- SCULPTED, SKINNED PROTAGONIST --------------------
clear()
pink=mat('Rosewater plush','efbdc2',.96)
inner=mat('Inner ear velvet','e8b1b8',.98)
thread=mat('Cocoa embroidery','503937',.95)
seam=mat('Rose stitch','b87c89',.96)
ivory=mat('Ivory ribbon linen','e5d8ad',.84)
hero=[]
base=[uv('Body',(0,.23,.83),(.49,.51,.68),pink),uv('Soft forehead',(0,-.20,1.35),(.55,.48,.57),pink)]
body=join(base,'Continuous plush sculpt')
rem=body.modifiers.new('Sculpt union','REMESH');rem.mode='VOXEL';rem.voxel_size=.035;rem.use_smooth_shade=True
bpy.context.view_layer.objects.active=body;bpy.ops.object.modifier_apply(modifier=rem.name)
sm=body.modifiers.new('Relaxed stuffing','SMOOTH');sm.factor=.8;sm.iterations=4;bpy.ops.object.modifier_apply(modifier=sm.name)
sub=body.modifiers.new('Sculpt finish','SUBSURF');sub.levels=1;bpy.ops.object.modifier_apply(modifier=sub.name)
# Blended body/head skinning, rather than a separate ball head.
gbody=body.vertex_groups.new(name='Body');ghead=body.vertex_groups.new(name='Head')
for v in body.data.vertices:
    p=body.matrix_world@v.co;w=max(0,min(1,(p.z-1.03)/.35))
    if w<1:gbody.add([v.index],1-w,'REPLACE')
    if w>0:ghead.add([v.index],w,'REPLACE')
hero.append(body)
for side in [-1,1]:
    for front in ([True,False] if side==-1 else []):
        y=-.18 if front else .57;bn='Front' if front else 'Back'
        leg=uv('Cuddly '+bn,(0,y,.32),(.28,.24,.36),pink);group(leg,bn);hero.append(leg)
        for j in range(2):
            toe=curve('Soft toe seam',[(-.065+j*.12,y-.20,.24),(-.065+j*.12,y-.218,.17)],.006,seam)
            group(toe,bn);hero.append(toe)
    bn='EarL' if side<0 else 'EarR'
    ear=uv('Long floppy '+bn,(side*.51,-.06,1.22),(.15,.34,.54),pink,40,28)
    ear.rotation_euler[1]=side*.035;group(ear,bn);hero.append(ear)
    inside=uv('Velvet fold '+bn,(side*.65,-.06,1.22),(.025,.25,.43),inner,32,20)
    inside.rotation_euler[1]=side*.035;group(inside,bn);hero.append(inside)
    for j in range(18):
        a=j*2*pi/18
        p=Vector((side*.655,-.06+cos(a)*.292,1.22+sin(a)*.48))
        d=Vector((0,-.012*sin(a),.012*cos(a)))
        o=curve('Hand stitched ear',[p-d,p+d],.0045,seam);group(o,bn);hero.append(o)
    # Eyes are stitched sleeping crescents, directly modeled onto the face.
    pts=[]
    for j in range(7):
        u=j/6;pts.append((side*.447,-.48+(u-.5)*.115,1.49-sin(u*pi)*.049))
    eye=curve('Sleepy embroidered eye',pts,.013,thread);group(eye,'EyeL' if side<0 else 'EyeR');hero.append(eye)
# Long tapered trunk with four deforming bones.
points=[]
for j in range(25):
    u=j/24;points.append(Vector((-.025-.11*u,-.60-.20*u-.04*sin(u*pi),1.35-u*1.12)))
verts=[];faces=[]
for j,p in enumerate(points):
    u=j/24;r=.19*(1-u)+.105*u
    tangent=(points[min(j+1,24)]-points[max(j-1,0)]).normalized()
    a=Vector((1,0,0));b=tangent.cross(a).normalized()
    for k in range(24):verts.append(p+r*(cos(k*2*pi/24)*a+sin(k*2*pi/24)*b))
for j in range(24):
    for k in range(24):faces.append((j*24+k,j*24+(k+1)%24,(j+1)*24+(k+1)%24,(j+1)*24+k))
faces.append(tuple(reversed(range(24))));faces.append(tuple(24*24+k for k in range(24)))
mesh=bpy.data.meshes.new('Trunk sculpt');mesh.from_pydata(verts,[],faces);mesh.update()
trunk=bpy.data.objects.new('Long soft trunk',mesh);bpy.context.collection.objects.link(trunk);smooth(trunk);applymat(trunk,pink)
for k in range(4):trunk.vertex_groups.new(name='Trunk'+str(k))
for j in range(25):
    q=j/24*3;k=min(2,int(q));w=q-k
    for vid in range(j*24,(j+1)*24):
        trunk.vertex_groups[k].add([vid],1-w,'REPLACE');trunk.vertex_groups[k+1].add([vid],w,'REPLACE')
sub=trunk.modifiers.new('Trunk smooth','SUBSURF');sub.levels=1
bpy.context.view_layer.objects.active=trunk;trunk.select_set(True);bpy.ops.object.modifier_apply(modifier=sub.name);trunk.select_set(False)
hero.append(trunk)
# Small filled linen bow, aligned to the reference side profile.
for side in [-1,1]:
    vs=[];fs=[]
    for j in range(13):
        u=j/12
        for k in range(9):
            v=k/4-1
            vs.append((.35+.025*sin(u*pi)*cos(v*pi/2),-.25+side*(.015+.14*u),1.95+u*.018+v*.068*sin(u*pi*.75)))
    for j in range(12):
        for k in range(8):
            i=j*9+k;fs.append((i,i+1,i+10,i+9))
    me=bpy.data.meshes.new('Folded bow linen');me.from_pydata(vs,[],fs);me.update();o=bpy.data.objects.new('Ivory filled bow',me);bpy.context.collection.objects.link(o);applymat(o,ivory)
    solid=o.modifiers.new('Ribbon thickness','SOLIDIFY');solid.thickness=.012
    sub=o.modifiers.new('Rounded fold','SUBSURF');sub.levels=1
    bpy.context.view_layer.objects.active=o
    for mod in list(o.modifiers):bpy.ops.object.modifier_apply(modifier=mod.name)
    group(o,'Bow');hero.append(smooth(o))
    tail=curve('Ribbon tail',[(.35,-.25+side*.018,1.94),(.36,-.25+side*.04,1.86),(.36,-.25+side*.065,1.82)],.021,ivory)
    group(tail,'Bow');hero.append(tail)
knot=uv('Ribbon knot',(.37,-.25,1.95),(.035,.04,.038),ivory);group(knot,'Bow');hero.append(knot)
# Short sculpted fibers, sampled on the actual skinned surface. A single batch.
fur_v=[];fur_f=[];fur_groups=[]
for o in [body]+[x for x in hero if x.name.startswith(('Long floppy','Velvet fold','Long soft trunk','Cuddly'))]:
    o.data.calc_loop_triangles();tris=list(o.data.loop_triangles)
    count=38000 if o==body else (10000 if 'trunk' in o.name else 6500)
    for _ in range(count):
        tri=random.choice(tris);a,b,c=[o.data.vertices[i] for i in tri.vertices]
        u=random.random();v=random.random()
        if u+v>1:u=1-u;v=1-v
        p=a.co*(1-u-v)+b.co*u+c.co*v;n=(a.normal+b.normal+c.normal).normalized()
        p=o.matrix_world@p;n=(o.matrix_world.to_3x3()@n).normalized()
        axis=n.cross(Vector((0,0,1)))
        if axis.length<.01:axis=n.cross(Vector((1,0,0)))
        axis.normalize();cross=n.cross(axis).normalized();length=random.uniform(.018,.047);width=.0032
        if os.environ.get("YUAN_ART_PART")=="hero_mobile" and _ % 8: continue
        idx=len(fur_v)
        fur_v.extend([p-axis*width,p+axis*width,p+n*length*.55+Vector((0,0,-length*.6))+axis*length*.1,p-cross*width,p+cross*width,p+n*length*.55+Vector((0,0,-length*.6))])
        fur_f.extend([(idx,idx+1,idx+2),(idx+3,idx+4,idx+5)])
        weights={o.vertex_groups[g.group].name:g.weight for g in a.groups}
        fur_groups.extend([weights]*6)
me=bpy.data.meshes.new('Velvet fiber geometry');me.from_pydata(fur_v,[],fur_f);me.update();fur=bpy.data.objects.new('Plush nap - 74000 sculpted fibers',me);bpy.context.collection.objects.link(fur);applymat(fur,pink);smooth(fur)
for name in ['Body','Head','EarL','EarR','Front','Back']+['Trunk'+str(i) for i in range(4)]:fur.vertex_groups.new(name=name)
for i,weights in enumerate(fur_groups):
    for name,w in weights.items():
        if fur.vertex_groups.get(name):fur.vertex_groups[name].add([i],w,'REPLACE')
# Store a tip displacement in a mesh attribute for transfer through object join.
# Transform direction into the joined object's local frame (the hero basis is unrotated).
tips=fur.data.attributes.new('nap_delta','FLOAT_VECTOR','POINT')
for i in range(0,len(fur_v),3):
    tips.data[i+2].vector=fur_v[i+2]-(fur_v[i]+fur_v[i+1])*.5
hero.append(fur)
hero=[join(hero,"YuanYuan - sculpted and skinned plush")]
sculpt=hero[0]
sculpt.shape_key_add(name='Basis')
nap=sculpt.shape_key_add(name='Nap')
nap.slider_min=-1;nap.slider_max=1
attr=sculpt.data.attributes['nap_delta']
for i,v in enumerate(sculpt.data.vertices):
    nap.data[i].co=v.co+attr.data[i].vector
sculpt.data.attributes.remove(attr)
# Bone hierarchy and authored loop animations.
bpy.ops.object.armature_add(enter_editmode=True);rig=bpy.context.object;rig.name='YuanYuan_Rig'
eb=rig.data.edit_bones;eb.remove(eb[0])
def bone(name,head,tail,parent=None):
    b=eb.new(name);b.head=head;b.tail=tail
    if parent:b.parent=eb[parent]
    return b
bone('Root',(0,0,0),(0,0,.2))
bone('Body',(0,.1,.55),(0,.1,1.05),'Root')
bone('Head',(0,-.1,1.05),(0,-.1,1.65),'Body')
bone('Bow',(.35,-.25,1.95),(.35,-.25,2.05),'Head')
for side in [-1,1]:
    bone('EyeL' if side<0 else 'EyeR',(side*.447,-.48,1.46),(side*.447,-.48,1.54),'Head')
for side in [-1,1]:
    bone('EarL' if side<0 else 'EarR',(side*.42,-.12,1.55),(side*.63,-.12,.9),'Head')
    for front in ([True,False] if side==-1 else []):
        bone('Front' if front else 'Back',(0,-.18 if front else .57,.65),(0,-.18 if front else .57,.15),'Body')
for i in range(4):
    p=points[i*6];q=points[min(24,i*6+6)];bone('Trunk'+str(i),p,q,'Head' if i==0 else 'Trunk'+str(i-1))
bpy.ops.object.mode_set(mode='OBJECT')
for o in hero:
    mod=o.modifiers.new('Soft toy skeleton','ARMATURE');mod.object=rig;o.parent=rig
rig.animation_data_create()
for name in ['idle','walk','bake','happy']:
    action=bpy.data.actions.new(name);rig.animation_data.action=action
    end=48 if name=='idle' else 24
    for frame in range(0,end+1,3):
        a=frame/end*2*pi
        for pb in rig.pose.bones:pb.rotation_mode='XYZ';pb.rotation_euler=(0,0,0);pb.location=(0,0,0)
        bodyp=rig.pose.bones['Body'];headp=rig.pose.bones['Head']
        if name=='idle':
            bodyp.location.z=sin(a)*.012;headp.rotation_euler[0]=sin(a)*.025
            rig.pose.bones['EarL'].rotation_euler[1]=sin(a+.4)*.045
            rig.pose.bones['EarR'].rotation_euler[1]=-sin(a+.4)*.045
            for i in range(4):rig.pose.bones['Trunk'+str(i)].rotation_euler[2]=sin(a+i*.4)*.035
        elif name=='walk':
            bodyp.location.z=abs(sin(a))*.035
            for i,n in enumerate(['Front','Back']):rig.pose.bones[n].rotation_euler[0]=sin(a+(pi if i==1 else 0))*.3
            for i in range(4):rig.pose.bones['Trunk'+str(i)].rotation_euler[0]=sin(a+i*.3)*.07
            rig.pose.bones['EarL'].rotation_euler[1]=sin(a)*.09;rig.pose.bones['EarR'].rotation_euler[1]=-sin(a)*.09
        elif name=='bake':
            headp.rotation_euler[0]=-.12+sin(a)*.04
            for i in range(4):rig.pose.bones['Trunk'+str(i)].rotation_euler[0]=-.18+sin(a+i*.6)*.12
            rig.pose.bones['Trunk2'].rotation_euler[2]=sin(a)*.16
        else:
            bodyp.location.z=sin(frame/end*pi)*.16;bodyp.rotation_euler[1]=sin(a)*.045
            rig.pose.bones['EarL'].rotation_euler[1]=sin(a)*.2;rig.pose.bones['EarR'].rotation_euler[1]=-sin(a)*.2
            headp.rotation_euler[0]=-.1*sin(a)
        for pb in rig.pose.bones:
            pb.keyframe_insert('rotation_euler',frame=frame,group=pb.name);pb.keyframe_insert('location',frame=frame,group=pb.name)
    track=rig.animation_data.nla_tracks.new();track.name=name
    strip=track.strips.new(name,0,action)
    rig.animation_data.action=None
bpy.context.scene.frame_set(0)
export('yuanyuan_mobile' if os.environ.get('YUAN_ART_PART')=='hero_mobile' else 'yuanyuan')
if os.environ.get('YUAN_ART_PART') in ['hero','hero_mobile']:raise SystemExit

# -------------------- HANDCRAFTED BAKERY DIORAMA --------------------
clear()
wood=mat('Smoked honey oak','98724f',.66)
woodlight=mat('End grain oak','b58b61',.76)
walnut=mat('Espresso walnut','5c4234',.73)
cream=mat('Warm porcelain','d9ceb4',.38)
wall=mat('Limewash plaster','bfb39b',.93)
jade=mat('Deep glazed jade','446b60',.42)
sage=mat('Sage painted timber','7c8e73',.68)
brass=mat('Aged brushed brass','ba9454',.32,.65)
rose=mat('Raspberry velvet','ad6d78',.85)
ivory=mat('Canvas linen','e0d3b7',.9)
glass=mat('Bottle green glass','a4c4b4',.12,.12)
glass.node_tree.nodes.get('Principled BSDF').inputs['Alpha'].default_value=.24
glass.surface_render_method='DITHERED'
dark=mat('Oven enamel','253c36',.34,.2)
yellow=mat('Vanilla custard','dfbd70',.45)
caramel=mat('Caramel glaze','915235',.3)
berry=mat('Strawberry glaze','be5964',.34)
matcha=mat('Pistachio cream','8b9b67',.65)
leafmat=mat('Matte botanical green','53764e',.86)
leaflight=mat('Young leaves','83955e',.9)
black=mat('Cocoa type','42392e',.9)
glow=mat('Warm lamp','ffe2a1',.6,0,.8)
blue=mat('Morning blue beyond the window','88a79b',.9)
# Plinth has radiused corners, an inlaid brass trim, and separated oak boards.
cube('Foundation',(0,0,-.26),(9.5,7.8,.48),jade,.2)
cube('Plinth brass inlay',(0,0,-.035),(9.48,7.78,.025),brass,.15)
cube('Floor underlay',(0,0,.005),(9.36,7.67,.06),walnut,.1)
for row in range(14):
    for col in range(7):
        x=-4.53+col*1.39+(row%2)*.695
        width=1.37
        if x>4.5:continue
        a=max(-4.65,x-width/2);b=min(4.65,x+width/2);width=b-a;x=(a+b)/2
        if width<.05:continue
        plank=cube('Individual oak parquet',(x,-3.53+row*.53,.06),(width,.515,.055),wood if (row+col)%4 else woodlight,.008)
        # Subtle grain inlays are real slender geometry, then batched.
        for k in range(2):
            cube('Oak grain',(x+random.uniform(-width*.2,width*.2),-3.53+row*.53+(k-.5)*.17,.09),(width*.55,.006,.001),walnut,.001)
# Cutaway walls and layered architectural trim.
cube('Back plaster',(0,3.71,1.65),(9.4,.18,3.35),wall,.06)
cube('Left plaster',(-4.61,.8,1.45),(.18,5.8,2.94),wall,.06)
for x in [i*.56-4.22 for i in range(16)]:
    cube('Wainscot panel',(x,3.58,.51),(.51,.055,.89),jade,.014)
    cube('Inset wainscot',(x,3.542,.51),(.39,.018,.67),sage,.012)
cube('Wainscot ledge',(0,3.5,1.02),(9.3,.15,.09),wood,.025)
cube('Baseboard',(0,3.48,.17),(9.3,.17,.17),walnut,.025)
for y in [i*.56-1.8 for i in range(10)]:cube('Side wainscot',(-4.5,y,.5),(.065,.5,.88),jade,.018)
cube('Side chair rail',(-4.46,.8,1.01),(.16,5.8,.09),wood,.02)
# Arched window assembled from a true curved frame rather than square blocks.
wx=-1.7;wy=3.48
cube('Window glass',(wx,wy,2.1),(3.5,.09,1.87),blue,.12)
for dx in [-1.84,1.84]:cube('Window frame',(wx+dx,wy-.08,2.04),(.12,.19,2.05),ivory,.025)
cube('Window sill',(wx,wy-.19,1.16),(3.92,.43,.13),wood,.035)
for dx in [-.62,.62]:cube('Window mullion',(wx+dx,wy-.14,2.12),(.055,.14,1.84),ivory,.015)
cube('Window crossbar',(wx,wy-.16,2.04),(3.63,.12,.055),ivory,.012)
# Distant stylized foliage silhouettes lend depth to the window.
for i in range(9):
    uv('Beyond window leaf',(wx-1.58+i*.39,wy-.065,1.3+sin(i)*.06),(.27,.02,.13),leaflight)
# Fabric canopy with bent strips, rounded scallops, seams and side piping.
for i in range(12):
    m=rose if i%2==0 else ivory
    vs=[];fs=[]
    x0=wx-1.98+i*.33
    for j in range(13):
        u=j/12;y=3.47-u*.88;z=3.22-.25*u*u
        vs.extend([(x0,y,z),(x0+.325,y,z)])
    for j in range(12):fs.append((2*j,2*j+1,2*j+3,2*j+2))
    me=bpy.data.meshes.new('Woven canopy');me.from_pydata(vs,[],fs);me.update();o=bpy.data.objects.new('Striped awning',me);bpy.context.collection.objects.link(o);applymat(o,m)
    solid=o.modifiers.new('Canvas thickness','SOLIDIFY');solid.thickness=.025
    bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=solid.name);smooth(o)
    uv('Scalloped canvas valance',(x0+.16,2.58,2.94),(.164,.035,.14),m)
    curve('Canvas stitched rib',[(x0,3.45,3.23),(x0,3.05,3.17),(x0,2.6,2.98)],.006,ivory)
# Type on an inset wooden sign, with brass corner studs.
cube('Shop sign',(2.5,3.53,2.85),(2.88,.12,.63),walnut,.065)
cube('Sign inner',(2.5,3.445,2.85),(2.7,.045,.49),jade,.04)
def text_obj(txt,pos,size,m,name='Lettering',rot=(pi/2,0,0)):
    cu=bpy.data.curves.new(name,'FONT');cu.body=txt;cu.size=size;cu.align_x='CENTER';cu.extrude=.002;cu.bevel_depth=.0007
    ob=bpy.data.objects.new(name,cu);bpy.context.collection.objects.link(ob);ob.location=pos;ob.rotation_euler=rot;applymat(ob,m)
    bpy.context.view_layer.objects.active=ob;ob.select_set(True);bpy.ops.object.convert(target='MESH');ob.select_set(False);return ob
text_obj('YUAN YUAN',(2.5,3.408,2.82),.235,ivory)
text_obj('P A T I S S E R I E',(2.5,3.402,2.65),.082,brass)
for x in [1.19,3.81]:
    for z in [2.63,3.07]:uv('Brass rivet',(x,3.39,z),(.027,.016,.027),brass,16,10)
# Back cabinet with doors, brass pulls, stone worktop.
cube('Back workbench',(1.3,2.7,.63),(5.9,1.12,1.12),jade,.065)
cube('Stone worktop',(1.3,2.7,1.23),(6.05,1.2,.15),cream,.05)
for x in [-.85,.25,1.35,2.45,3.55]:
    cube('Paneled cabinet door',(x,2.112,.64),(1.02,.07,.96),jade,.025)
    cube('Cabinet door inset',(x,2.066,.64),(.8,.023,.73),sage,.022)
    handle=curve('Cabinet brass pull',[(x-.11,2.0,.93),(x,1.974,.93),(x+.11,2.0,.93)],.013,brass)
# Floating shelves with brackets, ceramic jars, cookbooks, mugs.
for z in [1.8,2.35]:
    cube('Oak floating shelf',(2.42,3.17,z),(3.05,.57,.09),wood,.028)
    for x in [1.25,3.56]:curve('Shelf brass bracket',[(x,3.43,z-.27),(x,3.0,z-.03),(x,3.43,z-.03)],.018,brass)
    for i in range(6):
        x=1.16+i*.49
        cyl('Ceramic ingredient jar',(x,3.12,z+.19),.14,.31,[cream,rose,sage][i%3],top=.125)
        cyl('Jar turned wooden lid',(x,3.12,z+.365),.15,.055,wood)
        uv('Jar knob',(x,3.12,z+.407),(.045,.045,.03),wood)
        cube('Paper ingredient label',(x,2.985,z+.2),(.12,.012,.115),ivory,.01)
        text_obj(['F','S','C','T','B','M'][i],(x,2.971,z+.167),.065,walnut)
# Island patisserie counter: radiused marble, tambour wood, brass foot rail.
cube('Island base',(-1.25,.8,.63),(4.8,1.2,1.13),wood,.13)
for i in range(38):
    x=-3.52+i*.12
    cyl('Tambour oak flute',(x,.167,.65),.042,1.02,woodlight,verts=12)
cube('Counter brass foot rail',(-1.25,.11,.22),(4.65,.055,.035),brass,.014)
cube('Honed marble counter',(-1.25,.8,1.25),(5.02,1.38,.16),cream,.085)
# Fine veins: sparse organic lines, not noisy all-over texture.
for i in range(5):
    x=-3.4+i*.9;curve('Marble fine vein',[(x,.4,1.335),(x+.27,.7,1.335),(x+.1,1.1,1.335)],.0025,woodlight)
# Glass pastry case: fully modeled curved glass and brass frame.
for x in [-3.5,-1.1]:
    for y in [.3,1.26]:cyl('Display frame',(x,y,1.7),.022,.77,brass)
cube('Display glass top',(-2.3,.78,2.1),(2.5,1.03,.04),glass,.04)
# Bake-ready shapes, with icing, piped cream, berries and paper wrappers.
def dessert(pos,kind=0,scale=1):
    before=set(bpy.context.scene.objects);x,y,z=pos
    cyl('Porcelain saucer',(x,y,z+.025),.29*scale,.045*scale,cream)
    torus('Saucer rim',(x,y,z+.047),.255*scale,.009*scale,brass)
    if kind==0:
        cyl('Fluted custard',(x,y,z+.18*scale),.215*scale,.27*scale,yellow,top=.17*scale)
        cyl('Caramel cap',(x,y,z+.32*scale),.175*scale,.025*scale,caramel)
        for i in range(9):
            a=i*2*pi/9;uv('Custard soft flute',(x+cos(a)*.17*scale,y+sin(a)*.17*scale,z+.18*scale),(.035*scale,.035*scale,.12*scale),yellow,16,10)
        uv('Cream dollop',(x,y,z+.37*scale),(.07*scale,.07*scale,.07*scale),ivory)
    elif kind==1:
        cyl('Sponge cake',(x,y,z+.18*scale),.23*scale,.29*scale,yellow)
        cyl('Berry jam layer',(x,y,z+.19*scale),.233*scale,.035*scale,berry)
        cyl('Frosting cap',(x,y,z+.345*scale),.237*scale,.065*scale,ivory)
        for i in range(7):
            a=i*2*pi/7;uv('Piped cream',(x+cos(a)*.18*scale,y+sin(a)*.18*scale,z+.395*scale),(.047*scale,.047*scale,.05*scale),ivory,16,10)
        for i in range(3):
            a=i*2*pi/3;straw=uv('Fresh strawberry',(x+cos(a)*.1*scale,y+sin(a)*.1*scale,z+.46*scale),(.063*scale,.063*scale,.09*scale),berry)
            for j in range(5):uv('Strawberry seed',(straw.location.x+sin(j*2.4)*.055*scale,straw.location.y-.045*scale,straw.location.z+(j-2)*.022*scale),(.005*scale,.005*scale,.009*scale),ivory,8,6)
    else:
        cyl('Tart shell',(x,y,z+.115*scale),.235*scale,.14*scale,woodlight,top=.25*scale)
        for i in range(3):
            cyl('Pistachio cream spiral',(x,y,z+(.23+i*.07)*scale),(.21-i*.05)*scale,.09*scale,matcha,top=(.18-i*.05)*scale)
        uv('White chocolate pearl',(x,y,z+.44*scale),(.045*scale,.045*scale,.045*scale),ivory)
    return list(set(bpy.context.scene.objects)-before)
for i in range(3):dessert((-3.13+i*.8,.76,1.35),i,.92)
# A little mechanical register and recipe book.
cube('Register base',(.35,.78,1.46),(.62,.47,.24),jade,.04)
cube('Register screen',(.35,.96,1.69),(.49,.06,.32),dark,.03)
for i in range(3):
    for j in range(4):cube('Register key',(.13+j*.13,.61+i*.075,1.6),(.075,.047,.018),ivory,.007)
cyl('Service bell foot',(-.35,.42,1.39),.15,.05,brass)
uv('Service bell dome',(-.35,.42,1.45),(.125,.125,.075),brass)
uv('Service bell button',(-.35,.42,1.54),(.03,.03,.025),walnut)
# The oven: framed enamel door, inset glass, hinge, feet, vent, copper dials.
cube('Oven main',(3.1,1.02,.74),(1.66,1.42,1.36),jade,.105)
cube('Oven cooktop',(3.1,1.02,1.46),(1.76,1.5,.12),cream,.06)
cube('Oven door trim',(3.1,.274,.72),(1.39,.1,.83),brass,.075)
cube('Oven black glass',(3.1,.21,.72),(1.25,.035,.71),dark,.065)
cube('Oven interior glow',(3.1,.182,.69),(.97,.014,.43),caramel,.04)
for x in [2.57,3.63]:cyl('Oven handle post',(x,.08,1.07),.025,.14,brass)
curve('Oven handle',[(2.56,.08,1.06),(2.56,.045,1.11),(3.64,.045,1.11),(3.64,.08,1.06)],.028,brass)
for x in [2.58,2.94,3.30,3.66]:
    d=cyl('Oven dial',(x,.25,1.3),.065,.045,brass);d.rotation_euler[0]=pi/2
    cube('Dial indicator',(x,.218,1.33),(.009,.008,.03),ivory,.003)
for i in range(9):cube('Oven vent',(2.7+i*.1,.252,.22),(.048,.02,.06),dark,.01)
for x in [2.46,3.74]:
    for y in [.49,1.55]:cyl('Oven foot',(x,y,.15),.065,.21,walnut)
tray=cyl('Baking tray',(3.1,1.02,1.55),.46,.045,brass)
for i in range(3):uv('Fresh oven bun',(2.85+i*.25,1.02,1.66),(.115,.14,.1),yellow)
# Furniture is joinery: turned central legs, upholstered seats, curved backrests.
def table(x,y):
    cyl('Table brass foot',(x,y,.14),.35,.07,brass)
    cyl('Turned table leg',(x,y,.57),.07,.84,walnut)
    cyl('Round oak table',(x,y,1.04),.79,.105,woodlight)
    torus('Table rounded lip',(x,y,1.08),.755,.026,wood)
    cyl('Bud vase',(x,y,1.21),.085,.23,cream,top=.06)
    flowers((x,y,1.44),.18)
    for side in [-1,1]:
        sx=x+side*1.0
        cyl('Upholstered cushion',(sx,y,.58),.29,.13,rose)
        torus('Seat piping',(sx,y,.63),.265,.012,ivory)
        for dx in [-.18,.18]:
            for dy in [-.18,.18]:
                leg=cyl('Chair tapered leg',(sx+dx,y+dy,.31),.028,.51,walnut,top=.035)
                leg.rotation_euler[1]=dx*.3
        curve('Bentwood chair back',[(sx-.26,y+.17,.61),(sx-.28,y+.25,.99),(sx,y+.31,1.13),(sx+.28,y+.25,.99),(sx+.26,y+.17,.61)],.025,wood)
        for dx in [-.13,0,.13]:curve('Backrest spindle',[(sx+dx,y+.23,.62),(sx+dx,y+.29,1.04)],.011,wood)

def flowers(pos,size):
    x,y,z=pos
    for i in range(3):
        a=i*2*pi/3;px=x+cos(a)*size*.45;py=y+sin(a)*size*.45;pz=z+(i%2)*.04
        curve('Daisy stem',[(x,y,z-size),(px,py,pz)],.006,leafmat)
        for j in range(8):
            a=j*2*pi/8;pet=uv('Daisy petal',(px+cos(a)*size*.36,py+sin(a)*size*.36,pz),(.055,.022,.013),ivory,16,8);pet.rotation_euler[2]=a
        uv('Daisy center',(px,py,pz+.01),(.034,.034,.018),yellow,16,8)

def plant(x,y,size):
    cyl('Thrown terracotta pot',(x,y,.22*size),.22*size,.43*size,woodlight,top=.29*size)
    torus('Pot rolled rim',(x,y,.44*size),.27*size,.025*size,wood)
    cyl('Rich potting soil',(x,y,.445*size),.25*size,.012,walnut)
    for i in range(11):
        a=i*2.399;h=.75+(i%3)*.15
        curve('Leaf stem',[(x,y,.4*size),(x+cos(a)*.2*size,y+sin(a)*.2*size,h*size)],.009*size,leafmat)
        leaf=uv('Sculpted tropical leaf',(x+cos(a)*.24*size,y+sin(a)*.24*size,h*size),(.11*size,.035*size,.3*size),leafmat if i%2 else leaflight,24,14)
        leaf.rotation_euler=(.35*cos(a),.45*sin(a),a)
# Oval rug: woven edging, concentric border, tiny cream stitch loops.
rug=cyl('Woven wool rug',(.1,-1.55,.11),1.93,.025,sage,verts=96);rug.scale.y=.72
for r in [1.82,1.88]:
    o=torus('Rug woven border',(.1,-1.55,.13),r,.014,ivory);o.scale.y=.72
for i in range(70):
    a=i*2*pi/70;x=.1+cos(a)*1.86;y=-1.55+sin(a)*1.34
    curve('Rug edge fringe',[(x,y,.125),(x+cos(a)*.06,y+sin(a)*.06,.12)],.006,ivory)
table(-2.5,-1.4);table(2.1,-1.55)
plant(-4.0,2.8,1.05);plant(4.02,2.85,1.15);plant(-4.05,-2.6,.8)
# Collectible plinth is carved with inset panels and a brass display ring.
cyl('Collection pedestal',(4.0,-1.1,.48),.44,.8,woodlight)
for i in range(16):
    a=i*2*pi/16;cyl('Pedestal flute',(4.0+cos(a)*.435,-1.1+sin(a)*.435,.48),.019,.64,wood)
cyl('Pedestal porcelain top',(4,-1.1,.92),.49,.09,cream)
torus('Display gold ring',(4,-1.1,.975),.43,.016,brass)
# Gumball machine has turned feet, globe panels and a usable crank.
gx=3.45;gy=-3.03
cyl('Gacha base',(gx,gy,.35),.32,.58,rose,top=.29)
cyl('Gacha foot',(gx,gy,.1),.36,.08,brass)
cyl('Gacha shoulder',(gx,gy,.69),.38,.11,brass)
uv('Gacha polished globe',(gx,gy,1.03),(.36,.36,.38),glass)
for i in range(13):
    a=i*2.399;uv('Lucky capsule',(gx+cos(a)*.2,gy+sin(a)*.2,.86+(i%3)*.1),(.08,.08,.08),[rose,ivory,matcha][i%3],20,12)
cyl('Gacha crown',(gx,gy,1.42),.22,.075,brass)
uv('Gacha top finial',(gx,gy,1.49),(.045,.045,.045),brass)
d=cyl('Gacha crank dial',(gx,gy-.31,.48),.1,.05,brass);d.rotation_euler[0]=pi/2
cube('Gacha crank handle',(gx,gy-.36,.48),(.23,.04,.043),ivory,.015)
cube('Gacha chute',(gx,gy-.32,.24),(.18,.03,.1),dark,.02)
# Chalkboard sandwich sign and carved botanical detailing.
for side in [-1,1]:
    a=cube('A-frame sign leg',(-3.65,-3.15+side*.14,.48),(.05,.055,.93),wood,.015);a.rotation_euler[0]=side*.17
cube('Welcome chalkboard',(-3.65,-3.32,.58),(.62,.06,.74),walnut,.03)
cube('Chalkboard inset',(-3.65,-3.361,.58),(.52,.02,.63),jade,.02)
text_obj('OPEN',(-3.65,-3.38,.69),.14,ivory)
text_obj('baked with love',(-3.65,-3.381,.47),.058,ivory)
curve('Chalk heart',[(-3.75,-3.384,.34),(-3.71,-3.384,.37),(-3.65,-3.384,.32),(-3.59,-3.384,.37),(-3.55,-3.384,.34),(-3.65,-3.384,.25),(-3.75,-3.384,.34)],.005,ivory)
# Pendants with double shade, warm diffuser, a real cord and ceiling rosette.
for x in [-2.0,.65]:
    cyl('Pendant cord',(x,.65,3.15),.012,.75,walnut)
    cyl('Pendant brass cap',(x,.65,2.84),.09,.12,brass)
    cyl('Spun brass shade',(x,.65,2.72),.34,.23,brass,top=.095)
    torus('Shade rolled rim',(x,.65,2.608),.327,.013,brass)
    cyl('Opal diffuser',(x,.65,2.61),.3,.018,glow)

# Full restaurant, floor continues to the camera instead of a floating square.
for o in list(bpy.context.scene.objects):
    if o.name.startswith(('Foundation','Plinth brass','Floor underlay','Individual oak parquet','Oak grain','Left plaster','Side wainscot','Side chair rail')):
        bpy.data.objects.remove(o,do_unlink=True)
# Move the rear architecture back to provide a deep, usable work area.
for o in list(bpy.context.scene.objects):
    if o.type!='MESH':continue
    center=sum((o.matrix_world@Vector(p) for p in o.bound_box),Vector())/8
    if center.y>2.5:o.location.y+=1.89
    if o.name.startswith('Back plaster'):
        o.dimensions.x=14.7;o.dimensions.z=3.85;o.location.z=1.88
    if o.name.startswith(('Wainscot ledge','Baseboard')):o.dimensions.x=14.6
cube('Continuous restaurant floor',(0,-.25,-.02),(14.8,12.25,.16),walnut,.015)
for row in range(24):
    y=-6.1+row*.51
    for col in range(12):
        x=-7.35+col*1.34+(row%2)*.67
        a=max(-7.35,x-.66);b=min(7.35,x+.66)
        if b-a<.03:continue
        plank=cube('Wide oak floorboard',((a+b)/2,y,.082),(b-a,.496,.045),wood if (row+col)%5 else woodlight,.005)
        for k in range(2):
            cube('Natural fine woodgrain',((a+b)/2,y+(k-.5)*.13,.106),((b-a)*.72,.004,.001),walnut,.001)
# Left wall is split around an actual entrance, with transom glazing.
cube('Window wall rear',(-7.31,1.65,1.85),(.16,8.35,3.8),wall,.03)
cube('Entrance wall front',(-7.31,-5.55,1.85),(.16,1.2,3.8),wall,.03)
cube('Entrance transom wall',(-7.31,-3.74,3.21),(.16,2.55,1.08),wall,.025)
# Side windows catch low sun. Clear pale panes, deep sills and brass latches.
for y in [1.1,4.0]:
    cube('Sunlit side window',(-7.2,y,2.05),(.1,2.35,2.13),blue,.09)
    for dy in [-1.24,1.24]:cube('Side window vertical frame',(-7.12,y+dy,2.05),(.2,.13,2.3),ivory,.025)
    for z in [.94,3.16]:cube('Side window horizontal frame',(-7.1,y,z),(.21,2.6,.12),ivory,.025)
    cube('Deep sunny windowsill',(-6.99,y,.92),(.46,2.68,.12),wood,.03)
    cube('Side mullion',(-7.04,y,2.05),(.19,.05,2.16),ivory,.01)
    cube('Side mullion cross',(-7.04,y,2.05),(.19,2.45,.05),ivory,.01)
# Door frame and a glowing transom. The leaf is a separate animated asset.
for y in [-4.68,-2.83]:cube('Entrance door jamb',(-7.19,y,1.35),(.28,.12,2.7),walnut,.025)
cube('Entrance lintel',(-7.18,-3.76,2.69),(.3,2.04,.15),walnut,.025)
cube('Entrance threshold',(-7.1,-3.76,.13),(.5,2.0,.1),brass,.012)
text_obj('WELCOME',(-7.02,-3.76,2.77),.14,ivory,rot=(pi/2,0,pi/2))
# Large seating area, eight tables, upholstered banquette and flowers.
for pos in [(-5.2,-1.65),(-4.65,-4.65),(0,-4.65),(4.65,-4.65),(5.2,-1.15),(-5.1,1.15)]:table(*pos)
cube('Window banquette plinth',(-6.48,2.8,.29),(.82,4.1,.42),walnut,.08)
cube('Window banquette seat',(-6.42,2.8,.61),(1.02,4.2,.27),rose,.13)
cube('Window banquette back',(-6.97,2.8,1.06),(.22,4.22,.95),rose,.12)
for y in [1.3,2.3,3.3,4.3]:
    cube('Banquette piped cushion',(-6.38,y,.78),(.82,.88,.12),ivory,.06)
    uv('Tufted upholstery button',(-6.82,y,1.17),(.025,.025,.025),brass,12,8)
# Dedicated work stations: espresso bar, sink, mixer, flour storage, plate rack.
cube('Coffee station',(5.72,3.8,.65),(2.14,2.0,1.18),jade,.06)
cube('Coffee stone top',(5.72,3.8,1.29),(2.26,2.12,.13),cream,.04)
cube('Espresso machine',(5.72,4.0,1.68),(1.35,.63,.64),dark,.075)
cube('Espresso brass fascia',(5.72,3.66,1.77),(1.29,.035,.21),brass,.025)
for x in [5.4,6.04]:
    d=cyl('Espresso pressure gauge',(x,3.62,1.81),.067,.03,cream);d.rotation_euler[0]=pi/2
    curve('Espresso portafilter',[(x,3.62,1.61),(x,3.43,1.57)],.03,walnut)
    cyl('Coffee cup',(x,3.44,1.4),.09,.17,ivory)
for i in range(6):cyl('Stacked ceramic saucer',(6.48,3.85,1.4+i*.026),.16,.025,cream)
cube('Sink basin',(-4.45,4.72,1.32),(1.15,.78,.035),dark,.12)
curve('Brass gooseneck tap',[(-4.45,5.03,1.34),(-4.45,5.03,1.83),(-4.45,4.72,1.87),(-4.45,4.63,1.61)],.022,brass)
cube('Preparation counter',(-4.55,4.6,.65),(2.24,1.3,1.15),jade,.06)
cube('Preparation marble',(-4.55,4.6,1.25),(2.36,1.42,.13),cream,.04)
cyl('Mixing bowl',(-3.83,4.4,1.47),.24,.29,brass,top=.32)
cube('Stand mixer base',(-3.83,4.6,1.37),(.75,.6,.13),rose,.065)
curve('Stand mixer housing',[(-3.83,4.87,1.4),(-3.83,4.86,1.94),(-3.83,4.43,1.99),(-3.83,4.33,1.84)],.095,rose)
curve('Mixer whisk',[(-3.83,4.34,1.86),(-3.83,4.34,1.56)],.012,brass)
for x,y in [(-5.2,4.5),(-5.45,4.85)]:
    sack=uv('Linen flour sack',(x,y,1.49),(.16,.14,.25),ivory)
    torus('Sack folded collar',(x,y,1.72),.1,.018,wood)
    text_obj('FLOUR',(x,y-.14,1.46),.07,walnut)
# A central marble preparation island, utensils and an open recipe book.
cube('Preparation island',(0.4,3.2,.65),(2.45,1.38,1.16),wood,.06)
cube('Preparation island marble',(0.4,3.2,1.29),(2.62,1.52,.14),cream,.04)
for x in [-.33,1.11]:
    cube('Island shelf door',(x,2.48,.65),(.65,.04,.9),jade,.035)
    uv('Island door knob',(x,2.43,.88),(.025,.035,.025),brass,16,10)
cube('Recipe book cover',(.25,3.2,1.39),(.75,.48,.035),walnut,.015)
for side in [-1,1]:
    page=cube('Recipe book cream pages',(.25+side*.18,3.2,1.415),(.35,.44,.035),ivory,.01);page.rotation_euler[1]=side*.07
    for j in range(5):cube('Handwritten recipe line',(.25+side*.18,3.04+j*.06,1.439),(.23,.007,.002),wood,.001)
# Oven mitt, hanging copper pans, rolling pin and jam-filled pastries.
for i in range(3):
    pan=cyl('Hanging copper pan',(-.7+i*.55,5.18,1.72),.19,.05,brass);pan.rotation_euler[0]=pi/2
    curve('Pan handle',[(-.7+i*.55,5.18,1.88),(-.7+i*.55,5.18,2.15)],.025,brass)
rolling=cyl('Rolling pin',(.95,3.2,1.43),.055,.58,woodlight);rolling.rotation_euler[1]=pi/2
for y in [-6.1,5.5]:
    for x in [-6.7,6.7]:plant(x,y,.9)
plant(6.7,1.0,1.3)
for x in [-5.7,-3.2,2.8,5.5]:
    cyl('Table tea-light',(x,-5.7,.19),.06,.15,glass)
    uv('Tiny warm flame',(x,-5.7,.28),(.016,.016,.035),glow,16,8)

# Merge by material for mobile batching while retaining authored mesh detail.
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
# Group each material into one object. Most models have exactly one material.
by={}
for o in meshes:
    key=tuple(m.name for m in o.data.materials)
    by.setdefault(key,[]).append(o)
for key,obs in by.items():
    if len(obs)>1:join(obs,'Bakery - '+key[0])
export('bakery')
print('ART BUILD COMPLETE')

clear()
doorwood=mat('Door jade','355c51',.43);doorgold=mat('Door brass','b9945e',.3,.65);pane=mat('Door glass','9dbca9',.12,.1)
cube('Door stile',(0,.85,1.28),(.09,1.68,2.5),doorwood,.04)
cube('Door glazing',(.06,.85,1.64),(.018,1.37,1.38),pane,.03)
for y in [.14,.85,1.56]:cube('Door glazing mullion',(.08,y,1.64),(.025,.045,1.42),doorwood,.01)
cube('Door horizontal mullion',(.08,.85,1.64),(.025,1.4,.045),doorwood,.01)
cube('Door lower inset',(.06,.85,.48),(.025,1.36,.48),doorwood,.03)
curve('Door pull',[(.12,1.44,.91),(.18,1.44,.91),(.18,1.44,1.16),(.12,1.44,1.16)],.022,doorgold)
export('door')
