"""Model the two reference guests from front silhouettes. +Z is up, -Y faces camera."""
import os
exec(open(os.path.dirname(__file__)+'/build_art.py').read().split('# -------------------- SCULPTED')[0])
def silhouette(name,profile,material):
    verts=[];faces=[];segments=64
    for z,xradius,yradius in profile:
        for i in range(segments):
            a=2*pi*i/segments
            verts.append((xradius*cos(a),yradius*sin(a),z))
    for j in range(len(profile)-1):
        for i in range(segments):
            a=j*segments+i;b=j*segments+(i+1)%segments
            faces.append((a,b,b+segments,a+segments))
    faces.extend([tuple(reversed(range(segments))),tuple((len(profile)-1)*segments+i for i in range(segments))])
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob);applymat(ob,material)
    mod=ob.modifiers.new('Continuous rounded silhouette','SUBSURF');mod.levels=2
    bpy.context.view_layer.objects.active=ob;bpy.ops.object.modifier_apply(modifier=mod.name);smooth(ob)
def finish(kind):
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    join(meshes,kind);export('guest_'+kind)
clear()
snow=mat('Snow feather','edf5fa',.91); ink=mat('Graphite flight feathers','302d36',.75)
chestnut=mat('Chestnut scapulars','b58053',.82);beak=mat('Tiny slate beak','41424b',.45)
ebony=mat('Black bead eyes','201d26',.37);spark=mat('Soft eye reflection','62646a',.78)
silhouette('Riceball snow plumage',[(.13,.20,.19),(.17,.43,.34),(.41,.58,.46),(.67,.605,.47),(.88,.56,.43),(1.10,.455,.365),(1.32,.36,.29),(1.44,.23,.205),(1.48,.09,.09),(1.49,.014,.014)],snow)
for side in [-1,1]:
    for j in range(3):
        feather=uv('Folded black primary',(side*(.53-.018*j),.04+j*.06,.54-j*.05),(.113,.21,.31),ink)
        feather.rotation_euler[0]=-.44
    mantle=uv('Chestnut shoulder',(side*.485,-.015,.80),(.097,.214,.23),chestnut);mantle.rotation_euler[0]=-.35
    uv('Cream wing stripe',(side*.558,-.09,.73),(.033,.09,.13),snow)
    eye=uv('Gentle upright eye',(side*.207,-.311,1.155),(.040,.026,.062),ebony);eye.rotation_euler[2]=side*.35
    uv('Sewn highlight',(side*.207-.011,-.334,1.178),(.006,.004,.007),spark,12,8)
    for x in [-.05,0,.05]:uv('Little charcoal toe',(side*.235+x,-.14,.125),(.048,.095,.053),ink,16,10)
    tail=uv('Long graduated tail',(side*.054,.57,.44),(.084,.47,.069),ink);tail.rotation_euler[0]=.30
    quill=uv('Ivory outer tail',(side*.118,.60,.46),(.032,.42,.036),snow);quill.rotation_euler[0]=.30
# A shallow black inverted triangle, flush with the face.
mesh=bpy.data.meshes.new('Flat black beak')
mesh.from_pydata([(-.067,-.477,1.10),(.067,-.477,1.10),(0,-.477,1.005),(-.067,-.483,1.10),(.067,-.483,1.10),(0,-.483,1.005)],[],[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)])
mesh.update()
obj=bpy.data.objects.new('Flat inverted beak',mesh)
bpy.context.collection.objects.link(obj)
applymat(obj,mat('Black beak','141416',.91))
finish('riceball')
if os.environ.get('YUAN_GUEST_PART') == 'riceball': raise SystemExit
clear()
green=mat('Leaf green skin','82bc59',.84);underside=mat('Soft green lower lip','699c4a',.87)
olive=mat('Frog olive folds','64974b',.84);dark=mat('Frog dark eyes and mouth','28452e',.78);eye=mat('Frog ink eye','202c26',.79)
silhouette('Laide continuous head and belly',[(.15,.24,.22),(.20,.43,.33),(.36,.545,.398),(.56,.59,.435),(.75,.568,.425),(.93,.483,.36),(1.12,.404,.295),(1.25,.30,.235),(1.32,.185,.17),(1.34,.045,.055)],green)
for side in [-1,1]:
    thigh=uv('Folded haunch',(side*.46,.03,.32),(.175,.245,.210),olive)
    foot=uv('Broad splayed foot',(side*.52,-.135,.165),(.21,.245,.123),green);foot.rotation_euler[2]=side*.34
    for j in range(3):
        uv('Webbed toe pad',(side*(.429+j*.088),-.33+j*.019,.141),(.054,.077,.044),green,20,12)
    arm=uv('Short downturned arm',(side*.555,-.045,.58),(.104,.131,.235),green);arm.rotation_euler[1]=-side*.23
    uv('Calm black eye',(side*.23,-.296,1.065),(.060,.025,.053),eye)
    uv('Outer eyelid',(side*.27,-.267,1.05),(.038,.026,.025),eye,16,10)
    uv('Nostril',(side*.067,-.358,.979),(.019,.016,.020),dark,16,10)
# Mouth follows the front surface; lowest points turn down at both cheeks.
curve('Downturned embroidered mouth',[(-.32,-.316,.783),(-.25,-.34,.832),(-.15,-.373,.886),(0,-.389,.913),(.15,-.373,.886),(.25,-.34,.832),(.32,-.316,.783)],.016,dark)
curve('Lower lip ridge',[(-.105,-.396,.849),(0,-.405,.847),(.105,-.396,.849)],.014,underside)
finish('laide')
