import re,sys,urllib.request,json
UA={'User-Agent':'Mozilla/5.0'}
def get(u):
    return urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=60).read().decode('utf8','replace')
def listing(fid):
    h=get('https://drive.google.com/drive/folders/'+fid)
    out={}
    for m in re.finditer(r'data-id="([^"]+)"',h):
        i=m.group(1)
        if i=='_gd': continue
        t=re.findall(r'data-tooltip="([^"]+)"',h[m.end():m.end()+1500])
        if t: out[i]=t[0]
    return out
if __name__=='__main__':
    print(json.dumps(listing(sys.argv[1]),indent=0))
