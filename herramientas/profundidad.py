# Profundidad con IA (Depth Anything V2 small, Apache-2.0) sobre CPU.
import numpy as np, cv2, onnxruntime as ort, os
_S = None
def profundidad(rgba, lado=518):
    global _S
    if _S is None:
        _S = ort.InferenceSession(os.environ.get("MODELO_PROFUNDIDAD", "/home/claude/ia/depth_small.onnx"), providers=["CPUExecutionProvider"])
    h, w = rgba.shape[:2]
    a = rgba[:, :, 3:4].astype(np.float32) / 255
    rgb = rgba[:, :, :3][:, :, ::-1].astype(np.float32) / 255 * a + 0.5 * (1 - a)   # fondo gris neutro
    s = lado / max(h, w)
    H, W = max(14, int(round(h * s / 14)) * 14), max(14, int(round(w * s / 14)) * 14)
    x = cv2.resize(rgb, (W, H), interpolation=cv2.INTER_AREA)
    x = (x - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]
    d = _S.run(None, {"pixel_values": x.transpose(2, 0, 1)[None].astype(np.float32)})[0][0]
    d = cv2.resize(d, (w, h), interpolation=cv2.INTER_CUBIC)
    m = rgba[:, :, 3] > 127
    v = d[m]; lo, hi = np.percentile(v, 2), np.percentile(v, 98)
    return np.clip((d - lo) / max(hi - lo, 1e-6), 0, 1) * m   # 1 = más cerca
