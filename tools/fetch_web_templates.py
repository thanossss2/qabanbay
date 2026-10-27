import io, urllib.request, zipfile
from pathlib import Path
url='https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_export_templates.tpz'
class RemoteZip(io.RawIOBase):
 def __init__(self):
  req=urllib.request.Request(url,method='HEAD')
  with urllib.request.urlopen(req,timeout=60) as r:
   self.url=r.url
   self.size=int(r.headers['Content-Length'])
  self.pos=0
 def seekable(self): return True
 def tell(self): return self.pos
 def seek(self,offset,whence=0):
  self.pos=offset if whence==0 else self.pos+offset if whence==1 else self.size+offset
  return self.pos
 def read(self,size=-1):
  if size<0: size=self.size-self.pos
  if not size: return b''
  end=min(self.size,self.pos+size)-1
  req=urllib.request.Request(self.url,headers={'Range':f'bytes={self.pos}-{end}'})
  with urllib.request.urlopen(req,timeout=120) as r:
   if r.status !=206: raise RuntimeError(f'Expected HTTP 206, got {r.status}')
   expected=f'bytes {self.pos}-{end}/{self.size}'
   if r.headers.get('Content-Range')!=expected: raise RuntimeError('Bad range response')
   data=r.read()
  if len(data)!=end-self.pos+1: raise RuntimeError('Truncated range')
  self.pos+=len(data)
  return data
root=Path('/workspace/.runtime/data/godot/export_templates/4.6.3.stable')
root.mkdir(parents=True,exist_ok=True)
with zipfile.ZipFile(RemoteZip()) as z:
 for name in z.namelist():
  if name.endswith('web_nothreads_release.zip'):
   data=z.read(name)
   path=root/Path(name).name
   path.write_bytes(data)
   with zipfile.ZipFile(io.BytesIO(data)) as inner:
    assert inner.testzip() is None
   print(path.name, len(data), 'ZIP CRC validated',flush=True)
print('Done')
