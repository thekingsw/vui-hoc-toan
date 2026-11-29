#!/usr/bin/env python3
"""Nướng (bake) trang phục thành ảnh hoàn chỉnh cho từng dáng linh vật.

Chạy ở gốc repo:   python tools/bake_outfits.py [--preview outfits_preview.png]
Cần: pip install pillow
Đọc:  assets/config/outfits.json, shop_items.json (ảnh + fit từng món), mascot_anchors.json
Ghi:  assets/images/outfits/outfit_{id}_{dáng}.webp   (dáng: happy, neutral, think, sad)

Mỗi ảnh là canvas vuông CANVAS_SCALE × ảnh gốc, linh vật nằm chính giữa (chừa chỗ cho mũ, vẹt
nhô ra ngoài). App chỉ việc vẽ ảnh này thay cho linh vật: KHÔNG ghép lớp lúc chạy, nên không thể lệch.
Muốn nâng cấp nghệ thuật: thay file cùng tên bằng ảnh vẽ tay/AI (cùng canvas, cùng vị trí linh vật).
"""
import argparse, base64, io, json, os
from PIL import Image, ImageDraw

S = 512                      # cỡ ảnh linh vật gốc
MOODS = [("happy", "mascot_happy"), ("neutral", "mascot_idle"), ("think", "mascot_think"), ("sad", "mascot_sad")]
Z = {"neck": 1, "pet": 2, "eyes": 3, "hat": 4}   # body < linh vật < neck < pet < eyes < hat


def load(path, w=None):
    if os.path.exists(path):
        im = Image.open(path)
    elif os.path.exists(path + ".b64"):
        im = Image.open(io.BytesIO(base64.b64decode(open(path + ".b64").read())))
    else:
        raise FileNotFoundError(path)
    im = im.convert("RGBA")
    return im.resize((w, w), Image.LANCZOS) if w else im


def bake(mood, mascot_file, parts, items, anchors, canvas_scale):
    C = int(S * canvas_scale)
    off = (C - S) // 2
    can = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    P = anchors[mood]
    layers = []
    for pid in parts:
        it = items[pid]; f = it["fit"]
        w = int(S * f["scale"])
        img = load(it["asset"], w)
        x, y = P[f["mount"]]["x"], P[f["mount"]]["y"]
        px, py = f["pivot"]["x"], f["pivot"]["y"]
        tilt = P.get("tilt", 0)
        if f["mount"] in ("hat", "eyes") and tilt:
            img = img.rotate(-tilt, resample=Image.BICUBIC, center=(px * w, py * w))
        layers.append((it["slot"], img, (int(S * x - px * w) + off, int(S * y - py * w) + off)))
    for s, img, pos in layers:
        if s == "body":
            can.alpha_composite(img, pos)
    can.alpha_composite(load(f"assets/images/mascot/{mascot_file}.webp"), (off, off))
    for s, img, pos in sorted([l for l in layers if l[0] != "body"], key=lambda l: Z.get(l[0], 9)):
        can.alpha_composite(img, pos)
    return can


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/images/outfits")
    ap.add_argument("--preview", default="")
    ap.add_argument("--quality", type=int, default=82)
    a = ap.parse_args()
    cfg = json.load(open("assets/config/outfits.json"))
    items = {i["id"]: i for i in json.load(open("assets/config/shop_items.json"))["items"] if i.get("fit")}
    anchors = json.load(open("assets/config/mascot_anchors.json"))
    scale = cfg.get("canvas_scale", 1.3)
    os.makedirs(a.out, exist_ok=True)
    outfits = [{"id": "none", "name": "Không mặc", "parts": []}] + cfg["outfits"]
    total = 0
    sheet = Image.new("RGB", (4 * 300, len(outfits) * 300), (215, 238, 248)) if a.preview else None
    for r, o in enumerate(outfits):
        for c, (mood, mf) in enumerate(MOODS):
            im = bake(mood, mf, o["parts"], items, anchors, scale)
            p = os.path.join(a.out, f"outfit_{o['id']}_{mood}.webp")
            im.save(p, "WEBP", quality=a.quality, method=6)
            total += os.path.getsize(p)
            if sheet:
                t = im.resize((300, 300), Image.LANCZOS)
                sheet.paste(t, (c * 300, r * 300), t)
        if sheet:
            ImageDraw.Draw(sheet).text((6, r * 300 + 4), o["name"], fill=(0, 0, 0))
    print(f"Đã nướng {len(outfits) * 4} ảnh, tổng {total / 1024:.0f} KB -> {a.out}")
    if sheet:
        sheet.save(a.preview); print("Xem trước:", a.preview)
