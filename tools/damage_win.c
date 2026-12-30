// Only what changes is drawn: what is sent to draw is compared with the last time, and the rest of the
// window stays as it is in each buffer. Without a graphics card a whole window takes the processors
// tens of milliseconds, and a letter far less than one.
typedef struct { float x0, y0, x1, y1; } UiDamage;  // In points; nothing when x1 <= x0.
typedef struct { uint8_t *at; size_t cap; uint32_t n; } UiKept;
enum { KEPT_BANDS = UI_MAX_DRAW_BAND + 2u };
typedef struct UiSeen {
    bool        ready;                       // What is kept is what the buffers show.
    float       scale;
    UiKept      kinds[5];                    // Quads, triangles, images, strokes, glyphs.
    UiKept      clips;
    uint32_t    base[4];                     // How many of each of the first four go under the overlay.
    uint32_t    band_n[4];
    UiGlyphBand bands[4][KEPT_BANDS];
    UiDamage    due[SWAPCHAIN_BUFFERS];      // What each buffer has yet to be told.
} UiSeen;
static const UiDamage DAMAGE_ALL = { -1e9f, -1e9f, 1e9f, 1e9f };

static void damage_add(UiDamage *d, UiDamage e) {
    if (!(e.x1 > e.x0) || !(e.y1 > e.y0)) return;
    if (!(d->x1 > d->x0)) { *d = e; return; }
    if (e.x0 < d->x0) d->x0 = e.x0;
    if (e.y0 < d->y0) d->y0 = e.y0;
    if (e.x1 > d->x1) d->x1 = e.x1;
    if (e.y1 > d->y1) d->y1 = e.y1;
}

static float half_at(const uint8_t *p, size_t at) {
    uint16_t h;
    memcpy(&h, p + at, 2u);
    float v = ldexpf((float)(h & 0x3FFu) + ((h & 0x7C00u) ? 1024.0f : 0.0f), (int)((h & 0x7C00u) ? (h >> 10u) & 31u : 1u) - 25);
    return (h & 0x8000u) ? -v : v;
}

// Where one of them is drawn, as the vertex shaders say.
static UiDamage inst_box(uint32_t kind, const uint8_t *p, float scale) {
    float f[8];
    memcpy(f, p, kind == 4u ? 8u : sizeof(f));
    UiDamage b;
    if (kind == 0u || kind == 2u) {
        float pad = 1.5f;
        if (kind == 0u) {
            uint32_t what;
            memcpy(&what, p + 32u, 4u);
            float blur = half_at(p, 72u);
            if (what == 0u && blur > 0.0f) pad = blur * 2.4f + fabsf(half_at(p, 74u)) + 2.0f;
        }
        b = (UiDamage){ f[0] - pad, f[1] - pad, f[0] + f[2] + pad, f[1] + f[3] + pad };
        if (f[6] > 0.0f && f[7] > 0.0f) {
            if (f[4] > b.x0) b.x0 = f[4];
            if (f[5] > b.y0) b.y0 = f[5];
            if (f[4] + f[6] < b.x1) b.x1 = f[4] + f[6];
            if (f[5] + f[7] < b.y1) b.y1 = f[5] + f[7];
        }
    } else if (kind == 1u) {
        b = (UiDamage){ fminf(f[0], fminf(f[2], f[4])) - 2.0f, fminf(f[1], fminf(f[3], f[5])) - 2.0f, fmaxf(f[0], fmaxf(f[2], f[4])) + 2.0f, fmaxf(f[1], fmaxf(f[3], f[5])) + 2.0f };
    } else if (kind == 3u) {
        uint32_t round;
        memcpy(&round, p + 60u, 4u);
        float pad = f[6] + 2.0f;
        if (round == 2u) {
            float r = f[4] + pad;
            b = (UiDamage){ f[0] - r, f[1] - r, f[0] + r, f[1] + r };
        } else {
            b = (UiDamage){ fminf(f[0], fminf(f[2], f[4])) - pad, fminf(f[1], fminf(f[3], f[5])) - pad, fmaxf(f[0], fmaxf(f[2], f[4])) + pad, fmaxf(f[1], fmaxf(f[3], f[5])) + pad };
        }
    } else {
        float s = scale > 0.0f ? scale : 1.0f;
        b = (UiDamage){ (f[0] - 1.0f) / s, (f[1] - 1.0f) / s, (f[0] + half_at(p, 16u) + 2.0f) / s, (f[1] + half_at(p, 18u) + 2.0f) / s };
    }
    if (!isfinite(b.x0) || !isfinite(b.y0) || !isfinite(b.x1) || !isfinite(b.y1)) return DAMAGE_ALL;
    return b;
}

