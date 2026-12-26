# Cliente de TRELLIS.2 (Microsoft, licencia MIT) en su espacio público de Hugging Face (gráfica gratuita con cupo).
# Uso: python3 trellis.py imagen.png salida.glb [resolucion=512] [caras=40000] [textura=1024]
import sys, json, time, random, string, urllib.request, uuid, os
BASE = "https://microsoft-trellis-2.hf.space/gradio_api"
SES = "".join(random.choices(string.ascii_lowercase + string.digits, k=11))

TOKEN = os.environ.get("HF_TOKEN", "")   # se lee de un secreto (GitHub), nunca escrito aquí
def cabeceras(extra=None):
    h = dict(extra or {})
    if TOKEN:
        h["Authorization"] = "Bearer " + TOKEN
    return h

def post(url, data, ctype="application/json"):
    req = urllib.request.Request(url, data=data, headers=cabeceras({"Content-Type": ctype}))
    return json.loads(urllib.request.urlopen(req, timeout=120).read())

def subir(ruta):
    b = "----" + uuid.uuid4().hex
    nombre = os.path.basename(ruta)
    cuerpo = (f"--{b}\r\nContent-Disposition: form-data; name=\"files\"; filename=\"{nombre}\"\r\nContent-Type: image/png\r\n\r\n").encode() + open(ruta, "rb").read() + f"\r\n--{b}--\r\n".encode()
    return post(BASE + "/upload", cuerpo, "multipart/form-data; boundary=" + b)[0]

def llamar(fn, datos, espera=900):
    post(BASE + "/queue/join", json.dumps({"data": datos, "fn_index": fn, "session_hash": SES, "event_data": None, "trigger_id": None}).encode())
    r = urllib.request.urlopen(urllib.request.Request(f"{BASE}/queue/data?session_hash={SES}", headers=cabeceras()), timeout=espera)
    for linea in r:
        linea = linea.decode().strip()
        if not linea.startswith("data:"):
            continue
        m = json.loads(linea[5:])
        if m.get("msg") == "estimation":
            print("  en cola, puesto", m.get("rank"), "· espera aprox", round(m.get("rank_eta") or 0), "s", flush=True)
        if m.get("msg") == "process_completed":
            if not m.get("success"):
                raise SystemExit("TRELLIS falló: " + json.dumps(m.get("output"))[:400])
            return m["output"]["data"]

def generar(img, salida, res="512", caras=40000, textura=1024):
    llamar(2, [])
    ruta = subir(img)
    f = {"path": ruta, "meta": {"_type": "gradio.FileData"}, "orig_name": os.path.basename(img)}
    pre = llamar(4, [f])[0]
    t = time.time()
    out = llamar(6, [pre, 0, res, 7.5, 0.7, 12, 5.0, 7.5, 0.5, 12, 3.0, 1.0, 0.0, 12, 3.0, caras, textura])
    glb = out[0]
    url = glb.get("url") or (BASE + "/file=" + glb["path"])
    urllib.request.urlretrieve(url, salida)
    print(salida, os.path.getsize(salida) // 1024, "KB en", round(time.time() - t), "s")

if __name__ == "__main__":
    a = sys.argv
    generar(a[1], a[2], a[3] if len(a) > 3 else "512", float(a[4]) if len(a) > 4 else 40000, float(a[5]) if len(a) > 5 else 1024)
