# Fábrica 3D en GitHub: pasa cada imagen de fabrica/entrada a un modelo 3D completo (con espalda y lados
# inventados por la IA) usando TripoSR (Stability AI + Tripo AI, licencia MIT), en CPU.
import os, sys, glob, time
import numpy as np, torch
from PIL import Image
sys.path.insert(0, os.environ.get("TRIPOSR", "TripoSR"))
from tsr.system import TSR
from tsr.utils import resize_foreground

ENT, SAL = sys.argv[1], sys.argv[2]
PARTE, PARTES = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (0, 1)   # trabajo repartido entre máquinas
os.makedirs(SAL, exist_ok=True)
torch.set_num_threads(os.cpu_count() or 4)
t0 = time.time()
model = TSR.from_pretrained("stabilityai/TripoSR", config_name="config.yaml", weight_name="model.ckpt")
model.renderer.set_chunk_size(8192)
model.to("cpu")
print("modelo cargado en", round(time.time() - t0), "s", flush=True)
for ruta in sorted(glob.glob(os.path.join(ENT, "*.png")))[PARTE::PARTES]:
    nombre = os.path.splitext(os.path.basename(ruta))[0]
    destino = os.path.join(SAL, nombre + ".glb")
    if os.path.exists(destino):
        continue
    t = time.time()
    im = Image.open(ruta).convert("RGBA")
    im = resize_foreground(im, 0.85)
    a = np.asarray(im).astype(np.float32) / 255.0
    rgb = a[:, :, :3] * a[:, :, 3:4] + (1 - a[:, :, 3:4]) * 0.5          # fondo gris como en el entrenamiento
    im = Image.fromarray((rgb * 255).astype(np.uint8))
    with torch.no_grad():
        codigos = model([im], device="cpu")
        malla = model.extract_mesh(codigos, True, resolution=256)[0]
    malla.export(destino)
    print(nombre, "->", destino, len(malla.faces), "caras en", round(time.time() - t), "s", flush=True)
