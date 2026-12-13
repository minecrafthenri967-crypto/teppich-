import bpy as b, math, random, subprocess
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
R=Path(__file__).resolve().parents[1]
subprocess.run(['py',str(R/'scripts/hall_textures.py')],check=True)
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene; assets={}; parts=[]; mats={}; stats=[]
def mat(key):
 if key in mats:return mats[key]
 m=b.data.materials.new(key);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF')
 if key.startswith('#'):
  rgb=[int(key[i:i+2],16)/255 for i in (1,3,5)]
  m.diffuse_color=tuple(((v+.055)/1.055)**2.4 if v>.04045 else v/12.92 for v in rgb)+(1,)
  p.inputs['Base Color'].default_value=m.diffuse_color
 else:
  t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=b.data.images.load(str(R/(key+'.png')));t.image.pack();m.node_tree.links.new(t.outputs[0],p.inputs['Base Color'])
 mats[key]=m;return m
def paint(key):
 o=b.context.object;o.data.materials.append(mat(key));parts.append(o);return o
def box(pos,size,key):
 b.ops.mesh.primitive_cube_add(size=1,location=pos);o=paint(key);o.dimensions=size;return o
def cyl(pos,r,h,key,r2=None,n=20,rot=(0,0,0)):
 b.ops.mesh.primitive_cone_add(vertices=n,radius1=r,radius2=r if r2 is None else r2,depth=h,location=pos,rotation=rot);return paint(key)
def topuv(o):
 uv=o.data.uv_layers.active
 for f in o.data.polygons:
  for i in f.loop_indices:
   v=o.data.vertices[o.data.loops[i].vertex_index].co;uv.data[i].uv=(v.x+.5,v.y+.5)
def finish(name,variants=False):
 b.ops.object.select_all(action='DESELECT')
 for o in parts:o.select_set(True)
 o=parts[0];b.context.view_layer.objects.active=o
 if len(parts)>1:b.ops.object.join()
 parts.clear();b.ops.object.transform_apply(location=True,rotation=True,scale=True)
 bounds=list(zip(*(v.co[:] for v in o.data.vertices))); offset=Vector([(min(a)+max(a))/2 for a in bounds[:2]]+[min(bounds[2])])
 for v in o.data.vertices:v.co-=offset
 o.name=name;o.data.calc_loop_triangles();stats.append((name,len(o.data.loop_triangles),tuple(o.dimensions)))
 b.ops.export_scene.fbx(filepath=str(R/(name+'.fbx')),use_selection=True,object_types={'MESH'},apply_unit_scale=False,apply_scale_options='FBX_SCALE_ALL',axis_forward='-Z',axis_up='Y',use_triangles=True,path_mode='COPY',embed_textures=True,bake_anim=False)
 assets[name]=o;o.hide_render=True;o.hide_set(True);return o
# Unwrap cylinder side along its axis, both ends onto the spiral disk.
roll=cyl((0,0,.3),.3,3,'wool_0',n=12,rot=(pi/2,0,0))
for f in roll.data.polygons:
 for i in f.loop_indices:
  v=roll.data.vertices[roll.data.loops[i].vertex_index].co
  if len(f.vertices)>4:u,w=.75+v.x/.3*.244,.5+v.y/.3*.488
  else:
   a=math.atan2(v.y,v.x);mid=math.atan2(f.center.y,f.center.x);a=mid+(a-mid+pi)%(2*pi)-pi
   u,w=.25+v.z/3*.495,(a+pi)/(2*pi)
  roll.data.uv_layers.active.data[i].uv=(u,w)
finish('carpet_roll')
rng=random.Random(219)
for stage,(rows,r,depths) in enumerate([(2,.65,1),(3,.78,1),(4,.98,1),(6,1.08,2),(8,1.12,3)],1):
 for j in range(rows - (stage == 5)):
  for i in range(rows-j):
   for k in range(depths):
    o=roll.copy();o.data=roll.data.copy();sc.collection.objects.link(o);o.hide_set(False);o.hide_render=False;parts.append(o)
    o.active_material=mat('wool_'+str(rng.randrange(5)));o.scale=(r/.3,(3 if stage==1 else 3.8)/3,r/.3)
    o.location=((i-(rows-j-1)/2)*2*r,(k-(depths-1)/2)*(3.85)+rng.uniform(-.12,.12),j*1.72*r)
    o.rotation_euler.z=rng.uniform(-.055,.055)
 finish('pile_stage'+str(stage))
