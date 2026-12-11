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

def finish_openings(pos, faces, slot, item):
    """Press the collar, cuffs and open armholes, fading into the facing.

    The source proxies end on whole body triangles. Their front neck edge
    can step up and down by 4 cm. Trace the sewn opening in topology order
    so an armhole, a sleeve or two nearby panels never get joined.
    """
    if slot not in ("shirt", "torso", "outer", "armor", "cuirass"):
        return pos
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    from scipy.spatial import cKDTree

    _, first, welded = np.unique(np.rint(pos*100000).astype(int), axis=0,
                                 return_index=True, return_inverse=True)
    triangles = welded[faces]
    edges = np.sort(np.concatenate([triangles[:, [0,1]], triangles[:, [1,2]],
                                    triangles[:, [2,0]]]), axis=1)
    edges, counts = np.unique(edges, axis=0, return_counts=True)
    boundary = edges[counts == 1]
    if not len(boundary):
        return pos
    ids, pairs = np.unique(boundary, return_inverse=True)
    pairs = pairs.reshape(-1, 2)
    graph = coo_matrix((np.ones(len(pairs)), (pairs[:,0], pairs[:,1])),
                       shape=(len(ids),len(ids))).tocsr()
    graph = graph + graph.T
    count, groups = connected_components(graph, directed=False)
    for group in range(count):
        candidates = np.flatnonzero(groups == group)
        points = pos[first[ids[candidates]]]
        if len(points)<10 or np.ptp(points[:,2])<.045:
            continue
        collar=(points[:,1].min()>1.37 and points[:,0].min()<-.035 and
                points[:,0].max()>.035 and np.max(np.abs(points[:,0]))<.165)
        sleeve=(points[:,1].min()>1.16 and
                (points[:,0].min()>.095 or points[:,0].max()<-.095) and
                np.ptp(points[:,0])<.23)
        if not (collar or sleeve):
            continue
        if not np.all(np.diff(graph.indptr)[candidates] == 2):
            continue
        loop = [candidates[0]]
        previous = -1
        for _ in range(len(points)-1):
            node = loop[-1]
            linked = graph.indices[graph.indptr[node]:graph.indptr[node+1]]
            nxt = linked[0] if linked[0] != previous else linked[1]
            previous = node
            loop.append(nxt)
        ring = pos[first[ids[loop]]]
        # Smooth in loop order instead of sorting by x: front and back of
        # a collar pass through the same horizontal coordinates.
        target = ring.copy()
        for _ in range(3):
            target = (.25*np.roll(target,1,axis=0) + .50*target +
                      .25*np.roll(target,-1,axis=0))
        centre = np.mean(ring,axis=0)
        if sleeve:
            # Follow the full oval of the wrist/armhole. Restore the width
            # lost during pressing so the fabric clears a moving forearm.
            spread=np.sqrt(np.mean((ring-centre)**2,axis=0))
            pressed=np.maximum(.001,np.sqrt(np.mean((target-centre)**2,axis=0)))
            recovery=np.clip(spread/pressed,1.,1.16)
            recovery[0]=1.
            target=centre+(target-centre)*recovery
        else:
            radial = target[:,[0,2]] - centre[[0,2]]
            radius = np.linalg.norm(radial,axis=1)
            radial /= np.maximum(radius[:,None],.001)
            target[:,[0,2]] += radial*.0035
            front = np.clip(radial[:,1],0,1)**1.5
            # An undershirt peeks over the bodice; a coat or shirt has its
            # own continuous opening. The back still rests against the nape.
            drop = .028 if "bodice" in item else (.014 if slot in ("outer","torso") else .006)
            target[:,1] -= front*drop
            target[:,2] += front*drop*.52
        distances, indices = cKDTree(ring).query(pos,k=3)
        falloff = np.clip(1.-distances[:,0]/.053,0,1)
        falloff = falloff*falloff*(3.-2.*falloff)
        weights = 1./np.maximum(distances,.00001)**2
        delta = ((target-ring)[indices]*weights[:,:,None]).sum(1)/weights.sum(1)[:,None]
        pos = pos + delta*falloff[:,None]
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
