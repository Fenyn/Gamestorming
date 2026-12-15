"""Usage: browse_sheet.py out_prefix cols cell scale img1 img2 ... ; labels = file stem. Pages of up to rows*cols."""
import sys
sys.path.insert(0,r'C:\Users\Midge\AppData\Roaming\Python\Python313\site-packages')
from PIL import Image,ImageDraw,ImageFont
import os
out,cols,cell,per=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4])
files=sys.argv[5:]
font=ImageFont.load_default()
lab=14
for pg in range(0,len(files),per):
    chunk=files[pg:pg+per]
    rows=(len(chunk)+cols-1)//cols
    im=Image.new('RGB',(cols*cell,rows*(cell+lab)),(60,60,70))
    d=ImageDraw.Draw(im)
    for i,f in enumerate(chunk):
        x=(i%cols)*cell; y=(i//cols)*(cell+lab)
        try:
            t=Image.open(f).convert('RGBA'); t.thumbnail((cell,cell),Image.LANCZOS)
            im.paste(t,(x+(cell-t.width)//2,y),t)
        except Exception as e: pass
        d.text((x+2,y+cell),os.path.splitext(os.path.basename(f))[0][:int(cell/6)],fill=(255,255,0),font=font)
    assert max(im.size)<1900
    im.save(f'{out}_{pg//per+1}.png')
    print(f'{out}_{pg//per+1}.png',im.size)
