import urllib.request,json,os,datetime
ROOT=r'C:\godot\game'
BASE='https://map.ustc.edu.cn/'
CODES=['001002','002001','002002','002003','002004','002005','002006','002999','003001','007001','010001','010002','010003','010004','010005','010006','010007','010008','010009','010010','010011','010012','010013','010016','011001']
REGIONS=[
 {'id':'east','label':'东校区','origin':[14336,4608],'width':4608,'height':3072},
 {'id':'west','label':'西校区','origin':[4096,512],'width':4864,'height':3328},
 {'id':'middle','label':'中校区','origin':[11264,3584],'width':3072,'height':2304},
 {'id':'north','label':'北校区','origin':[18432,2560],'width':2048,'height':1280},
 {'id':'south','label':'南校区','origin':[19456,13312],'width':3328,'height':2304},
 {'id':'hightech','label':'高新校区','origin':[6144,28672],'width':5632,'height':3840},
]
def classify(x):
 a=x.get('address',''); X=x['x0'];Y=x['y0']
 if '高新' in a:return 'hightech'
 if '东校区' in a or '东区' in a:return 'east'
 if '西校区' in a or '西区' in a:return 'west'
 if '中校区' in a or '中区' in a:return 'middle'
 if '北校区' in a or '北区' in a:return 'north'
 if '南校区' in a or '南区' in a:return 'south'
 if Y>25000:return 'hightech'
 if Y>11500:return 'south'
 if Y<4700 and X>18000:return 'north'
 if X+0.75*Y>=21400:return 'east'
 if X+0.4*Y>=14000:return 'middle'
 return 'west'
items={}
for code in CODES:
 req=urllib.request.Request(BASE+'japi/get_poi_by_sort_xq?sortcode='+code,headers={'User-Agent':'Mozilla/5.0','Referer':BASE})
 payload=json.loads(urllib.request.urlopen(req,timeout=25).read().decode('utf-8','replace'))
 for raw in payload:
  if raw.get('x') is None or raw.get('y') is None: continue
  pid=int(raw['id'])
  items[str(pid)]={'pid':pid,'value':raw.get('title',''),'x0':float(raw['x']),'y0':float(raw['y']),'poitype':int(raw.get('poitype',0)),'sortcode':raw.get('sortcode',code),'address':raw.get('address',''),'photo':raw.get('thumbs',''),'panorama':raw.get('pano','')}
by={r['id']:[] for r in REGIONS}
for item in sorted(items.values(),key=lambda a:a['pid']):
 rid=classify(item); r=next(x for x in REGIONS if x['id']==rid)
 px,py=item['x0'],item['y0']
 by[rid].append({'id':'p'+str(item['pid']),'source_pid':item['pid'],'label':item['value'],'source_position':[px,py],'position':[(px-r['origin'][0])/2.0,(py-r['origin'][1])/2.0],'poitype':item['poitype'],'sortcode':item['sortcode'],'source_address':item['address'],'source_photo':item['photo'],'source_panorama':item['panorama'],'in_reference_bounds':r['origin'][0]<=px<r['origin'][0]+r['width'] and r['origin'][1]<=py<r['origin'][1]+r['height'],'source_kind':'official_public_poi','assignment':'live_api_20261226_address_preferred_else_manual_oblique_region_partition'})
old=json.load(open(os.path.join(ROOT,'data','reconstruction','campus_inventory.json'),encoding='utf-8'))
for r in old['regions']:
 rid=r['id']; r['pois']=by[rid]; r['poi_count']=len(by[rid]); r['reference_status']='live_public_api_snapshot_20261226'
out={'schema_version':old.get('schema_version',1),'generated_at_utc':'2026-12-26T15:45:00Z','source':'https://map.ustc.edu.cn/japi/get_poi_by_sort_xq?sortcode={code}','sortcodes':CODES,'regions':old['regions'],'notice':'Live official public POI refresh. Coordinates and labels are official map points. Building footprints remain in independently authored reconstruction data and require facade review.'}
outpath=os.path.join(ROOT,'data','reconstruction','campus_inventory_live_20261226.json')
with open(outpath,'w',encoding='utf-8') as f: json.dump(out,f,ensure_ascii=False,indent=2)
with open(os.path.join(ROOT,'data','reconstruction','public_pois_live_20261226.json'),'w',encoding='utf-8') as f: json.dump(sorted(items.values(),key=lambda a:a['pid']),f,ensure_ascii=False,indent=2)
print(outpath)
for rid in by: print(rid,len(by[rid]))
