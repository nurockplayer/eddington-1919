"""Bake metric oak scans and geometry-dependent wear into each board's own face islands."""

from dataclasses import dataclass
from pathlib import Path
from tempfile import TemporaryDirectory

import bpy
import numpy as np

from materials import SCANS, material

ATLAS = 2048
GUTTER = 8


@dataclass
class Board:
    obj: bpy.types.Object
    kind: str
    grain: int
    scan: tuple = ()


def read_scan(stem):
    image = bpy.data.images.load(str(SCANS / (stem + '.jpg')))
    pixels = np.empty(len(image.pixels), dtype=np.float32)
    image.pixels.foreach_get(pixels)
    width, height = image.size
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[::-1, :, :3]


def bake_image(path, pixels):
    height, width, _ = pixels.shape
    image = bpy.data.images.new(path.stem, width=width, height=height, alpha=False)
    image.pixels.foreach_set(np.ascontiguousarray(pixels[::-1]).ravel())
    image.filepath_raw = str(path)
    image.file_format = 'JPEG'
    image.save()
    bpy.data.images.remove(image)
    # Godot's JPEG decoder rejects the ICC segment written by Blender 5.3.
    jpeg = path.read_bytes()
    app2 = jpeg.index(b'ICC_PROFILE\0') - 4
    end = app2 + 2 + int.from_bytes(jpeg[app2 + 2:app2 + 4], 'big')
    path.write_bytes(jpeg[:app2] + jpeg[end:])
    image = bpy.data.images.load(str(path))
    image.pack()
    return image


def bounds(obj):
    corners = np.asarray([tuple(v.co) for v in obj.data.vertices])
    offset = np.array(obj.location + obj.parent.location)
    return corners.min(axis=0) + offset, corners.max(axis=0) + offset


def contact_boxes(obj):
    lo, hi = bounds(obj)
    if not obj.name.startswith('Rebated breech cheek'):
        return [(lo, hi)]
    # The inner tongue stops at the two rebates. Its ends come from the profile.
    y, z = (sorted(set(round(v.co[axis], 5) for v in obj.data.vertices)) for axis in (1, 2))
    shoulder = y[1] + obj.location.y
    tongue_lo, tongue_hi = lo.copy(), hi.copy()
    tongue_lo[2], tongue_hi[2] = z[1], z[-2]
    if obj.location.y < 0:
        hi[1] = tongue_lo[1] = shoulder
    else:
        lo[1] = tongue_hi[1] = shoulder
    return [(lo, hi), (tongue_lo, tongue_hi)]


def falloff(distance, width):
    t = 1 - np.clip(distance / width, 0, 1)
    return t * t * (3 - 2 * t)


def variation(p, wavelength):
    # Overlapping wavelengths break the edge polishing into irregular runs.
    x, y, z = p / wavelength
    return (np.sin(4.2*x + 1.3*y - 2.1*z)
            + .64*np.sin(3.1*y + 5.2*z - 1.7*x)
            + .37*np.sin(9.5*x - 4.6*y + 3.2*z)) / 2.01


