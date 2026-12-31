"""캐릭터 시트 모으기(hero_sheet.sh가 부른다): 왼쪽에 흉상 하나, 오른쪽에 전신 네 쪽(너비의 65% 넘게). 바탕은 고른 한지빛 하나.
hero_sheet.py 폴더 사람…   → 폴더/sheet_<사람>.png · sheet_all.jpg"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

O = sys.argv[1]
H = sys.argv[2:]
PXM = 640          # 전신의 점/미터
PAPER = np.array([245, 239, 226], float)
SRC=3.8; MID=1.80          # hero_full: 화면 높이의 미터
def load(p):
    a=np.array(Image.open(p).convert('RGB')).astype(float); bg=np.median(a[:30].reshape(-1,3),0)
    return a,bg
def cut(a,bg):
    """바깥과 이어진 바탕을 가린다: 사람만 1"""
    near=np.abs(a-bg).max(2)<7
    lab,n=nd.label(near); edge=np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]])); edge=edge[edge>0]
    # 팔과 몸 사이처럼 갇힌 바탕도 넓으면 바탕
    size=nd.sum(near,lab,np.arange(n+1)); flat=nd.standard_deviation(a.sum(2),lab,np.arange(n+1))
    ok=np.zeros(n+1,bool); ok[edge]=True; ok|=(size>400)&(flat<1.2); ok[0]=False
    return ~ok[lab]
def full(h,q):
    a,bg=load(os.path.join(O, f's_{h}_hero_full:0:{q}.png')); m=cut(a,bg); k=PXM/(a.shape[0]/SRC)
    lab,n=nd.label(m); s=nd.sum(m,lab,np.arange(1,n+1)); m=np.isin(lab,np.flatnonzero(s>60)+1)
    ys,xs=np.nonzero(m); y0,y1,x0,x1=max(ys.min()-6,0),min(ys.max()+7,a.shape[0]),max(xs.min()-6,0),min(xs.max()+7,a.shape[1])
    touch=(ys.min()<=1,xs.min()<=1,xs.max()>=a.shape[1]-2)
    c=a[y0:y1,x0:x1]*(PAPER/bg); mm=nd.gaussian_filter(m[y0:y1,x0:x1].astype(float),0.5)
    c=PAPER+(c-PAPER)*np.clip(nd.maximum_filter(mm,3),0,1)[...,None]
    im=Image.fromarray(np.clip(c,0,255).astype('uint8')); im=im.resize((max(1,round(im.width*k)),max(1,round(im.height*k))),Image.LANCZOS)
    foot=(a.shape[0]/2+MID*(a.shape[0]/SRC)-y0)*k          # 땅(높이 0)의 자리
    return np.array(im).astype(float),foot,touch
PXB=1230          # 흉상의 점/미터(셋이 같은 크기)
def bust(h):
    a,bg=load(os.path.join(O, f's_{h}_hero_bust:0:4.png')); m=cut(a,bg)
    c=a*(PAPER/bg); c=PAPER+(c-PAPER)*nd.maximum_filter(m,3)[...,None]
    hh=c.shape[0]; ppm=hh/1.62; ys=np.nonzero(m.any(1))[0]; y0=max(ys.min()-20,0)
    mid=c.shape[1]/2; X=(np.arange(c.shape[1])-mid)/ppm; Y=1.46+0.81-np.arange(hh)/ppm          # 미터(그 사람의 키 몫)
    xs=np.nonzero(m[(Y>1.24)].any(0))[0]; half=max(abs(xs.min()-mid),abs(xs.max()-mid))/ppm
    rng=np.random.default_rng(5); n2=nd.gaussian_filter(rng.normal(size=c.shape[:2]),(26,26)); n2/=n2.std()
    # 물감이 종이에 스며 옅어지는 끝: 둥글고 고르게(삐죽한 조각 없이)
    low=1.135+0.135*(np.abs(X)/half)**2.4
    k=np.clip((Y[:,None]-low[None]+0.007*n2)/0.10,0,1); k=k*k*(3-2*k)
    c=PAPER+(c-PAPER)*k[...,None]
    y1=int((1.46+0.81-1.10)*ppm); x0,x1=int(max(mid-half*ppm-14,0)),int(min(mid+half*ppm+14,c.shape[1]))
    if x0==0 or x1==c.shape[1]: print(h,'흉상이 가장자리에 닿음')
    im=Image.fromarray(np.clip(c[y0:y1,x0:x1],0,255).astype('uint8')); r=PXB/ppm
    return np.array(im.resize((round(im.width*r),round(im.height*r)),Image.LANCZOS)).astype(float)
def put(o,a,x,y):
    h,w=a.shape[:2]; o[y:y+h,x:x+w]=np.minimum(o[y:y+h,x:x+w],a)
def one(h,top_m=None):
    F=[full(h,q) for q in range(4)]
    for q,f in enumerate(F):
        if any(f[2]): print(h,q,'가장자리에 닿음',f[2])
    gap=round(0.30*PXM); mar=round(0.24*PXM)
    W4=sum(f[0].shape[1] for f in F)+gap*3
    up=max(f[1] for f in F); low=max(f[0].shape[0]-f[1] for f in F)
    HH=int(max(up+low+mar*2,1.05*PXM*2))
    b=bust(h); BW=b.shape[1]
    if b.shape[0]>HH-mar*1.2: r=(HH-mar*1.2)/b.shape[0]; b=np.array(Image.fromarray(b.astype('uint8')).resize((round(b.shape[1]*r),round(b.shape[0]*r)),1)).astype(float)
    W=mar+BW+gap+W4+mar
    o=np.tile(PAPER,(HH,W,1)); base=HH-mar-low
    put(o,b,mar+(BW-b.shape[1])//2,int((HH-b.shape[0])*0.52))
    x=mar+BW+gap
    for f in F: put(o,f[0],x,int(round(base-f[1]))); x+=f[0].shape[1]+gap
    o=np.clip(o,0,255).astype('uint8')          # 바탕은 한 빛깔로 고르게(오려 내기 쉽게)
    Image.fromarray(o).save(os.path.join(O, f'sheet_{h}.png')); print(h,(W,HH),'네 쪽의 너비 %.0f%%'%(100*W4/W),'키 %d점'%PXM)
    return o
R = [one(h) for h in H if os.path.exists(os.path.join(O, f's_{h}_hero_full:0:3.png'))]
W = max(r.shape[1] for r in R)
y = 0
o = np.tile(PAPER, (sum(r.shape[0] for r in R), W, 1)).astype('uint8')
for r in R:
    o[y:y + r.shape[0], (W - r.shape[1]) // 2:(W - r.shape[1]) // 2 + r.shape[1]] = r
    y += r.shape[0]
Image.fromarray(o).save(os.path.join(O, 'sheet_all.jpg'), quality=93)
