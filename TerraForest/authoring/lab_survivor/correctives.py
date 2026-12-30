# SPDX-License-Identifier: 0BSD
"""Offline sampling of grip.gdshader and joint.gdshader into standard morph tracks."""
import io
import json
import os
import struct
import sys

os.environ["OPENBLAS_NUM_THREADS"] = "1"
import numpy as np
from PIL import Image

UP = np.array([0., 1., 0.])
REST = np.array([0., 0., 0., 1.])


def norm(x):
    return x / np.maximum(1e-14, np.linalg.norm(x, axis=-1, keepdims=True))


def rotate(q, v):
    xyz = q[..., :3]
    return v+2*np.cross(xyz, np.cross(xyz, v)+q[..., 3:]*v)


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def wrist(v, n, params, loose):
    q, end = params[:, None, :4], params[:, None, 4:8]
    y = v[..., 1:2]
    near = smooth(-.047, .024, y)
    far = smooth(-.290, -.222, y)
    rotation = norm(np.where(y < -.14, end+(q-end)*far, q+(REST-q)*near))
    tip = rotate(rotation, v+UP*.26)
    axis = np.sign(y+.26)*rotate(norm(end+q), UP)
    tip += axis*np.maximum(0., .08*np.abs(y+.26)-(tip*axis).sum(-1, keepdims=True))
    target = np.where(y < -.14, tip-rotate(q, UP*.26), rotate(rotation, v))
    direction = rotate(rotation, n)
    if loose is not None:
        trail = np.abs(rotate(q, UP)[..., :1])
        bend = np.clip((.235-trail)*.26, -.05, .05)*loose*(y > .08)
        curl = norm(REST+bend*np.array([1., 0., 0., 0.]))
        pivot = UP*.092
        target = np.where(y > .08, pivot+rotate(curl, v-pivot), target)
        direction = np.where(y > .08, rotate(curl, n), direction)
    return target-v, direction-n


def cloth(v, n, alpha, region, params):
    q, end = params[:, None, 8:12], params[:, None, 12:16]
    y, z = v[:, 1:2], v[:, 2:]
    twist = norm(q+(end-q)*smooth(*region, y))
    drop = np.maximum(0., -(rotate(q, [0., 0., 1.])*rotate(end, UP)).sum(-1, keepdims=True))
    shoulder = smooth(-.097, .008, y)
    inward = .015*(1.-smooth(.055, .185, y))
    down = .023*(1.-smooth(.012, .093, y))
    ease = (.10*alpha-.016)*drop
    roll = .015*smooth(.008, .070, -z)*smooth(-.043, .065, y)*(1.-smooth(.065, .140, y))*drop
    shift = np.concatenate((np.zeros_like(roll), roll-inward*shoulder, ease-down*shoulder), -1)
    target = rotate(twist, v)+rotate(q, shift)*drop
    target += UP*params[:, None, 16:]*(1.-smooth(.0, .255, y))
    return target, rotate(twist, n)


