"""Takes the bead off the ribbon R (owner, Dec 18: "remove the ball from the icon").

The bead sits where two edges of the ribbon meet, so taking it off means rebuilding a
short stretch of that edge, the background its glow lit, and the bit of ribbon it hid.
refresh.py calls `remove_bead` on each icon (day, night, tinted) after the background
and salmon are swapped, so every size, the Mac icon and the opening letter lose it too.

1. The edge. In each column clear of the bead: the strongest step from background to
   ribbon, to a fraction of a pixel. Under the bead: a smooth curve (cubic Hermite) that
   meets the edges on either side at their height and slope.
2. The background above the edge, out to where the glow fades: the smoothest surface that
   meets the untouched background around it (a Laplace solve, Perez et al., "Poisson
   Image Editing", SIGGRAPH 2003, without the guide field). The edge is a wall, so no
   ribbon colour leaks up.
3. The ribbon the bead hid: each pixel takes the ribbon at the same depth below the edge
   from the columns just clear of the bead on either side, mixed by distance, so the
   ribbon's lit lip carries through instead of being smoothed away.
4. Pixels the edge runs through keep their ribbon share; only their background share is
   swapped, so the edge stays as smooth as it was drawn.
5. The paper's grain added back where pixels were rebuilt, at the strength measured in
   clean background (about half a level in 255).
"""
import numpy as np
import scipy.sparse as sp
import scipy.sparse.linalg as spl

BX, BY, BR = 499.3, 476.9, 26.7     # the bead: fitted to its outline in the night icon
X0, Y0, N = 330, 300, 360           # the window that's worked on


def _column_edges(a, colour, xa, xb):
    s = a if colour else a.mean(axis=2, keepdims=True)
    xs, ys = [], []
    for x in range(X0 + 2, X0 + N - 2):
        if xa < x < xb:
            continue
        guess = -0.29 * x + 643
        lo, hi = int(guess - 14) - Y0, int(guess + 14) - Y0
        dx = x + 0.5 - BX
        if abs(dx) < BR + 2:            # start below the bead where it hangs over the column
            lo = max(lo, int(BY + np.sqrt((BR + 2) ** 2 - dx * dx)) + 2 - Y0)
        col = s[lo:hi, x - X0]
        # By day the ribbon is whiter than the background on one side and pinker on the
        # other, so any change of colour counts; on black, only dark to light.
        step = np.linalg.norm(np.diff(col, axis=0), axis=1) if colour else np.diff(col[:, 0])
        step[:3] = 0
        step[-4:] = 0
        i = int(np.argmax(step))
        if step[i] < 20:
            continue
        above, below = col[max(i - 3, 0)], col[min(i + 4, len(col) - 1)]
        span = below - above
        share = [np.dot(col[k] - above, span) / max(np.dot(span, span), 1e-6) for k in range(i - 2, i + 4)]
        for k in range(len(share) - 1):
            if share[k] < 0.5 <= share[k + 1]:
                y = (i - 2 + k) + (0.5 - share[k]) / max(share[k + 1] - share[k], 1e-6) + 0.5
                xs.append(x)
                ys.append(lo + y + Y0)
                break
    return np.array(xs, float), np.array(ys, float)


def _edge(xs, ys, xa, xb):
    cols = np.arange(X0, X0 + N, dtype=float)
    med = np.array([np.median(ys[max(i - 3, 0):i + 4]) for i in range(len(ys))])
    measured = np.interp(cols, xs, med)
    measured = np.convolve(np.pad(measured, 2, mode="edge"), np.ones(5) / 5, mode="valid")
    left = (xs > xa - 16) & (xs <= xa)
    right = (xs >= xb) & (xs < xb + 16)
    pl, pr = np.polyfit(xs[left], med[left], 1), np.polyfit(xs[right], med[right], 1)
    ya, yb, h = np.polyval(pl, xa), np.polyval(pr, xb), xb - xa
    t = np.clip((cols - xa) / h, 0, 1)
    hermite = ((2 * t**3 - 3 * t**2 + 1) * ya + (t**3 - 2 * t**2 + t) * h * pl[0]
               + (-2 * t**3 + 3 * t**2) * yb + (t**3 - t**2) * h * pr[0])
    return np.where((cols > xa) & (cols < xb), hermite, measured)


