import sys, glob
from PIL import Image
pre = sys.argv[1]
cols = int(sys.argv[2]) if len(sys.argv) > 2 else 4
fs = sorted(glob.glob('build/%s_[0-9][0-9].png' % pre))
ims = [Image.open(f).resize((320, 200)) for f in fs]
w, h = 320, 200
out = Image.new('RGB', (w * cols + (cols - 1) * 4, (h + 4) * ((len(ims) + cols - 1) // cols)), (60, 60, 60))
for i, im in enumerate(ims):
    out.paste(im, ((i % cols) * (w + 4), (i // cols) * (h + 4)))
out.save('build/%s_sheet.png' % pre)
print(len(ims), 'shots')