// A place that cuts what is drawn in it; one with nothing but zeros cuts nothing.
static UiDamage clip_box(const uint8_t *p) {
    float f[4];
    memcpy(f, p, sizeof(f));
    if ((f[0] == 0.0f && f[1] == 0.0f && f[2] == 0.0f && f[3] == 0.0f) || !isfinite(f[0]) || !isfinite(f[1]) || !isfinite(f[2]) || !isfinite(f[3])) return DAMAGE_ALL;
    return (UiDamage){ f[0] - 1.0f, f[1] - 1.0f, f[0] + f[2] + 1.0f, f[1] + f[3] + 1.0f };
}

// Two stretches of the same kind: what they have alike at the start and at the end is where it was.
static void damage_between(UiDamage *d, uint32_t kind, size_t size, const uint8_t *was, uint32_t was_n, const uint8_t *now, uint32_t now_n, float scale) {
    uint32_t least = was_n < now_n ? was_n : now_n, head = 0u, tail = 0u;
    if (was_n == now_n) {
        // The usual: some of them in their place.
        for (uint32_t i = 0u; i < now_n; i++) {
            const uint8_t *a = was + (size_t)i * size, *b = now + (size_t)i * size;
            if (memcmp(a, b, size) == 0) continue;
            damage_add(d, inst_box(kind, a, scale));
            damage_add(d, inst_box(kind, b, scale));
        }
        return;
    }
    while (head < least && memcmp(was + (size_t)head * size, now + (size_t)head * size, size) == 0) head++;
    while (tail < least - head && memcmp(was + (size_t)(was_n - 1u - tail) * size, now + (size_t)(now_n - 1u - tail) * size, size) == 0) tail++;
    for (uint32_t i = head; i < was_n - tail; i++) damage_add(d, inst_box(kind, was + (size_t)i * size, scale));
    for (uint32_t i = head; i < now_n - tail; i++) damage_add(d, inst_box(kind, now + (size_t)i * size, scale));
}

static bool keep(UiKept *k, const void *from, size_t size, uint32_t n) {
    size_t need = size * (size_t)n;
    if (need > k->cap) {
        uint8_t *more = realloc(k->at, need * 2u);
        if (!more) { k->n = 0u; return false; }
        k->at = more;
        k->cap = need * 2u;
    }
    if (need > 0u) memcpy(k->at, from, need);
    k->n = n;
    return true;
}

static void seen_forget(UiSeen *s) {
    if (!s) return;
    s->ready = false;
    for (uint32_t i = 0u; i < SWAPCHAIN_BUFFERS; i++) s->due[i] = DAMAGE_ALL;
}

static void seen_free(UiSeen *s) {
    for (uint32_t i = 0u; i < 5u; i++) free(s->kinds[i].at);
    free(s->clips.at);
    memset(s, 0, sizeof(*s));
}

