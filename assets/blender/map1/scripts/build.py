import bpy, math, subprocess
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
R=Path(__file__).resolve().parents[1]
subprocess.run(['py',str(R/'scripts/textures.py')],check=True)
b=bpy
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
def material(name,file):
 m=b.data.materials.new(name);m.use_nodes=True
 nodes=m.node_tree.nodes
 t=nodes.new('ShaderNodeTexImage'); t.image=b.data.images.load(str(R/file)); t.image.pack()
 m.node_tree.links.new(t.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
 return m,t
def solid(name,rings,mat,uv):
 N=len(rings[0]); faces=[tuple(reversed(range(N)))]
 for j in range(len(rings)-1):
  for i in range(N):
   a=j*N+i;k=j*N+(i+1)%N
   faces.append((a,k,k+N,a+N))
 faces.append(tuple(range((len(rings)-1)*N,len(rings)*N)))
 me=b.data.meshes.new(name);me.from_pydata(sum(rings,[]),[],faces);me.update()
 ob=b.data.objects.new(name,me);sc.collection.objects.link(ob);me.materials.append(mat)
 layer=me.uv_layers.new()
 for f in me.polygons:
  for i in f.loop_indices:
   v=me.vertices[me.loops[i].vertex_index].co
   layer.data[i].uv=uv(v,f.index==len(faces)-1)
 return ob
rugmat,tex=material('Knotted wool','rug_clean.png')
rug=solid('rug',[[(s*x,t*y,z) for s,t in [(-1,-1),(1,-1),(1,1),(-1,1)]] for x,y,z in [(3.97,2.97,0),(4,3,.035),(4,3,.105),(3.96,2.96,.15)]],rugmat,lambda v,top:(v.x/7.92+.5,v.y/5.92+.5) if top else (.002,.002))
# Two exact palette swatches keep the joined shoe soles on one material.
from subprocess import run
run(['py','-c',"from PIL import Image;import sys;i=Image.new('RGB',(16,8),'#3cc9a8');i.paste('#299e8b',(8,0,16,8));i.save(sys.argv[1])",str(R/'mat_palette.png')],check=True)
mm,_=material('Moulded rubber','mat_palette.png')
def ring(rx,ry,z):
 return [(rx*cos(i*pi/32),ry*sin(i*pi/32),z) for i in range(64)]
mat=solid('stand_mat',[ring(1.46,.86,0),ring(1.5,.9,.035),ring(1.5,.9,.115),ring(1.46,.86,.16),ring(1.41,.81,.17)],mm,lambda *_:(.25,.5))
parts=[mat]
for sign in [-1,1]:
 rings=[]
 for z,k in [(.169,.96),(.19,1),(.2,.94)]:
  pts=[]
  for i in range(32):
   a=i*pi/16
   y=.52*k*sin(a)
   width=.125+.075*((sin(a)+1)/2)+.025*math.exp(-((sin(a)-.65)/.3)**2)
   x=width*k*cos(a)
   pts.append((sign*.43+x+sign*(.09*y+.035*cos(a)**2),y,z))
  rings.append(pts)
 parts.append(solid('sole',rings,mm,lambda *_:(.75,.5)))
def select(obs,active):
 b.ops.object.select_all(action='DESELECT')
 for ob in obs:ob.select_set(True)
 b.context.view_layer.objects.active=active
select(parts,mat);b.ops.object.join()
for ob in [rug,mat]:
 select([ob],ob)
 b.ops.export_scene.fbx(filepath=str(R/(ob.name+'.fbx')),use_selection=True,object_types={'MESH'},apply_unit_scale=False,apply_scale_options='FBX_SCALE_ALL',axis_forward='-Z',axis_up='Y',use_triangles=True,path_mode='COPY',embed_textures=True,bake_anim=False)
 ob.data.calc_loop_triangles();print(ob.name,len(ob.data.loop_triangles))
mat.location.y=-4.3
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(R/'map1.blend'))
sc.render.engine='BLENDER_EEVEE'
sc.render.resolution_x=800;sc.render.resolution_y=600;sc.render.resolution_percentage=100
sc.view_settings.view_transform='Standard'
sc.world=b.data.worlds.new('Studio');sc.world.color=(.38,.38,.38)
b.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.005))
floor=b.data.materials.new('Warm sand');floor.diffuse_color=(.53,.34,.19,1);b.context.object.data.materials.append(floor)
b.ops.object.light_add(type='AREA',location=(-3,2,8));b.context.object.data.energy=900;b.context.object.data.shape='DISK';b.context.object.data.size=6
b.ops.object.camera_add(location=(-3,-8,8.5));cam=b.context.object;cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';sc.camera=cam
def render(name,size):
 cam.data.ortho_scale=size;sc.render.filepath=str(R/('preview_'+name+'.png'));b.ops.render.render(write_still=True)
mat.hide_render=True
render('rug',10.7)
nt=rugmat.node_tree
def node(t):return nt.nodes.new(t)
d=node('ShaderNodeTexImage');d.image=b.data.images.load(str(R/'rug_dirt.png'))
coord=node('ShaderNodeTexCoord');sep=node('ShaderNodeSeparateXYZ');nt.links.new(coord.outputs['UV'],sep.inputs[0])
cut=node('ShaderNodeMath');cut.operation='LESS_THAN';cut.inputs[1].default_value=.5;nt.links.new(sep.outputs[0],cut.inputs[0])
mul=node('ShaderNodeMath');mul.operation='MULTIPLY';nt.links.new(cut.outputs[0],mul.inputs[0]);nt.links.new(d.outputs['Alpha'],mul.inputs[1])
mix=node('ShaderNodeMixRGB')
for a,c in zip([mul.outputs[0],tex.outputs[0],d.outputs[0]],mix.inputs):nt.links.new(a,c)
nt.links.new(mix.outputs[0],nt.nodes.get('Principled BSDF').inputs['Base Color'])
render('rug_dirty',10.7)
mat.hide_render=False;mat.location.y=0;rug.hide_render=True
render('mat',3.9)


