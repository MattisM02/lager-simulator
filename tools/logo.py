# Erzeugt das Pick’n-Pack-Logo als SVG. Aufruf: python logo.py <Barlow-Bold.ttf> <Zielordner>
import sys, pathlib
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.transformPen import TransformPen
font=TTFont(sys.argv[1]); out=pathlib.Path(sys.argv[2]); G=font.getGlyphSet(); CM=font.getBestCmap()
AMBER,BLUE,GREEN,WOOD,INK,WHITE,NIGHT='#FFB31A','#2459B8','#3FCB74','#C98D4B','#17140D','#FFFFFF','#0E131B'

def text(s,x,y,w,h,fill,heavy=0,track=0):
    """Text als Pfad, genau in das Rechteck x,y,w,h eingepasst (Schriftbild, nicht Schriftzeile)."""
    pos=0; pens=[]; bb=None
    for c in s:
        n=CM[ord(c)]; b=BoundsPen(G); G[n].draw(TransformPen(b,(1,0,0,1,pos,0))); pens.append((n,pos))
        if b.bounds: bb=b.bounds if bb is None else (min(bb[0],b.bounds[0]),min(bb[1],b.bounds[1]),max(bb[2],b.bounds[2]),max(bb[3],b.bounds[3]))
        pos+=G[n].width+track
    k=min((w-heavy)/(bb[2]-bb[0]),(h-heavy)/(bb[3]-bb[1]))
    ox=x+(w-k*(bb[2]-bb[0]))/2-k*bb[0]; oy=y+(h+k*(bb[3]-bb[1]))/2+k*bb[1]
    p=SVGPathPen(G,ntos=lambda v:f'{v:.1f}'.rstrip('0').rstrip('.'))
    for n,q in pens: G[n].draw(TransformPen(p,(k,0,0,-k,ox+k*q,oy)))
    st=f' stroke="{fill}" stroke-width="{heavy}" stroke-linejoin="round"' if heavy else ''
    return f'<path d="{p.getCommands()}" fill="{fill}"{st}/>'

def crate(x,y,w,h,c,r=22,lip=20):
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{c}"/>'
            f'<rect x="{x+lip}" y="{y+h-lip-10}" width="{w-2*lip}" height="10" rx="5" fill="#000" opacity=".2"/>')

def pallet(x,y,w,c,s=1):
    b=26*s; g=40*s; bw=120*s
    return ''.join(f'<rect x="{a}" y="{t}" width="{q}" height="{z}" rx="{6*s}" fill="{c}"/>' for a,t,q,z in
        [(x,y,w,b),(x+14*s,y+b-4,bw,g+8),(x+(w-bw)/2,y+b-4,bw,g+8),(x+w-bw-14*s,y+b-4,bw,g+8),(x,y+b+g,w,b*.8)])

def logo(mono=None):
    a,b,g,w=(mono,)*4 if mono else (AMBER,BLUE,GREEN,WOOD)
    cut='#000' if mono else None
    s=crate(60,130,760,300,a)+text('PICK',110,175,660,195,cut or INK,16,18)
    s+=f'<g transform="rotate(9 970 245)">{crate(860,130,220,220,g)}{text("’n",905,170,130,125,cut or INK,12)}</g>'
    s+=crate(60,446,1020,370,b)+text('PACK',120,492,900,260,cut or WHITE,20,30)
    s+=pallet(40,832,1060,w)
    if mono:
        s=s.replace(' opacity=".2"','')
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1140 990"><mask id="m" maskUnits="userSpaceOnUse" x="0" y="0" width="1140" height="990">{s.replace(mono,"#fff")}</mask><rect width="1140" height="990" fill="{mono}" mask="url(#m)"/></svg>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1140 990">{s}</svg>'

def wide():
    s=crate(40,60,760,300,AMBER)+text('PICK',90,105,660,195,INK,16,18)
    s+=f'<g transform="rotate(9 925 235)">{crate(825,130,200,200,GREEN)}{text("’n",866,166,118,114,INK,11)}</g>'
    s+=crate(1050,60,790,300,BLUE)+text('PACK',1090,105,710,195,WHITE,16,18)+pallet(20,376,1840,WOOD)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1880 480">{s}</svg>'

def icon():
    s=f'<rect width="1024" height="1024" rx="210" fill="{NIGHT}"/>'
    s+=crate(212,150,600,560,AMBER,44,40)+text('P',300,215,424,390,INK,26)+pallet(152,736,720,WOOD,1.25)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024">{s}</svg>'

for n,s in {'logo':logo(),'logo-breit':wide(),'logo-weiss':logo('#FFFFFF'),'logo-schwarz':logo('#17140D'),'icon':icon()}.items():
    (out/f'{n}.svg').write_text(s,encoding='utf-8')
