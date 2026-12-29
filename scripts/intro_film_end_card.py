#!/usr/bin/env python3
"""The last card of the opening film: the title screen's crest, built from the game's own layers.

Same places and motion as HexboundCrest.swift and HexboundCrestRibbon.swift, so the film ends on
what the title screen shows. No bony hands here: the narrator's own lies right under the crest.

`crest(x)` returns the crest x seconds after it lands (premultiplied BGRA, uint8). The film's
render.py (Art's Mac, `_build/intro_film/v3_grim/source/source.zip`) draws it in scene 10 where it
used to draw LOGO. When the wordmark changes, render from 51.2 s on again: docs/08_prompts/INTRO_FILM.md.

    python3 scripts/intro_film_end_card.py card.png     # one frame, to look at
"""
import math,os,sys
import cv2,numpy as np
from PIL import Image,ImageDraw,ImageFont
_RES=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),'Hexbound','Hexbound','Resources')
CR=os.path.join(_RES,'Assets.xcassets','Crest','');CF=os.path.join(_RES,'Fonts','PirataOne-Regular.ttf')
CWID=820                                   # the crest's width W, px
CW,CH=int(CWID*1.5),int(CWID*1.5);OX,OY=(CW-CWID)//2,int(CWID*.25)
def _pm(i):
    a=i[:,:,3:].astype(np.float32)/255;return np.dstack([(i[:,:,:3]*a+.5).astype(np.uint8),i[:,:,3]])
def _img(n):return _pm(np.array(Image.open(f'{CR}{n}.imageset/{n}@3x.png').convert('RGBA'))[:,:,[2,1,0,3]])
def _fit(i,w,h=None):
    h=h or w*i.shape[0]/i.shape[1];return cv2.resize(i,(max(1,round(w)),max(1,round(h))),interpolation=cv2.INTER_AREA if w<i.shape[1] else cv2.INTER_CUBIC)
def _over(d,s,x,y,op=1.):
    x,y=round(x),round(y);h,w=s.shape[:2];t=d[y:y+h,x:x+w]
    if op<1:s=cv2.convertScaleAbs(s,alpha=op)
    a=cv2.merge([255-s[:,:,3]]*4);d[y:y+h,x:x+w]=cv2.add(cv2.multiply(t,a,scale=1/255),s)
def _at(d,s,fx,fy,op=1.):_over(d,s,OX+fx*CWID-s.shape[1]/2,OY+fy*CWID-s.shape[0]/2,op)
def _radial(r,stops,col):                  # premultiplied light, BGR
    n=int(r*2);yy,xx=np.mgrid[0:n,0:n];q=np.hypot(xx-r,yy-r)/r
    a=np.interp(q,[s for s,_ in stops],[v for _,v in stops]);a[q>=1]=0
    return np.dstack([a*c for c in col]+[a*255]).clip(0,255).astype(np.uint8)
W_=CWID
_pool=_radial(.64*W_,[(0,.18),(.5,.08),(1,0)],(0x37,0xA5,0xD4))
_chain=_fit(_img('crest-chain'),.075*W_);_plate=_fit(_img('crest-plate'),.80*W_);_gem=_fit(_img('crest-gem'),.16*W_)
_gl=_radial(.2*W_,[(0,.8),(.5,.25),(1,0)],(0xB0,0x40,0x80))
_word=_fit(_img('crest-wordmark'),W_)
# the letters' own silhouette, tinted 0xFFAA33 and blurred
_p=int(.12*W_);_s=cv2.copyMakeBorder(_word[:,:,3],_p,_p,_p,_p,cv2.BORDER_CONSTANT,value=0).astype(np.float32)
_s=cv2.GaussianBlur(_s,(0,0),.03*W_);_glow=np.dstack([_s*c/255 for c in(0x33,0xAA,0xFF)]+[_s]).astype(np.uint8)
# ribbon: tails, band, motto; one cloth
BW=.86*W_;px=BW/810;AMP=BW*.026
_bh,_tw,_th,_tuck,_drop=150*px,357*px,224*px,200*px,25*px
RW,RH=round(BW+2*(_tw-_tuck)),round(_drop+_th+2*AMP)+8
_rib=np.zeros((RH,RW,4),np.uint8);_y=AMP+4
_over(_rib,_fit(_img('crest-ribbon-tail-left'),_tw,_th),0,_y+_drop);_t=_fit(_img('crest-ribbon-tail-right'),_tw,_th);_over(_rib,_t,RW-_t.shape[1],_y+_drop)
_over(_rib,_fit(_img('crest-ribbon-band'),BW,_bh),_tw-_tuck,_y)
def _motto():
    im=Image.new('RGBA',(round(BW),round(_bh)),(0,0,0,0));d=ImageDraw.Draw(im);f=ImageFont.truetype(CF,round(.09*W_));c=(BW/2,_bh*.47)
    d.text(c,'Forge your Fate',font=f,fill=(0x14,0x0A,0x0B,255),anchor='mm',stroke_width=max(1,round(BW*.0045)),stroke_fill=(0x14,0x0A,0x0B,255))
    m=Image.new('L',im.size,0);ImageDraw.Draw(m).text(c,'Forge your Fate',font=f,fill=255,anchor='mm')
    g=np.linspace(0,1,im.height)[:,None,None];k=np.clip((g-.25)/.5,0,1);col=np.array([0xF3,0xE6,0xC4])*(1-k)+np.array([0xD8,0xC4,0x9A])*k
    im.paste(Image.fromarray(np.broadcast_to(col,(im.height,im.width,3)).astype(np.uint8)),(0,0),m);return _pm(np.array(im)[:,:,[2,1,0,3]])
