from pathlib import Path
import sys,math,heapq,json,argparse
sys.path.insert(0,str(Path(__file__).parent))
from nav_reader import read_nav,center
root=Path(__file__).resolve().parents[1]; out=root/'build/mirage-tactics';out.mkdir(parents=True,exist_ok=True)
parser=argparse.ArgumentParser();parser.add_argument('nav',type=Path);args=parser.parse_args()
a=read_nav(args.nav)
anchors=[('ramp',(450,-1700,-168)),('palace',(800,-2100,-40)),('A',(-432,-2204,-168)),('apps',(-1200,600,-40)),('B',(-2056,256,-168)),('topmid',(250,-300,-168)),('mid',(-600,-600,-264)),('short',(-1300,-100,-168)),('apps_approach',(950,500,-262)),('apps_stairs_exit',(600,700,-136))]
ids=list(a);index={k:i for i,k in enumerate(ids)}
goals=[min(ids,key=lambda k:math.dist(center(a[k]),p)) for _,p in anchors]
rev={k:[] for k in ids}
for k,v in a.items():
 for group in v[3]:
  for e in group:
   dz=center(a[e])[2]-center(v)[2]
   if -160<dz<64:rev[e].append(k)
routes=[]
for goal in goals:
 d={goal:0};n={goal:goal};q=[(0,goal)]
 while q:
  dist,k=heapq.heappop(q)
  if dist!=d[k]:continue
  for e in rev[k]:
   nd=dist+math.dist(center(a[k]),center(a[e]))
   if nd<d.get(e,1e30):d[e]=nd;n[e]=k;heapq.heappush(q,(nd,e))
 routes.append(n)
with (out/'mirage_nav.txt').open('w') as f:
 f.write(f'{len(a)} {len(goals)}\n');f.write(' '.join(str(index[k]) for k in goals)+'\n')
 for k in ids:
  v=a[k];f.write(' '.join(map(str,[*v[0],*v[1],v[5],*[index[n[k]] if k in n else -1 for n in routes],*v[2]]))+'\n')
report=[dict(name=name,nav=g,position=center(a[g]),reachable=len(n)) for (name,_),g,n in zip(anchors,goals,routes)]
(out/'nav-report.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report))
