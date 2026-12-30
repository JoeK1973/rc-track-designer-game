"""Blender: pictures of the finished car. -- <car.glb> <chassis.glb or -> <out folder> <view,view> <livery.jpg>..."""
import bpy,sys,os
from math import *
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:];bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
bpy.ops.import_scene.gltf(filepath=os.path.abspath(a[0]));O={o.name:o for o in S.objects}
for n in('WheelFR','WheelFL','WheelRR','WheelRL'):
    w=O['Wheel'];o=bpy.data.objects.new('p'+n,w.data);S.collection.objects.link(o);o.location=O[n].matrix_world.translation;o.rotation_mode='XYZ';o.rotation_euler=(0,0,pi if n[6]=='L' else 0)
O['Wheel'].hide_render=True
if a[1]!='-':
    if 'Floor' in O: O['Floor'].hide_render=True
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(a[1]))
MATTE=os.environ.get('MATTE')
mt=next((m for m in bpy.data.materials if m.name.startswith('Tour5Livery')),None)
for m in bpy.data.materials:
    if m.name.startswith('tc_') and m.node_tree: v=m.node_tree.nodes.new('ShaderNodeVertexColor');m.node_tree.links.new(v.outputs[0],m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
V={'C':((-1.0,-1.25,.3),(-.2,0,.125),52),'S':((.35,-.95,.42),(.0,-.1,.05),42),'k':((.75,-.3,.42),(.34,-.0,.14),50),'j':((.86,.42,.4),(.4,.1,.1),62),'q':((.95,-.95,.55),(.0,0,.09),42),'r':((-1.0,.9,.6),(-.02,0,.08),42),'s':((0,-1.6,.25),(0,0,.12),50),'t':((.015,-.001,1.9),(0,0,0),50),'f':((1.4,0,.36),(0,0,.1),50),'b':((-1.4,0,.45),(0,0,.12),50),'w':((.52,-.6,.16),(.26,-.18,.07),50),'n':((.9,-.45,.28),(.3,0,.09),50),'c':((.35,-.62,.62),(.02,0,.05),42),'d':((-.35,.62,.62),(-.05,0,.05),42),'e':((-.62,-.45,.42),(-.25,0,.05),50),'g':((.62,.45,.42),(.25,0,.05),50),'u':((.5,-.8,-.6),(0,0,.05),42)}
if MATTE: mt.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.06,.09,.16,1);mt.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.28
me=bpy.data.meshes.new('g');me.from_pydata([(-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0)],[],[(0,1,2,3)]);g=bpy.data.objects.new('g',me);S.collection.objects.link(g);gm=bpy.data.materials.new('g');gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.32,.34,.36,1);gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.8;me.materials.append(gm)
W=bpy.data.worlds.new('w');S.world=W;W.node_tree.nodes['Background'].inputs[0].default_value=(.75,.82,.92,1);W.node_tree.nodes['Background'].inputs[1].default_value=.75
if '-noshell' in a: a.remove('-noshell');O['Body'].hide_render=True
l=bpy.data.lights.new('s','SUN');l.energy=3.;l.angle=.12;o=bpy.data.objects.new('s',l);o.rotation_euler=(.6,.35,.4);S.collection.objects.link(o)
S.render.engine='BLENDER_EEVEE';S.eevee.taa_render_samples=24;S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast';S.render.resolution_x,S.render.resolution_y=1200,760
c=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',c);S.collection.objects.link(co);S.camera=co;c.clip_start=.01
CAMS=__import__('json').load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','source','cams.json'))) if any(v[0]=='P' for v in a[3].split(',')) else {}
for lv in a[4:] or ['-']:
    if lv!='-' and mt:
        t=mt.node_tree;q=t.nodes.get('lv') or t.nodes.new('ShaderNodeTexImage');q.name='lv';q.image=bpy.data.images.load(os.path.abspath(lv));b=t.nodes['Principled BSDF'];t.links.new(q.outputs[0],b.inputs['Base Color']);b.inputs['Coat Weight'].default_value=.6
    for v in a[3].split(','):
        if v[0]=='P':                                      # from where a photo was taken (cams.json, on Joe's PC)
            q=CAMS[v[1:]];R=q['R'];w,h=q['size'];k=1000/max(w,h);S.render.resolution_x,S.render.resolution_y=int(w*k),int(h*k);from mathutils import Matrix
            co.matrix_world=Matrix([[R[0][j],-R[1][j],-R[2][j],0] for j in range(3)]+[[0,0,0,1]]);co.location=((q['p'][0]+10.2)/1000,q['p'][1]/1000,(q['p'][2]+63.5)/1000);c.sensor_fit='HORIZONTAL' if w>=h else 'VERTICAL';c.lens=q['f']/max(w,h)*(c.sensor_width if w>=h else c.sensor_height);c.shift_x=-q.get('sx',0);c.shift_y=q.get('sy',0);g.hide_render=False
            S.render.filepath=os.path.abspath(os.path.join(a[2],v+'.png'));bpy.ops.render.render(write_still=True);continue
        p,t_,lens=V[v];g.hide_render=v=='u';co.location=p;co.rotation_euler=(Vector(t_)-Vector(p)).to_track_quat('-Z','Y' if v!='t' else 'X').to_euler();c.lens=lens;S.render.filepath=os.path.abspath(os.path.join(a[2],os.path.splitext(os.path.basename(lv))[0].replace('-','plain')+'_'+v+'.png'));bpy.ops.render.render(write_still=True)
