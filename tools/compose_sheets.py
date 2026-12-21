import json, os, sys
from PIL import Image, ImageDraw, ImageFont
src, out = sys.argv[1], sys.argv[2]
idx = json.load(open(f"{src}/index.json"))
F = lambda s: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", s)
BG=(251,243,228); LN=(90,62,43)
poses=[("stand_happy","Diam"),("walk0_happy","Jalan 1"),("walk1_happy","Jalan 2"),("sit_happy","Duduk"),("work_happy","Bekerja"),("lie_sleepy","Tidur"),("stand_neutral","Datar"),("stand_angry","Marah")]
def char_sheet(prefixes, title, fn):
    rows=[c for c in idx["chars"] if any(c["id"].startswith(p) for p in prefixes)]
    cw,ch,nw,top=210,330,300,150
    W=nw+cw*len(poses)+30; H=top+ch*len(rows)+30
    im=Image.new("RGB",(W,H),BG); d=ImageDraw.Draw(im)
    d.text((30,30),title,font=F(52),fill=LN)
    for j,(p,lab) in enumerate(poses):
        d.text((nw+cw*j+cw//2,top-30),lab,font=F(24),fill=(160,82,45),anchor="mm")
    for i,c in enumerate(rows):
        y=top+ch*i
        if i%2==0: d.rectangle([10,y,W-10,y+ch],fill=(246,234,210))
        name=c["name"]; 
        words=name.split(" "); lines=[]; cur=""
        for w in words:
            if len(cur+" "+w)>14 and cur: lines.append(cur); cur=w
            else: cur=(cur+" "+w).strip()
        lines.append(cur)
        for k,l in enumerate(lines): d.text((30,y+ch//2-18*len(lines)+36*k),l,font=F(30),fill=LN)
        for j,(p,lab) in enumerate(poses):
            f=f"{src}/chars/{c['id']}_{p}.png"
            s=Image.open(f).convert("RGBA")
            sc=min((cw-16)/s.width,(ch-20)/s.height); s=s.resize((int(s.width*sc),int(s.height*sc)),Image.LANCZOS)
            im.paste(s,(nw+cw*j+(cw-s.width)//2,y+(ch-s.height)//2),s)
    im.save(f"{out}/{fn}")
char_sheet(["pemain","kru_"],"Cozy Train - Sheet Pose Pemain & Kru","Sheet Pose Kru.png")
char_sheet(["pengacau_"],"Cozy Train - Sheet Pose Pengacau","Sheet Pose Pengacau.png")
char_sheet(["penumpang_"],"Cozy Train - Sheet Pose Penumpang","Sheet Pose Penumpang.png")
# gerbong
ws=idx["wagons"]; cols=3; tw=640
crops=[]
for w in ws:
    s=Image.open(f"{src}/wagons/{w['file']}.png").convert("RGB")
    f=w["file"]; cargo=any(f.endswith(x) for x in ["bagasi","barang","tangki","datar","tertutup","terbuka","pendingin","petikemas","kendaraan","pos","pembangkit","inspeksi","perawatan","derek","penolong","ternak","kayu","batubara","semen","mineral","kimia","militer"])
    cw_=600 if f.startswith("00") else (1040 if cargo else 1440)
    z=min(1920/(cw_+140),1.3); half=min(960,int(cw_*z/2)+12)
    s=s.crop((960-half,20,960+half,1060))
    s.save(f"{out}/gerbong/{w['file']}.png") if os.path.isdir(f"{out}/gerbong") else None
    sc=tw/s.width; crops.append((w["name"],s.resize((tw,int(s.height*sc)),Image.LANCZOS)))
rh=max(c[1].height for c in crops)+60
rows=(len(crops)+cols-1)//cols
W=cols*(tw+30)+30; H=130+rows*rh
im=Image.new("RGB",(W,H),BG); d=ImageDraw.Draw(im)
d.text((30,30),"Cozy Train - Sheet Gerbong (lokomotif + 32 gerbong)",font=F(46),fill=LN)
for k,(n,s) in enumerate(crops):
    x=30+(k%cols)*(tw+30); y=120+(k//cols)*rh
    im.paste(s,(x,y+44)); d.text((x,y+8),f"{k}. {n}" if k else n,font=F(24),fill=LN)
im.save(f"{out}/Sheet Gerbong.png")
print("ok")
