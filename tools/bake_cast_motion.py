"""Pack illustrated key poses into 12 exposures per clip, with a common sole and hip pivot.

Usage: python bake_cast_motion.py <folder of named source PNGs>
The resulting PNGs can also be edited directly in Godot's art/animation/cast folder.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from bake_riding_motion import flow, resize

ROOT = Path(__file__).resolve().parents[1] / "art" / "animation"
N = 192
FOOT = 184
# Source rows; fill fraction for the standing reference; hero heights are set in-game.
ACTORS = {"youth": (6, 160), "adult": (6, 160), "veteran": (6, 160),
          "archer": (4, 158), "infantry": (4, 158), "elder": (4, 164),
          "boar": (4, 108), "lance": (4, 131), "mounted-bow": (4, 131),
          "standing": (4, 131), "herd": (3, 112), "fallen": (5,158),
          "mounted-saber": (2,131), "breakthrough": (3,160),
          "elder-walk": (1,164), "saddled": (1,112), "duelist": (6,131),
          "kumys-drink": (4,160), "mount-weight": (5,131),
          "batyr-ride": (6,131), "guard-ride": (6,131)}
RIDERS = {"batyr-ride","guard-ride","duelist"}


def gutters(density, count):
    edges = [0]
    span = len(density) / count
    for i in range(1, count):
        expected = i * span
        radius = int(span * .18)
        options = np.arange(round(expected) - radius, round(expected) + radius + 1)
        score = density[options] + .34 * ((options-expected)/radius)**2
        edges.append(int(options[np.argmin(score)]))
    return edges + [len(density)]


def key_poses(source, rows):
    pixels = np.array(source.convert("RGBA"))
    if pixels[:,:,3].min()>125:
        rgb=pixels[:,:,:3].astype(int)
        pale=(rgb.min(2)>153)&(rgb.max(2)-rgb.min(2)<43)
        flood=Image.new("L",(source.width+2,source.height+2),255)
        flood.paste(Image.fromarray(np.uint8(pale)*255),(1,1))
        ImageDraw.floodfill(flood,(0,0),128)
        pixels[:,:,3][np.asarray(flood)[1:-1,1:-1]==128]=0
        white=(rgb.min(2)>219)&(rgb.max(2)-rgb.min(2)<8)
        holes=Image.fromarray(np.uint8(white)*255).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))
        pixels[:,:,3][np.asarray(holes)>0]=0
    opaque = pixels[:,:,3] > 131
    rows_y = gutters(opaque.sum(1), rows)
    result = []
    for top,bottom in zip(rows_y,rows_y[1:]):
        columns = gutters(opaque[top:bottom].sum(0), 6)
        poses = []
        for left,right in zip(columns,columns[1:]):
            piece = pixels[top:bottom,left:right].copy()
            mask = piece[:,:,3] > 131
            # Cluster thin isolated edge specks with their own silhouettes.
            cluster = Image.fromarray(np.uint8(mask)*255).filter(ImageFilter.MaxFilter(5))
            ys,xs = np.where(mask)
            if not len(xs):
                raise ValueError("Empty pose cell")
            cx,cy = np.median(xs), np.median(ys)
            seed = np.argmin((xs-cx)**2 + (ys-cy)**2)
            ImageDraw.floodfill(cluster,(int(xs[seed]),int(ys[seed])),128)
            piece[:,:,3] = 255 * (mask & (np.asarray(cluster)==128))
            im = Image.fromarray(piece)
            poses.append(im.crop(im.getbbox()))
        result.append(poses)
    return result


def align(poses, name, target_height):
    baseline = np.median([p.height for p in poses[0]])
    if name in ("fallen","breakthrough"):
        baseline=np.median([row[0].height for row in poses])
    factor = min(target_height / baseline, (N-8) / max(p.width for row in poses for p in row))
    for row_index,row in enumerate(poses):
        if name=="kumys-drink":
            height=131 if row_index==3 else target_height
            factor=min(height/np.median([p.height for p in row]),(N-8)/max(p.width for p in row))
        for index,pose in enumerate(row):
            size = (max(1,round(pose.width*factor)),max(1,round(pose.height*factor)))
            im = pose.resize(size,Image.Resampling.LANCZOS)
            alpha = np.array(im.getchannel("A"))>130
            im.putalpha(Image.fromarray(np.uint8(alpha)*255))
            y,x = np.where(alpha)
            hips = x[(y>im.height*.53)&(y<im.height*.72)]
            pivot = np.median(hips) if len(hips) else im.width/2
            if name in RIDERS or name in ("herd","boar","standing","lance","mounted-bow","mounted-saber","saddled","mount-weight") or (name=="kumys-drink" and row_index==3):
                pivot = im.width*.5
            tile = Image.new("RGBA",(N,N))
            left = max(1,min(N-im.width-1,round(N/2-pivot)))
            tile.paste(im,(left,FOOT-im.height))
            row[index] = tile


def intermediate(left,right):
    a,b = np.asarray(left),np.asarray(right)
    def light(arr):
        return (arr[:,:,:3].mean(2)*(.65/255)+.35)*(arr[:,:,3]/255)
    la,lb = light(a),light(b)
    y,x = np.indices((N,N))
    def warp(p,reference,target):
        u,v = flow(reference,target)
        # A coarse, bounded field moves a whole limb together. Pixel-level
        # flow previously tore narrow wrists and reins between drawn keys.
        u=resize(resize(u,7),N).clip(-6,6)*N/u.shape[1]
        v=resize(resize(v,7),N).clip(-6,6)*N/v.shape[0]
        return p[np.rint(y-v*.5).astype(int).clip(0,N-1),
                 np.rint(x-u*.5).astype(int).clip(0,N-1)]
    # Warp a single silhouette. Combining both silhouettes duplicates fingers,
    # reins and spear tips during a fast change of pose.
    return Image.fromarray(warp(a,la,lb))


HEROES = {"youth", "adult", "veteran"}
HUMANS = HEROES | {"archer", "infantry", "elder", "elder-walk"}


def body_center(frame):
    # Ignore thin extremities (spear, plume, tail) which can span the entire cell.
    core = np.asarray(frame.getchannel("A").filter(ImageFilter.MinFilter(13))) > 0
    y, x = np.where(core)
    low, high = np.quantile(y, [.30, .67])
    belt = (y >= low) & (y <= high)
    return np.array([np.median(x[belt]), np.median(y[belt])])


def register_body(frame, center, destination):
    # Translate the trunk as one piece. Below it, let the knees absorb the height
    # change, leaving the lowest contacting toe on the ground.
    cx, cy = center
    tx, ty = destination
    y, x = np.indices((N, N))
    source_y = np.where(y < ty, y + cy - ty,
                        cy + (y - ty) * (FOOT - 1 - cy) / (FOOT - 1 - ty))
    left, _, right, _ = frame.getbbox()
    shift = int(np.clip(round(tx-cx), -left, N-right))
    source_x = x - shift
    source_y = np.rint(source_y).astype(int)
    valid = (source_x >= 0) & (source_x < N) & (source_y >= 0) & (source_y < N)
    pixels = np.zeros((N,N,4), dtype=np.uint8)
    pixels[valid] = np.asarray(frame)[source_y[valid],source_x[valid]]
    return Image.fromarray(pixels)


def steady_poses(frames, name, row):
    centers = np.asarray([body_center(frame) for frame in frames])
    center = np.median(centers, axis=0)
    stride = ((name in HUMANS | {"boar", "herd"} and row == 1)
              or name == "elder-walk" or (name,row)==("elder",3)
              or name in RIDERS | {"lance","mounted-bow"} and row in (0, 2))
    falling = name in {"fallen","breakthrough","saddled"} or (name,row) in {("herd",2),("boar",3)} or name=="mount-weight" and row>=2
    flight = name in HEROES and row == 2 or name=="mount-weight" and row<2
    planted = ((name in HEROES and row in (3,5))
               or name in {"archer","infantry"} and row in (2,3))
    stabilized = []
    for i, frame in enumerate(frames):
        previous = centers[(i-1)%6 if stride else max(i-1,0)]
        following = centers[(i+1)%6 if stride else min(i+1,5)]
        target = (previous + centers[i]*2 + following)/4
        if stride:
            target = center + np.clip(target-center, [-2,-2], [2,2])
        elif falling:
            target[1] = centers[i,1]  # Preserve the full descent and kneeling pose.
        elif not flight:
            target = center + np.clip(target-center, [-4,-3], [4,3])
        stabilized.append(register_body(frame,centers[i],target))
    if (name in HUMANS-{"elder-walk"} or name in {"boar","herd"}) and row==0:
        # Breath is a small continuous motion from one drawing, with planted feet.
        base = frames[0]
        origin = centers[0]
        stabilized = [register_body(base, origin, origin+[0,-(1-np.cos(i*np.pi/3))]) for i in range(6)]
    resting_mount = name=="standing" or (name,row) in {("mounted-saber",1),("kumys-drink",3)} or name in RIDERS and row>=4
    if planted or resting_mount:
        anchors = [support_span(pose) for pose in stabilized]
        target = np.median(anchors,axis=0)
        planted_poses = [plant_pose(pose,span,target) for pose,span in zip(stabilized,anchors)]
        if planted:
            # The boots remain registered to one pixel row while knees and
            # hips move above them. This prevents a planted spear strike from
            # sliding across the ground, without flattening the leg motion.
            boot_reference = np.asarray(planted_poses[0])[145:N].copy()
            for index, pose in enumerate(planted_poses):
                pixels = np.asarray(pose).copy()
                pixels[145:N] = boot_reference
                planted_poses[index] = Image.fromarray(pixels)
        return planted_poses
    return stabilized


def support_span(pose):
    mask = np.asarray(pose.getchannel("A"))[FOOT-13:FOOT]>0
    _,x = np.where(mask)
    return np.quantile(x,[.13,.87])


def plant_pose(pose,span,target):
    # Continuous deformation of this drawing, from the hips to the soles.
    # Nothing above or below the belt is sourced from another pose.
    y,x=np.indices((N,N))
    t=np.clip((y-111)/(FOOT-112),0,1)
    weight=t*t*(3-2*t)
    spread=np.clip((x-target[0])/max(target[1]-target[0],1),0,1)
    shift=(span[0]-target[0])*(1-spread)+(span[1]-target[1])*spread
    source_x=np.rint(x+weight*shift.clip(-13,13)).astype(int).clip(0,N-1)
    return Image.fromarray(np.asarray(pose)[y,source_x])


def cast_palette():
    # Shared ink, skin, fur, steppe leather, iron, bronze and woven cloth ramps.
    ramps=[
        "18151b 2a2326 403437 5c5050 827570 a89a8d cbbdad e2d5c3 f6edd8",
        "32201d 593328 804a33 a66442 c58254 dd9e70 ecba8d f4cda1 ffe0ba",
        "261c1a 3a2820 503629 684930 835c3a a5794a bc925e d6b385 edd1a2",
        "352d24 51402a 705638 927243 b4945d d2ad6a eac382 f8dba5 ffeccd",
        "24272c 323740 454b51 5e6365 787b78 969691 b8b8ab d7d8ca f2eddf",
        "192629 26383a 304a48 406156 567667 74917c 9caa91 bec4a2",
        "1d2533 253448 34475c 475c72 60778b 8697a3 aeb7ba",
        "30202b 492733 67303c 873c44 a74b4e c65f55 de7c64 e99e7e",
        "202124 342c31 4a3b43 624956 835e66 a27b7f c29b96",
        "271b1c 492822 693c28 915335 b66e46 ce8957 dfad78"
    ]
    colors=[bytes.fromhex(color) for ramp in ramps for color in ramp.split()]
    palette=Image.new("P",(1,1))
    palette.putpalette(b"".join(colors+[colors[0]]*(256-len(colors))))
    return palette


def color_cast(sheet):
    alpha=sheet.getchannel("A")
    color=sheet.convert("RGB").quantize(palette=cast_palette(),dither=Image.Dither.NONE).convert("RGB")
    color.putalpha(alpha)
    return color


def bake(name, src, dest):
    rows,height=ACTORS[name]
    poses=key_poses(Image.open(src),rows)
    align(poses,name,height)
    sheet=Image.new("RGBA",(12*N,rows*N))
    for row,frames in enumerate(poses):
        frames=steady_poses(frames,name,row)
        loop = ((name in HUMANS | {"boar","herd"} and row in (0,1)) or name=="elder-walk" or (name,row)==("elder",3)
                or name in RIDERS | {"lance","mounted-bow"} and row in (0,2))
        for i,frame in enumerate(frames):
            following=frames[(i+1)%6] if loop or i<5 else frame
            middle=intermediate(frame,following) if following is not frame else frame.copy()
            if (name in HEROES and row in (3,5)) or (name in {"archer","infantry"} and row in (2,3)):
                # The in-between exposure is generated after the key poses;
                # restore the same grounded boot strip so interpolation never
                # makes a planted strike slide between pixels.
                middle_pixels=np.asarray(middle).copy()
                middle_pixels[145:N]=np.asarray(frames[0])[145:N]
                middle=Image.fromarray(middle_pixels)
            sheet.paste(frame,(2*i*N,row*N))
            sheet.paste(middle,((2*i+1)*N,row*N))
        if (name in HEROES and row in (3,5)) or (name in {"archer","infantry"} and row in (2,3)):
            # Final atlas-level guard: every exposure, including generated
            # in-betweens, gets exactly the same grounded boot strip.
            reference=sheet.crop((0,row*N+145,N,row*N+N))
            for column in range(12):
                sheet.paste(reference,(column*N,row*N+145))
        if name == "elder" and row == 2:
            # The raised-staff sheet has a detached palm speck in its last
            # exposures; remove it so the hand silhouette stays one piece.
            for column in range(6,12):
                pixel = sheet.getpixel((column*N+144,row*N+102))
                sheet.putpixel((column*N+144,row*N+102),(pixel[0],pixel[1],pixel[2],0))
    sheet=color_cast(sheet)
    sheet.save(dest)
    if name == "youth":
        bake_finishing_spear(sheet, dest.with_name("spear-finish.png"))
    print("Baked",name,flush=True)


def bake_finishing_spear(sheet, dest):
    # Extend the ash shaft for the two-handed finishing pose. Keep the original
    # hand and the steel point at their native scale, including intermediate poses.
    width, extension = 288, 76
    result = Image.new("RGBA",(12*width,N))
    for i in range(12):
        frame = sheet.crop((i*N,3*N,(i+1)*N,4*N))
        alpha = np.asarray(frame.getchannel("A")) > 0
        y,x = np.where(alpha[:134,148:])
        tip = 148+int(x.max())
        join = tip-32
        shaft_y = np.median(np.where(alpha[:134,join])[0])
        point_y = np.median(np.where(alpha[:134,tip])[0])
        rise = round(extension*(point_y-shaft_y)/(tip-join))
        blade = frame.crop((join,0,N,134))
        frame.paste((0,0,0,0),(join,0,N,134))
        tile = Image.new("RGBA",(width,N))
        tile.paste(frame)
        draw = ImageDraw.Draw(tile)
        y = round(shaft_y)
        for offset, color, weight in [(0,"#382319",5),(-1,"#946039",3),(-2,"#cc9c60",1)]:
            draw.line((join-1,y+offset,join+extension+1,y+rise+offset),fill=color,width=weight)
        tile.alpha_composite(blade,(join+extension,rise))
        # Dip the point with the front arm at full extension. The planted boots
        # and hip stay fixed; the long shaft takes the angle of the hands.
        yy,xx=np.indices((N,width))
        pressure=np.interp(i,[0,3,6,8,11],[0,.25,1,.85,0])
        lever=np.maximum(xx-96,-32)
        shoulder=np.clip((149-yy)/32,0,1)
        sy=np.rint(yy-.14*pressure*lever*shoulder).astype(int)
        tile=Image.fromarray(np.asarray(tile)[np.clip(sy,0,N-1),xx])
        result.paste(tile,(i*width,0))
    result.save(dest)

if __name__=="__main__":
    folder=Path(sys.argv[1])
    dest=ROOT/"cast"
    dest.mkdir(exist_ok=True)
    for name in sys.argv[2:] or ACTORS:
        bake(name,folder/(name+".png"),dest/(name+".png"))
