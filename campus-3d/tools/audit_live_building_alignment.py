import json,math,os,statistics,datetime
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INV=json.load(open(os.path.join(ROOT,'data','reconstruction','campus_inventory_live_20261226.json'),encoding='utf-8'))
regions={r['id']:r for r in INV['regions']}
report={'generated_at_utc':'2026-12-27T00:40:00Z','source':'https://map.ustc.edu.cn/japi/get_poi_by_sort_xq?sortcode={code}','notice':'POI points validate identity and vicinity. They are not surveyed building footprints. Geometry remains independently traced from official oblique tiles.','regions':{}}
for rid,r in regions.items():
    mn=min(1280.0/r['width'],760.0/r['height'])
    pois={p['id']:p for p in r['pois']}
    path=os.path.join(ROOT,'data','reconstruction','individual_rebuild',rid+'.json')
    source=json.load(open(path,encoding='utf-8'))
    aligned=[]; unmatched=[]
    for b in source.get('buildings',[]):
        pid=str(b.get('source_poi',b.get('id','')))
        if not b.get('parts'): continue
        points=[p for part in b['parts'] for p in part.get('footprint',[])]
        if not points: continue
        if pid not in pois:
            unmatched.append(pid); continue
        cx=sum(p[0] for p in points)/len(points); cy=sum(p[1] for p in points)/len(points)
        poi=pois[pid]; px,py=poi['position'][0]*mn,poi['position'][1]*mn
        distance=math.hypot(cx-px,cy-py)
        aligned.append({'id':pid,'label':b.get('label',''),'model_center':[round(cx,2),round(cy,2)],'poi_overview':[round(px,2),round(py,2)],'distance_overview':round(distance,2),'status':'reference_trace_with_poi_vicinity' if distance<=70 else 'manual_review_candidate'})
    dists=[x['distance_overview'] for x in aligned]
    report['regions'][rid]={'official_poi_count':len(r['pois']),'independent_model_count':len(source.get('buildings',[])),'matched_model_count':len(aligned),'manual_review_candidates':[x for x in aligned if x['status']=='manual_review_candidate'],'median_distance_overview':round(statistics.median(dists),2) if dists else None,'max_distance_overview':round(max(dists),2) if dists else None,'unmatched_model_ids':unmatched}
out=os.path.join(ROOT,'data','reconstruction','live_building_alignment_report_20261227.json')
json.dump(report,open(out,'w',encoding='utf-8'),ensure_ascii=False,indent=2)
print(out)
for rid,v in report['regions'].items(): print(rid,'official',v['official_poi_count'],'models',v['independent_model_count'],'matched',v['matched_model_count'],'review',len(v['manual_review_candidates']),'median',v['median_distance_overview'])