class Fit:
    def __init__(self, source, blob):
        self.data, self.blob = source, blob
        self.extra = source["performance"]
        self.refs = {}
        self.output = bytearray()
        self.takes = [(k, t) for k, t in sorted(self.extra["takes"].items()) if "frames" in t]

    def array(self, ref, width=3, dtype="<f4"):
        start, size = ref
        return np.frombuffer(self.blob, dtype, size//4, start).reshape(-1, width).astype(
            np.float64 if dtype == "<f4" else int)

    def put(self, value):
        raw = value if isinstance(value, bytes) else np.asarray(value, "<f4").tobytes()
        ref = [len(self.output), len(raw)]
        self.output.extend(raw)
        return ref

    def compress(self, key, samples, solve, vertices, limit, mask=None):
        # Train on evenly spaced poses, then project and check *every* tick.
        # An uncentred basis leaves zero weights exactly at bind.
        counts = [t["frames"][1]//356 for _, t in samples]
        count = sum(counts)

        def rows(indices):
            p, n = solve(indices)
            return np.concatenate((p, .01*n), axis=2).reshape(len(indices), -1)

        indices = np.linspace(0, count-1, min(320, count), dtype=int)
        x = np.concatenate([rows(group) for group in np.array_split(indices, 5)])
        val, vec = np.linalg.eigh(x@x.T)
        keep = np.flatnonzero(val > 1e-11)[::-1][:limit]
        axes = (vec[:, keep].T@x)/np.sqrt(val[keep, None])
        # Fix eigenvector sign for deterministic packet generation.
        axes *= np.sign(axes[np.arange(len(axes)), np.abs(axes).argmax(1)])[:, None]
        # Include rare bends which a variance-only fit can discard. Pick
        # whole residual poses by the worst vertex, preserving seam copies.
        if mask is not None:
            extra = []
            for start in range(0, count, 96):
                row = rows(np.arange(start, min(start+96, count)))
                residual = row-(row@axes.T)@axes
                errors = np.abs(residual.reshape(len(row), -1, 6)[..., :3]).max(axis=(1, 2))
                extra.append(residual[np.argsort(errors)[-6:]])
            pool = np.concatenate(extra)
            for _ in range(14):
                errors = np.abs(pool.reshape(len(pool), -1, 6)[..., :3]).max(axis=(1, 2))
                if errors.max()<.00035:
                    break
                worst = pool[errors.argmax()]
                axis = norm(worst-(worst@axes.T)@axes)
                axes = np.vstack((axes, axis))
                pool -= (pool@axis)[:, None]*axis
        weights = []
        worst, total, before = 0., 0., 0.
        for start in range(0, count, 96):
            row = rows(np.arange(start, min(start+96, count)))
            w = row@axes.T
            weights.append(w)
            residual = (row-w@axes).reshape(len(row), -1, 6)[..., :3]
            error = (residual**2).sum(axis=2)
            worst = max(worst, float(error.max()))
            total += error.sum()
            before += np.square(row.reshape(len(row), -1, 6)[..., :3]).sum()
        w = np.concatenate(weights)
        gain = np.maximum(.00001, np.abs(w).max(axis=0))/.98
        w /= gain
        targets = (axes*gain[:, None]).reshape(len(gain), -1, 6)
        targets[:, :, 3:] *= 100
        if mask is not None:
            out = np.zeros((len(gain), vertices, 6))
            out[:, mask] = targets
            targets = out
        if not np.isfinite(targets).all() or not np.isfinite(w).all():
            raise ValueError("Invalid corrective "+key)
        split = np.split(w, np.cumsum(counts)[:-1])
        metrics = dict(ticks=count, modes=len(gain), maxMM=round(1000*worst**.5, 5),
                       rmsMM=round(1000*(total/(vertices*count))**.5, 5),
                       correctionMM=round(1000*(before/(vertices*count))**.5, 5))
        self.refs[key] = dict(metrics=metrics, shapes=self.put(targets),
                              weights={k:self.put(a) for (k, _), a in zip(samples, split, strict=True)})

    def arm(self, side, closed):
        samples = [(k, t) for k,t in self.takes if (t["poses"][side] in ("PowerGrip", "Slide")) == closed]
        data = self.data["hands"]
        src = data["closed" if closed else "base"]
        pos = self.array(src["v"])
        alpha = self.array(src["c"], 4)[:, 3:]
        mask = pos[:, 1] < .025
        if not closed:
            mask |= (alpha[:, 0] < 1.) & (pos[:, 1] > .07)
        loose = None if closed else 1.-alpha[mask]
        sign = [1. if side else -1., 1., 1.]
        p, n = pos[mask]*sign, norm(self.array(src["n"])[mask])*sign
        blend = [(p*0., n*0.)]
        ids, amounts, params = [], [], []
        labels = [""]
        for k, t in samples:
            label = t["poses"][side]
            if label == "Slide":
                label = "Feed"
            if label == "PowerGrip":
                label = ""
            if label not in labels:
                labels.append(label)
                shape = data["feed"] if closed else data["poses"][label]
                mirror = [-sign[0] if shape.get("left") else sign[0], 1., 1.]
                blend.append((self.array(shape["v"])[mask]*mirror-p, norm(self.array(shape["n"])[mask])*mirror-n))
            f = self.array(t["frames"], 89)
            amounts.extend(f[:, 84+side] if label in ("Feed", "Fist", "Point", "Cradle", "Support", "Pinch") else np.ones(len(f)))
            ids.extend([labels.index(label)]*len(f))
            params.append(self.array(t["joints"], 34)[:, 17*side:17*side+17])
        params, ids, amounts = np.concatenate(params), np.array(ids), np.array(amounts)[:, None, None]
        dp, dn = np.stack(blend).transpose(1, 0, 2, 3)

        def solve(i):
            v, normal = p+dp[ids[i]]*amounts[i], n+dn[ids[i]]*amounts[i]
            return wrist(v, normal, params[i], loose)

        self.compress(("Shaft" if closed else "Open")+"LR"[side], samples, solve, len(pos), 24, mask)

    def skeleton(self, samples):
        keys = np.concatenate([self.array(t["keys"], 399) for k,t in samples]).reshape(-1, 57, 7)
        count = len(keys)
        self.bind = np.zeros((57, 3))
        self.poses = np.zeros((count, 57, 3, 4))
        for i, (_, parent, *local) in enumerate(self.data["bones"]):
            rot = rotate(norm(keys[:, i, None, 3:]), np.eye(3)).transpose(0, 2, 1)
            p = np.concatenate((rot, keys[:, i, :3, None]), axis=2)
            self.bind[i] = local
            if parent >= 0:
                self.bind[i] += self.bind[parent]
                world = self.poses[:, parent]
                p = world[:, :, :3]@p
                p[:, :, 3] += world[:, :, 3]
            self.poses[:, i] = p
        self.poses[:, :, :, 3] -= np.einsum("nbij,bj->nbi", self.poses[..., :3], self.bind)

    def garment(self, key, samples, src, local, frame, params=None):
        # glTF applies morph targets before skinning. Move the desired
        # cloth point back through its original weighted pose first.
        v, n = self.array(src["v"]), norm(self.array(src["n"]))
        rest, normal = self.array(local["v"]), norm(self.array(local["n"]))
        if len(rest) != len(v) or not np.array_equal(self.array(src["i"]), self.array(local["i"])):
            raise ValueError(f"{key} lost its vertex correspondence")
        joints, weights = self.array(local["b"], 4, "<i4"), self.array(local["w"], 4)
        ids = np.unique(joints[weights>0])
        mix = np.stack([(weights*(joints == j)).sum(axis=1) for j in ids], axis=1)
        mix /= mix.sum(axis=1, keepdims=True)
        if params is not None:
            alpha = self.array(src["c"], 4)[:, 3:]

        def solve(i):
            mat = frame[i, :9].reshape(-1, 3, 3)
            rot = np.linalg.inv(mat).transpose(0, 2, 1)
            p, u = (v, n) if params is None else cloth(v, n, alpha, src["region"], params[i])
            target = p@mat+frame[i, None, 9:12]
            posed = (mix@self.poses[i][:, ids].reshape(len(i), len(ids), 12)).reshape(len(i), len(v), 3, 4)
            inv = np.linalg.inv(posed[..., :3])
            point = np.einsum("fvij,fvj->fvi", inv, target-posed[..., 3])
            direction = norm(np.einsum("fvij,fvj->fvi", inv, u@rot))
            return point-rest, direction-normal

        self.compress(key, samples, solve, len(v), 22 if params is not None else 13)

    def clothes(self):
        samples = [(k, t) for k,t in self.takes if not k.startswith("FP_")]
        self.skeleton(samples)
        frame = np.concatenate([self.array(t["coat"], 12) for _, t in samples])
        for slot, src in enumerate(self.extra["vest"]):
            key = "Torso_"+str(slot)
            self.garment(key, samples, src, self.data["surfaces"][key], frame)
        for side, tag in enumerate("LR"):
            src = self.extra["sleeves"][tag]
            key = "UpperArm"+tag+"_0"
            params = np.concatenate([self.array(t["joints"], 34) for _, t in samples])[:, 17*side:17*side+17]
            f = np.concatenate([self.array(t["frames"], 89) for _, t in samples])[:, 36*side:36*side+12]
            self.garment(key, samples, src, self.data["surfaces"][key], f, params)
            fp = [(k,t) for k,t in self.takes if k.startswith("FP_")]
            inputs = np.concatenate([self.array(t["joints"], 34) for _, t in fp])[:, 17*side:17*side+17]
            v, n, alpha = self.array(src["v"]), norm(self.array(src["n"])), self.array(src["c"], 4)[:, 3:]

            def solve(i):
                p, u = cloth(v, n, alpha, src["region"], inputs[i])
                return p-v, u-n

            self.compress("ViewSleeve"+tag, fp, solve, len(v), 17)

    def atlas(self, kind, skin):
        """Independent padded triangles keep overlapping finger charts separate."""
        src = self.data["hands"][kind]
        tri = self.array(src["i"], 3, "<i4")
        chart = self.array(src["uv2"], 2)
        tint = self.array(src["c"], 4)[:, :3]
        tint[chart[:, 0]<0] = .85
        gain = np.floor(np.abs(chart))/255.
        attrs = np.column_stack((self.array(src["uv"], 2), np.abs(chart)%1.,
                                 tint*gain[:, :1], gain[:, 1], chart[:, 1]<0))
        start, size = self.data["palm"]
        palm = linear(self.blob[start:start+size])
        edge = 18
        span = int(np.ceil(np.sqrt(len(tri))))
        dim = span*edge
        paint = np.zeros((dim, dim, 3), np.uint8)
        surface = np.zeros_like(paint)
        origin = np.stack((np.arange(len(tri))%span, np.arange(len(tri))//span), axis=1)*edge
        local = np.array([[2,2],[edge-3,2],[2,edge-3]])
        uv = (origin[:, None]+local+.5)/dim
        grid = np.indices((edge, edge))[::-1].reshape(2, -1).T
        x,y = np.clip((grid-2)/(edge-5), 0., 1.).T
        mix = np.stack([np.maximum(0., 1.-x-y), x, y], axis=1)
        mix /= mix.sum(axis=1, keepdims=True)
        for j in range(0, len(tri), 128):
            a = mix@attrs[tri[j:j+128]]
            colour = sample(skin, a[..., :2])
            inside = sample(palm, a[..., 2:4])*[.87,.86,.75]
            colour = (colour+(inside-colour)*a[..., 7:8])*a[..., 4:7]
            srgb = np.where(colour<=.0031308, 12.92*colour, 1.055*np.maximum(0.,colour)**(1/2.4)-.055)
            xx, yy = (grid+origin[j:j+128, None]).transpose(2, 0, 1)
            paint[yy, xx] = np.rint(255*np.clip(srgb, 0., 1.))
            surface[yy, xx, 1] = np.rint(255*(.61-.145*a[..., 8]))
        self.refs[kind] = dict(uv=self.put(uv), colour=self.put(png(paint)), surface=self.put(png(surface)))


def png(rgb):
    stream = io.BytesIO()
    Image.fromarray(rgb).save(stream, format="PNG")
    return stream.getvalue()


def linear(raw):
    a = np.asarray(Image.open(io.BytesIO(raw)).convert("RGB"))/255.
    return np.where(a <= .04045, a/12.92, ((a+.055)/1.055)**2.4)


def sample(tex, uv):
    h,w,_ = tex.shape
    p = uv*[w,h]-.5
    x,y = np.floor(p).astype(int).transpose(2, 0, 1)
    a,b = (p%1.)[..., :1], (p%1.)[..., 1:]
    return ((1.-b)*((1.-a)*tex[y%h,x%w]+a*tex[y%h,(x+1)%w])
            +b*((1.-a)*tex[(y+1)%h,x%w]+a*tex[(y+1)%h,(x+1)%w]))


if __name__ == "__main__":
    from pack_survivor import block
    job = Fit(json.loads(block()), block())
    texture = linear(block())
    job.clothes()
    for closed in [False, True]:
        job.atlas("closed" if closed else "base", texture)
        for side in range(2):
            job.arm(side, closed)
    header = json.dumps(job.refs, sort_keys=True, allow_nan=False).encode()
    sys.stdout.buffer.write(struct.pack("<I", len(header))+header+job.output)
