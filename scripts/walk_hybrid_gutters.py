"""Populate vertical gutters from their neighboring authoritative raster cores.

Cairo replay can differ by 1–3 RGB levels with a different band origin. Every
physical pixel belongs to exactly one core. Copy only gutter pixels from that
core, including corners; never resample or alter any core or alpha value.
"""
import hashlib
from pathlib import Path
from PIL import Image

GUTTER_VERSION=1


def normalize_gutters(level,folder,asset_prefix):
    tiles=level['tiles'];columns=level['columns']

    def filename(tile):return folder/f"r{tile['row']:03d}-c{tile['column']:03d}.webp"

    def load(tile):
        if tile.get('empty'):
            return Image.new('RGBA',(tile['pixelWidth'],tile['pixelHeight']))
        with Image.open(filename(tile)) as image:return image.convert('RGBA')

    for tile in tiles:
        image=load(tile);before=image.tobytes()
        x,y=map(int,tile['source'][:2]);w,h=tile['core'][2:]
        core_before=hashlib.sha256(image.crop((x,y,x+w,y+h)).tobytes()).digest()
        for step,amount,destination in [(-1,y,0),(1,image.height-y-h,y+h)]:
            if not amount:continue
            neighbor=tiles[(tile['row']+step)*columns+tile['column']]
            source=load(neighbor);ny=int(neighbor['source'][1])
            if step<0:ny+=neighbor['core'][3]-amount
            image.paste(source.crop((0,ny,source.width,ny+amount)),(0,destination))
            source.close()
        assert hashlib.sha256(image.crop((x,y,x+w,y+h)).tobytes()).digest()==core_before,'gutter normalization changed core'
        target=filename(tile)
        if image.getchannel('A').getbbox() is None:
            target.unlink(missing_ok=True)
            for key in ('asset','sha256','bytes'):tile.pop(key,None)
            tile['empty']=True
        else:
            if image.tobytes()!=before or not target.exists():
                image.save(target,'WEBP',lossless=True,method=4,exact=True)
            raw=target.read_bytes();tile.pop('empty',None)
            tile.update(asset=f'{asset_prefix}/{target.name}',sha256=hashlib.sha256(raw).hexdigest(),bytes=len(raw))
        image.close()
    return level