dark='#364452';mint='#5fc9aa';cream='#ffdf95';wood='#b67b50'
cyl((0,0,.14),.91,.28,dark,n=40);cyl((0,0,.31),1,.23,'#697785',.97,40)
cyl((0,0,.45),.97,.11,dark,.91,40);cyl((0,.24,.55),.32,.1,'#243342',n=28);cyl((0,.24,.61),.27,.035,mint,n=28)
for x,c in [(-.16,cream),(.12,'#ff8368')]:cyl((x,-.4,.514),.085,.03,c)
box((0,-.96,.29),(.48,.08,.105),'#263543');finish('vacuum_robot')
for key,file,size in [('helper_rug','helper_0',(4,3,.08)),('floor_tile','hall_planks',(16,16,.22))]:
 o=box((0,0,size[2]/2),size,file);topuv(o);finish(key)
for window in [False,True]:
 def wall(x,z,w,h,c):box((x,0,z),(w,.45,h),c)
 wall(0,1.5,16,3,'#b3d5ab');wall(0,3.15,16,.3,mint);wall(0,.15,16,.3,wood)
 if window:
  for x in [-7,7]:wall(x,8.65,2,10.7,cream)
  wall(0,13,12,2,cream);wall(0,4,12,1.4,cream)
  for x in [-6,-2,2,6]:box((x,0,8.35),(.22,.6,7.4),'#aa8062')
  for z in [4.7,9.9,12]:box((0,0,z),(12.3,.7,.22),'#aa8062')
 else:wall(0,8.65,16,10.7,cream)
 finish('wall_window' if window else 'wall_segment')
def leaf(pos,scale,c,tilt=0,az=0):
 b.ops.mesh.primitive_ico_sphere_add(subdivisions=1,location=pos);o=paint(c);o.scale=scale;o.rotation_euler=(0,tilt,az)
greens=['#599e6a','#79b966','#a3cc74']
for v in [1,2]:
 cyl((0,0,.55),.46,1.1,'#bf7858' if v==1 else '#619d98',.7,12);cyl((0,0,1.06),.73,.19,'#e1aa78',n=12);cyl((0,0,1.16),.63,.02,'#795641')
 for j in range(9):
  a=j*2.4;leaf((.33*cos(a),.33*sin(a),1.85+v*.12),(.25,.2,1.0+j%3*.2),greens[j%3],.3+j%3*.15,a)
 finish('plant_pot_'+str(v))
cyl((0,0,1.8),.42,3.6,wood,.28,9)
for j in range(6):
 a=j*2.4;leaf((1.1*cos(a),1.1*sin(a),4.3+j%3*.7),(1.6,1.42,1.9),greens[j%3])
finish('tree_outside')
for z in [.35,2.1]:
 box((0,0,z),(5,1.35,.2),wood)
 for j,c in enumerate([mint,'#ee9081','#709fc7',cream,'#aa8aba']):
  x=j-2;h=.55+.15*(j%3)
  cyl((x,0,z+.1+h/2),.24,h,c,.21,10);cyl((x,0,z+.1+h+.09),.13,.18,dark,n=10);cyl((x,0,z+.35),.242,.18,'#fff0c9',n=10)
for x in [-1.9,1.9]:box((x,.48,1.05),(.2,.25,2.1),wood)
finish('shelf_bottles')
def ring(pos,major,minor,c,rot=(pi/2,0,0)):
 b.ops.mesh.primitive_torus_add(location=pos,rotation=rot,major_radius=major,minor_radius=minor,major_segments=24,minor_segments=6);return paint(c)
