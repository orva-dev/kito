from pathlib import Path
import json,struct,shutil
r=Path('Resources')
folder=r/'AppIcon.appiconset'
folder.mkdir(exist_ok=True)
entries=[]
data=b''
for n,codes in zip([16,32,128,256,512],['icp4ic11','icp5ic12','ic07ic13','ic08ic14','ic09ic10']):
 for i in range(2):
  size=f'{n}x{n}'
  name='icon_'+size+('@2x' if i else '')+'.png'
  src=r/'AppIcon.iconset'/name
  shutil.copy(src,folder)
  entries.append(dict(filename=name,idiom='mac',scale=f'{i+1}x',size=size))
  b=src.read_bytes()
  assert struct.unpack('>II',b[16:24])==(n<<i,n<<i)
  data+=codes[i*4:i*4+4].encode()+struct.pack('>I',8+len(b))+b
(folder/'Contents.json').write_text(json.dumps(dict(images=entries,info=dict(author='xcode',version=1)),indent=2))
(r/'AppIcon.icns').write_bytes(b'icns'+struct.pack('>I',len(data)+8)+data)