def finish(board, xyz, points, obstacles, flange):
    lo, hi = bounds(board.obj)
    front = .5 * (lo[0] + hi[0])
    kind = board.kind
    shoulder = np.full(xyz.shape[1:], np.inf, dtype=np.float32)
    touched = shoulder.copy()
    for a, b in zip(points, np.roll(points, -1, axis=0)):
        axis = np.argmax(np.abs(b - a))
        fixed = [i for i in range(3) if i != axis]
        along = np.clip(xyz[axis], min(a[axis], b[axis]), max(a[axis], b[axis]))
        distance = np.sqrt((xyz[axis] - along)**2 + sum((xyz[i] - a[i])**2 for i in fixed))
        shoulder = np.minimum(shoulder, distance)
        at_front = 0 in fixed and a[0] <= front
        cap_edge = (axis == 1 and a[2] == hi[2]) or axis == 2
        cheek_edge = axis == 2 and abs(a[1]) > .150
        if at_front and (kind in ('rail', 'holder_top', 'grip')
                         or (kind == 'cap' and cap_edge)
                         or (kind == 'cheek' and cheek_edge)):
            touched = np.minimum(touched, distance)

    gap = np.full_like(shoulder, np.inf)
    for other_lo, other_hi in obstacles:
        delta = np.maximum(np.maximum(other_lo[:, None, None] - xyz, xyz - other_hi[:, None, None]), 0)
        gap = np.minimum(gap, np.sqrt(np.sum(delta * delta, axis=0)))
    if flange:
        x, radius, width = flange
        radial = np.hypot(xyz[1], xyz[2])
        radial_gap = np.maximum(np.maximum(radius - .039 - radial, radial - radius), 0)
        axial_gap = np.maximum(np.abs(xyz[0] - x) - width / 2, 0)
        gap = np.minimum(gap, np.hypot(axial_gap, radial_gap))

    coarse = variation(xyz, .055)
    fine = variation(xyz, .009)
    flecks = variation(xyz, .0017)
    dirt = falloff(gap, .0037 + .0013*fine + .0005*flecks)
    if flange:
        line = falloff(gap, .0045 + .0025*fine + .0011*flecks) * (.70 + .25*fine + .13*flecks)
        shade = falloff(gap, .024 + .004*coarse)
        dirt = .78*line + .22*shade
    edge = falloff(touched, .0021 + .00055*fine)
    polish = edge * np.clip(.62 + .92*fine + .35*flecks + .42*coarse, 0, 1) * (1 - dirt)
    rub = falloff(touched, .025) * (.56 + .44*coarse)
    if kind == 'panel':
        rub = falloff(np.hypot((xyz[1] - .010) * .72, xyz[2] - .047), .060)
    if kind == 'cap':
        rub = falloff(xyz[0] - lo[0], .035) * (.64 + .36*coarse)
        rub *= falloff(hi[2] - xyz[2], .009)
    if kind == 'blade':
        # The guide bears just inboard of each long edge, parallel to slide travel.
        track = np.abs(np.abs(xyz[2]) - (.079 + .0008*coarse))
        rub = falloff(track, .009) * (.84 + .16*coarse)
        polish = .32*falloff(track, .0032) * (.82 + .18*fine)
    tone = 1 + .23*coarse + .07*fine + .022*flecks + .16*rub - .20*falloff(shoulder, .024)
    if kind == 'cap':
        tone += .25*rub
    if kind == 'panel' and xyz[0, 0, 0] < front:
        # Two shallow scores below the pull, cut through the oil without exposing pale wood.
        y, z = xyz[1] - .010, xyz[2] - .040
        for shift, slope in ((-.012, -.37), (.004, .27)):
            score = falloff(np.abs(z - slope*y - shift), .00024) * falloff(np.abs(y), .018)
            tone -= .17*score
    tone *= 1 - .69*dirt
    return tone, polish, dirt, rub


