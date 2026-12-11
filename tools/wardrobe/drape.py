"""Era-specific silhouette and offline decimation for skinned garments."""
import numpy as np
from vtkmodules.vtkCommonCore import vtkPoints
from vtkmodules.vtkCommonDataModel import vtkPolyData,vtkCellArray
from vtkmodules.vtkFiltersCore import vtkDecimatePro
from vtkmodules.util.numpy_support import numpy_to_vtk,numpy_to_vtkIdTypeArray,vtk_to_numpy

def shape(points,normal,item,slot,sex):
    pos=points.copy()
    waist=.99 if sex=="male" else .96
    x,y,z=pos.T
    z0=-.020
    angle=np.arctan2(x,z-z0)
    radial=np.sqrt(x*x+(z-z0)**2)
    if item=="med_wool_mantle":
        # A wool cloak hangs clear of the girdle and the skirt's widest cut.
        # Its shoulder opening stays fitted while the hem falls away from the hips.
        ease=np.clip((1.22-y)/.32,0.,1.)
        ease=ease*ease*(3.-2.*ease)
        pos[:,0]+=.075*ease*np.sin(angle)
        pos[:,2]+=.082*ease*np.cos(angle)
    if slot in ["legs","torso","outer","apron"] and any(n in item for n in ("skirt","kirtle","robe","gown","cote","mantle","surcoat","greatcoat","apron","shawl")):
        drop=np.clip((waist-y)/max(.15,waist-y.min()),0,1)
        flow=drop**1.25
        count=9 if item.startswith("ren_") else 6
        pleat=(.008+np.cos(angle*count+.43*np.sin(2*angle))*.015)*flow
        if "mantle" in item:pleat+=.018*flow*np.clip(-np.cos(angle),0,1)
        pos[:,0]+=np.divide(x,radial+.002)*pleat
        pos[:,2]+=np.divide(z-z0,radial+.002)*pleat
        pos[:,1]+=.008*flow**4*np.cos(angle*count)
    if "doublet" in item or "bodice" in item:
        shoulder=np.clip(1.-abs(abs(x)-.27)/.15,0,1)*np.clip((y-waist-.20)/.15,0,1)
        pos+=normal*(.017*shoulder*(.72+.28*np.cos(x*95)))[:,None]
    if "waistcoat" in item or "bodice" in item:
        taper=.019*np.exp(-((y-waist)/.12)**2)
        pos[:,0]*=1.-taper
    return pos

def simplify(pos,faces,budget):
    """Select original vertices so bone indices, folds and panel UVs survive."""
    if len(faces)<=budget:return np.arange(len(pos)),faces
    poly=vtkPolyData();pts=vtkPoints()
    pts.SetData(numpy_to_vtk(np.asarray(pos,dtype='f4'),deep=1));poly.SetPoints(pts)
    cells=vtkCellArray()
    cells.SetData(numpy_to_vtkIdTypeArray(np.arange(len(faces)+1,dtype='int64')*3,deep=1),
                  numpy_to_vtkIdTypeArray(np.ascontiguousarray(faces.reshape(-1),dtype='int64'),deep=1))
    poly.SetPolys(cells)
    ids=numpy_to_vtk(np.arange(len(pos),dtype='int32'),deep=1);ids.SetName("source_index")
    poly.GetPointData().AddArray(ids)
    dec=vtkDecimatePro();dec.SetInputData(poly);dec.SetTargetReduction(1-budget/len(faces))
    dec.PreserveTopologyOn();dec.SplittingOff();dec.BoundaryVertexDeletionOff();dec.Update()
    out=dec.GetOutput()
    keep=vtk_to_numpy(out.GetPointData().GetArray("source_index")).copy()
    reduced=vtk_to_numpy(out.GetPolys().GetConnectivityArray()).copy().reshape(-1,3)
    return keep,reduced

def boot_tucks(pos, item):
    """Narrow a divided trouser leg at a boot opening in its unposed mesh.

    Boots share a last on each body rig. Follow the centre of each trouser
    leg by height and taper just above the opening. The continuous trouser
    fabric can move with the knees without exposing triangle cut edges.
    """
    if not any(key in item for key in ("trousers", "pants", "hose", "jeans", "chinos", "stockings", "leggings")):
        return {}
    y = pos[:, 1]
    shapes = {}
    for name, rim in (("tuck_low", .15), ("tuck_high", .40)):
        result = np.zeros_like(pos)
        for side in (-1, 1):
            leg = pos[:, 0] * side > 0
            levels = np.linspace(.07, rim + .15, 16)
            slices = []
            for level in levels:
                band = pos[leg & (abs(y - level) < .05)][:, [0, 2]]
                if len(band):
                    center = (band.max(axis=0) + band.min(axis=0)) / 2
                    slices.append((level, *center))
            if not slices:
                continue
            h, cx, cz = np.asarray(slices).T
            # At the rim and underneath, leave room for the foot to flex.
            fade = np.clip((rim + .12 - y[leg]) / .12, 0, 1)
            smooth = fade * fade * (3 - 2 * fade) * .52
            result[leg, 0] = (np.interp(y[leg], h, cx) - pos[leg, 0]) * smooth
            result[leg, 2] = (np.interp(y[leg], h, cz) - pos[leg, 2]) * smooth
        shapes[name] = result
    return shapes


def cut_options(pos,item,slot,sex):
    # Work in the panel's bind pose. Waist, armholes and cuffs stay sewn in
    # their original positions as the pattern changes below the hip.
    if slot not in ["torso","outer","legs","apron"] or not any(word in item for word in
       ["kirtle","cote","tunic","skirt","robe","gown","apron","greatcoat","surcoat","mantle"]):return {}
    waist=.99 if sex=="male" else .96
    length=waist-pos[:,1].min()
    if length<.19:return {}
    depth=np.clip((waist-pos[:,1])/length,0,1)
    short=np.zeros_like(pos)
    short[:,1]=depth**1.15*min(.17,length*.30)
    full=np.zeros_like(pos)
    radial=pos[:,[0,2]].copy();radial[:,1]+=.02
    radial/=np.maximum(np.linalg.norm(radial,axis=1,keepdims=True),.002)
    angle=np.arctan2(radial[:,0],radial[:,1])
    flare=depth**1.5*(.052+.013*np.cos(angle*8))
    full[:,0]=radial[:,0]*flare;full[:,2]=radial[:,1]*flare
    full[:,1]=-depth*.025
    return {"short":short,"full":full}
