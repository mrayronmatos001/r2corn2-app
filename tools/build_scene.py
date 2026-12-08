#!/usr/bin/env python3
"""Monta assets/scene/scene.html: a cena 3D da estufa (Three.js) como uma página
única, com uma ponte para o Flutter. Uso:
  python3 tools/build_scene.py <index.html do protótipo web> <pasta do pacote three>
"""
import re, sys, os

src = open(sys.argv[1], encoding='utf-8').read()
three_dir = sys.argv[2]
three = open(os.path.join(three_dir, 'build/three.min.js'), encoding='utf-8').read()
orbit = open(os.path.join(three_dir, 'examples/js/controls/OrbitControls.js'), encoding='utf-8').read()

def between(a, b):
    i = src.index(a)
    j = src.index(b, i)
    return src[i:j]

lines = src.split('\n')
def line_starting(prefix):
    for l in lines:
        if l.startswith(prefix):
            return l
    raise SystemExit('linha não encontrada: ' + prefix)

null_block = between('/* sem 3D (rede bloqueada', 'var state={')
state_line = line_starting('var state={')
view_line = line_starting('var VIEW={')
inner_line = line_starting('var INNER=')
scene_code = between('/* ---------- cena ---------- */', '/* ---------- interação ---------- */')
loop_code = between('/* ---------- laço de animação ---------- */', "renderAll();setTab('dash');")

# resize: troca a versão do protótipo (que lia o DOM) por uma que recebe o layout do Flutter
a = loop_code.index('function resize(){')
b = loop_code.index('resize();', a) + len('resize();')
resize_new = r'''var LAYOUT={dash:true,panelH:0};
function resize(){var w=stage.clientWidth,h=stage.clientHeight;if(!w||!h)return;renderer.setSize(w,h,false);camera.aspect=w/h;
 var dash=LAYOUT.dash,ph=LAYOUT.panelH,ox=0,oy=0;
 if(dash){oy=Math.round(h*(w/h<1?.14:.1));}
 else{oy=Math.round(Math.min(ph,h*.6)/2);}
 var k=Math.max(1.18,Math.min(1.75,1.14+(1.6-w/h)*.5));
 HOME.pos.copy(HOME.tgt).add(homeDir.clone().multiplyScalar(k));
 if(!moved&&!tween)camera.position.copy(HOME.pos);
 if(oy){camera.setViewOffset(w,h,ox,oy,w,h);}else{camera.clearViewOffset();}
 camera.updateProjectionMatrix();kick=3;}
new ResizeObserver(resize).observe(stage);resize();'''
loop_code = loop_code[:a] + resize_new + loop_code[b:]