box((0,.23,.65),(1.1,.48,1.3),dark)
for y in [-.45,-.22,.01]:ring((0,y,1.18),.78,.14,mint)
for y in [-.64,.21]:cyl((0,y,1.18),.95,.13,'#406572',n=24,rot=(pi/2,0,0))
cyl((0,-.74,1.18),.32,.16,cream,rot=(pi/2,0,0));finish('hose_reel')
cyl((0,0,.55),.47,1.1,'#68abc0',.65,20);cyl((0,0,1.106),.6,.01,'#416e84');ring((0,0,1.12),.635,.045,'#a8ddd9',(0,0,0));ring((0,0,1.12),.61,.045,dark);finish('bucket')
# Arrange the editable asset library in rows.
for i,o in enumerate(assets.values()):
 o.hide_set(False);o.location=(i%5*20,i//5*20,0)
b.context.preferences.filepaths.save_version=0
for o in assets.values():o.hide_render=False
b.ops.wm.save_as_mainfile(filepath=str(R/'hall_library.blend'))
for o in assets.values():o.hide_render=True
sc.render.engine='CYCLES';sc.cycles.samples=6;sc.cycles.use_denoising=True
sc.world=b.data.worlds.new('Daylight');sc.world.use_nodes=True;sc.world.node_tree.nodes.get("Background").inputs[0].default_value=(.82,.88,1,1);sc.view_settings.view_transform='AgX'
b.ops.object.light_add(type='SUN');sun=b.context.object;sun.rotation_euler=(.40,.48,-.4);sun.data.energy=3;sun.data.angle=.22
b.ops.object.camera_add();cam=b.context.object;cam.data.type='ORTHO';sc.camera=cam
shown=[]
def place(key,x,y,z=0,s=(1,1,1),angle=0):
 o=assets[key].copy();sc.collection.objects.link(o);o.location=(x,y,z);o.scale=s;o.rotation_euler.z=angle;o.hide_render=False;shown.append(o);return o
def render(name,target,direction,width,w,h):
 cam.location=Vector(target)+Vector(direction)*4;cam.rotation_euler=(-Vector(direction)).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=width
 sc.render.resolution_x=w;sc.render.resolution_y=h;sc.render.resolution_percentage=100;sc.render.filepath=str(R/('preview_'+name+'.png'));b.ops.render.render(write_still=True)
 for o in shown:o.hide_render=True
 shown.clear()
b.ops.mesh.primitive_plane_add(size=300,location=(0,0,-.03));paint('#faf3de')
for i,x in enumerate([-25,-19,-10,2,19],1):place('pile_stage'+str(i),x,0,angle=-.27)
render('pile_stages',(2,0,6.8),(0,-10,4),64,1440,510)
place('helper_rug',0,0);place('vacuum_robot',0,0,.08);render('robot',(0,0,.2),(3,-5,4),5.2,840,600)
for x in [-16,0,16]:
 for y in [-8,8]:place('floor_tile',x,y)
 place('wall_window',x,16,.22);place('tree_outside',x,21,.22,(1.6,1.6,1.6))
for y in [-8,8]:place('wall_segment',-24,y,.22,angle=pi/2)
for i,x in enumerate([-8,6]):
 place('helper_rug',x,-6,.22,(2,2,1));place('helper_rug',x,-10,.22,(.75,.52,1))
for i,x in enumerate([-13,-6,1]):
 o=place('helper_rug',x,8,.22);o.material_slots[0].link='OBJECT';o.material_slots[0].material=mat('helper_'+str(i+1));place('vacuum_robot',x,8,.31)
place('pile_stage3',16,10,.22);place('plant_pot_1',-21,13,.22);place('plant_pot_2',21,14,.22)
place('shelf_bottles',-23,1,4,angle=pi/2);place('hose_reel',-22,-6,3,angle=pi/2);place('bucket',-20,-6,.22)
render('hall_kit',(0,1,4),(22,-33,27),65,1200,820)
for n,t,s in stats:print('ASSET',n,t,'x'.join(f'{v:.2f}' for v in s))

