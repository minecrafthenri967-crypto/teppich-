import bpy, math, numpy as np
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi
root = Path(__file__).resolve().parents[2]
names = ['sponge','premium_sponge','scrub_brush','carpet_cleaner','pegboard']
palette = ['ffcc45','56a955','7654b6','e1edff','90accc','dda05c','ff5984','ff9c32','ed7734','9c59d0','503f72','ffc942','c4e7ef','54c4e5','99a2b3','b97c46']
def finish(o,c,bevel=0):
    if bevel:
        m=o.modifiers.new('Rounded edges','BEVEL'); m.width=bevel; m.segments=3
        bpy.ops.object.modifier_apply(modifier=m.name)
        m=o.modifiers.new('Corner normals','WEIGHTED_NORMAL'); bpy.ops.object.modifier_apply(modifier=m.name)
    parts.append((o,c))
    return o
def box(pos,size,c,r):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    o=bpy.context.object; o.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,c,r)
def rod(a,b,r,c,n=12,r2=None):
    a,b=Vector(a),Vector(b)
    bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r,radius2=r if r2 is None else r2,depth=(b-a).length,location=(a+b)/2)
    o=bpy.context.object; o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    return finish(o,c)
def loft(rings,c):
    n=len(rings[0]); end=(len(rings)-1)*n
    faces=[tuple(reversed(range(n))),tuple(range(end,end+n))]
    for j in range(len(rings)-1):
        for i in range(n):
            k=(i+1)%n; faces.append((j*n+i,j*n+k,(j+1)*n+k,(j+1)*n+i))
    m=bpy.data.meshes.new('Shell'); m.from_pydata(sum(rings,[]),[],faces); m.update()
    o=bpy.data.objects.new('Shell',m); bpy.context.collection.objects.link(o)
    for f in list(m.polygons)[2:]: f.use_smooth=True
    return finish(o,c)
def pad(z,h,c):
    rings=[]
    for dz,s in [(0,.94),(.035,.985),(.075,1),(h-.075,1),(h-.035,.985),(h,.94)]:
        row=[]
        for i in range(40):
            t=2*pi*i/40; x=math.copysign(abs(cos(t))**.45,cos(t)); y=math.copysign(abs(sin(t))**.45,sin(t))
            row.append((s*.8*x,s*.5*y*(.84+.16*x*x),z+dz))
        rings.append(row)
    loft(rings,c)
def build(name):
    if 'sponge' in name:
        premium=name.startswith('premium')
        pad(0,.39 if premium else .49,2 if premium else 0)
        pad(.39 if premium else .49,.31 if premium else .21,2 if premium else 1)
        if premium:
            ring=[]
            for i in range(8):
                t=i*pi/4; r=.17 if i%2==0 else .069
                ring.append((.53+r*cos(t),.17+r*sin(t),.704))
            loft([ring,[(x,y,.729) for x,y,z in ring],[(.53+(x-.53)*.015,.17+(y-.17)*.015,.782) for x,y,z in ring]],3)
    elif name=='scrub_brush':
        box((0,0,.49),(1.8,.87,.29),5,.14)
        for i in range(8):
            for j in range(4):
                x=(i-3.5)*.198; y=(j-1.5)*.185
                rod((x*1.07,y*1.1,0),(x,y,.38),.096,6 if i<3 else 7 if i<6 else 8,10,.08)
        rings=[]
        for i in range(19):
            t=pi*i/18; x=-.60*cos(t); z=.60+.50*sin(t)**.70
            dx=.60*sin(t); dz=.50*.70*max(.001,sin(t))**(-.30)*cos(t)
            v=Vector((-dz,0,dx)).normalized()
            rings.append([tuple(Vector((x,.125*cos(a*pi/6),z))+v*(.105*sin(a*pi/6))) for a in range(12)])
        loft(rings,5)
    elif name=='carpet_cleaner':
        box((0,.30,.40),(1.17,.97,.45),11,.10)
        box((0,.45,1.14),(.87,.41,1.48),9,.12).rotation_euler.x=-.11
        box((0,.14,.78),(.85,.51,.28),11,.07)
        box((0,.14,1.27),(.77,.44,.79),12,.08)
        box((0,.115,1.10),(.78,.45,.46),13,.062)
        rod((0,.16,1.65),(0,.16,1.73),.15,10)
        for sign in (-1,1):
            rod((sign*.025,0,.26),(sign*.55,0,.26),.26,11,20)
            box((sign*.59,.01,.34),(.11,.38,.50),9,.05)
            rod((sign*.53,.60,.252),(sign*.68,.60,.252),.25,10,20)
            rod((sign*.681,.60,.252),(sign*.70,.60,.252),.12,14,16)
        box((0,.015,.59),(1.28,.35,.17),9,.05)
        rod((0,.51,1.79),(0,.76,3.22),.079,14)
        rod((0,.51,1.81),(0,.55,2.01),.126,11)
        rod((0,.74,3.09),(0,.79,3.35),.116,9)
        rod((0,.79,3.34),(0,1.16,3.41),.10,10)
    else:
        box((0,-.15,0),(14,.3,5),15,.085)
        for x in (-5.6,-2.8,0,2.8,5.6):
            rod((x,-.29,.89),(x,-.40,.89),.18,14,16)
            rod((x,-.38,.89),(x,-.66,.89),.09,14)
            rod((x,-.65,.88),(x,-.75,.97),.09,14)
            rod((x,-.75,.95),(x,-.75,1.15),.09,14)