interaction = r'''
/* ---------- interação ---------- */
function post(o){try{Bridge.postMessage(JSON.stringify(o));}catch(e){}}
var ray=new THREE.Raycaster(),ndc=new THREE.Vector2();
var pickables=[];scene.traverse(function(o){if(o.isMesh&&o.userData.pick)pickables.push(o);});
function pick(ev){
 var r=canvas.getBoundingClientRect();ndc.set(((ev.clientX-r.left)/r.width)*2-1,-((ev.clientY-r.top)/r.height)*2+1);
 ray.setFromCamera(ndc,camera);
 var hits=ray.intersectObjects(pickables,false).filter(function(h){return h.object.visible;});
 var h=hits.find(function(h){return !h.object.userData.glass;})||hits[0];
 return h?{id:h.object.userData.pick,lid:!!h.object.userData.lid}:null;
}
var selId=null,selBox=new THREE.Box3(),helper=new THREE.Box3Helper(selBox,0x5b9bff);helper.visible=false;scene.add(helper);
var tween=null;
function flyTo(p,t,dur){tween={t0:performance.now(),dur:dur||850,p0:camera.position.clone(),q0:controls.target.clone(),p1:p,q1:t};}
var homeDir=HOME.pos.clone().sub(HOME.tgt),moved=false;
controls.addEventListener('start',function(){tween=null;moved=true;});
function focusOn(id){
 var g=comps[id].group,b=new THREE.Box3().setFromObject(g),c=b.getCenter(new THREE.Vector3());
 var v=VIEW[id],dir=new THREE.Vector3(v[0],v[1],v[2]).normalize();
 flyTo(c.clone().add(dir.multiplyScalar(v[3])),c);
}
var INNER=['mcu','rele','lm2596','modsolo','protoboard','baterias'];
function select(id,fly,fromCanvas){
 selId=id;
 helper.visible=!!id;
 if(id&&fly)focusOn(id);
 post({type:'select',id:id,fromCanvas:!!fromCanvas});
}
var down=null;
canvas.addEventListener('pointerdown',function(e){down={x:e.clientX,y:e.clientY};});
canvas.addEventListener('pointerup',function(e){
 if(!down)return;var mv=Math.hypot(e.clientX-down.x,e.clientY-down.y);down=null;if(mv>6)return;
 var h=pick(e);if(!h)return;
 post({type:'tap',id:h.id,lid:h.lid});
 select(h.id,true,true);
});
function tglXray(on){glassList.forEach(function(g){g.m.opacity=on?g.op*.3:g.op;});edgeList.forEach(function(g){g.m.opacity=on?g.op*.45:g.op;});}
'''

bridge = r'''
/* ---------- ponte com o Flutter ---------- */
window.applyState=function(o){
 if('angle' in o){state.angle=o.angle;state.door=o.angle>10;}
 if('fan' in o)state.fan=!!o.fan;
 if('pump' in o)state.pump=!!o.pump;
 if('lid' in o)state.lid=!!o.lid;
 if('eco' in o)state.eco=!!o.eco;
 if('lvl' in o)sim.lvl=o.lvl;
 kick=6;
};
window.selectPart=function(id,fly){
 if(id&&INNER.indexOf(id)>-1){post({type:'lid',open:true});}
 selId=id||null;helper.visible=!!id;
 if(id&&fly)focusOn(id);
 kick=40;
};
window.setLayout=function(o){LAYOUT.dash=!!o.dash;LAYOUT.panelH=o.panelH||0;resize();};
window.setXray=function(on){tglXray(on);kick=6;};
window.setWires=function(on){wires.visible=on;kick=6;};
window.setSpin=function(on){controls.autoRotate=on;kick=6;};
window.goHome=function(){moved=false;flyTo(HOME.pos.clone(),HOME.tgt.clone());selId=null;helper.visible=false;post({type:'select',id:null,fromCanvas:false});kick=40;};
window.addEventListener('load',function(){post({type:'ready',webgl:!NO3D});});
'''

js = ('(function(){\n' + null_block + '\n' + state_line + '\nvar sim={lvl:92};\n' + view_line + '\n' +
      scene_code + interaction + inner_line.replace('var INNER=', 'var INNER_UNUSED=') + '\n' + loop_code + '\nrequestAnimationFrame(loop);\n' + bridge + '\n})();')

html = '''<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
<style>
html,body{height:100%;margin:0;overflow:hidden;background:#000}
#stage{position:absolute;inset:0;background:radial-gradient(ellipse at 50% 38%,#14161b,#000 72%)}
#cv{position:absolute;inset:0;width:100%;height:100%;display:block;touch-action:none;outline:none}
#nogl{position:absolute;inset:0;pointer-events:none;display:none;align-items:center;justify-content:center;padding:24px;text-align:center;color:#8d8d96;font:15px system-ui,sans-serif}
</style></head><body>
<div id="stage"><canvas id="cv"></canvas><div id="nogl">Modelo 3D indisponível neste momento.</div></div>
<script>''' + three + '''</script>
<script>''' + orbit + '''</script>
<script>''' + js + '''</script>
</body></html>'''
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'scene', 'scene.html')
open(out, 'w', encoding='utf-8').write(html)
print('ok', len(html), 'bytes')
