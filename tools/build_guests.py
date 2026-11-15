import os
exec(open(os.path.dirname(__file__)+'/build_art.py').read().split('# -------------------- SCULPTED')[0])
for kind,hex in [('bunny','d9cbb5'),('bear','b28c67'),('cat','a5b09b')]:
    clear();fur=mat('Soft guest coat',hex,.93);dark=mat('Cocoa eyes','433b31',.24);cream=mat('Warm cream','e5d7b8',.8);nose=mat('Rose cheeks','bc8890',.86);cloth=mat('Tailored clothes',{'bunny':'958399','bear':'596e51','cat':'bfa879'}[kind],.92);thread=mat('Cloth seam','dacbb1',.9)
    uv('Plush pear body',(0,0,.5),(.32,.26,.42),fur)
    uv('Sculpted head',(0,-.04,1.02),(.43,.34,.39),fur,40,28)
    for side in [-1,1]:
        uv('Soft foot',(side*.17,-.07,.14),(.14,.21,.12),fur)
        a=uv('Rounded arm',(side*.32,-.015,.53),(.12,.14,.24),fur);a.rotation_euler[1]=side*.19
        if kind=='bunny':
            e=uv('Long ear',(side*.19,.015,1.57),(.115,.11,.43),fur);e.rotation_euler[1]=side*.12
            uv('Velvet ear inset',(side*.19,-.085,1.57),(.065,.025,.32),nose)
        elif kind=='bear':
            uv('Round ear',(side*.3,.0,1.3),(.155,.11,.15),fur)
            uv('Ear inset',(side*.3,-.09,1.3),(.085,.025,.08),nose)
        else:
            e=cyl('Soft triangle ear',(side*.29,.0,1.36),.14,.3,fur,top=.018,verts=24);e.rotation_euler[1]=side*.24
        uv('Glass bead eye',(side*.15,-.352,1.06),(.035,.023,.047),dark)
        uv('Eye glint',(side*.15-.008,-.373,1.076),(.009,.006,.012),cream,12,8)
        uv('Blushed cheek',(side*.23,-.329,.946),(.075,.02,.034),nose)
    uv('Muzzle',(0,-.35,.94),(.14,.065,.085),cream)
    uv('Stitched nose',(0,-.407,.98),(.037,.025,.028),dark)
    curve('Little smile',[(-.045,-.405,.925),(0,-.415,.91),(.045,-.405,.925)],.007,dark)
    if kind=='bunny':
        cyl('Linen dress',(0,.01,.39),.33,.39,cloth,top=.24)
        torus('Dress hem',(0,.01,.205),.318,.012,thread)
        uv('Dress collar',(0,-.245,.65),(.2,.035,.07),cream)
    elif kind=='bear':
        uv('Overalls',(0,.025,.37),(.325,.267,.27),cloth)
        cube('Overall bib',(0,-.255,.54),(.35,.045,.28),cloth,.06)
        for side in [-1,1]:
            curve('Overall strap',[(side*.135,-.27,.43),(side*.17,-.26,.73),(side*.19,.08,.73)],.024,cloth)
            uv('Brass button',(side*.135,-.295,.59),(.024,.014,.024),cream,16,10)
        cube('Bib pocket',(0,-.29,.46),(.16,.018,.12),cloth,.025)
    else:
        uv('Soft knit sweater',(0,.012,.51),(.329,.274,.29),cloth)
        torus('Sweater collar',(0,0,.75),.18,.035,cream)
        for z in [.42,.5,.58]:
            curve('Knitted stripes',[(-.27,-.16,z),(-.16,-.25,z),(0,-.275,z),(.16,-.25,z),(.27,-.16,z)],.012,cream)
        curve('Curled cat tail',[(0,.21,.3),(.3,.38,.38),(.4,.42,.62),(.31,.43,.72)],.07,fur)
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH'];join(meshes,'Tailored '+kind)
    export('guest_'+kind)
print('GUEST ART COMPLETE')
