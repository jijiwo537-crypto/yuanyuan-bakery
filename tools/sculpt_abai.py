"""Builds 阿白, a cute shoebill, from its skeleton outwards.

Anatomy first (side view, +z forward, y up), following a real shoebill
(Balaeniceps rex), then pushed a little towards a plush toy (head and eyes
a bit larger, legs a bit shorter):

  * Legs. What looks like a backward knee is the ankle (intertarsal joint).
    The femur and knee are hidden inside the body; the tibiotarsus runs down
    and BACK from the knee to the ankle, its upper part feathered
    ("trousers"); the bare tarsometatarsus runs down and slightly FORWARD to
    the foot. Four very long toes: three forward, the hallux pointing back,
    all on the ground.
  * Body. A forward-tilted oval around the spine (pelvis behind and lower,
    shoulders in front and higher), with the breast over the keel.
  * Neck. Thick and short, an S-curve: back from the shoulders, then up and
    forward to the skull.
  * Skull. Large and round with the occipital crest (a short tuft) at the
    back; eyes on the sides, set high and forward under a brow ridge.
  * Beak. Hinged at the skull, very broad and deep (the "shoe"), with a
    central keel (culmen) ending in a hooked nail; it angles down so it can
    rest on the breast.
  * Wings. Folded in a Z: humerus back from the shoulder, forearm forward to
    the wrist (the bend sits high at the front of the folded wing), hand and
    primaries back along the body, their tips crossing above the short tail.

Each soft volume is attached to a bone segment (radius per end), so the
shape follows the skeleton instead of being pushed around by hand.

Outputs assets/models/abai_body.glb, abai_leg.glb (lower tibia, ankle,
tarsus and foot; origin on the floor under the ankle), abai_skeleton.json
(joints, for the game's eye/leg placement) and docs/abai_skeleton.png.
Run: python3 tools/sculpt_abai.py
"""
import json
import numpy as np
from skimage import measure
import trimesh
import fast_simplification

V = np.array

# ---------------------------------------------------------------- skeleton
J = {
    # leg (right side, x > 0; mirrored for the left)
    'hip': V([0.15, 0.98, -0.1]),
    'knee': V([0.18, 0.86, 0.07]),
    'ankle': V([0.17, 0.46, -0.07]),
    'foot': V([0.17, 0.05, 0.02]),
    # spine
    'pelvis': V([0.0, 0.96, -0.2]),
    'mid': V([0.0, 1.06, -0.02]),
    'shoulder': V([0.0, 1.24, 0.1]),
    'keel': V([0.0, 0.98, 0.16]),
    'tail_base': V([0.0, 0.86, -0.34]),
    'tail_tip': V([0.0, 0.66, -0.48]),
    # neck S-curve to the skull
    'c1': V([0.0, 1.32, 0.04]),
    'c2': V([0.0, 1.42, 0.0]),
    'c3': V([0.0, 1.52, 0.04]),
    'skull': V([0.0, 1.66, 0.07]),
    'occiput': V([0.0, 1.74, -0.12]),
    'beak_hinge': V([0.0, 1.6, 0.26]),
    'eye': V([0.17, 1.7, 0.2]),
    # folded wing (right)
    'w_shoulder': V([0.2, 1.24, 0.06]),
    'elbow': V([0.27, 1.02, -0.16]),
    'wrist': V([0.3, 1.2, 0.04]),
    'w_tip': V([0.14, 0.76, -0.46]),
}
BEAK_ANGLE = 0.62   # radians below horizontal
BEAK_LEN = 0.62
SKULL_R = (0.255, 0.24, 0.26)


def mirror(p):
    return p * V([-1, 1, 1])


