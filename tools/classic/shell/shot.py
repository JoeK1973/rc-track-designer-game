"""Blender: pictures of the finished car. -- <car.glb> <chassis.glb or -> <out folder> <view,view> <livery.jpg>..."""
import bpy,sys,os
from math import *
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:];bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene
bpy.ops.import_scene.gltf(filepath=os.path.abspath(a[0]));O={o.name:o for o in S.objects}
for n in('WheelFR','WheelFL','WheelRR','WheelRL'):
    w=O['Wheel'] if n[5]=='F' else O['WheelRear'];o=bpy.data.objects.new('p'+n,w.data);S.collection.objects.link(o);o.location=O[n].matrix_world.translation;o.rotation_mode='XYZ';o.rotation_euler=(0,0,pi if n[6]=='L' else 0)
O['Wheel'].hide_render=O['WheelRear'].hide_render=True
if a[1]!='-':
    if 'Floor' in O: O['Floor'].hide_render=True
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(a[1]))
mt=next((m for m in bpy.data.materials if m.name.startswith('ClassicLivery')),None)
for m in bpy.data.materials:
    if m.name.startswith('tc_') and m.node_tree: v=m.node_tree.nodes.new('ShaderNodeVertexColor');m.node_tree.links.new(v.outputs[0],m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
V={'C':((.34,-.3,.36),(.0,0,.02),50),'D':((-.34,.26,.3),(-.02,0,.02),50),'w':((-.2,-.4,.09),(-.112,-.09,.032),130),'v':((.02,-.4,.09),(.148,-.08,.03),130),'q':((.42,-.42,.24),(.02,0,.03),42),'r':((-.45,.40,.26),(-.02,0,.035),42),'s':((0,-.7,.10),(.015,0,.045),50),'t':((.015,-.001,.8),(.015,0,0),50),'f':((.6,0,.16),(0,0,.035),42),'c':((.2,-.28,.2),(.03,0,.05),50),'n':((.42,-.22,.13),(.15,0,.03),50),'b':((-.38,-.22,.16),(-.13,0,.03),50),'u':((.2,-.35,-.3),(0,0,.02),42)}
me=bpy.data.meshes.new('g');me.from_pydata([(-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0)],[],[(0,1,2,3)]);g=bpy.data.objects.new('g',me);S.collection.objects.link(g);gm=bpy.data.materials.new('g');gm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.32,.34,.36,1);gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.8;me.materials.append(gm)
W=bpy.data.worlds.new('w');S.world=W;W.node_tree.nodes['Background'].inputs[0].default_value=(.75,.82,.92,1);W.node_tree.nodes['Background'].inputs[1].default_value=.75
if '-noshell' in a: a.remove('-noshell');O['Body'].hide_render=True
l=bpy.data.lights.new('s','SUN');l.energy=3.;l.angle=.12;o=bpy.data.objects.new('s',l);o.rotation_euler=(.6,.35,.4);S.collection.objects.link(o)
S.render.engine='BLENDER_EEVEE';S.eevee.taa_render_samples=24;S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast';S.render.resolution_x,S.render.resolution_y=1200,760
c=bpy.data.cameras.new('c');co=bpy.data.objects.new('c',c);S.collection.objects.link(co);S.camera=co;c.clip_start=.01
for lv in a[4:] or ['-']:
    if lv!='-' and mt:
        t=mt.node_tree;q=t.nodes.get('lv') or t.nodes.new('ShaderNodeTexImage');q.name='lv';q.image=bpy.data.images.load(os.path.abspath(lv));b=t.nodes['Principled BSDF'];t.links.new(q.outputs[0],b.inputs['Base Color']);b.inputs['Coat Weight'].default_value=.6
    for v in a[3].split(','):
        p,t_,lens=V[v];g.hide_render=v=='u';co.location=p;co.rotation_euler=(Vector(t_)-Vector(p)).to_track_quat('-Z','Y' if v!='t' else 'X').to_euler();c.lens=lens;S.render.filepath=os.path.abspath(os.path.join(a[2],os.path.splitext(os.path.basename(lv))[0].replace('-','plain')+'_'+v+'.png'));bpy.ops.render.render(write_still=True)