// What changes from the last time, which is kept for the next one.
static UiDamage seen_change(
    UiSeen *s, const void *const from[5], const uint32_t n[5], const uint32_t base[4],
    const ClipRect *clips, uint32_t clip_n, const UiGlyphBand *const bands[4], const uint32_t band_n[4], float scale
) {
    static const size_t sizes[5] = { sizeof(QuadInst), sizeof(TriInst), sizeof(ImageInst), sizeof(StrokeInst), sizeof(GlyphInst) };
    UiDamage d = { 0.0f, 0.0f, 0.0f, 0.0f };
    bool all = !s->ready || s->scale != scale;
    // What is cut by a place that is another now can only have been, or be, inside of it.
    for (uint32_t i = 0u; i < clip_n || i < s->clips.n; i++) {
        const uint8_t *a = i < s->clips.n ? s->clips.at + (size_t)i * sizeof(ClipRect) : NULL;
        const uint8_t *b = i < clip_n ? (const uint8_t *)&clips[i] : NULL;
        if (all || (a && b && memcmp(a, b, sizeof(ClipRect)) == 0)) continue;
        if (a) damage_add(&d, clip_box(a));
        if (b) damage_add(&d, clip_box(b));
    }
    for (uint32_t i = 0u; i < 4u && !all; i++) {
        if (band_n[i] != s->band_n[i] || band_n[i] > KEPT_BANDS) { all = true; break; }
        for (uint32_t b = 0u; b < band_n[i]; b++) if (bands[i][b].band != s->bands[i][b].band) all = true;
    }
    if (!all) {
        for (uint32_t k = 0u; k < 4u; k++) {
            const uint8_t *was = s->kinds[k].at, *now = from[k];
            damage_between(&d, k, sizes[k], was, s->base[k], now, base[k], scale);
            damage_between(&d, k, sizes[k], was + (size_t)s->base[k] * sizes[k], s->kinds[k].n - s->base[k], now + (size_t)base[k] * sizes[k], n[k] - base[k], scale);
        }
        for (uint32_t i = 0u; i < 4u; i++) {
            for (uint32_t b = 0u; b < band_n[i]; b++) {
                const UiGlyphBand *o = &s->bands[i][b], *w = &bands[i][b];
                damage_between(&d, 4u, sizes[4], s->kinds[4].at + (size_t)o->first * sizes[4], o->count, (const uint8_t *)from[4] + (size_t)w->first * sizes[4], w->count, scale);
            }
        }
    }
    bool kept = keep(&s->clips, clips, sizeof(ClipRect), clip_n);
    for (uint32_t k = 0u; k < 5u; k++) kept = keep(&s->kinds[k], from[k], sizes[k], n[k]) && kept;
    for (uint32_t k = 0u; k < 4u; k++) {
        s->base[k] = base[k];
        s->band_n[k] = band_n[k];
        if (band_n[k] <= KEPT_BANDS) memcpy(s->bands[k], bands[k], (size_t)band_n[k] * sizeof(UiGlyphBand)); else kept = false;
    }
    s->scale = scale;
    s->ready = kept;
    return all ? DAMAGE_ALL : d;
}

static D3D12_RECT damage_px(UiDamage d, float scale, uint32_t w, uint32_t h) {
    D3D12_RECT r = { 0, 0, 0, 0 };
    if (!(d.x1 > d.x0)) return r;
    float x0 = floorf(d.x0 * scale) - 1.0f, y0 = floorf(d.y0 * scale) - 1.0f, x1 = ceilf(d.x1 * scale) + 1.0f, y1 = ceilf(d.y1 * scale) + 1.0f;
    if (!(x0 < (float)w) || !(y0 < (float)h) || !(x1 > 0.0f) || !(y1 > 0.0f)) return r;
    r.left = x0 > 0.0f ? (LONG)x0 : 0;
    r.top = y0 > 0.0f ? (LONG)y0 : 0;
    r.right = x1 < (float)w ? (LONG)x1 : (LONG)w;
    r.bottom = y1 < (float)h ? (LONG)y1 : (LONG)h;
    return r;
}

// Whether a solid colour covers the window, so that nothing of what is behind it is seen: what is drawn
// over it leaves it solid, except the holes for the glass of the system (kind 1).
static bool frame_is_solid(const UiGpu *g, uint32_t qn) {
    bool solid = false;
    for (uint32_t i = 0u; i < qn; i++) {
        const QuadInst *q = &g->quads[i];
        if (q->kind == 1u) return false;
        if (solid || q->kind != 0u || (q->flags & UI_FLAG_CLIP_INDEX) != 0u) continue;
        if (q->clip[0] != 0.0f || q->clip[1] != 0.0f || q->clip[2] != 0.0f || q->clip[3] != 0.0f) continue;
        float fill[4], radii[4], border[4];
        unpack_f16x4_cpu(&q->fill, fill);
        unpack_f16x4_cpu(&q->radii, radii);
        unpack_f16x4_cpu(&q->border, border);
        solid = q->rect[0] <= 0.0f && q->rect[1] <= 0.0f && q->rect[0] + q->rect[2] >= (float)g->width_pt
             && q->rect[1] + q->rect[3] >= (float)g->height_pt && fill[3] >= 1.0f && border[0] <= 0.0f
             && radii[0] <= 0.0f && radii[1] <= 0.0f && radii[2] <= 0.0f && radii[3] <= 0.0f;
    }
    return solid;
}

