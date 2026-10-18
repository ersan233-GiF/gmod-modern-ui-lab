from PIL import Image
src = r"D:\程序\harness远程\gmod-modern-ui-lab\bench\results\run_20261018_011527\shots\ingame-showcase.png"
dst = r"D:\程序\harness远程\gmod-modern-ui-lab\bench\results\run_20261018_011527\shots\ingame-panel-crop.png"
im = Image.open(src)
print("source", im.size)
crop = im.crop((800, 530, 1760, 1070))
crop.save(dst)
print("crop", crop.size, dst)
