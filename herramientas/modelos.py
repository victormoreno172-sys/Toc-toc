# Pasa todos los recortes de los escenarios a modelos 3D con el modo que le va a cada uno.
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from a3d import convertir
R = os.path.join(os.path.dirname(__file__), "..") + "/"
GIRAR = "abeto arbol_navidad muneco pinguino farola_nieve farola_neon farola_luna palmera palmera_baja sombrilla antorcha cono hidrante papelera cristal_rosa cristal_cian cupula roca cohete torre alien astronauta robot coral_rosa coral_naranja alga medusa pez_globo iglu castillo pelota coco caracola farolillo palmera_maceta".split()
CAJA = {"casa_nieve0": .8, "casa_nieve1": .8, "caseta": .8, "socorrista": .8, "maquina": .5, "cabina": .7, "buzon": .6, "carrito": .5, "carrito_helado": .5, "altavoz": .6, "regalos": .7, "cofre_hundido": .6, "hielo": 1.0, "banco": .35, "banco_nieve": .35}
INFLAR = "reno gato bici patinete flecha bandera tumbona tabla cangrejo estrella_mar cubo trineo valla_nieve baston parabolica rover tortuga pulpo ancla estrella_roja erizo cangrejo_rojo pez_amarillo pez_rosa".split()
os.makedirs(R + "modelos", exist_ok=True)
total = 0
for n in GIRAR:
    total += convertir(R + f"pixel/{n}.png", R + f"modelos/{n}.glb", 36, "girar")
for n, f in CAJA.items():
    total += convertir(R + f"pixel/{n}.png", R + f"modelos/{n}.glb", 36, "caja", f)
for n in INFLAR:
    total += convertir(R + f"pixel/{n}.png", R + f"modelos/{n}.glb", 32, "inflar")
for i in range(8):
    total += convertir(R + f"pixel/edificio{i}.png", R + f"modelos/edificio{i}.glb", 72, "caja", 0.3)
for lado in ("izq", "der"):
    for cara in ("normal", "pisa", "feliz"):
        total += convertir(R + f"pixel/pie_{lado}_{cara}.png", R + f"modelos/pie_{lado}_{cara}.glb", 40, "inflar")
print("modelos hechos, triángulos en total:", total)
