import sys,zipfile,os
z,dest=sys.argv[1:3]
assert not os.path.exists(dest) or not os.listdir(dest)
os.makedirs(dest,exist_ok=True)
root=os.path.realpath(dest)
with zipfile.ZipFile(z) as f:
    for m in f.infolist():
        t=os.path.realpath(os.path.join(dest,m.filename))
        if not t.startswith(root): print('skip unsafe',m.filename); continue
        f.extract(m,dest)
print(z,'->',dest,len(os.listdir(dest)))
