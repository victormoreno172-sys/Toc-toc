# Pasa todos los recortes de los escenarios a modelos 3D con la Fábrica 3D (inflado Poisson + IA de profundidad).
# Cada tipo de objeto lleva su grosor: lo redondo, redondo; las fachadas, casi planas con relieve.
import os, sys, glob
sys.path.insert(0, os.path.dirname(__file__))
from fabrica3d import convertir
R = os.path.join(os.path.dirname(__file__), "..") + "/"
REDONDO = "abeto arbol_navidad muneco pinguino farola_nieve farola_neon farola_luna palmera palmera_baja sombrilla antorcha cono hidrante papelera cristal_rosa cristal_cian cupula roca cohete torre alien astronauta robot coral_rosa coral_naranja alga medusa pez_globo iglu castillo pelota coco caracola farolillo palmera_maceta".split()
CAJA = "casa_nieve0 casa_nieve1 caseta socorrista maquina cabina buzon carrito carrito_helado altavoz regalos cofre_hundido hielo banco banco_nieve".split()
PERFIL = "reno gato bici patinete flecha bandera tumbona tabla cangrejo estrella_mar cubo trineo valla_nieve baston parabolica rover tortuga pulpo ancla estrella_roja erizo cangrejo_rojo pez_amarillo pez_rosa".split()
trabajos = [(n, 1.0, 1.0, 0.9, 160) for n in REDONDO] + [(n, 0.55, 1.3, 0.7, 160) for n in CAJA] + \
           [(n, 0.6, 1.0, 0.8, 160) for n in PERFIL] + [("edificio%d" % i, 0.22, 1.6, 0.5, 220) for i in range(8)] + \
           [("pie_%s_%s" % (l, c), 0.55, 0.4, 0.5, 160) for l in ("izq", "der") for c in ("normal", "pisa", "feliz")]
os.makedirs(R + "modelos", exist_ok=True)
total = 0
for n, g, rel, det, lado in trabajos:
    total += convertir(R + f"pixel/{n}.png", R + f"modelos/{n}.glb", g, rel, det, lado)
print(len(trabajos), "modelos, triángulos en total:", total)
