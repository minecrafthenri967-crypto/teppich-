import bpy, math
from pathlib import Path
from mathutils import Vector
R=Path(__file__).resolve().parents[1]
b=bpy;b.ops.wm.read_factory_settings(use_empty=True);sc=b.context.scene
m=b.data.materials.new('Moulded rubber');m.use_nodes=True
t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=b.data.images.load(str(R/'mat_palette.png'));t.image.pack();m.node_tree.links.new(t.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
def mesh(name,rings,uv):
 n=len(rings[0]);f=[tuple(reversed(range(n)))]+[(j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(len(rings)-1) for i in range(n)]+[tuple(range((len(rings)-1)*n,len(rings)*n))]
 me=b.data.meshes.new(name);me.from_pydata(sum(rings,[]),[],f);me.update();o=b.data.objects.new(name,me);sc.collection.objects.link(o);me.materials.append(m);layer=me.uv_layers.new()
 for p in me.polygons:
  for i in p.loop_indices:layer.data[i].uv=uv
 return o
def ring(rx,ry,z):return [(rx*math.cos(i*math.pi/32),ry*math.sin(i*math.pi/32),z) for i in range(64)]
mat=mesh('stand_mat',[ring(1.46,.86,0),ring(1.5,.9,.035),ring(1.5,.9,.115),ring(1.46,.86,.16),ring(1.41,.81,.17)],(.25,.5))
# Local outline travels around the shoe, toe at positive Y; inner edge has a pronounced arch.
outline=[(0,.5),(.10,.48),(.165,.43),(.19,.35),(.19,.23),(.175,.13),(.15,.06),(.115,-.04),(.10,-.13),(.125,-.23),(.135,-.34),(.12,-.43),(.08,-.48),(0,-.5),(-.08,-.48),(-.12,-.43),(-.135,-.34),(-.13,-.24),(-.12,-.15),(-.125,-.07),(-.15,.02),(-.18,.12),(-.19,.23),(-.18,.35),(-.14,.44),(-.08,.49)]
for sign in [-1,1]:
 def pts(z,scale):
  a=-sign*math.radians(8);c=math.cos(a);s=math.sin(a)
  return [(sign*.42+(sign*x*c-y*s)*scale,(sign*x*s+y*c)*scale,z) for x,y in outline]
 cutter=mesh('cut',[pts(.139,1),pts(.3,1)],(.25,.5))
 b.context.view_layer.objects.active=mat;mod=mat.modifiers.new('Pressed sole','BOOLEAN');mod.operation='DIFFERENCE';mod.object=cutter
 b.ops.object.modifier_apply(modifier=mod.name);b.data.objects.remove(cutter,do_unlink=True)
 sole=mesh('sole',[pts(.140,.985),pts(.145,.985),pts(.169,1)],(.75,.5))
 # top is recessed, with bevel sloping down toward the center
 for v in sole.data.vertices[-len(outline):]:v.co.z=.143
 b.ops.object.select_all(action='DESELECT');mat.select_set(True);sole.select_set(True);b.context.view_layer.objects.active=mat;b.ops.object.join()
b.ops.object.select_all(action='DESELECT');mat.select_set(True);b.context.view_layer.objects.active=mat
b.ops.export_scene.fbx(filepath=str(R/'stand_mat.fbx'),use_selection=True,object_types={'MESH'},apply_unit_scale=False,apply_scale_options='FBX_SCALE_ALL',axis_forward='-Z',axis_up='Y',use_triangles=True,path_mode='COPY',embed_textures=True,bake_anim=False)
mat.data.calc_loop_triangles();print('TRIANGLES',len(mat.data.loop_triangles))
sc.render.engine='BLENDER_EEVEE';sc.render.resolution_x=800;sc.render.resolution_y=600;sc.render.resolution_percentage=100;sc.view_settings.view_transform='Standard';sc.world=b.data.worlds.new('Studio');sc.world.color=(.38,.38,.38)
b.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.005));floor=b.data.materials.new('Warm sand');floor.diffuse_color=(.53,.34,.19,1);b.context.object.data.materials.append(floor)
b.ops.object.light_add(type='AREA',location=(-3,2,8));b.context.object.data.energy=900;b.context.object.data.shape='DISK';b.context.object.data.size=6
b.ops.object.camera_add(location=(-3,-8,8.5));cam=b.context.object;cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=3.9;sc.camera=cam
sc.render.filepath=str(R/'preview_mat.png');b.ops.render.render(write_still=True)
cam.location=(0,0,9);cam.rotation_euler=(0,0,0);sc.render.filepath=str(R/'preview_mat_top.png');b.ops.render.render(write_still=True)
