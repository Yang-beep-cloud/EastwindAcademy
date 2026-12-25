"""Fetch licensed material maps for the local art source. Not a runtime dependency."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from hashlib import md5
import json
import urllib.request

OUT=Path(__file__).resolve().parents[2]/"assets/daylight"
ASSETS=["asphalt_02","grass_ground","brick_wall_001","concrete_pavement","concrete_wall_004",
        "bark_platanus","chinese_hackberry_bark","denim_fabric","kloofendal_38d_partly_cloudy_puresky"]
def get(url):
    req=urllib.request.Request(url,headers={"User-Agent":"USTCCampusGame/1.0 (Godot student project)"})
    with urllib.request.urlopen(req,timeout=22) as conn:
        return conn.read()

def fetch(key):
    meta=json.loads(get("https://api.polyhaven.com/files/"+key))
    maps=[("hdri","2k","hdr")] if key.endswith("puresky") else [("Diffuse","1k","jpg"),("nor_gl","1k","jpg"),("arm","1k","jpg")]
    for slot,res,ext in maps:
        if slot not in meta:continue
        item=meta[slot][res][ext]
        assert item["url"].startswith("https://dl.polyhaven.org/")
        path=OUT/(key+"_"+slot+"."+ext)
        if path.exists():
            assert md5(path.read_bytes()).hexdigest()==item["md5"],path
            continue
        raw=get(item['url'])
        assert md5(raw).hexdigest()==item["md5"]
        path.write_bytes(raw)
        print(path.name,len(raw),flush=True)
if __name__=="__main__":
    OUT.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(fetch,ASSETS))