def _laplace(a, unknown, known):
    """Unknown pixels become the mean of their known and unknown neighbours."""
    H, W = unknown.shape
    idx = -np.ones((H, W), int)
    uy, ux = np.nonzero(unknown)
    idx[uy, ux] = np.arange(len(uy))
    rows, cols, vals = [], [], []
    b = np.zeros((len(uy), a.shape[2]))
    degree = np.zeros(len(uy))
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        ny, nx = uy + dy, ux + dx
        ok = (ny >= 0) & (ny < H) & (nx >= 0) & (nx < W)
        ny, nx = np.where(ok, ny, 0), np.where(ok, nx, 0)
        is_unknown, is_known = ok & unknown[ny, nx], ok & known[ny, nx]
        degree += is_unknown | is_known
        r = np.nonzero(is_unknown)[0]
        rows += list(r)
        cols += list(idx[ny[r], nx[r]])
        vals += [-1.0] * len(r)
        r = np.nonzero(is_known)[0]
        b[r] += a[ny[r], nx[r]]
    rows += list(range(len(uy)))
    cols += list(range(len(uy)))
    vals += list(degree)
    M = sp.csr_matrix((vals, (rows, cols)), shape=(len(uy), len(uy)))
    out = a.copy()
    for c in range(a.shape[2]):
        out[uy, ux, c] = spl.spsolve(M, b[:, c])
    return out


def remove_bead(img, glow, colour=False, span=(481.0, 528.0), grain=0.5, seed=7):
    """img: H×W×3 floats. glow: how far from the bead's centre its light reaches, px.
    colour: find the edge by any change of colour (the day icon) rather than by lightness.
    span: the columns where the bead hides the edge."""
    xa, xb = span
    full = img.copy()
    a = full[Y0:Y0 + N, X0:X0 + N].copy()
    xs, ys = _column_edges(a, colour, xa, xb)
    edge = _edge(xs, ys, xa, xb)

    yy, xx = np.mgrid[0:N, 0:N]
    gx, gy = xx + X0 + 0.5, yy + Y0 + 0.5           # pixel centres
    e = edge[xx]
    r = np.hypot(gx - BX, gy - BY)
    cover = np.clip(gy - e + 0.5, 0, 1)             # share of the pixel that is ribbon
    background, ribbon = cover == 0, cover == 1
    seam = ~background & ~ribbon

    # 2. Background.
    redo_bg = (r < glow) & (gy < e + 1.5)
    bg = _laplace(a, redo_bg, background & ~redo_bg)

    # 3. Ribbon under the bead, from both sides at the same depth below the edge.
    bead = r < BR + 1.5

    def sample(x, y):
        f = y - Y0 - 0.5
        y0 = np.clip(np.floor(f).astype(int), 0, N - 2)
        f = (f - np.floor(f))[..., None]
        return a[y0, int(x) - X0] * (1 - f) + a[y0 + 1, int(x) - X0] * f

    depth = gy - e
    t = np.clip((gx - xa) / (xb - xa), 0, 1)[..., None]
    rib = (1 - t) * sample(xa, edge[int(xa) - X0] + depth) + t * sample(xb, edge[int(xb) - X0] + depth)
    redo_rib = bead & (gy > e - 1.5)

    out = a.copy()
    sel = redo_bg & background
    out[sel] = bg[sel]
    sel = redo_rib & ribbon
    rim = np.clip(BR + 1.5 - r, 0, 1)[..., None]    # soft edge of the bead's footprint
    out[sel] = (rim * rib + (1 - rim) * a)[sel]

    # 4. The seam.
    c = cover[..., None]
    sel = seam & bead
    out[sel] = (c * rib + (1 - c) * bg)[sel]
    sel = seam & ~bead & (r < glow)
    old_bg = np.roll(a, 3, axis=0)                  # the background 3 px above
    out[sel] = (a - (1 - c) * (old_bg - bg))[sel]

    # 5. Grain.
    rebuilt = (redo_bg & background) | (redo_rib & ribbon)
    if grain > 0:
        rng = np.random.default_rng(seed)
        noise = grain * (0.6 * rng.normal(0, 1, (N, N, 1)) + 0.8 * rng.normal(0, 1, (N, N, 3)))
        out = np.where(rebuilt[..., None], out + noise, out)

    full[Y0:Y0 + N, X0:X0 + N] = out
    return full
