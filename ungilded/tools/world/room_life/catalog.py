"""Reads the room layouts of Pf2e.Core."""
import re, glob, os
CORE = 'F:/dev/Pf2e.Core/Pf2e.Core/'
DIR = CORE + 'MapGen/Rooms/'
def rooms():
    out={}
    for theme in ('Sewer','Cave','Crypt','Tomb','Desert','Forest','Snow','Swamp','Farm'):
        t=open(f'{DIR}RoomCatalog.{theme}.cs',encoding='utf-8-sig').read()
        for b in re.split(r'\n            new\(\)\n',t)[1:]:
            g=lambda k:re.search(k+r' = "([^"]*)"',b)
            arr=lambda k:(lambda m:re.findall(r'"((?:[^"\\]|\\.)*)"',m.group(1)) if m else None)(re.search(r'\b'+k+r' = new\[\]\s*\{(.*?)\n                \}',b,re.S))
            r=dict(id=g('Id').group(1),name=g('Name').group(1),biome=g('BiomeId').group(1),kind=re.search(r'RoomKind\.(\w+)',b).group(1),oneway='OneWay = true' in b,theme=theme)
            r['rows']=[x.replace('\\"','"') for x in arr('Rows')]; r['h']=arr('Heights')
            out[r['id']]=r
    return out
if __name__=='__main__':
    import sys
    for r in rooms().values():
        if len(sys.argv)>1 and r['id'] not in sys.argv[1:] and r['theme'] not in sys.argv[1:]: continue
        print(f"== {r['id']} | {r['name']} | {r['biome']} {r['kind']}{' ONEWAY' if r['oneway'] else ''} {len(r['rows'][0])}x{len(r['rows'])}")
        for i,x in enumerate(r['rows']): print(f"{len(r['rows'])-1-i:2d} {x}  {r['h'][i] if r['h'] else ''}")
