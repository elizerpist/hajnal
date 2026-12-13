"""One bounded librsvg/Cairo renderer and lossless tile writer for both maps.

Run under Ubuntu proot with its installed Pillow and librsvg; no downloads.
Cairo's device translation retains world-space gradients and fractional extents.
"""
import copy
import ctypes as C
import ctypes.util
import hashlib
import math
from pathlib import Path
import time
import xml.etree.ElementTree as ET
from PIL import Image

class Rect(C.Structure):
    _fields_=[(k,C.c_double) for k in ('x','y','width','height')]


def bind(lib,name,result,args):
    function=getattr(lib,name);function.restype=result;function.argtypes=args
    return function


class Renderer:
    def __init__(self,svg):
        root=ET.fromstring(svg)
        composite='data-hybrid-composite'
        marked=[node for node in root.iter() if composite in node.attrib]
        if marked and (any(node not in list(root) or node.get(composite)!='atop' for node in marked)
                       or root.get('opacity','1')!='1' or root.get('style')):
            raise ValueError('unsupported SVG composite program context')
        self.width,self.height=(float(root.get(key)) for key in ('width','height'))
        if not all(math.isfinite(value) and value>0 for value in (self.width,self.height)):
            raise ValueError('SVG requires positive authored logical dimensions')
        self.rsvg=C.CDLL(ctypes.util.find_library('rsvg-2'))
        self.cairo=C.CDLL(ctypes.util.find_library('cairo'))
        self.gobject=C.CDLL(ctypes.util.find_library('gobject-2.0'))
        ptr=C.c_void_p;double=C.c_double;integer=C.c_int
        bind(self.rsvg,'rsvg_handle_new_from_data',ptr,[C.c_char_p,C.c_size_t,C.POINTER(ptr)])
        bind(self.rsvg,'rsvg_handle_render_document',integer,[ptr,ptr,C.POINTER(Rect),C.POINTER(ptr)])
        bind(self.rsvg,'rsvg_handle_get_intrinsic_size_in_pixels',integer,[ptr,C.POINTER(double),C.POINTER(double)])
        bind(self.cairo,'cairo_image_surface_create',ptr,[integer,integer,integer])
        bind(self.cairo,'cairo_create',ptr,[ptr])
        bind(self.cairo,'cairo_recording_surface_create',ptr,[integer,C.POINTER(Rect)])
        bind(self.cairo,'cairo_set_source_surface',None,[ptr,ptr,double,double])
        bind(self.cairo,'cairo_paint',None,[ptr])
        bind(self.cairo,'cairo_set_operator',None,[ptr,integer])
        bind(self.cairo,'cairo_translate',None,[ptr,double,double])
        bind(self.cairo,'cairo_scale',None,[ptr,double,double])
        bind(self.cairo,'cairo_surface_flush',None,[ptr])
        bind(self.cairo,'cairo_image_surface_get_data',ptr,[ptr])
        bind(self.cairo,'cairo_image_surface_get_stride',integer,[ptr])
        bind(self.cairo,'cairo_surface_destroy',None,[ptr])
        bind(self.cairo,'cairo_destroy',None,[ptr])
        bind(self.gobject,'g_object_unref',None,[ptr])
        self.handle=self.rsvg.rsvg_handle_new_from_data(svg,len(svg),None)
        if not self.handle:raise ValueError('librsvg rejected source')
        w,h=double(),double()
        if not self.rsvg.rsvg_handle_get_intrinsic_size_in_pixels(self.handle,C.byref(w),C.byref(h)):
            raise ValueError('SVG requires explicit logical dimensions')
        # Authored dimensions own tile coverage. Keep the native renderer viewport
        # unchanged: older librsvg rounds intrinsic dimensions to float32.
        viewport=Rect(0,0,w.value,h.value)
        self.recording=self.cairo.cairo_recording_surface_create(0x3000,C.byref(viewport))
        context=self.cairo.cairo_create(self.recording)
        try:
            if not marked:
                if not self.rsvg.rsvg_handle_render_document(self.handle,context,C.byref(viewport),None):
                    raise ValueError('librsvg recording failed')
            else:
                # Record the small source-ordered program once. Ordinary SVGs
                # keep their original native rendering path above. Each pass
                # owns the same native viewport; ATOP preserves accumulated alpha.
                defs=[child for child in root if child.tag.endswith('}defs')]
                passes=[];ordinary=[]
                for child in root:
                    if child in defs:continue
                    if composite in child.attrib:
                        if ordinary:passes.append((2,ordinary));ordinary=[]
                        passes.append((5,[child]))
                    else:ordinary.append(child)
                if ordinary:passes.append((2,ordinary))
                for operator,children in passes:
                    document=ET.Element(root.tag,root.attrib)
                    document.extend(copy.deepcopy(defs))
                    for child in children:
                        item=copy.deepcopy(child);item.attrib.pop(composite,None)
                        document.append(item)
                    renderer=Renderer(ET.tostring(document))
                    try:
                        self.cairo.cairo_set_operator(context,operator)
                        if operator==2:
                            # Keep native primitive recording for ordinary OVER
                            # passes; nesting a surface can perturb edge alpha.
                            if not self.rsvg.rsvg_handle_render_document(renderer.handle,context,C.byref(viewport),None):
                                raise ValueError('librsvg composite recording failed')
                        else:
                            self.cairo.cairo_set_source_surface(context,renderer.recording,0,0)
                            self.cairo.cairo_paint(context)
                    finally:renderer.close()
        finally:self.cairo.cairo_destroy(context)

    def render(self,x,y,width,height,density):
        surface=self.cairo.cairo_image_surface_create(0,width,height)
        context=self.cairo.cairo_create(surface)
        try:
            self.cairo.cairo_translate(context,-x,-y)
            self.cairo.cairo_scale(context,density,density)
            self.cairo.cairo_set_source_surface(context,self.recording,0,0)
            self.cairo.cairo_paint(context)
            self.cairo.cairo_surface_flush(surface)
            stride=self.cairo.cairo_image_surface_get_stride(surface)
            raw=C.string_at(self.cairo.cairo_image_surface_get_data(surface),stride*height)
            # Cairo is premultiplied BGRA; Pillow's RGBa conversion unpremultiplies.
            return Image.frombytes('RGBa',(width,height),raw,'raw','BGRa',stride).convert('RGBA')
        finally:
            self.cairo.cairo_destroy(context);self.cairo.cairo_surface_destroy(surface)

    def close(self):
        if self.handle:
            self.gobject.g_object_unref(self.handle);self.handle=None
            self.cairo.cairo_surface_destroy(self.recording)


