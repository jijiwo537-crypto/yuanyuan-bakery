"""Sculpts 阿白 (shoebill plush) as signed-distance fields and meshes them.

Everything is blended into seamless surfaces (smooth unions), like clay,
instead of separate primitives. Output: assets/models/abai_body.glb and
abai_leg.glb (one leg + foot, origin at the ankle on the floor, mirrored in
the game). Vertex colours carry the fur / beak / freckle paint.

Units: metres-ish, y up, +z forward. Height about 2.0 before game scaling.
Run: python3 tools/sculpt_abai.py
"""
import numpy as np
from skimage import measure
import trimesh
import fast_simplification

V = np.array


def rot(axis, a):
    c, s = np.cos(a), np.sin(a)
    if axis == 'x': return V([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == 'y': return V([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return V([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def ellipsoid(p, c, r, R=None):
    q = p - c
    if R is not None: q = q @ R  # rows are points; R maps world->local via transpose trick
    r = V(r)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def round_cone(p, a, b, ra, rb, xscale=1.0):
    q = p.copy()
    q[..., 0] /= xscale
    ab = b - a
    t = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
    d = np.linalg.norm(q - (a + t[..., None] * ab), axis=-1)
    return d - (ra + (rb - ra) * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def fuzz(p, amp):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    n = (np.sin(x * 61 + np.sin(y * 37)) * np.sin(y * 53 + 1.3) * np.sin(z * 47 + np.sin(x * 29))
         + 0.5 * np.sin(x * 131 + y * 97) * np.sin(z * 113 - y * 71))
    return amp * n


HEAD = V([0.0, 1.62, 0.03])
HEAD_R = (0.27, 0.26, 0.28)


def feathers(p, side):
    """Folded wing: three overlapping rows of long soft feathers."""
    d = np.full(p.shape[:-1], 9.0)
    ids = np.zeros(p.shape[:-1])
    n = 0
    for row in range(4):
        for col in range(5):
            n += 1
            y = 1.22 - row * 0.15 - col * 0.025
            z = 0.12 - col * 0.11 - row * 0.03
            # Sit on the body's side, a little proud of it.
            ry = 0.4 - abs(y - 0.98) * 0.5
            x = side * (ry + 0.005 + row * 0.008)
            R = rot('x', -0.35 - col * 0.06) @ rot('z', side * (0.1 + row * 0.05))
            e = ellipsoid(p, V([x, y - 0.14, z - 0.03]), (0.045, 0.2 + row * 0.03, 0.085), R)
            m = e < d
            ids = np.where(m, n, ids)
            d = smin(d, e, 0.012) if n > 1 else e
    return d, ids


def body_sdf(p):
    """Returns (distance, region) ; region 0 fur, 1 feather, 2 beak, 3 nail, 4 belly."""
    body = ellipsoid(p, V([0, 0.97, -0.01]), (0.4, 0.47, 0.34))
    chest = ellipsoid(p, V([0, 1.05, 0.1]), (0.32, 0.38, 0.26))
    neck = round_cone(p, V([0, 1.2, 0.0]), V([0, 1.5, 0.02]), 0.27, 0.21)
    head = ellipsoid(p, HEAD, HEAD_R)
    d = smin(body, chest, 0.08)
    d = smin(d, neck, 0.12)
    d = smin(d, head, 0.1)
    # Heavy brow ridges over the eyes.
    for s in (-1, 1):
        brow = ellipsoid(p, HEAD + V([s * 0.16, 0.085, 0.17]), (0.1, 0.035, 0.07), rot('y', s * 0.55) @ rot('z', -s * 0.25))
        d = smin(d, brow, 0.035)
        # Soft cheek fluff below the eyes.
        cheek = ellipsoid(p, HEAD + V([s * 0.15, -0.09, 0.12]), (0.1, 0.09, 0.09))
        d = smin(d, cheek, 0.05)
    # Crest: wispy feathers swept up and back off the crown.
    crest = 9.0
    for i, (x, y, z, ax, az, L) in enumerate([
            (-0.023, 0.240, 0.050, -0.429, -0.126, 0.230),
            (-0.088, 0.232, 0.033, -0.386, -0.604, 0.254),
            (0.089, 0.224, 0.017, -0.569, -0.436, 0.217),
            (0.025, 0.216, 0.000, -0.469, -0.194, 0.185),
            (0.004, 0.208, -0.017, -0.603, 0.198, 0.244),
            (0.046, 0.200, -0.033, -0.665, -0.606, 0.229),
            (0.066, 0.192, -0.050, -0.850, -0.639, 0.217),
            (0.039, 0.184, -0.067, -0.798, 0.209, 0.262),
            (-0.010, 0.176, -0.083, -0.968, 0.131, 0.264),
            (-0.066, 0.168, -0.100, -0.896, -0.573, 0.192),
            (0.023, 0.160, -0.117, -0.944, -0.234, 0.200),
            (-0.027, 0.152, -0.133, -1.154, -0.284, 0.229),
            (0.033, 0.144, -0.150, -1.205, 0.234, 0.263),
            (0.031, 0.136, -0.167, -1.196, 0.321, 0.186),
            (0.073, 0.128, -0.183, -1.268, 0.295, 0.227),
            (0.060, 0.120, -0.200, -1.386, -0.459, 0.227)]):
        R = rot('x', ax) @ rot('z', az)
        # Tip offset along the feather's own up axis.
        up = (R @ V([0, 1, 0]))
        c = HEAD + V([x, y, z]) + up * L * 0.55
        e = ellipsoid(p, c, (0.02, L, 0.05), R)
        crest = smin(crest, e, 0.02) if i else e
    d = smin(d, crest, 0.04)
    # Folded wings with layered feathers.
    wing_d = 9.0
    wid = np.zeros(p.shape[:-1])
    for s in (-1, 1):
        wd, ids = feathers(p, s)
        wid = np.where(wd < wing_d, ids, wid)
        wing_d = np.minimum(wing_d, wd)
    # Tail feathers at the back, under the wings.
    for k in (-1, 0, 1):
        t = ellipsoid(p, V([k * 0.07, 0.55, -0.3]), (0.05, 0.16, 0.06), rot('x', 0.5) @ rot('z', k * 0.2))
        wing_d = smin(wing_d, t, 0.02)
    d = d + fuzz(p, 0.004)
    wing_d = wing_d + fuzz(p, 0.003)
    fur = smin(d, wing_d, 0.025)
    # The beak: a broad, deep clog hanging forward and down, with a keel.
    # Long axis tilted ~55 degrees down from forward; deep and broad at the
    # base, tapering to a rounded tip with a hooked nail.
    ang = 0.72
    R = rot('x', ang)
    fwd = R @ V([0, 0, 1])
    base = HEAD + V([0, -0.01, 0.17])
    tip = base + fwd * 0.7
    beak = ellipsoid(p, base + fwd * 0.24, (0.15, 0.16, 0.34), R)
    front = ellipsoid(p, base + fwd * 0.5, (0.105, 0.09, 0.21), R)
    beak = smin(beak, front, 0.06)
    keel = ellipsoid(p, base + fwd * 0.34 + (R @ V([0, 0.11, 0])), (0.04, 0.05, 0.36), R)
    beak = smin(beak, keel, 0.05)
    nail = round_cone(p, tip + (R @ V([0, 0.07, -0.02])), tip + (R @ V([0, -0.04, 0.03])), 0.035, 0.016)
    beak_all = smin(beak, nail, 0.02)
    dist = smin(fur, beak_all, 0.015)
    region = np.zeros(p.shape[:-1], dtype=np.int32)
    region = np.where(wing_d < d - 0.002, 1, region)
    region = np.where(beak_all < fur, 2, region)
    region = np.where((nail < beak + 0.01) & (beak_all < fur), 3, region)
    belly = ellipsoid(p, V([0, 0.98, 0.2]), (0.22, 0.34, 0.2))
    region = np.where((region == 0) & (belly < 0.02), 4, region)
    return dist, region, wid


def leg_sdf(p):
    """One leg and foot, ankle at origin on the floor, toes towards +z."""
    leg = round_cone(p, V([0, 0.08, -0.02]), V([0, 0.72, -0.01]), 0.075, 0.065)
    pad = ellipsoid(p, V([0, 0.05, 0.02]), (0.11, 0.06, 0.1))
    d = smin(leg, pad, 0.05)
    for a in (-0.42, 0.0, 0.42):
        dirv = V([np.sin(a), 0, np.cos(a)])
        toe = round_cone(p, V([0, 0.05, 0.03]), V([0, 0.045, 0.03]) + dirv * 0.2, 0.055, 0.058)
        knob = ellipsoid(p, V([0, 0.05, 0.03]) + dirv * 0.21, (0.06, 0.05, 0.06))
        d = smin(d, smin(toe, knob, 0.02), 0.03)
    heel = ellipsoid(p, V([0, 0.045, -0.08]), (0.06, 0.045, 0.07))
    d = smin(d, heel, 0.03)
    d = d + fuzz(p * 1.3, 0.004)
    d = np.maximum(d, -p[..., 1])  # flat sole
    return d


def mesh_field(fn, lo, hi, step, chunk=40):
    lo, hi = V(lo), V(hi)
    xs = np.arange(lo[0], hi[0], step)
    ys = np.arange(lo[1], hi[1], step)
    zs = np.arange(lo[2], hi[2], step)
    vol = np.zeros((len(xs), len(ys), len(zs)), dtype=np.float32)
    for i in range(0, len(xs), chunk):
        X, Y, Z = np.meshgrid(xs[i:i + chunk], ys, zs, indexing='ij')
        P = np.stack([X, Y, Z], -1)
        r = fn(P)
        vol[i:i + chunk] = r[0] if isinstance(r, tuple) else r
    verts, faces, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step, step, step))
    verts += lo
    return verts, faces[:, ::-1]


def decimate(v, f, target):
    if len(f) <= target: return v, f
    v2, f2 = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), 1.0 - target / len(f))
    return v2, f2


def colours_body(v):
    d, region, wid = body_sdf(v[None])
    region, wid = region[0], wid[0]
    fur = V([0.63, 0.645, 0.69])
    col = np.tile(fur, (len(v), 1))
    shade = 0.03 * np.sin(v[:, 1] * 40 + v[:, 0] * 23) * np.sin(v[:, 2] * 31)
    col += shade[:, None]
    fe = region == 1
    tone = 0.94 + 0.05 * np.sin(wid * 2.3)
    col[fe] = V([0.56, 0.58, 0.63]) * tone[fe, None]
    col[region == 4] = V([0.69, 0.70, 0.74])
    bk = region == 2
    peach = V([0.86, 0.74, 0.69])
    col[bk] = peach
    # Dark freckles towards the beak's upper surface and tip.
    fr = (np.sin(v[:, 0] * 190) * np.sin(v[:, 1] * 170 + 2) * np.sin(v[:, 2] * 210 + 1)) > 0.55
    col[bk & fr] = V([0.5, 0.44, 0.44])
    col[region == 3] = V([0.55, 0.47, 0.46])
    # Darker crest tips.
    crest = (v[:, 1] > HEAD[1] + 0.2) & (region == 0)
    col[crest] *= 0.92
    return np.clip(col, 0, 1)


def export(v, f, col, path):
    m = trimesh.Trimesh(vertices=v, faces=f, process=False)
    m.fix_normals()
    rgba = np.concatenate([col, np.ones((len(col), 1))], 1)
    m.visual.vertex_colors = (rgba * 255).astype(np.uint8)
    m.export(path)
    print(path, len(v), 'verts', len(f), 'tris')


def eye_spot(side):
    d = V([side * 0.62, 0.1, 0.78]); d /= np.linalg.norm(d)
    c = HEAD + V([0, 0.02, 0.0])
    for t in np.arange(0.0, 0.5, 0.002):
        q = c + d * t
        if body_sdf(q[None, None])[0][0, 0] > 0: return q, d
    return c, d


if __name__ == '__main__':
    print('eye', eye_spot(1))
    import sys
    step = float(sys.argv[1]) if len(sys.argv) > 1 else 0.009
    v, f = mesh_field(body_sdf, (-0.55, 0.3, -0.55), (0.55, 2.0, 0.85), step)
    v, f = decimate(v, f, 26000)
    export(v, f, colours_body(v), 'assets/models/abai_body.glb')
    lv, lf = mesh_field(leg_sdf, (-0.3, -0.01, -0.2), (0.3, 0.8, 0.35), step * 0.7)
    lv, lf = decimate(lv, lf, 5000)
    lc = np.tile(V([0.6, 0.615, 0.66]), (len(lv), 1))
    lc += 0.025 * (np.sin(lv[:, 0] * 90) * np.sin(lv[:, 1] * 80) * np.sin(lv[:, 2] * 70))[:, None]
    export(lv, lf, np.clip(lc, 0, 1), 'assets/models/abai_leg.glb')
