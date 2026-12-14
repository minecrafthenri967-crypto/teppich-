"""Build the carpet tools in Blender with --background --python contact_tools.py."""
import sys
from pathlib import Path
from math import cos, sin, tau, radians
import bpy
from mathutils import Matrix, Vector

out = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(out / 'scripts'))
import shop_tools as shop
from shop_tools import box, loft, rod

# Solid atlas cells use the same material pipeline as the shop tools.
shop.out = out
shop.palette = ['000000'] * 16
shop.palette[3:5] = ['24272b', '393c41']
shop.palette[6:15] = ['e42e26','ffd329','999fa5','d4aa4c','218f39','e0ebf0','a1bac3','31b8bb','268f93']
BLACK, GRAPHITE, RED, YELLOW, SILVER, BRASS, GREEN, ICE, SHADE, TEAL, DARK = 3,4,6,7,8,9,10,11,12,13,14


def oval_stack(sections, color, sides=16):
    loft([[(x + w*cos(tau*i/sides), y + d*sin(tau*i/sides), z)
           for i in range(sides)] for x,y,z,w,d in sections], color)


def spray():
    # Build in side elevation. Y runs from the outlet back to the inlet.
    def shaft(start, end, radius, color, back=None):
        rod((0,start,0),(0,end,0),radius,color,16,back)
    for z in (-.039,.039):
        box((0,.12,z),(.16,.24,.048),BLACK,.008)
    shaft(.22,.52,.085,BLACK,.155)
    shaft(.52,.75,.155,BLACK)
    shaft(.74,1.45,.12,GRAPHITE)
    shaft(1.38,1.64,.155,BLACK)
    shaft(1.6,2.52,.118,BLACK)
    box((0,1.98,-.07),(.44,.55,.31),BLACK,.035)
    for sign in (-1,1):
        box((sign*.22,1.98,-.067),(.016,.235,.065),RED,0)
    for z1,z2,r,c,r2 in [(-1.35,-1.30,.239,ICE,.28),(-1.3,-.36,.28,ICE,.28),
                          (-.37,-.32,.28,SHADE,.26),(-.34,-.16,.311,BLACK,.311)]:
        rod((0,1.98,z1),(0,1.98,z2),r,c,20,r2)
    shaft(2.35,2.53,.184,RED)
    shaft(2.62,2.79,.179,SILVER)
    shaft(2.77,3.35,.19,YELLOW,.157)
    shaft(3.34,3.54,.086,SILVER)
    shaft(3.52,3.65,.072,BRASS)
    oval_stack([(0,3.41,-1.45,.19,.21),(0,3.39,-1.32,.20,.21),
                (0,3.32,-1.16,.166,.18),(0,3.25,-.94,.18,.20),
                (0,3.21,-.78,.16,.17),(0,3.12,-.38,.165,.18),
                (0,3.05,-.06,.17,.185)],YELLOW,12)
    rod((0,3.42,-1.49),(0,3.41,-1.42),.185,SILVER)
    rod((0,3.52,-1.82),(0,3.42,-1.47),.09,GREEN)
    # Extruded curved trigger lever, seen broadside.
    profile=[(3.45,.08),(3.54,.06),(3.55,-.16),(3.75,-.16),(3.77,-.21),
             (3.67,-.29),(3.65,-.42),(3.89,-.88),(3.97,-1.13),
             (3.96,-1.22),(3.90,-1.25),(3.81,-1.02),(3.62,-.69),(3.40,-.44)]
    loft([[(x,y,z) for y,z in reversed(profile)] for x in (-.08,.08)],SILVER)
    return 60


