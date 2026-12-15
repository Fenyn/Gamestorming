import re,sys,os,urllib.request
UA={'User-Agent':'Mozilla/5.0'}
def get(u):
    return urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=120).read()
def entries(fid):
    h=get('https://drive.google.com/embeddedfolderview?id='+fid).decode('utf8','replace')
    return list(zip(re.findall(r'id="entry-([^"]+)"',h),re.findall(r'class="flip-entry-title">([^<]+)<',h)))
def pull(fid,name,dest):
    p=os.path.join(dest,name)
    if os.path.exists(p) and os.path.getsize(p)>0: return
    d=get('https://drive.usercontent.google.com/download?id=%s&export=download&confirm=t'%fid)
    if d[:15].lower().startswith(b'<!doctype html') or d[:6]==b'<html>': print('HTML!',name); return
    open(p,'wb').write(d)
if __name__=='__main__':
    dest=sys.argv[1]; os.makedirs(dest,exist_ok=True)
    for fid in sys.argv[2:]:
        for i,n in entries(fid):
            if n.endswith(('.gltf','.glb','.txt','.png','.jpg','.fbx')): pull(i,n,dest)
            else: print('skip',n)