def texture(name):
    S=128; side=S*4; arr=np.ones((side,side,4),np.float32)
    y,x=np.mgrid[0:S,0:S]/(S-1)
    rng=np.random.default_rng(16)
    for i,hexcode in enumerate(palette):
        col=np.array(bytes.fromhex(hexcode) and list(bytes.fromhex(hexcode)))/255
        tile=np.tile(col,(S,S,1))
        if i in (0,1):
            tile*= (1+rng.normal(0,.012,(S,S,1)))
            for _ in range(15 if i==0 else 8):
                cx,cy=rng.uniform(.08,.92,2); r=rng.uniform(.018,.049)
                d=((x-cx)/(r*.70))**2+((y-cy)/r)**2
                tile*=np.where(d<1,.69+.18*d+.07*(y-cy)/r,1)[:,:,None]
        if i==2:
            t=np.clip(.08+.87*x+.13*y,0,1)[:,:,None]
            tile=(1-t)*np.array([.34,.71,.99])+t*np.array([.78,.34,.95])
        if i in (5,15):
            tile*= (1+.025*np.sin(47*y+1.7*np.sin(x*5))+.014*np.sin(119*y+x*9))[:,:,None]
        if i==15:
            d=(((x*15)%1-.5)*2.8)**2+(((y*6)%1-.5)*2.5)**2
            tile*=np.where(d<.12,.28,np.where(d<.21,.56,1))[:,:,None]
        row,colidx=divmod(i,4); arr[row*S:(row+1)*S,colidx*S:(colidx+1)*S,:3]=np.clip(tile,0,1)
    im=bpy.data.images.new(name+'_atlas',side,side); im.pixels.foreach_set(arr.ravel())
    im.filepath_raw=str(out/(name+'_atlas.png')); im.file_format='PNG'; im.save(); im.pack()
    return im
for name in (names if __name__ == '__main__' else []):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts=[]; out=root/('shop' if name=='pegboard' else 'tools'); out.mkdir(exist_ok=True)
    build(name); verts=[]; faces=[]; cells=[]; smooth=[]
    bpy.context.view_layer.update()
    for o,c in parts:
        offset=len(verts); verts.extend([tuple(o.matrix_world@v.co) for v in o.data.vertices])
        for f in o.data.polygons:
            faces.append(tuple(offset+k for k in f.vertices)); cells.append(c); smooth.append(f.use_smooth)
        bpy.data.objects.remove(o,do_unlink=True)
    m=bpy.data.meshes.new(name); m.from_pydata(verts,[],faces); m.update()
    obj=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(obj)
    uv=m.uv_layers.new()
    for f,c,soft in zip(m.polygons,cells,smooth):
        f.use_smooth=soft
        for li in f.loop_indices:
            x,y,z=verts[m.loops[li].vertex_index]
            u,v=.5,.5
            if c in (0,1,2,5):
                u=x/1.82+.5; v=y+.5 if abs(f.normal.z)>.5 else z/.72
            if c==15 and f.normal.y<-.9: u=x/14+.5; v=z/5+.5
            uv.data[li].uv=((c%4+.012+.976*max(0,min(1,u)))/4,(c//4+.012+.976*max(0,min(1,v)))/4)
    mat=bpy.data.materials.new(name); mat.use_nodes=True; sh=mat.node_tree.nodes.get('Principled BSDF')
    sh.inputs['Roughness'].default_value=.22 if name=='premium_sponge' else .43
    tex=mat.node_tree.nodes.new('ShaderNodeTexImage'); tex.image=texture(name)
    mat.node_tree.links.new(tex.outputs['Color'],sh.inputs['Base Color']); m.materials.append(mat)
    obj.select_set(True); bpy.context.view_layer.objects.active=obj
    m.calc_loop_triangles(); print('VERIFIED',name,len(m.loop_triangles),flush=True)
    assert len(m.loop_triangles)<(3000 if name=='pegboard' else 2500)
    bpy.ops.export_scene.fbx(filepath=str(out/(name+'.fbx')),use_selection=True,object_types={'MESH'},apply_unit_scale=False,apply_scale_options='FBX_SCALE_ALL',axis_forward='-Z',axis_up='Y',use_triangles=True,path_mode='COPY',embed_textures=True,bake_anim=False)
    scene=bpy.context.scene; scene.world=bpy.data.worlds.new('Studio'); scene.world.use_nodes=True
    scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.82,.85,.92,1)
    board=name=='pegboard'; machine=name=='carpet_cleaner'
    target=Vector((0,.3,1.72) if machine else (0,0,0) if board else (0,0,.47))
    bpy.ops.object.camera_add(location=target+Vector((4,-9,3) if board else (-4,-5,3.8)))
    cam=bpy.context.object; cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    cam.data.type='ORTHO'; cam.data.ortho_scale=15 if board else 4.65 if machine else 2.45
    scene.camera=cam
    bpy.ops.object.light_add(type='AREA',location=(-3,-4,7)); light=bpy.context.object; light.data.energy=430; light.data.size=5
    light.rotation_euler=(target-light.location).to_track_quat('-Z','Y').to_euler()
    scene.render.engine='CYCLES'; scene.cycles.samples=6; scene.cycles.use_denoising=True
    scene.render.resolution_x=850 if board else 540; scene.render.resolution_y=480; scene.render.resolution_percentage=100
    scene.render.filepath=str(out/('preview_'+name+'.png')); bpy.ops.render.render(write_still=True)