def rot(axis, a):
    c, s = np.cos(a), np.sin(a)
    if axis == 'x': return V([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == 'y': return V([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return V([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def ellipsoid(p, c, r, R=None):
    q = p - c
    if R is not None: q = q @ R
    r = V(r)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def bone(p, a, b, ra, rb):
    """Soft volume around a bone segment a->b (round cone)."""
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    d = np.linalg.norm(p - (a + t[..., None] * ab), axis=-1)
    return d - (ra + (rb - ra) * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def plush(p, amp):
    """Very fine, low plush nap (kept subtle so the surface stays clean)."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    return amp * np.sin(x * 140 + np.sin(z * 90)) * np.sin(y * 150 + np.sin(x * 70)) * np.sin(z * 130)


def beak_frame():
    R = rot('x', BEAK_ANGLE)
    return R, R @ V([0, 0, 1])


# ---------------------------------------------------------------- volumes
def wing(p, side):
    """Folded wing following humerus, forearm and hand."""
    m = (lambda v: v) if side > 0 else mirror
    sh, el, wr, tip = m(J['w_shoulder']), m(J['elbow']), m(J['wrist']), m(J['w_tip'])
    # Coverts over the arm bones: a flat pad spanning shoulder-elbow-wrist.
    arm = smin(bone(p, sh + V([side*0.03,0,0]), el + V([side*0.06,0,0]), 0.085, 0.08), bone(p, el + V([side*0.06,0,0]), wr + V([side*0.04,0,0]), 0.08, 0.085), 0.08)
    # Primaries from the wrist back to the tip, a flat blade lying on the body.
    mid = (wr + tip) * 0.5
    axis = tip - wr
    L = np.linalg.norm(axis)
    yaw = np.arctan2(axis[0], axis[2])
    pitch = -np.arcsin(axis[1] / L)
    R = rot('y', yaw) @ rot('x', pitch)
    blade = ellipsoid(p, mid + V([side * 0.075, 0, 0]), (0.075, 0.23, L * 0.56), R @ rot('z', side * 0.4))
    return smin(arm, blade, 0.1)


def body_sdf(p):
    """Returns (distance, region): 0 fur, 1 wing, 2 beak, 3 nail, 4 breast."""
    # Torso around the spine, breast over the keel.
    torso = smin(bone(p, J['pelvis'], J['mid'], 0.25, 0.34), bone(p, J['mid'], J['shoulder'], 0.35, 0.26), 0.1)
    breast = ellipsoid(p, J['keel'], (0.3, 0.32, 0.24))
    d = smin(torso, breast, 0.1)
    tail = bone(p, J['tail_base'], J['tail_tip'], 0.12, 0.05)
    d = smin(d, tail, 0.08)
    # Feathered thighs ("trousers") over the upper tibiotarsus.
    for s in (1, -1):
        m = (lambda v: v) if s > 0 else mirror
        thigh = bone(p, m(J['knee']), m(J['knee'] + (J['ankle'] - J['knee']) * 0.45), 0.12, 0.075)
        d = smin(d, thigh, 0.08)
    # Thick S-shaped neck.
    neck = smin(bone(p, J['shoulder'], J['c1'], 0.24, 0.2), bone(p, J['c1'], J['c2'], 0.2, 0.18), 0.06)
    neck = smin(neck, bone(p, J['c2'], J['c3'], 0.18, 0.18), 0.06)
    d = smin(d, neck, 0.1)
    # Big round skull with brow ridges and the occipital crest.
    skull = ellipsoid(p, J['skull'], SKULL_R)
    d = smin(d, skull, 0.1)
    for s in (1, -1):
        e = J['eye'] if s > 0 else mirror(J['eye'])
        brow = ellipsoid(p, e + V([0, 0.055, 0.0]), (0.075, 0.025, 0.06), rot('y', s * 0.6))
        d = smin(d, brow, 0.03)
    crest = 9.0
    tufts = [(0.0, -0.6, 0.0, 0.24), (0.07, -0.8, -0.45, 0.19), (-0.07, -0.8, 0.45, 0.19),
             (0.0, -1.1, 0.1, 0.21), (0.03, -0.35, -0.2, 0.16), (-0.04, -0.45, 0.25, 0.15)]
    for i, (x, ax, az, L) in enumerate(tufts):
        R = rot('x', ax) @ rot('z', az)
        up = R @ V([0, 1, 0])
        c = J['occiput'] + V([x, 0, 0]) + up * L * 0.55
        e = ellipsoid(p, c, (0.038, L, 0.06), R)
        crest = smin(crest, e, 0.03) if i else e
    d = smin(d, crest, 0.04)
    d = d + plush(p, 0.0012)
    # Folded wings lie on the body with a soft crease.
    w = np.minimum(wing(p, 1), wing(p, -1)) + plush(p, 0.0008)
    fur = smin(d, w, 0.012)
    # Beak: the shoe. Broad, deep at the hinge, culmen keel, hooked nail.
    R, fwd = beak_frame()
    hinge = J['beak_hinge']
    tip = hinge + fwd * BEAK_LEN
    # One continuous tapered hull in the beak's own frame (no stacked
    # pieces, so the top line runs smoothly from the forehead to the nail):
    # broad and deep at the hinge, the culmen gently arched, rounded tip.
    q = (p - hinge) @ R
    L = BEAK_LEN
    zc = np.clip(q[..., 2], 0, L)
    t = zc / L
    w = 0.19 * (1.0 - 0.3 * t * t)
    h = 0.21 * (1.0 - 0.5 * t)
    yc = 0.03 * np.sin(np.pi * t) - 0.03 * t * t
    rr = np.sqrt((q[..., 0] / w) ** 2 + ((q[..., 1] - yc) / h) ** 2 + ((q[..., 2] - zc) / np.minimum(w, h)) ** 2)
    beak = (rr - 1.0) * np.minimum(w, h)
    nail = bone(p, tip + (R @ V([0, 0.035, -0.07])), tip + (R @ V([0, -0.06, 0.0])), 0.03, 0.017)
    beak_all = smin(beak, nail, 0.035)
    dist = smin(fur, beak_all, 0.02)
    region = np.zeros(p.shape[:-1], dtype=np.int32)
    region = np.where(w < d - 0.002, 1, region)
    region = np.where(beak_all < fur, 2, region)
    region = np.where((nail < beak + 0.01) & (beak_all < fur), 3, region)
    region = np.where((region == 0) & (ellipsoid(p, J['keel'] + V([0, 0.02, 0.08]), (0.2, 0.26, 0.18)) < 0.02), 4, region)
    return dist, region


def leg_sdf(p):
    """Lower tibiotarsus, ankle, tarsometatarsus and the four toes.
    Local space: origin on the floor below the ankle."""
    o = V([J['ankle'][0], 0, J['ankle'][2]])
    knee = J['knee'] - o
    ankle = J['ankle'] - o
    foot = J['foot'] - o
    upper = knee + (ankle - knee) * 0.35   # hidden in the feathered thigh
    tibia = bone(p, upper, ankle, 0.05, 0.045)
    joint = ellipsoid(p, ankle, (0.055, 0.06, 0.055))
    tarsus = bone(p, ankle, foot + V([0, 0.03, 0]), 0.043, 0.04)
    d = smin(smin(tibia, joint, 0.03), tarsus, 0.03)
    base = foot
    pad = ellipsoid(p, base, (0.06, 0.04, 0.06))
    d = smin(d, pad, 0.04)
    # Three long forward toes and the hallux pointing back.
    for a, L in ((-0.5, 0.24), (0.0, 0.28), (0.5, 0.24), (np.pi, 0.13)):
        dirv = V([np.sin(a), 0, np.cos(a)])
        end = base + dirv * L + V([0, -0.012, 0])
        toe = bone(p, base, end, 0.032, 0.024)
        knuckle = ellipsoid(p, base + dirv * L * 0.55, (0.034, 0.03, 0.04))
        d = smin(d, smin(toe, knuckle, 0.02), 0.03)
    d = d + plush(p, 0.0008)
    d = np.maximum(d, -p[..., 1])   # flat on the floor
    return d


# ---------------------------------------------------------------- meshing
def mesh_field(fn, lo, hi, step, chunk=40):
    lo, hi = V(lo), V(hi)
    xs, ys, zs = (np.arange(lo[i], hi[i], step) for i in range(3))
    vol = np.zeros((len(xs), len(ys), len(zs)), dtype=np.float32)
    for i in range(0, len(xs), chunk):
        X, Y, Z = np.meshgrid(xs[i:i + chunk], ys, zs, indexing='ij')
        r = fn(np.stack([X, Y, Z], -1))
        vol[i:i + chunk] = r[0] if isinstance(r, tuple) else r
    verts, faces, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step, step, step))
    return verts + lo, faces


def decimate(v, f, target):
    if len(f) <= target: return v, f
    return fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), 1.0 - target / len(f))


def colours_body(v):
    _, region = body_sdf(v[None])
    region = region[0]
    col = np.tile(V([0.64, 0.655, 0.7]), (len(v), 1))
    col[region == 1] = V([0.57, 0.59, 0.64])
    # Primaries a shade darker towards the tips.
    tipk = np.clip((0.95 - v[:, 1]) / 0.3, 0, 1)
    col[region == 1] *= (1.0 - 0.1 * tipk[region == 1])[:, None]
    col[region == 4] = V([0.71, 0.72, 0.76])
    bk = region == 2
    col[bk] = V([0.87, 0.76, 0.7])
    fr = (np.sin(v[:, 0] * 190) * np.sin(v[:, 1] * 170 + 2) * np.sin(v[:, 2] * 210 + 1)) > 0.74
    col[bk & fr] = V([0.62, 0.54, 0.52])
    col[region == 3] = V([0.76, 0.62, 0.58])
    return np.clip(col, 0, 1)


def export(v, f, col, path):
    m = trimesh.Trimesh(vertices=v, faces=f, process=False)
    if m.is_watertight: m.fix_normals()
    rgba = np.concatenate([col, np.ones((len(col), 1))], 1)
    m.visual.vertex_colors = (rgba * 255).astype(np.uint8)
    m.export(path)
    print(path, len(v), 'verts', len(f), 'tris')


def eye_spot():
    d = J['eye'] - J['skull']
    d /= np.linalg.norm(d)
    for t in np.arange(0.0, 0.5, 0.002):
        q = J['skull'] + d * t
        if body_sdf(q[None, None])[0][0, 0] > 0: return q, d
    return J['eye'], d


def skeleton_diagram(v_body, leg_v, path):
    """Side view: silhouette of the sculpt with the skeleton drawn over it."""
    from PIL import Image, ImageDraw
    W, H, S = 900, 1000, 430.0
    img = Image.new('RGB', (W, H), (247, 240, 228))
    g = ImageDraw.Draw(img)
    to = lambda q: (W * 0.42 + q[2] * S, H - 60 - q[1] * S)
    for q in v_body[::2]:
        x, y = to(q); g.point((x, y), fill=(190, 195, 206))
    for q in leg_v:
        x, y = to(q + V([0, 0, J['ankle'][2]])); g.point((x, y), fill=(170, 176, 190))
    red, blue = (214, 74, 84), (60, 96, 170)
    R, fwd = beak_frame()
    J2 = dict(J, beak_tip=J['beak_hinge'] + fwd * BEAK_LEN)
    chains = [['pelvis', 'mid', 'shoulder', 'c1', 'c2', 'c3', 'skull'], ['pelvis', 'tail_base', 'tail_tip'],
              ['hip', 'knee', 'ankle', 'foot'], ['skull', 'beak_hinge', 'beak_tip'],
              ['w_shoulder', 'elbow', 'wrist', 'w_tip']]
    for ch in chains:
        col = blue if ch[0] == 'w_shoulder' else red
        g.line([to(J2[k]) for k in ch], fill=col, width=4)
        for k in ch:
            x, y = to(J2[k]); g.ellipse((x - 6, y - 6, x + 6, y + 6), fill=col)
    for L in (0.28, -0.13):
        g.line([to(J['foot']), to(J['foot'] + V([0, 0, L]))], fill=red, width=4)
    for k in ['knee', 'ankle', 'skull', 'wrist', 'elbow', 'pelvis', 'beak_tip', 'shoulder']:
        x, y = to(J2[k]); g.text((x + 9, y - 6), k, fill=(60, 50, 50))
    img.save(path)
    print(path)


if __name__ == '__main__':
    import sys
    step = float(sys.argv[1]) if len(sys.argv) > 1 else 0.0085
    v, f = mesh_field(body_sdf, (-0.55, 0.4, -0.65), (0.55, 2.05, 0.95), step)
    v, f = decimate(v, f, 26000)
    export(v, f, colours_body(v), 'assets/models/abai_body.glb')
    lv, lf = mesh_field(leg_sdf, (-0.25, -0.01, -0.25), (0.25, 0.75, 0.45), step * 0.7)
    lv, lf = decimate(lv, lf, 5000)
    export(lv, lf, np.tile(V([0.5, 0.515, 0.56]), (len(lv), 1)), 'assets/models/abai_leg.glb')
    eye, n = eye_spot()
    meta = {'eye': [round(float(x), 4) for x in eye], 'eye_dir': [round(float(x), 4) for x in n],
            'ankle': [round(float(x), 4) for x in J['ankle']]}
    json.dump(meta, open('assets/models/abai_skeleton.json', 'w'), indent=1)
    print(meta)
    skeleton_diagram(v, lv, 'docs/abai_skeleton.png')
