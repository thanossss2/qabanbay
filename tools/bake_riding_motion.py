"""Bake cleaned silhouettes and motion-compensated half-steps for the riding cycles."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
root = Path(__file__).resolve().parents[1] / 'art' / 'animation'
N = 144
def silhouette(cell, anchor=True):
    tile = cell.resize((N,N),Image.Resampling.LANCZOS)
    pixels=np.array(tile)
    mask=Image.fromarray(np.uint8(pixels[:,:,3]>60)*255).filter(ImageFilter.MaxFilter(5))
    ys,xs=np.where(np.asarray(mask)>0)
    if not len(xs): raise ValueError('empty animation cell')
    # Flood from the torso rather than accidental fragments at the cell boundary.
    k=np.argmin((xs-N*.5)**2+(ys-N*.53)**2)
    ImageDraw.floodfill(mask,(int(xs[k]),int(ys[k])),128)
    keep=(np.asarray(mask)==128)&(pixels[:,:,3]>40)
    pixels[:,:,3]=keep*255
    tile=Image.fromarray(pixels)
    if not anchor: return tile
    box=tile.getbbox()
    ys,xs=np.where(keep & (np.indices(keep.shape)[0]>N*.55) & (np.indices(keep.shape)[0]<N*.72))
    pivot=round(np.median(xs)) if len(xs) else (box[0]+box[2])//2
    out=Image.new('RGBA',(N,N))
    out.paste(tile,(max(-9,min(9,N//2-pivot)),round(N*.915)-box[3]))
    return out

def avg(a,r=4):
    pad=np.pad(a,r,mode='edge')
    integral=np.pad(pad,((1,0),(1,0))).cumsum(0).cumsum(1)
    w=r*2+1
    return (integral[w:,w:]-integral[:-w,w:]-integral[w:,:-w]+integral[:-w,:-w])/(w*w)

def resize(a,k):
    return np.array(Image.fromarray(a.astype('float32')).resize((k,k),Image.Resampling.BILINEAR))

def sample(a,x,y):
    n=a.shape[0]; x=np.clip(x,0,n-1.001); y=np.clip(y,0,n-1.001)
    xi=x.astype(int); yi=y.astype(int); dx=x-xi; dy=y-yi
    return (a[yi,xi]*(1-dx)+a[yi,xi+1]*dx)*(1-dy)+(a[yi+1,xi]*(1-dx)+a[yi+1,xi+1]*dx)*dy

def flow(a,b):
    u=v=np.zeros((1,1))
    for k in (36,72,N):
        u=resize(u,k)*2; v=resize(v,k)*2
        aa=resize(a,k); bb=resize(b,k); gy,gx=np.gradient(bb); y,x=np.indices((k,k))
        for _ in range(4):
            xx=x+u; yy=y+v; ix=sample(gx,xx,yy); iy=sample(gy,xx,yy)
            err=aa-sample(bb,xx,yy)
            m=avg(ix*ix)+.001; n=avg(iy*iy)+.001; c=avg(ix*iy)
            ex=avg(ix*err); ey=avg(iy*err); det=m*n-c*c
            u+=np.clip((n*ex-c*ey)/det,-2,2); v+=np.clip((m*ey-c*ex)/det,-2,2)
    return u,v

def half(left,right):
    a=np.asarray(left); b=np.asarray(right)
    def light(p):
        return (p[:,:,:3].mean(2)/255*.65+.35)*(p[:,:,3]/255)
    la,lb=light(a),light(b)
    y,x=np.indices((N,N))
    def warped(p,u,v):
        return p[np.clip(np.rint(y-v*.5).astype(int),0,N-1),np.clip(np.rint(x-u*.5).astype(int),0,N-1)]
    l=warped(a,*flow(la,lb)); r=warped(b,*flow(lb,la))
    # Hard alpha and nearest-neighbour warping keep pixel edges and spear tips crisp.
    mid=np.where((l[:,:,3:4]>0),l,r).copy()
    common=(l[:,:,3]>0)&(r[:,:,3]>0)
    close=np.max(abs(l[:,:,:3].astype(int)-r[:,:,:3]),axis=2)<70
    mid[common&close]=(l[common&close].astype(float)*.5+r[common&close]*.5).astype('uint8')
    return Image.fromarray(mid)

def cells(im,cols,rows):
    w,h=im.size
    return [im.crop((round(i%cols*w/cols),round(i//cols*h/rows),round((i%cols+1)*w/cols),round((i//cols+1)*h/rows))) for i in range(cols*rows)]
if __name__ == "__main__":
    for name in ('riders','riders-bow','riders-armored','riders-bow-armored','horse-v2'):
        lone=name=='horse-v2'
        raw=cells(Image.open(root/(name+'.png')).convert('RGBA'),4 if lone else 6,4)
        frames=[silhouette(c) for c in raw]
        if lone: frames=[frames[i] for i in (0,0,0,0,0,0,8,9,10,11,4,0)]
        out=Image.new('RGBA',(N*12,N*(len(frames)//6)))
        for i,frame in enumerate(frames):
            row,col=divmod(i,6)
            nxt=frames[row*6+(col+1)%6]
            out.paste(frame,(col*2*N,row*N))
            out.paste(half(frame,nxt),(col*2*N+N,row*N))
        out.save(root/(name+'-motion.png'),optimize=True)
    
