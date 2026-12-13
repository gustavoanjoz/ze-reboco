# Tira o fundo branco dos originais do Nano Banana (branch artes-originais),
# recorta, gera @2x/@3x e otimiza com pngquant + oxipng.
# Uso: python3 tools/processar-icones-categoria.py <pasta-originais> <pasta-saida>
# Precisa de: pillow numpy scipy pyoxipng e o pngquant no PATH.
import sys, os, subprocess, numpy as np
from PIL import Image
from scipy import ndimage
import oxipng
src, outdir = sys.argv[1], sys.argv[2]
SIZES = {'2x': 132, '3x': 198}
for f in sorted(os.listdir(src)):
    if not f.endswith(('.png','.jpg')): continue
    name = os.path.splitext(f)[0]
    im = np.asarray(Image.open(os.path.join(src,f)).convert('RGB')).astype(np.int16)
    dist = (255 - im).max(axis=2)              # distância do branco
    near_white = dist < 14
    lab, _ = ndimage.label(near_white)
    border = set(np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]]))) - {0}
    bg = np.isin(lab, list(border))
    fg = ~bg
    fg = ndimage.binary_fill_holes(fg)
    fg = ndimage.binary_erosion(fg, iterations=2)
    # mantém só o maior objeto + partes grandes (gota d'água etc.)
    lab2, n = ndimage.label(fg)
    sizes = ndimage.sum(fg, lab2, range(1, n+1))
    keep = [i+1 for i,s in enumerate(sizes) if s > 0.002*fg.size]
    fg = np.isin(lab2, keep)
    alpha = ndimage.gaussian_filter(fg.astype(np.float32), 1.0)
    rgba = np.dstack([im.astype(np.uint8), (alpha*255).clip(0,255).astype(np.uint8)])
    ys, xs = np.where(fg)
    y0,y1,x0,x1 = ys.min(), ys.max(), xs.min(), xs.max()
    side = int(max(y1-y0, x1-x0) * 1.06)
    cy, cx = (y0+y1)//2, (x0+x1)//2
    canvas = Image.new('RGBA', (side, side), (0,0,0,0))
    crop = Image.fromarray(rgba, 'RGBA').crop((cx-side//2, cy-side//2, cx-side//2+side, cy-side//2+side))
    canvas.alpha_composite(crop)
    # redimensiona com alpha pré-multiplicado
    pm = canvas.convert('RGBa')
    os.makedirs(os.path.join(outdir, f'{name}.imageset'), exist_ok=True)
    for scale, px in SIZES.items():
        out = os.path.join(outdir, f'{name}.imageset', f'{name}@{scale}.png')
        pm.resize((px,px), Image.LANCZOS).convert('RGBA').save(out)
        subprocess.run(['pngquant','--quality=80-95','--speed','1','--strip','--force','--output',out,out], check=False)
        oxipng.optimize(out, level=6, strip=oxipng.StripChunks.safe())