def tile_layout(width,height,density,core=512,gutter=2):
    pixelwidth,pixelheight=math.ceil(width*density),math.ceil(height*density)
    for row,y in enumerate(range(0,pixelheight,core)):
        for column,x in enumerate(range(0,pixelwidth,core)):
            w,h=min(core,pixelwidth-x),min(core,pixelheight-y)
            sx,sy=max(0,x-gutter),max(0,y-gutter)
            ex,ey=min(pixelwidth,x+w+gutter),min(pixelheight,y+h+gutter)
            dw,dh=min(w/density,width-x/density),min(h/density,height-y/density)
            yield {'row':row,'column':column,'core':[x,y,w,h],
                   'pixelWidth':ex-sx,'pixelHeight':ey-sy,
                   'source':[x-sx,y-sy,dw*density,dh*density],
                   'dest':[x/density,y/density,dw,dh], '_crop':[sx,sy,ex,ey]}


_band_renderer=None


def _set_band_renderer(renderer):
    global _band_renderer
    _band_renderer=renderer


def _write_band(job):
    block,folder,asset_prefix,density=job
    renderer=_band_renderer
    sx=min(t['_crop'][0] for t in block);sy=min(t['_crop'][1] for t in block)
    ex=max(t['_crop'][2] for t in block);ey=max(t['_crop'][3] for t in block)
    image=renderer.render(sx,sy,ex-sx,ey-sy,density)
    try:
        for tile in block:
            x,y,x2,y2=tile.pop('_crop');crop=image.crop((x-sx,y-sy,x2-sx,y2-sy))
            name=f"r{tile['row']:03d}-c{tile['column']:03d}.webp"
            if crop.getchannel('A').getbbox() is None:
                tile['empty']=True
                (folder/name).unlink(missing_ok=True)
            else:
                target=folder/name
                crop.save(target,'WEBP',lossless=True,method=4,exact=True)
                raw=target.read_bytes();tile.update(asset=f'{asset_prefix}/{name}',sha256=hashlib.sha256(raw).hexdigest(),bytes=len(raw))
        return block
    finally:image.close()


def write_level(renderer,folder,asset_prefix,density,core=512,gutter=2):
    import multiprocessing
    folder.mkdir(parents=True,exist_ok=True)
    tiles=list(tile_layout(renderer.width,renderer.height,density,core,gutter))
    rows=max(t['row'] for t in tiles)+1;columns=max(t['column'] for t in tiles)+1
    # One full-width band avoids repeated scene traversal for every column.
    # At 16x each worker's largest buffer is 19,504 x 516, never a full map.
    jobs=[([t for t in tiles if t['row']==row],folder,asset_prefix,density) for row in range(rows)]
    results=[]
    if density>=4 and rows>=2:
        # Fork inherits the immutable vector recording; each child owns its Cairo
        # replay state and raster buffer. Only two bands can be in flight.
        with multiprocessing.get_context('fork').Pool(2,initializer=_set_band_renderer,initargs=(renderer,)) as pool:
            for i,block in enumerate(pool.imap_unordered(_write_band,jobs,chunksize=1)):
                results.extend(block)
                if rows>8 and (i+1)%8==0:print(f'  {density}x bands {i+1}/{rows}',flush=True)
    else:
        _set_band_renderer(renderer)
        for job in jobs:results.extend(_write_band(job))
    results.sort(key=lambda t:(t['row'],t['column']))
    return {'density':density,'columns':columns,'rows':rows,'tiles':results}