def squeegee():
    # Local Z points from the rubber contact edge toward the hanging eye.
    def strip(width, sections, color):
        loft([[(x,y,z) for y,z in sections] for x in (-width/2,width/2)],color)
    strip(3.8,[(0,0),(.05,.21),(-.045,.21)],BLACK)
    strip(3.66,[(-.056,.08),(.043,.08),(.068,.13),(.062,.27),
                (-.048,.28),(-.068,.235)],SILVER)
    oval_stack([(0,0,.19,1.16,.068),(0,0,.30,1.15,.095),
                (0,-.015,.35,.92,.096),(0,-.04,.45,.65,.11),
                (0,-.052,.56,.47,.12),(0,-.05,.68,.39,.135),
                (0,-.03,.86,.33,.15),(0,0,1.03,.215,.142),
                (0,0,1.18,.19,.14)],TEAL,20)
    sections=[]
    for i in range(13):
        z=1.13+i*.073
        sections.extend([(0,0,z,.188,.14),(0,0,z+.017,.20,.15),
                         (0,0,z+.04,.20,.15)])
    oval_stack(sections,DARK,12)
    box((0,-.146,1.57),(.082,.023,.55),TEAL,.01)
    # Real through-hole in the flared end.
    cap=box((0,0,2.26),(.405,.267,.53),TEAL,.07)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.119,depth=.6,
        location=(0,0,2.29),rotation=(radians(90),0,0))
    cutter=bpy.context.object
    cutter.scale.y=1.24
    mod=cap.modifiers.new('Hanging eye','BOOLEAN')
    mod.operation='DIFFERENCE'
    mod.object=cutter
    bpy.context.view_layer.objects.active=cap
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter,do_unlink=True)
    return -45


def export(name, build):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shop.parts=[]
    pose=Matrix.Rotation(radians(build()),4,'X')
    bpy.context.view_layer.update()
    verts,faces,cells,soft=[],[],[],[]
    for obj,cell in shop.parts:
        base=len(verts)
        verts.extend(pose @ obj.matrix_world @ v.co for v in obj.data.vertices)
        for f in obj.data.polygons:
            faces.append([base+i for i in f.vertices])
            cells.append(cell)
            soft.append(f.use_smooth)
        bpy.data.objects.remove(obj,do_unlink=True)
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    uv=mesh.uv_layers.new()
    for f,c,s in zip(mesh.polygons,cells,soft):
        f.use_smooth=s
        for li in f.loop_indices:
            uv.data[li].uv=((c%4+.5)/4,(c//4+.5)/4)
    mat=bpy.data.materials.new(name)
    mat.use_nodes=True
    tex=mat.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image=shop.texture(name)
    shader=mat.node_tree.nodes.get('Principled BSDF')
    mat.node_tree.links.new(tex.outputs['Color'],shader.inputs['Base Color'])
    mesh.materials.append(mat)
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    bpy.context.view_layer.update()
    mesh.calc_loop_triangles()
    print(name,len(mesh.loop_triangles),tuple(obj.dimensions),flush=True)
    assert len(mesh.loop_triangles)<2000
    bpy.ops.export_scene.fbx(filepath=str(out/(name+'.fbx')),use_selection=True,
        object_types={'MESH'},apply_unit_scale=False,apply_scale_options='FBX_SCALE_ALL',
        axis_forward='-Z',axis_up='Y',use_triangles=True,path_mode='COPY',embed_textures=True,bake_anim=False)
    scene=bpy.context.scene
    target=Vector([(min(v[i] for v in verts)+max(v[i] for v in verts))/2 for i in range(3)])
    direction=Vector((6,-3,2) if name=='spray_gun' else (2.6,-5,4))
    bpy.ops.object.camera_add(location=target+direction)
    cam=bpy.context.object
    cam.rotation_euler=(-direction).to_track_quat('-Z','Y').to_euler()
    cam.data.type='ORTHO'
    cam.data.ortho_scale=4.9
    scene.camera=cam
    scene.world=bpy.data.worlds.new('Studio')
    scene.world.color=(.50,.54,.60)
    for delta,power in [((3,-4,6),520),((-4,2,4),380)]:
        bpy.ops.object.light_add(type='AREA',location=target+Vector(delta))
        light=bpy.context.object
        light.rotation_euler=(-Vector(delta)).to_track_quat('-Z','Y').to_euler()
        light.data.energy=power
        light.data.size=4
    scene.render.engine='CYCLES'
    scene.cycles.samples=10
    scene.cycles.use_denoising=True
    scene.render.resolution_x=720
    scene.render.resolution_y=640
    scene.render.resolution_percentage=100
    scene.render.filepath=str(out/('preview_'+name+'.png'))
    bpy.ops.render.render(write_still=True)


export('spray_gun',spray)
export('squeegee',squeegee)

