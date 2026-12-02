"""Pad missing generated texels from nearest valid color; preserve original HF GLBs."""
import json,struct,io,hashlib
from pathlib import Path
import os
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
root=Path(os.environ.get('FOH_MYTHIC_WORKSPACE', str(Path(__file__).resolve().parent/'workspace')));out=root/'repaired';out.mkdir(exist_ok=True)
kinds=['orc','goblin','troll','dragon','griffin','wolf','forest_spirit','bog_beast','stone_golem','harpy','unicorn']
import variant_looks
sources=sorted({variant_looks.source_key(k,v) for k in kinds for v in range(1,6)})
for key in sources:
 p=root/'raw'/f'{key}.glb';d=p.read_bytes();n=struct.unpack_from('<I',d,12)[0];j=json.loads(d[20:20+n]);binary=bytearray(d[28+n:])
 images={j['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]['source'] for m in j['materials']}
 repaired=0
 for index in images:
  spec=j['images'][index];view=j['bufferViews'][spec['bufferView']];off=view.get('byteOffset',0)
  im=Image.open(io.BytesIO(binary[off:off+view['byteLength']])).convert('RGBA');arr=np.array(im)
  valid=arr[:,:,3]>=128
  if valid.all() or not valid.any():continue
  nearest=distance_transform_edt(~valid,return_distances=False,return_indices=True)
  arr[~valid,:3]=arr[nearest[0][~valid],nearest[1][~valid],:3];arr[:,:,3]=255
  data=io.BytesIO();Image.fromarray(arr).save(data,format='PNG');payload=data.getvalue()
  binary.extend(b'\x00'*((-len(binary))%4));view['byteOffset']=len(binary);view['byteLength']=len(payload);binary.extend(payload);spec['mimeType']='image/png'
  repaired+=int((~valid).sum())
 binary.extend(b'\x00'*((-len(binary))%4));j['buffers'][0]['byteLength']=len(binary)
 meta=json.dumps(j,separators=(',',':')).encode();meta+=b' '*((-len(meta))%4)
 payload=struct.pack('<III',0x46546c67,2,28+len(meta)+len(binary))+struct.pack('<II',len(meta),0x4e4f534a)+meta+struct.pack('<II',len(binary),0x004e4942)+binary
 (out/f'{key}.glb').write_bytes(payload)
 print(key,'padded texels',repaired,flush=True)
