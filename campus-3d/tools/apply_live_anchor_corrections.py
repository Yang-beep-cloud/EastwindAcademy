import json,os,math,datetime
ROOT=r'C:\godot\game'
INV=json.load(open(os.path.join(ROOT,'data','reconstruction','campus_inventory_live_20261226.json'),encoding='utf-8'))
r=next(x for x in INV['regions'] if x['id']=='hightech'); by={x['id']:x for x in r['pois']}; mn=min(1280/r['width'],760/r['height'])
path=os.path.join(ROOT,'data','reconstruction','individual_rebuild','hightech.json'); data=json.load(open(path,encoding='utf-8'))
patch_ids={'p17995':'official live POI anchor for 教工食堂','p17993':'official live POI anchor for 行政与师生服务中心','p18003':'official live POI anchor for 9-7号楼学生公寓','p18001':'official live POI anchor for 9-5号楼学生公寓'}
changes=[]
for b in data['buildings']:
 pid=b['id']
 if pid not in patch_ids or not b.get('parts'): continue
 pts=[p for part in b['parts'] for p in part.get('footprint',[])]
 cx=sum(p[0] for p in pts)/len(pts); cy=sum(p[1] for p in pts)/len(pts)
 q=by[pid]; target=[q['position'][0]*mn,q['position'][1]*mn]; delta=[target[0]-cx,target[1]-cy]
 for part in b['parts']:
  for p in part.get('footprint',[]): p[0]+=delta[0]; p[1]+=delta[1]
  if part.get('feature_center'):
   part['feature_center'][0]+=delta[0]; part['feature_center'][1]+=delta[1]
  for door in part.get('doors',[]): door['ground'][0]+=delta[0]; door['ground'][1]+=delta[1]
  for p in part.get('roof_path',[]): p[0]+=delta[0]; p[1]+=delta[1]
 b['status']='live_poi_anchor_reviewed'
 b['geometry_revision']=str(b.get('geometry_revision',''))+'_live_anchor_20261227'
 b['reference_status']='official_poi_anchor_plus_oblique_shape_review'
 b['anchor_note']=patch_ids[pid]
 changes.append({'id':pid,'delta_overview':[round(delta[0],2),round(delta[1],2)],'target_overview':[round(target[0],2),round(target[1],2)]})
json.dump(data,open(path,'w',encoding='utf-8'),ensure_ascii=False,indent=2); open(path,'a',encoding='utf-8').write('\n')
out=os.path.join(ROOT,'data','reconstruction','hightech_live_anchor_corrections_20261227.json'); json.dump({'generated_at_utc':'2026-12-27T00:42:00Z','source':'https://map.ustc.edu.cn/','changes':changes},open(out,'w',encoding='utf-8'),ensure_ascii=False,indent=2); print(changes)
