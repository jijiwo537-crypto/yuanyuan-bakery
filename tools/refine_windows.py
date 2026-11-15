import os
exec(open(os.path.dirname(__file__)+'/build_art.py').read().split('# -------------------- SCULPTED')[0])
bpy.ops.wm.open_mainfile(filepath=ROOT+'/art_source/bakery.blend')
wall=next(o for o in bpy.context.scene.objects if o.type=='MESH' and any(m and m.name.startswith('Limewash plaster') for m in o.data.materials))
for i,(pos,dims) in enumerate([((-7.31,1.1,2.05),(1.0,2.28,2.04)),((-7.31,4.0,2.05),(1.0,2.28,2.04)),((-1.7,5.6,2.12),(3.47,1.0,1.85))]):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    cutter=bpy.context.object;cutter.name='Window opening cutter';cutter.scale=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mod=wall.modifiers.new('Sunlight opening '+str(i),'BOOLEAN');mod.operation='DIFFERENCE';mod.solver='EXACT';mod.object=cutter
    bpy.context.view_layer.objects.active=wall
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter,do_unlink=True)
export('bakery')
print('ARCHITECTURAL WINDOW OPENINGS COMPLETE')