_over(_rib,_motto(),_tw-_tuck,_y)
_gx,_gy=np.meshgrid(np.arange(RW,dtype=np.float32),np.arange(RH,dtype=np.float32))
def _ribbon(t,swell):
    x=np.arange(RW,dtype=np.float32);k=2*math.pi/(.55*RW);reach=.25+.75*(np.abs(x/RW-.5)*2)**1.6;amp=AMP*swell
    l=amp*reach*(.75*np.sin(x*k-2.4*t)+.35*np.sin(.53*x*k+1.3*t+1.7))
    o=cv2.remap(_rib,_gx,_gy+l[None,:],cv2.INTER_LINEAR,borderMode=cv2.BORDER_CONSTANT,borderValue=0)
    sh=np.clip(1+2*np.gradient(l),.75,1.25)[None,:,None];o=o.astype(np.float32);o[:,:,:3]=np.minimum(o[:,:,:3]*sh,o[:,:,3:]);return o.astype(np.uint8)
_wy,_wx=np.mgrid[0:_word.shape[0],0:_word.shape[1]]
def crest(x):
    """The crest x seconds after it lands."""
    d=np.zeros((CH,CW,4),np.uint8)
    _at(d,_pool,.5,.48)
    for fx in(.165,.835):_at(d,_chain,fx,.80)
    _at(d,_plate,.5,.48)
    fl=math.exp(-x*3.2)                    # the blow heats the letters and the gem
    _at(d,_gl,.5,.186,min(1,.35+.08*math.sin(x*1.3)+.6*fl));_at(d,_gem,.5,.186)
    _at(d,_glow,.5,.45,min(1,.32+.05*math.sin(x*2.1)+.68*fl))
    w=_word
    ph=(x-.75)/1.2                          # one pass of storm light
    if 0<ph<1:
        ph=ph*ph*(3-2*ph);ww,wh=_word.shape[1],_word.shape[0];c=ww*(-.3+1.6*ph)
        q=np.clip(1-np.abs((_wx-c)+(_wy-wh/2)*math.tan(math.radians(18)))/(ww*.1),0,1)*.35
        w=w.astype(np.float32);a=w[:,:,3:]/255
        w[:,:,:3]=np.minimum(w[:,:,:3]+q[:,:,None]*a*np.array([255,244,230]),w[:,:,3:]);w=w.astype(np.uint8)
    _at(d,w,.5,.45)
    r=_ribbon(x+3,.45+.4*min(1,x/1.5));_over(d,r,OX+.5*W_-RW/2,OY+.665*W_-_y-_bh/2)
    return d
if __name__=='__main__':
    d=crest(2.4);b=np.full((CH,CW,3),(18,13,13),np.uint8);a=cv2.merge([255-d[:,:,3]]*3)
    cv2.imwrite(sys.argv[1],cv2.add(cv2.multiply(b,a,scale=1/255),d[:,:,:3]))
