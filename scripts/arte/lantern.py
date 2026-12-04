import numpy as np, math, sys
from PIL import Image, ImageDraw, ImageFilter

def lantern(W=900, H=900, cord_top=0.0, glow=True):
    """Luminária japonesa de tecido: esfera achatada, gomos finos, abertura acesa embaixo."""
    S=3  # supersample handled by caller sizes
    img=Image.new('RGBA',(W,H),(0,0,0,0))
    cx=W/2
    rx=W*0.32; ry=rx*0.80
    cy=H*0.56
    yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
    nx=(xx-cx)/rx; ny=(yy-cy)/ry
    r2=nx**2+ny**2
    inside=r2<=1
    # luz interna: mais forte embaixo/centro
    lx=nx*0.9; ly=(ny-0.55)
    light=np.exp(-(lx**2+ly**2*1.1)*1.1)
    depth=np.sqrt(np.clip(1-r2,0,1))  # forma esférica
    base_hi=np.array([255,205,165],np.float32)
    base_mid=np.array([244,160,116],np.float32)
    base_lo=np.array([214,118,78],np.float32)
    t=np.clip(light*0.85+depth*0.35,0,1)[...,None]
    col=base_lo*(1-t)+base_mid*t
    t2=np.clip((light-0.55)*2.2,0,1)[...,None]
    col=col*(1-t2)+base_hi*t2
    # borda mais escura (tecido mais denso visto de lado)
    rim=np.clip((r2-0.78)/0.22,0,1)[...,None]
    col=col*(1-0.28*rim)
    # textura de linho
    rng=np.random.default_rng(7)
    noise=rng.normal(0,1,(H,W)).astype(np.float32)
    weave=(np.sin(xx*1.9)*0.5+np.sin(yy*2.1)*0.5)
    tex=(noise*4.5+weave*3.0)[...,None]
    col=np.clip(col+tex,0,255)
    alpha=np.where(inside,255,0).astype(np.uint8)
    arr=np.dstack([col.astype(np.uint8),alpha])
    body=Image.fromarray(arr,'RGBA')
    # suaviza a borda
    a=body.split()[3].filter(ImageFilter.GaussianBlur(1.2))
    body.putalpha(a)
    ribs=Image.new('RGBA',(W,H),(0,0,0,0))
    d=ImageDraw.Draw(ribs)
    # gomos (meridianos)
    n=10
    for k in range(n):
        phi=-math.pi/2+math.pi*(k+0.5)/n*1.0
        s=math.sin(phi)
        if abs(s)>0.985: continue
        pts=[]
        for i in range(0,201):
            v=-1+2*i/200
            x=cx+rx*s*math.sqrt(max(0,1-v*v))
            y=cy+ry*v
            pts.append((x,y))
        shade=int(90+60*(1-abs(s)))
        d.line(pts,fill=(128,62,32,int(120+70*(1-abs(s)))),width=max(2,int(W*0.0075)),joint='curve')
    ribs.putalpha(Image.fromarray(np.minimum(np.array(ribs.split()[3]),alpha)))
    body=Image.alpha_composite(body,ribs)
    # abertura acesa embaixo
    ow=rx*0.30; oh=ry*0.055; oy=cy+ry*0.94
    hole=Image.new('RGBA',(W,H),(0,0,0,0)); hd=ImageDraw.Draw(hole)
    hd.ellipse([cx-ow,oy-oh,cx+ow,oy+oh],fill=(255,246,214,255))
    hd.ellipse([cx-ow*0.75,oy-oh*0.7,cx+ow*0.75,oy+oh*0.7],fill=(255,252,238,255))
    # anel do aro
    body=Image.alpha_composite(body,hole)
    # topo: aro pequeno e cordão
    td=ImageDraw.Draw(body)
    tw=rx*0.13; th=ry*0.06; ty=cy-ry*0.985
    td.ellipse([cx-tw,ty-th,cx+tw,ty+th],fill=(120,70,40,255))
    out=Image.new('RGBA',(W,H),(0,0,0,0))
    if glow:
        g=Image.new('RGBA',(W,H),(0,0,0,0)); gd=ImageDraw.Draw(g)
        gd.ellipse([cx-rx*1.05,cy-ry*1.0,cx+rx*1.05,cy+ry*1.12],fill=(255,170,90,90))
        g=g.filter(ImageFilter.GaussianBlur(W*0.05))
        out=Image.alpha_composite(out,g)
    cd=ImageDraw.Draw(out)
    cd.line([(cx,H*cord_top),(cx,ty)],fill=(150,120,95,255),width=max(2,int(W*0.006)))
    out=Image.alpha_composite(out,body)
    # brilho difuso do tecido aceso (bloom)
    bloom=body.filter(ImageFilter.GaussianBlur(W*0.012))
    out=Image.blend(out,Image.alpha_composite(out,bloom),0.25)
    return out

if __name__=='__main__':
    im=lantern()
    bbox=im.getbbox(); im=im.crop(bbox)
    im.save(sys.argv[1])
    print(im.size)
