"""Measure illustrated crown centres on the school's oblique campus sheets.

This source stage does not edit scenes. Points are image coordinates normalised
to height 760, independent of each sheet's game scale. The source gives crown
forms, not a botanical survey. Trunk feet estimated from contours are less
reliable than centres, particularly where overlapping trees hide one another.
"""
import argparse
from collections import Counter
import json
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "data/blender_models"
SHEETS = ("east","middle","west","south","north","hightech")
MARKS = {"broadleaf":(255,242,68),"conifer":(0,200,254),"golden":(20,20,255),
         "columnar":(253,50,210),"palm":(42,195,255),"flowering":(222,240,245)}


def load_doc(name):
    return json.loads((MODEL / (name+".json")).read_text(encoding="utf-8-sig"))


def trace(sheet, photo):
    # Inspect each map at original pixel size: all sheets use the same
    # tile zoom. High-tech has a different, autumn-coloured symbol set.
    autumn = sheet == "hightech"
    k = photo.shape[0] / 760
    border = np.rint(np.array(load_doc(sheet+"_campus_landscape_authored")["boundary"])*k).astype("i")
    left,top,w,h = cv2.boundingRect(border)
    x0,y0 = max(0,left-70),max(0,top-95)
    image = photo[y0:top+h+70,x0:left+w+70]
    boundary = np.zeros(image.shape[:2],"B")
    cv2.fillPoly(boundary,[border - (x0,y0)],255)
    hsv = cv2.cvtColor(image,cv2.COLOR_BGR2HSV)
    # Hue alone confuses grass and tree crowns. Measure high-frequency
    # isotropic foliage detail, rejecting lawn, asphalt and hard edges.
    def colour(lo,hi):
        return cv2.inRange(hsv,lo,hi)
    green = colour((34,63,25),(58,215,155))
    blue = colour((47,53,20),(59,193,150))
    gold = (colour((4,98,36),(33,255,249)) if autumn else colour((22,98,39),(34,255,137)))
    flower = colour((146,46,109),(175,195,254))
    def half(a):
        return cv2.resize(a,(image.shape[1]//2,image.shape[0]//2),interpolation=cv2.INTER_AREA)
    # Avoid smoothing two populations together at outlines.
    channel = image[:,:,1]
    resid = cv2.absdiff(channel,cv2.blur(channel,(7,7)))
    signal = cv2.blur(half(cv2.min(resid,34)),(4,4)).astype("f")
    texture = np.clip((signal-(5.2 if autumn else 6.3))/5.5,0,1)
    value = half(channel).astype("f")
    bright = np.clip((value-32)/85,.06,1)
    masks = [half(m).astype("f")/255 for m in (green,blue,gold,flower)]
    leaves = (masks[0]*texture)
    maps = [leaves*(.44+.56*bright),
            masks[1]*texture*(.65+.35*bright),
            masks[2]*texture*(.68+.32*bright),
            masks[3]*texture]
    points=[]
    for i,taxon in enumerate(("broadleaf","columnar","golden","flowering")):
        if taxon=="flowering" and sheet!="east":
            continue
        sizes=[(3.5,4.2,.205),(2.8,5.5,.245),(3,4.8,.26),(3.7,4.8,.37)]
        if autumn: sizes=[(3.45,3.8,.147),(2.55,4.1,.205),(2.85,3.25,.219)]
        sx,sy,minimum=sizes[i]
        local=cv2.GaussianBlur(maps[i],(0,0),sx,sigmaY=sy)
        peaks=cv2.dilate(local,np.ones((13,11),np.uint8))
        for y,x in np.argwhere((local==peaks)&(local>minimum)):
            x,y=int(x),int(y)
            if x<9 or y<10 or x>=local.shape[1]-9 or y>=local.shape[0]-12: continue
            score=float(local[y,x])
            g=masks[0][y-6:y+7,x-5:x+6].mean()
            b=masks[1][y-6:y+7,x-5:x+6].mean()
            if i==1 and b<g*.50: continue
            if i==0 and b>g*.55: continue
            if i<2:
                tone=value[y-5:y+6,x-4:x+5]
                if autumn and np.mean(tone<86)<.31: continue
                if (masks[0][y-6:y+7,x-5:x+6] > .5).mean()<.39: continue
            if i==2 and autumn:
                if masks[0][y-9:y+12,x-9:x+10].mean()<.05: continue
                core=resid[y*2-8:y*2+9,x*2-8:x*2+9]
                if (core>9).mean()<.26: continue
            band=maps[i][max(0,y-19):y+26,x-3:x+4].mean(1)
            anchor=min(y,19)
            low=high=anchor
            while low>1 and band[low-2:low+1].mean()>.135: low-=1
            while high<len(band)-2 and band[high:high+3].mean()>.135: high+=1
            span=high-low
            kind=taxon
            if i==1 and span>=32 and not autumn: kind="conifer"
            offset=20 if autumn else (34 if i==1 else 24)
            if autumn and i==2: offset=15
            foot=int(round(np.clip((high-anchor)*2+5,.74*offset,1.32*offset)))
            point_x,point_y=2*x+1,2*y+1
            if point_y+foot>=boundary.shape[0] or not boundary[point_y+foot,point_x]: continue
            rank=score*(1.15 if i==1 else 1)
            points.append((rank,point_x+x0,point_y+y0,foot,kind,score))
    # Different crown axes and separate suppression on the autumn sheet.
    occupied=np.zeros(photo.shape[:2],np.uint8)
    out=[]
    for _,x,y,foot,kind,score in sorted(points,reverse=True):
        if occupied[y,x]:continue
        if autumn: rx,ry=(15,18) if kind=="golden" else (19,22)
        elif kind in ("columnar","conifer","golden"): rx,ry=16,37
        else:rx,ry=19,27
        cv2.ellipse(occupied,(x,y),(rx,ry),0,0,360,255,-1)
        out.append(dict(at=[round(x/k,2),round((y+foot)/k,2)],
                        kind=kind,crown=[round(x/k,2),round(y/k,2)],
                        score=round(float(min(.99,score*1.36+.19)),3)))
    return sorted(out,key=lambda rec:rec["at"][1])


def run(sheet,args):
    sheet_path=ROOT / "assets/reconstruction/references" / ("full_"+sheet) / "official_zoom2.png"
    photo=cv2.imread(str(sheet_path))
    out=trace(sheet,photo)
    k=photo.shape[0]/760
    original=load_doc("vegetation_reference/"+sheet)
    labels=[t for zone in original["areas"] for t in zone["trees"]]
    matched=0
    for t in labels:
        nearest=min(np.linalg.norm((np.array(r["crown"])-t["crown"])*k) for r in out)
        if nearest<=11: matched+=1
    print(f"{sheet}: {len(out)} crowns. Within 11px of independent marks: {matched}/{len(labels)}. "+
          str(dict(Counter(t["kind"] for t in out))),flush=True)
    if args.review:
        ordered=sorted(out,key=lambda t:(t['kind'],t['score']))
        count=min(len(ordered),160)
        tiles=[]
        for idx in np.rint(np.linspace(0,len(ordered)-1,count)).astype(int):
            r=ordered[idx]
            x,y=np.rint(np.array(r['crown'])*k).astype(int)
            cell=cv2.getRectSubPix(photo,(50,64),(int(x),int(y)))
            cv2.putText(cell,'%s %d'%(r['kind'][:2],round(r['score']*100)),(1,62),0,.33,MARKS[r['kind']],1,cv2.LINE_AA)
            tiles.append(cell)
        tiles.extend([np.zeros_like(tiles[0])]*(-len(tiles)%16))
        sheet_out=np.vstack([np.hstack(tiles[i:i+16]) for i in range(0,len(tiles),16)])
        cv2.imwrite(str(ROOT/f"tools/qa/symbolgrid{sheet}.png"),sheet_out)
        for r in out:
            p,q=[tuple(np.rint(np.array(r[key])*k).astype(int)) for key in ["crown","at"]]
            c=MARKS[r["kind"]]
            cv2.line(photo,p,q,c,1)
            cv2.circle(photo,p,3,c,1)
            cv2.line(photo,(q[0]-3,q[1]),(q[0]+3,q[1]),(250,250,250),1)
        cv2.imwrite(str(ROOT/f"tools/qa/symbols_{sheet}.png"),photo)
    if args.write:
        folder=MODEL / "tree_symbols"
        folder.mkdir(exist_ok=True)
        body=",\n".join(json.dumps(t,separators=(",",":")) for t in out)
        (folder / (sheet+".json")).write_text("[\n"+body+"\n]\n",encoding="utf8",newline="\n")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("regions",nargs="*")
    p.add_argument("--review",action="store_true")
    p.add_argument("--write",action="store_true")
    args=p.parse_args()
    cv2.setNumThreads(3)
    for sheet in args.regions or SHEETS: run(sheet,args)