def bake_boards(name, boards, contact, stem, flange):
    scans = [read_scan(stem + suffix) for suffix in ('', '_normal', '_rough')]
    surfaces = []
    for board in boards:
        obj = board.obj
        obj.data.update()
        offset = np.array(obj.location + obj.parent.location)
        for face in obj.data.polygons:
            axis = max(range(3), key=lambda i: abs(face.normal[i]))
            if board.scan:
                u, v, sx, sy = board.scan[axis]
            else:
                u = next(i for i in (board.grain, 1, 2, 0) if i != axis)
                v = next(i for i in range(3) if i not in (axis, u))
                sx, sy = 984, 12 + (face.index * 101 + len(surfaces) * 37) % 670
            points = np.array([tuple(obj.data.vertices[i].co) for i in face.vertices])
            lo, hi = points.min(axis=0), points.max(axis=0)
            if stem == 'breech_oak':
                near = (axis == 0 and face.normal.x < 0) or (
                    axis == 2 and face.normal.z > 0 and board.kind != 'sill')
                ppm = 4000 if near else 1450
            else:
                ppm = 6000 if axis == 0 and face.normal.x < 0 else 2400
            w, h = np.ceil((hi - lo)[[u, v]] * ppm).astype(int) + 2*GUTTER
            surfaces.append((h, w, board, face, points, lo, hi, offset, u, v, sx, sy, ppm))

    atlases = np.ones((3, ATLAS, ATLAS, 4), dtype=np.float32)
    open_rects = [(0, 0, ATLAS, ATLAS)]
    for h, w, board, face, points, lo, hi, offset, u, v, sx, sy, ppm in sorted(
            surfaces, key=lambda surface: -surface[0]):
        fits = [rect for rect in open_rects if rect[2] >= w and rect[3] >= h]
        if not fits:
            raise ValueError(f'{name} face atlas exceeds {ATLAS}px at {board.obj.name}')
        rect = min(fits, key=lambda rect: rect[2]*rect[3])
        open_rects.remove(rect)
        x, y, free_w, free_h = rect
        open_rects.extend([(x + w, y, free_w - w, h), (x, y + h, free_w, free_h - h)])
        a = np.clip((np.arange(w) + .5 - GUTTER) / ppm, 0, hi[u] - lo[u])
        b = np.clip((np.arange(h) + .5 - GUTTER) / ppm, 0, hi[v] - lo[v])
        xyz = np.broadcast_to((lo + offset)[:, None, None], (3, h, w)).copy()
        xyz[u] += a
        xyz[v] += b[:, None]
        obstacles = [box for obj in contact if obj != board.obj for box in contact_boxes(obj)]
        tone, polish, dirt, rub = finish(board, xyz, points + offset, obstacles, flange)

        source_ppm = 4000 if stem == 'breech_oak' else 6000
        x_px, y_px = sx + a*source_ppm, sy + b*source_ppm
        if not board.scan:
            # The longest rail continues past the crop. Fold only that short run at the boundary.
            x_px = np.minimum(x_px, 2*2027 - x_px)
        albedo, normal, roughness = (
            scan[np.ix_((y_px*scan.shape[0]/ATLAS).astype(int), (x_px*scan.shape[1]/ATLAS).astype(int))]
            for scan in scans)
        if stem == 'plate_oak':
            grade = (1.01, 1.12, 1.03) if board.kind == 'panel' else (1.04, 1.16, 1.06)
            albedo *= grade
        if board.kind == 'rebate':
            albedo *= .64
        if board.kind == 'holder_top' and face.normal.z > .5:
            albedo *= .57
        if board.grain not in (u, v):
            ring = np.hypot(xyz[u] - lo[u] - offset[u] + .037,
                            xyz[v] - lo[v] - offset[v] + .012)
            if flange:
                ring += .00016*variation(xyz, .022)
                frequency = min(8200, 2.7*ppm)
                rings = 1 + .054*np.sin(frequency*ring)
                albedo = rings[:, :, None] * np.array((.121, .111, .090))
            else:
                ring += .0014*variation(xyz, .028)
                rings = .37 + .07*np.sin(2700*ring) + .03*np.sin(5400*ring)
                albedo = rings[:, :, None] * np.array((.64, .43, .29))
            normal = (.5, .5, 1.)
        wear_color = (.14, .105, .071) if board.kind == 'cap' else (.24, .18, .122)
        colored = albedo * tone[:, :, None] + polish[:, :, None] * wear_color
        atlases[0, y:y+h, x:x+w, :3] = np.clip(colored, 0, 1)
        atlases[1, y:y+h, x:x+w, :3] = normal
        finish_map = roughness + .07*dirt[:, :, None] - .12*polish[:, :, None] - .05*rub[:, :, None]
        if board.kind == 'cap':
            rim = falloff(xyz[0] - (lo[0] + offset[0]), .004)
            rim *= falloff(hi[2] + offset[2] - xyz[2], .004)
            finish_map += (.92 - finish_map) * (.75*rim[:, :, None])
        if board.kind in ('panel', 'blade'):
            finish_map = .78 + .22*finish_map
        atlases[2, y:y+h, x:x+w, :3] = np.clip(finish_map, 0, 1)
        uv = board.obj.data.uv_layers.active.data
        for loop, point in zip(face.loop_indices, points):
            uv[loop].uv = ((x + GUTTER + (point[u] - lo[u]) * ppm) / ATLAS,
                           1 - (y + GUTTER + (point[v] - lo[v]) * ppm) / ATLAS)

    # Keep the pore maps at full density. Roughness only carries the broader finish variation.
    rough = atlases[2].reshape(ATLAS//2, 2, ATLAS//2, 2, 4).mean(axis=(1, 3))
    rough = np.round(rough * 63) / 63
    with TemporaryDirectory() as folder:
        maps = [bake_image(Path(folder) / f'{stem}_{suffix}.jpg', pixels)
                for suffix, pixels in zip(('worn', 'pores', 'finish'), (*atlases[:2], rough))]
    oak = material(name, (.08, .05, .03), 0, .86, albedo=maps[0], normal=maps[1], roughness=maps[2])
    oak.node_tree.nodes['Normal Map'].inputs['Strength'].default_value = .34
    for board in boards:
        board.obj.data.materials[0] = oak
