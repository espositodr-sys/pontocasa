import sys, math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0,'.')
from lantern import lantern

def tiles(W,H,s,ox=0,oy=0):
    im=Image.new('RGBA',(W,H),(141,162,180,255)); d=ImageDraw.Draw(im)
    blue2=(126,147,166,255); cream=(242,228,201,255); line=(232,220,198,255)
    lw=max(1,int(s*0.018))
    for r in range(-1,H//s+2):
        for c in range(-1,W//s+2):
            x=c*s+ox; y=r*s+oy; cx=x+s/2; cy=y+s/2; h=s*0.30
            d.polygon([(x,y),(x+s,y),(cx,cy)],fill=blue2)
            d.polygon([(x,y+s),(x+s,y+s),(cx,cy)],fill=blue2)
            for a,b in [((x,y),(x+s,y+s)),((x+s,y),(x,y+s))]:
                d.line([a,b],fill=line,width=lw)
            d.polygon([(cx,cy-h),(cx+h,cy),(cx,cy+h),(cx-h,cy)],fill=cream)
            q=s*0.09
            for (px,py,sx,sy) in [(x,y,1,1),(x+s,y,-1,1),(x,y+s,1,-1),(x+s,y+s,-1,-1)]:
                d.polygon([(px,py),(px+sx*q,py),(px,py+sy*q)],fill=cream)
            d.rectangle([x,y,x+s,y+s],outline=line,width=lw)
    return im

if __name__=='__main__':
    N=1024
    yy=np.linspace(0,1,N)[:,None]
    top=np.array([250,236,214]); bot=np.array([244,208,170])
    g=(top*(1-yy)+bot*yy)
    bg=np.repeat(g[:,None,:],N,axis=1).reshape(N,N,3).astype(np.uint8)
    icon=Image.fromarray(bg,'RGB').convert('RGBA')
    # piso em perspectiva simples na parte de baixo
    fh=int(N*0.20)
    floor=tiles(N,fh,128,ox=-64+N%128//2,oy=0)
    mask=Image.linear_gradient('L').resize((N,fh)).point(lambda v: min(255,int(v*1.5)))
    icon.paste(floor,(0,N-fh),mask)
    L=Image.open('LanternGlow.png')
    h=int(N*0.98); w=int(L.width*h/L.height)
    L=L.resize((w,h),Image.LANCZOS)
    icon.alpha_composite(L,((N-w)//2,-int(N*0.10)))
    icon.convert('RGB').save(sys.argv[1])
    print('ok',L.size)
