"""Builds ams-term (Blood) on Windows and Linux.

    python build.py                 the programs, beside this file
    python build.py check           only says whether everything is well typed
    python build.py test            the tests of the app, its MCP server and its SSH client
    python build.py --dev           builds sooner, runs slower
    python build.py --out DIR       somewhere else
    python build.py -- VERB ...     anything else for `blood`, in the same workspace

It needs the source of Blood 0.0.26 with its `blood` program (BLOOD_PORT_ROOT/blood, by default
~/blood-port/blood) and the library repositories (BLOOD_LIBS, by default ../../blood-libs).

The app is built in a small workspace, BLOOD_PORT_ROOT/mini (or BLOOD_MINI), with copies of the app, its libraries
and the packages of Blood that they use. Blood refuses its own UI packages' C sources in an
external dependency on Windows, and its whole repository takes a minute more to read.
"""
import argparse
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get("BLOOD_PORT_ROOT") or os.path.expanduser("~/blood-port")
LIBS = os.environ.get("BLOOD_LIBS") or os.path.join(HERE, "..", "..", "blood-libs")
WINDOWS = os.name == "nt"
EXE = ".exe" if WINDOWS else ""
# Program, entry point and folder. The app goes last: it takes the longest.
PROGRAMS = [
    ("ams-term-ssh", "amstermssh.main", "apps/amstermssh", os.path.join(HERE, "ssh")),
    ("ams-term-mcp", "amstermmcp.main", "apps/amstermmcp", os.path.join(HERE, "mcp")),
    ("ams-term-edit", "edit.main", "apps/edit", os.path.join(LIBS, "blood-edit")),
    ("ams-term", "amsterm.main", "apps/amsterm", os.path.join(HERE, "app")),
]

# What Windows says each program is, in its properties and in the Task Manager.
ABOUT = {
    "ams-term": "ams-term \u2014 Fast Minimalist AI-Native Terminal & SSH/SFTP Client",
    "ams-term-mcp": "ams-term MCP CLI & Stdio Bridge",
    "ams-term-ssh": "ams-term SSH connections",
    "ams-term-edit": "ams-term editor",
}


def version():
    with open(os.path.join(HERE, "app", "args.blood"), encoding="utf8") as f:
        return re.search(r'VERSION_TRIPLE: str = "([^"]+)"', f.read()).group(1)


def manifest(folder):
    with open(os.path.join(folder, "package.blood"), encoding="utf8") as f:
        # Not its comments, that may name other packages.
        return re.sub(r"(?m)^\s*//.*$", "", f.read())


def dependencies(text):
    return re.findall(r'Dep \{ name: "([^"]+)"', text)


def packages():
    """Every folder that goes in the workspace, by its place there."""
    blood = os.path.join(ROOT, "blood")
    ours = {os.path.basename(d)[len("blood-"):]: d for d in glob.glob(os.path.join(LIBS, "blood-*"))
            if os.path.exists(os.path.join(d, "package.blood"))}
    known = {}
    for path in glob.glob(os.path.join(blood, "pkg", "**", "package.blood"), recursive=True):
        folder = os.path.dirname(path)
        place = os.path.relpath(folder, blood).replace("\\", "/")
        if place[len("pkg/"):] in ours:
            continue
        text = manifest(folder)
        known[re.search(r'name: "([^"]+)"', text).group(1)] = (place, folder, text)
    for name, folder in ours.items():
        known[name] = ("pkg/" + name, folder, manifest(folder))
    found, waiting, seen = {}, [], set()
    for _, _, place, folder in PROGRAMS:
        found[place] = folder
        waiting += dependencies(manifest(folder))
    while waiting:
        name = waiting.pop()
        if name in seen:
            continue
        seen.add(name)
        if name not in known:
            sys.exit(f"the package {name} is neither in {LIBS} nor in {blood}")
        place, folder, text = known[name]
        found[place] = folder
        waiting += dependencies(text)
    return found


# What the app needs of Blood's terminal and it doesn't offer: a line of the view for each row, to leave
# space around commands. Each text is there once in Blood 0.0.26; the build stops if it isn't.
SLOTS = """        v.col("term_grid", ui.Box {
            style: v.style(ui.Style {
                pad: ui.Insets.xy(pad_x, pad_y),
                clip_children: true,
            }),
            w: .Fill,
            h: .Fill,
            gap: 0.0,
        }) { mut v =>
            let r: u64 = 0u64
            while r < rows {
"""
# The letters as the Rust ams-term has them: OpenMono, one weight for the interface, and light text on
# dark with the edges that egui gives it (2c - c*c), which would look thin otherwise.
BOLDER = """        for (uint32_t c = 0u; (subbin & 4u) != 0u && c < gw; c++) {
            uint8_t *px = t->atlas + (size_t)(ay + r) * UI_ATLAS_DIM + ax + c;
            *px = (uint8_t)(2u * *px - ((uint32_t)*px * *px + 127u) / 255u);
        }
"""
POLARITY = "        em.clip_ix = clip_ix | (pol << 30);\n"
ON_DARK = """        em.on_dark = pol == 2u || (pol == 0u && 54u * tr->rgba[0] + 183u * tr->rgba[1] + 19u * tr->rgba[2] > 128u * 256u) ? 4u : 0u;
"""
BAR = """    let find_open = state.overlay is .Find(_)
    let dragging = state.drag is .Scrollbar
    let hovered = state.scrollbar is .Hovered
    let active = dragging || hovered
    let fade_alpha: f32 = if find_open || active {
        1.0
    } else {
        match state.scrollbar {
            .Fading { alpha, .. } => alpha,
            _ => 0.0,
        }
    }
    if !(fade_alpha > 0.0) {
        return
    }
    let .Some(geometry) = scrollbar_geometry(state.snap.scroll, padding_y, cell_height) else {
        return
    }
    let width = if active { SCROLLBAR_ACTIVE_WIDTH_PT } else { SCROLLBAR_WIDTH_PT }
    let radius = width * 0.5
    let thumb_alpha: f32 = if dragging {
        0.58
    } else if hovered {
        0.46
    } else {
        0.28 * fade_alpha
    }
    v.col("term_scrollbar", ui.Box.fill()) { v =>
        v.decorative()
        if active {
            let _ = v.paint_rect(ui.PaintRect {
                at: ui.Rect.new(-SCROLLBAR_INSET_PT, geometry.track_top, width, geometry.track_height),
                fill: srgb_to_ui(state.snap_theme.fg, 0.06),
                radius,
                pin_x: .End,
                pin_y: .Start,
            })
        }
        let _ = v.paint_rect(ui.PaintRect {
            at: ui.Rect.new(-SCROLLBAR_INSET_PT, geometry.thumb_top, width, geometry.thumb_height),
            fill: srgb_to_ui(state.snap_theme.fg, thumb_alpha),
            radius,
            pin_x: .End,
            pin_y: .Start,
        })
        emit_prompt_scrollbar_ticks(mut v, state.snap_prompts.view_of(), state.snap_theme, geometry, width, fade_alpha)
"""
OWN_BAR = """    if !(state.snap.screen is .Primary) { return }
    let dragging = state.drag is .Scrollbar
    let hovered = state.scrollbar is .Hovered
    let .Some(geometry) = scrollbar_geometry(state.snap.scroll, padding_y, cell_height) else {
        return
    }
    let width: f32 = if dragging { 6.5 } else if hovered { SCROLLBAR_ACTIVE_WIDTH_PT } else { SCROLLBAR_WIDTH_PT }
    v.col("term_scrollbar", ui.Box.fill()) { v =>
        v.decorative()
        let _ = v.paint_rect(ui.PaintRect {
            at: ui.Rect.new(-4.0, geometry.track_top, 4.0, geometry.track_height),
            fill: srgb_to_ui(state.snap_theme.fg, if dragging || hovered { 0.02 } else { 0.008 }),
            radius: 2.0,
            pin_x: .End,
            pin_y: .Start,
        })
        let _ = v.paint_rect(ui.PaintRect {
            at: ui.Rect.new(width * 0.5 - 6.0, geometry.thumb_top, width, geometry.thumb_height),
            fill: if dragging { srgb_to_ui(state.snap_theme.cursor, 1.0) } else { srgb_to_ui(state.snap_theme.fg, if hovered { 0.33 } else { 0.10 }) },
            radius: width * 0.5,
            pin_x: .End,
            pin_y: .Start,
        })
"""
DAMAGE = open(os.path.join(HERE, "tools", "damage_win.c"), encoding="utf8", newline="\n").read()

# What two clicks take: all between blanks, quotes, brackets and the like, as in the Rust ams-term, so that a path is one word.
IS_WORD = """let is_word: bool = (cp >= 48u32 && cp <= 57u32)
        || (cp >= 65u32 && cp <= 90u32)
        || (cp >= 97u32 && cp <= 122u32)
        || cp == 95u32
        || cp >= 128u32"""
OWN_WORD = """let is_word: bool = cp != 34u32 && cp != 39u32 && cp != 40u32 && cp != 41u32 && cp != 44u32 && cp != 58u32 && cp != 60u32 && cp != 62u32
        && cp != 91u32 && cp != 93u32 && cp != 96u32 && cp != 123u32 && cp != 124u32 && cp != 125u32 && cp != 0x2502u32"""
WORD_ENDS = """/// The ends of the word at a point of the screen, in the rows it goes on through.
priv fn se_word_ends(state: PaneState, at: vt.AbsPoint) -> (vt.AbsPoint, vt.AbsPoint) {
    let top: u64 = rn_viewport_abs_row(state.snap, 0u64)
    let cols: u64 = state.snap.size.cols
    let start: vt.AbsPoint = at
    let end: vt.AbsPoint = at
    if at.abs_row < top || at.abs_row - top >= state.snap.rows.len() || cols == 0u64 || at.col >= cols { return (start, end) }
    if se_row_ends(state, at.abs_row - top, at.col).2 != 1u8 { return (start, end) }
    while start.abs_row > top && se_row_ends(state, start.abs_row - top, start.col).0 == 0u64 && state.snap.rows[start.abs_row - top - 1u64].wrapped {
        if se_row_ends(state, start.abs_row - top - 1u64, cols - 1u64).2 != 1u8 { break }
        start = vt.AbsPoint.new(start.abs_row - 1u64, cols - 1u64)
    }
    while end.abs_row - top + 1u64 < state.snap.rows.len() && se_row_ends(state, end.abs_row - top, end.col).1 >= cols && state.snap.rows[end.abs_row - top].wrapped {
        if se_row_ends(state, end.abs_row - top + 1u64, 0u64).2 != 1u8 { break }
        end = vt.AbsPoint.new(end.abs_row + 1u64, 0u64)
    }
    (start, end)
}

/// Where the word at `col` of row `r` starts and ends in it, and of what kind it is.
priv fn se_row_ends(state: PaneState, r: u64, col: u64) -> (u64, u64, u8) {
    let cols: u64 = state.snap.size.cols
    let cells: Vec<RnCellInfo> = rn_build_row_cells(state.snap.rows[r], r, cols, state.snap_width_method, state.snap_unmerged_ri.view_of(), state.snap_wide_pua.view_of())
    let (lo, hi) = rn_expand_word_cells(cells.view_of(), col, cols)
    (lo, hi, cells[col].cls)
}

"""

PLAIN_PATHS = """priv fn lt_stops(b: u8) -> bool {
    b <= 32u8 || b == 34u8 || b == 39u8 || b == 96u8 || b == 60u8 || b == 62u8 || b == 40u8 || b == 41u8 || b == 91u8 || b == 93u8
        || b == 123u8 || b == 125u8 || b == 124u8 || b == 44u8 || b == 59u8 || b == 61u8
}

/// The path at a byte of a line: whole, or from the folder of the terminal with a dot before.
pub fn plain_path_at(line: str, at: u64) -> Option<DetectedLink> {
    let n: u64 = line.len()
    if at >= n || lt_stops(line.byte(at)) { return .None }
    let a: u64 = at
    while a > 0u64 && !lt_stops(line.byte(a - 1u64)) { a -= 1u64 }
    let b: u64 = at + 1u64
    while b < n && !lt_stops(line.byte(b)) { b += 1u64 }
    let going: bool = true
    while going && b > a {
        let c: u8 = line.byte(b - 1u64)
        going = c == 46u8 || c == 58u8 || c == 33u8 || c == 63u8
        if going { b -= 1u64 }
    }
    // `:12` and `:12:5` at the end.
    let place: bool = true
    while place {
        let d: u64 = b
        while d > a && std.text.is_ascii_digit(line.byte(d - 1u64)) { d -= 1u64 }
        place = d < b && d > a + 1u64 && line.byte(d - 1u64) == 58u8
        if place { b = d - 1u64 }
    }
    if at >= b { return .None }
    let raw: view str = line[a..b]
    let drive: bool = raw.len() > 3u64 && std.text.is_ascii_alpha(raw.byte(0u64)) && raw.byte(1u64) == 58u8 && (raw.byte(2u64) == 92u8 || raw.byte(2u64) == 47u8)
    let home: bool = raw.starts_with("~/")
    let rooted: bool = raw.len() > 1u64 && (raw.starts_with("/") && !raw.starts_with("//") || home || raw.starts_with("./") || raw.starts_with("../"))
    if !drive && !rooted { return .None }
    let bars: u64 = 0u64
    let dot: bool = false
    for i in 0u64..raw.len() {
        if raw.byte(i) == 47u8 { bars += 1u64 }
        if raw.byte(i) == 46u8 { dot = true }
    }
    // A bare `/` or `/s` is a flag or a fraction rather than a path.
    if bars < 2u64 && !dot && !drive && !home { return .None }
    .Some(DetectedLink { start_byte: a, end_byte: b, target: LinkTarget.File { path: line[a..b].clone(), line: .None, col: .None } })
}

"""

PATCHES = {
    # Any path opens, as in the Rust ams-term, and not only one with its line.
    ("pkg/ui/terminal", "links.blood"): [
        ("priv fn lt_has_sep_or_known_ext(raw: str) -> bool {", PLAIN_PATHS + "priv fn lt_has_sep_or_known_ext(raw: str) -> bool {"),
    ],
    ("pkg/vt/screen", "select.blood"): [(IS_WORD, OWN_WORD)],
    ("pkg/ui/terminal", "session.blood"): [
        ("priv fn se_detect_link_at_cell(", WORD_ENDS + "priv fn se_detect_link_at_cell("),
        ("                    let sel: vt.Selection = vt.Selection { anchor, focus: anchor, kind }\n", """                    let ends: (vt.AbsPoint, vt.AbsPoint) = if (kind is .Word) && !held { se_word_ends(state, anchor) } else { (anchor, anchor) }
                    let sel: vt.Selection = vt.Selection { anchor: ends.0, focus: ends.1, kind }
"""),
        ("""    let .Some(found) = detect_link_at(
        line[seg_start..seg_end],
        state.snap_cwd,
        hit_byte - seg_start,
    ) else {
        return .None
    }
""", """    let known: Option<DetectedLink> = detect_link_at(line[seg_start..seg_end], state.snap_cwd, hit_byte - seg_start)
    let .Some(found) = if known is .None { plain_path_at(line[seg_start..seg_end], hit_byte - seg_start) } else { known } else { return .None }
"""),
        # Links show with Ctrl held, also over a program that has the mouse.
        ("let next_hover: Option<HoverLink> = if in_scrollbar {", "let next_hover: Option<HoverLink> = if in_scrollbar || !(mods.ctrl || mods.super_key) {"),
        ("(mods.super_key || (mods.ctrl && (modes.mouse_tracking is vt.MouseTracking.None)))", "(mods.super_key || mods.ctrl)"),
        ("let scrollbar_visible = !(state.scrollbar is .Hidden) || (state.overlay is .Find(_))", "let scrollbar_visible = true"),
        ("    snap: vt.Snapshot,\n    snap_palette", "    snap: vt.Snapshot,\n    row_slots: Vec<i64>,\n    snap_palette"),
        ("        snap: move snap,\n", "        snap: move snap,\n        row_slots: Vec.new<i64>(),\n"),
        # What is looked for is found from the end, where the terminal is, and not from its first line.
        ("    let .Some((pr, pc)) = prev_pos else { return 0u64 }", "    let .Some((pr, pc)) = prev_pos else { return n - 1u64 }"),
        ("se_run_search(state.term, query, case_sensitive)\n    let first_row: Option<u64> = if matches.len() > 0u64 { .Some(matches[0u64].abs_row)",
         "se_run_search(state.term, query, case_sensitive)\n    let last: u64 = matches.len().saturating_sub(1u64)\n    let first_row: Option<u64> = if matches.len() > 0u64 { .Some(matches[last].abs_row)"),
        ("        query: query.clone(),\n        matches: move matches,\n        active: 0u64,", "        query: query.clone(),\n        matches: move matches,\n        active: last,"),
        ("se_run_search(state.term, fb.query, next_cs)\n            let first_row: Option<u64> = if matches.len() > 0u64 { .Some(matches[0u64].abs_row)",
         "se_run_search(state.term, fb.query, next_cs)\n            let last: u64 = matches.len().saturating_sub(1u64)\n            let first_row: Option<u64> = if matches.len() > 0u64 { .Some(matches[last].abs_row)"),
        ("                matches: move matches,\n                active: 0u64,\n                case_sensitive: next_cs,", "                matches: move matches,\n                active: last,\n                case_sensitive: next_cs,"),
    ],
    ("pkg/ui/terminal", "render.blood"): [
        (IS_WORD, OWN_WORD),
        # The bar at the right as in the Rust ams-term: always there with something above, thin until pointed at.
        ("priv const rn_MIN_THUMB_H: f32 = 24.0", "priv const rn_MIN_THUMB_H: f32 = 18.0"),
        ("priv const SCROLLBAR_WIDTH_PT: f32 = 5.0", "priv const SCROLLBAR_WIDTH_PT: f32 = 3.0"),
        ("priv const SCROLLBAR_ACTIVE_WIDTH_PT: f32 = 7.0", "priv const SCROLLBAR_ACTIVE_WIDTH_PT: f32 = 6.0"),
        ("priv const SCROLLBAR_INSET_PT: f32 = 3.0", "priv const SCROLLBAR_INSET_PT: f32 = 5.0"),
        ("priv const ACTIVE_MATCH_TICK_HEIGHT_PT: f32 = 3.0", "priv const ACTIVE_MATCH_TICK_HEIGHT_PT: f32 = 2.0"),
        (BAR, OWN_BAR),
        ("emit_find_match_ticks(mut v, find_bar, state.snap_theme, geometry, width)", "emit_find_match_ticks(mut v, find_bar, state.snap_theme, geometry, 2.0)"),
        # The app draws its own bar to look for text, with buttons.
        ("            .Find(find_bar) => {\n                emit_find_pill(mut v, state, find_bar, pane_width)\n            }", "            .Find(_) => {}"),
        (SLOTS, SLOTS.replace("            let r: u64", "            let line: i64 = 0i64\n            let r: u64") + """                if state.row_slots.len() == rows {
                    let slot: i64 = state.row_slots[r]
                    if slot < 0i64 || slot >= rows.to_i64() {
                        r += 1u64
                        continue
                    }
                    if slot > line {
                        v.col_ix(1000000u64 + r, ui.Box { w: .Fill, h: .Fixed { pt: (slot - line).to_f32() * ch } }) { mut v => v.decorative() }
                    }
                    line = slot + 1i64
                }
""")],
    ("pkg/ui/win", "text_win.c"): [
        ("""        DWRITE_FONT_WEIGHT_REGULAR, DWRITE_FONT_WEIGHT_MEDIUM,
        DWRITE_FONT_WEIGHT_SEMI_BOLD, DWRITE_FONT_WEIGHT_BOLD
""", """        DWRITE_FONT_WEIGHT_REGULAR, DWRITE_FONT_WEIGHT_REGULAR,
        DWRITE_FONT_WEIGHT_REGULAR, DWRITE_FONT_WEIGHT_BOLD
"""),
        # Segoe UI as always, and not its variable version, that Blood prefers since 0.0.26.
        ('    if (resolve_family_in_collection(t, t->sys_col, L"Segoe UI Variable Text", weight, true, &t->slots[slot])) {',
         '    if (slot == UI_FACE_LIGHT) return init_default_slot(t, slot, L"Bahnschrift", L"Segoe UI", DWRITE_FONT_WEIGHT_REGULAR);\n'
         '    if (false && resolve_family_in_collection(t, t->sys_col, L"Segoe UI Variable Text", weight, true, &t->slots[slot])) {'),
        ("    init_default_slot(t, UI_FACE_ICON,", """    // OpenMono comes beside the program.
    WCHAR own[MAX_PATH + 32];
    DWORD own_n = GetModuleFileNameW(NULL, own, MAX_PATH);
    while (own_n > 0u && own[own_n - 1u] != L'\\\\') own_n--;
    if (own_n > 0u) {
        static const WCHAR own_name[] = L"OpenMono-Regular.ttf";
        memcpy(own + own_n, own_name, sizeof(own_name));
        const uint32_t own_slots[2] = { UI_FACE_MONO, UI_FACE_TABULAR_MONO };
        for (uint32_t i = 0u; i < 2u; i++) {
            FaceSlot found;
            memset(&found, 0, sizeof(found));
            if (GetFileAttributesW(own) == INVALID_FILE_ATTRIBUTES || !resolve_font_file(t, own, DWRITE_FONT_WEIGHT_REGULAR, &found)) continue;
            if (t->slots[own_slots[i]].set) drop_slot(&t->slots[own_slots[i]]);
            t->slots[own_slots[i]] = found;
        }
    }
    init_default_slot(t, UI_FACE_ICON,"""),
        ("""                   ((uint64_t)gid << 2) | (uint64_t)(subbin & 3u);
""", """                   ((uint64_t)gid << 2) | (uint64_t)(subbin & 3u) | ((uint64_t)(subbin >> 2) << 51);
"""),
        ("            memcpy(dst_g + dx_g, t->scratch + (size_t)(r - dy_g) * gw, gw);\n        }\n",
         "            memcpy(dst_g + dx_g, t->scratch + (size_t)(r - dy_g) * gw, gw);\n        }\n" + BOLDER.replace("c < gw", "c < uw")),
        ("raster_glyph(t, face, face_id, em_q4, gid, subbin, is_icon);", "raster_glyph(t, face, face_id, em_q4, gid, subbin | em->on_dark, is_icon);"),
        ("    float       shift_x, shift_y, loose, zoom, zoom_y;\n    bool        is_icon;\n} EmitCtx;", "    float       shift_x, shift_y, loose, zoom, zoom_y;\n    bool        is_icon;\n    uint32_t    on_dark;\n} EmitCtx;"),
        (POLARITY, POLARITY + ON_DARK),
    ],
    # Only what changes is drawn: tools/damage_win.c.
    ("pkg/ui/win", "d3d12_win.c"): [
        ("struct UiGpu {\n", "struct UiSeen;\nstatic void seen_forget(struct UiSeen *s);\nstatic void seen_free(struct UiSeen *s);\n\nstruct UiGpu {\n    struct UiSeen              *seen;\n    bool                        in_part;  // Only what is inside of part is drawn.\n    bool                        straight; // The last frame was drawn without the texture.\n    D3D12_RECT                  part;\n"),
        ("void ui_gpu_set_icon_run_prefix(UiGpu *g, uint32_t count) {", DAMAGE + "void ui_gpu_set_icon_run_prefix(UiGpu *g, uint32_t count) {"),
        ("scd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;", "scd.SwapEffect = DXGI_SWAP_EFFECT_FLIP_SEQUENTIAL;"),
        ("    for (uint32_t i = 0u; i < SWAPCHAIN_BUFFERS; i++) {\n        HRESULT hr = IDXGISwapChain3_GetBuffer(", "    seen_forget(g->seen);\n    for (uint32_t i = 0u; i < SWAPCHAIN_BUFFERS; i++) {\n        HRESULT hr = IDXGISwapChain3_GetBuffer("),
        # Another image in the same place, or none.
        ("static void invalidate_last_frame_for_image(UiGpu *g, uint32_t img) {\n", "static void invalidate_last_frame_for_image(UiGpu *g, uint32_t img) {\n    seen_forget(g->seen);\n"),
        # Blood draws every window that can be transparent in a texture, and copies it to the buffer of the screen putting
        # its see-through colours right. With a solid one below everything there are none, so it goes straight to the buffer.
        ("        ID3D12Device_CreateRenderTargetView(dev, g->sc_bufs[i], &rtvd, rtv_cpu(g, i));\n", """        ID3D12Device_CreateRenderTargetView(dev, g->sc_bufs[i], &rtvd, rtv_cpu(g, i));
        D3D12_RENDER_TARGET_VIEW_DESC straight = rtvd;
        straight.Format = DXGI_FORMAT_B8G8R8A8_UNORM_SRGB;
        _Static_assert(RTV_SLOT_HEADLESS + SWAPCHAIN_BUFFERS < RTV_HEAP_CAP, "no room for the views");
        ID3D12Device_CreateRenderTargetView(dev, g->sc_bufs[i], &straight, rtv_cpu(g, RTV_SLOT_HEADLESS + 1u + i));
"""),
        ("(!is_dcomp || g->target_tex != NULL)", "true"),
        ("    if (is_dcomp && !ensure_offscreen_target(g, pw, ph, g->theme_light)) {\n        drop_swapchain_bufs(g);\n        return false;\n    }\n", ""),
        ("    bool render_to_target = use_offscreen || is_dcomp;\n", """    bool straight = is_dcomp && !use_offscreen && frame_is_solid(g, qn);
    if (straight && g->target_tex && wait_gpu_idle(g)) drop_offscreen_target(g);
    bool render_to_target = use_offscreen || (is_dcomp && !straight);
"""),
        ("        sc_rtv = rtv_cpu(g, bb);\n", "        sc_rtv = rtv_cpu(g, straight ? RTV_SLOT_HEADLESS + 1u + bb : bb);\n"),
        ("        if (is_dcomp) {\n            // Convert", "        if (is_dcomp && !straight) {\n            // Convert"),
        # With a transparent window everything is drawn first in a texture, that keeps it as the buffers do.
        ("    g->target_theme_light = want_light;\n", "    g->target_theme_light = want_light;\n    seen_forget(g->seen);\n"),
        # The letters are always grey at their edges, as those of the Rust app.
        ("    bool ct_allowed = !g->surf.is_overlay && ct_env != 0 && shader_allows_ct\n", "    bool ct_allowed = false && !g->surf.is_overlay && ct_env != 0 && shader_allows_ct\n"),
        ("    free(g->clips);\n", "    free(g->clips);\n    if (g->seen) seen_free(g->seen);\n    free(g->seen);\n"),
        ("    D3D12_RECT scissor = { 0, 0, (LONG)g->px_w, (LONG)g->px_h };\n", ""),
        ("    ID3D12GraphicsCommandList_ClearRenderTargetView(cmd, rtv, clear_rgba, 0u, NULL);\n", """
    D3D12_RECT scissor = { 0, 0, (LONG)g->px_w, (LONG)g->px_h };
    if (g->in_part) scissor = g->part;
    if (scissor.right > scissor.left) ID3D12GraphicsCommandList_ClearRenderTargetView(cmd, rtv, clear_rgba, 1u, &scissor);
"""),
        ("    encode_scene_pass(g, g->cmd, scene_rtv, lf, &psos);\n", """
    D3D12_RECT changed = { 0, 0, (LONG)g->px_w, (LONG)g->px_h };
    if (!g->seen) {
        g->seen = calloc(1u, sizeof(UiSeen));
        seen_forget(g->seen);
    }
    // The texture doesn't have what was drawn without it.
    if (!use_offscreen && straight != g->straight) seen_forget(g->seen);
    if (!use_offscreen) g->straight = straight;
    if (g->seen && !use_offscreen) {
        // Letters that were thrown out of the atlas leave their place to others.
        if (need_r8 && dy0 == 0u) g->seen->ready = false;
        if (lf->base_g_band_n == 0u) lf->base_g_bands[lf->base_g_band_n++] = (UiGlyphBand){ 0u, 0u, base_g };
        if (lf->ov_g_band_n == 0u) lf->ov_g_bands[lf->ov_g_band_n++] = (UiGlyphBand){ 0u, base_g, ov_g };
        if (lf->base_ig_band_n == 0u) lf->base_ig_bands[lf->base_ig_band_n++] = (UiGlyphBand){ 0u, base_g + ov_g, base_ig };
        if (lf->ov_ig_band_n == 0u) lf->ov_ig_bands[lf->ov_ig_band_n++] = (UiGlyphBand){ 0u, base_g + ov_g + base_ig, ov_ig };
        const void *const from[5] = { g->quads, g->tris, g->imgs, s_src, g->glyphs };
        const uint32_t count[5] = { qn, tn, in_n, sn, gn };
        const uint32_t under[4] = { base_q, base_t, base_i, base_s };
        const UiGlyphBand *const bands[4] = { lf->base_g_bands, lf->ov_g_bands, lf->base_ig_bands, lf->ov_ig_bands };
        const uint32_t band_n[4] = { lf->base_g_band_n, lf->ov_g_band_n, lf->base_ig_band_n, lf->ov_ig_band_n };
        UiDamage d = seen_change(g->seen, from, count, under, g->clips, cn, bands, band_n, g->scale);
        for (uint32_t i = 0u; i < SWAPCHAIN_BUFFERS; i++) damage_add(&g->seen->due[i], d);
        UINT here = IDXGISwapChain3_GetCurrentBackBufferIndex(g->swapchain);
        changed = damage_px(d, g->scale, g->px_w, g->px_h);
        // What this buffer lacks has in it what the texture of a transparent window does.
        g->part = damage_px(g->seen->due[here], g->scale, g->px_w, g->px_h);
        g->in_part = true;
        g->seen->due[here] = (UiDamage){ 0.0f, 0.0f, 0.0f, 0.0f };
    } else {
        seen_forget(g->seen);
    }
    encode_scene_pass(g, g->cmd, scene_rtv, lf, &psos);
    g->in_part = false;
"""),
        ("        pso_set_release(&psos);\n        return 0uLL;", "        pso_set_release(&psos);\n        seen_forget(g->seen);\n        return 0uLL;"),
        ("        HRESULT phr = IDXGISwapChain3_Present(g->swapchain, 1u, 0u);\n", """        // What hasn't changed is not put together again either, nor sent to who looks from another computer.
        DXGI_PRESENT_PARAMETERS part = { .DirtyRectsCount = 1u, .pDirtyRects = &changed };
        bool some = changed.right > changed.left && (changed.right - changed.left < (LONG)g->px_w || changed.bottom - changed.top < (LONG)g->px_h);
        HRESULT phr = some ? IDXGISwapChain3_Present1(g->swapchain, 1u, 0u, &part) : IDXGISwapChain3_Present(g->swapchain, 1u, 0u);
"""),
    ],
    ("pkg/ui/win", "shell_win.c"): [
        # A step of the wheel is 40 points for the terminal of Blood, and so it was in the Rust app; here it came as 24.
        ("clamp_fp16(ui_win_wheel_delta_pt((int32_t)delta, lines, s->h_pt));", "clamp_fp16(((double)delta / (double)WHEEL_DELTA) * 40.0);\n            (void)lines;"),
        ("clamp_fp16(-ui_win_wheel_delta_pt((int32_t)delta, chars, s->w_pt));", "clamp_fp16(-((double)delta / (double)WHEEL_DELTA) * 40.0);\n            (void)chars;"),
    ],
    ("pkg/ui/linux", "text_linux.c"): [
        ("#include <strings.h>\n", "#include <strings.h>\n#include <unistd.h>\n"),
        ("fc_find_family(\"sans-serif\", fc_weight(w), false, &t->faces[w]);", "fc_find_family(\"sans-serif\", fc_weight(w == 3 ? 3 : 0), false, &t->faces[w]);"),
        ("    if (!fc_find_family(\"DejaVu Sans\"", """    // OpenMono comes beside the program.
    char own[PATH_CAP];
    ssize_t own_n = readlink("/proc/self/exe", own, sizeof(own) - 32u);
    while (own_n > 0 && own[own_n - 1] != '/') own_n--;
    if (own_n > 0) {
        FT_Face probe = NULL;
        memcpy(own + own_n, "OpenMono-Regular.ttf", sizeof("OpenMono-Regular.ttf"));
        if (FT_New_Face(t->ft, own, 0, &probe) == 0) {
            FT_Done_Face(probe);
            FaceFile found = { .set = true };
            snprintf(found.path, sizeof(found.path), "%s", own);
            t->faces[UI_FACE_MONO] = found;
            t->faces[UI_FACE_TABULAR_MONO] = found;
        }
    }
    if (!fc_find_family(\"DejaVu Sans\""""),
        ("((uint64_t)(gid & 0xFFFFFFu) << 2) | (uint64_t)(subbin & 3u);", "((uint64_t)(gid & 0xFFFFFFu) << 2) | (uint64_t)(subbin & 3u) | ((uint64_t)(subbin >> 2) << 60);"),
        ("    FT_Vector delta = { (FT_Pos)(subbin * 16u), 0 };", "    FT_Vector delta = { (FT_Pos)((subbin & 3u) * 16u), 0 };"),
        ("""        memcpy(t->atlas + (size_t)(ay + r) * UI_ATLAS_DIM + ax, bm->buffer + row, gw);
""", """        memcpy(t->atlas + (size_t)(ay + r) * UI_ATLAS_DIM + ax, bm->buffer + row, gw);
""" + BOLDER),
        ("raster(t, f, gid, subbin);", "raster(t, f, gid, subbin | em->on_dark);"),
        ("    float       shift_x, shift_y, loose, zoom, zoom_y;\n} Emit;", "    float       shift_x, shift_y, loose, zoom, zoom_y;\n    uint32_t    on_dark;\n} Emit;"),
        (POLARITY, POLARITY + ON_DARK),
    ],
}


def patched(place, name, data):
    if (place, name) not in PATCHES:
        return data
    text = data.decode("utf8").replace("\r\n", "\n")
    for old, new in PATCHES[place, name]:
        if text.count(old) != 1:
            sys.exit(f"{place}/{name} isn't that of Blood 0.0.26: {text.count(old)} times {old[:90]!r}")
        text = text.replace(old, new)
    return text.encode("utf8")


def lay_out(workspace):
    """Copies what has changed, so that Blood keeps what it already knows about the rest."""
    found, keep = packages(), set()
    for place, folder in found.items():
        for here, folders, files in os.walk(folder):
            inside = os.path.relpath(here, folder)
            if inside != "." and "package.blood" in files:
                # Another package: it has its own place if it is needed.
                folders[:] = []
                continue
            folders[:] = [f for f in folders if f not in (".git", ".blood", ".github")]
            for name in files:
                if name == "package.lock" or name.endswith(".exe"):
                    continue
                target = os.path.normpath(os.path.join(workspace, place, inside, name))
                keep.add(target)
                with open(os.path.join(here, name), "rb") as f:
                    data = f.read()
                if name == "package.blood":
                    # Here they are all siblings.
                    data = re.sub(rb", source: \.Blood|, source: \.Git \{[^}]*\}", b"", data)
                data = patched(place if inside == "." else place + "/" + inside.replace("\\", "/"), name, data)
                if os.path.exists(target):
                    with open(target, "rb") as f:
                        if f.read() == data:
                            continue
                os.makedirs(os.path.dirname(target), exist_ok=True)
                with open(target, "wb") as f:
                    f.write(data)
    for top in ("apps", "pkg"):
        for here, folders, files in os.walk(os.path.join(workspace, top)):
            folders[:] = [f for f in folders if f != ".blood"]
            for name in files:
                path = os.path.normpath(os.path.join(here, name))
                if path not in keep and name != "package.lock":
                    os.remove(path)
    members = ", ".join(f'"{place}"' for place in sorted(found))
    text = "Workspace {\n    members: [" + members + "]\n}\n"
    path = os.path.join(workspace, "workspace.blood")
    if not os.path.exists(path) or open(path, encoding="utf8").read() != text:
        with open(path, "w", encoding="utf8", newline="\n") as f:
            f.write(text)
        return True
    return False


def environment():
    env = dict(os.environ, BLOOD_STD_STORE=os.path.join(ROOT, "blood", "std-store"))
    env.setdefault("TMPDIR", tempfile.gettempdir())
    # The compiler and the linker that Blood looks for on Windows, when they aren't on the path.
    setup = os.path.join(ROOT, "env.ps1")
    if WINDOWS and os.path.exists(setup):
        script = f". '{setup}' *> $null; Get-ChildItem env: | ForEach-Object {{ \"$($_.Name)=$($_.Value)\" }}"
        out = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script],
                             capture_output=True, encoding="utf8", errors="replace", env=env).stdout
        env.update(line.split("=", 1) for line in out.splitlines() if re.match(r"\w+=", line))
        git = r"C:\Program Files\Git\mingw64"
        env["Path" if "Path" in env else "PATH"] = rf"{git}\libexec\git-core;{git}\bin;" + env.get("Path", env.get("PATH", ""))
    return env


def no_console(exe):
    """Marks the program as one with windows: Windows gives a console of its own to the others when
    they are opened from the desktop, and it stays behind the window."""
    # An antivirus may hold a program that has just been written.
    for wait in range(20):
        try:
            open(exe, "r+b").close()
            break
        except PermissionError:
            time.sleep(wait / 4)
    with open(exe, "r+b") as f:
        f.seek(60)
        header = int.from_bytes(f.read(4), "little")
        f.seek(header)
        if f.read(4) != b"PE\0\0":
            sys.exit(f"{exe} is not a program of Windows")
        f.seek(header + 24 + 68)
        f.write((2).to_bytes(2, "little"))


def main():
    options = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    options.add_argument("what", nargs="?", choices=["build", "check", "test"], default="build")
    options.add_argument("--dev", action="store_true")
    options.add_argument("--out", default=HERE)
    options.add_argument("--only", help="one program, such as ams-term-ssh")
    mine, rest = (sys.argv[1:sys.argv.index("--")], sys.argv[sys.argv.index("--") + 1:]) if "--" in sys.argv else (sys.argv[1:], [])
    args = options.parse_args(mine)
    workspace = os.environ.get("BLOOD_MINI") or os.path.join(ROOT, "mini")
    os.makedirs(workspace, exist_ok=True)
    changed = lay_out(workspace)
    env = environment()
    blood = os.path.join(ROOT, "blood", "blood" + EXE)

    def run(*words):
        p = subprocess.run([blood, *words], cwd=workspace, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        text = p.stdout.decode("utf8", "replace")
        # Blood looks for Visual Studio with a program that not everybody has.
        print("\n".join(l for l in text.splitlines() if "vswhere" not in l and "por lotes" not in l), flush=True)
        return p.returncode

    if changed:
        run("pkg", "lock")
    if rest:
        return run(*rest)
    programs = [p for p in PROGRAMS if args.only in (None, p[0])]
    if args.what == "check":
        return run("check", *[place for _, _, place, _ in programs])
    if args.what == "test":
        return max(run("test", place) for _, _, place, _ in programs if place != "apps/edit")
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    for name, entry, _, _ in programs:
        speed = ["--dev"] if args.dev else ["--release"] if name == "ams-term-ssh" else []
        code = run("build", entry, "-o", os.path.join(out, name + EXE), *speed)
        if code:
            return code
        if WINDOWS and name == "ams-term":
            no_console(os.path.join(out, name + EXE))
    for letters in "OpenMono-Regular.ttf", "ams-term-oblique.ttf":
        shutil.copyfile(os.path.join(HERE, "assets", letters), os.path.join(out, letters))
    for name, about in ABOUT.items() if WINDOWS else ():
        if args.only in (None, name):
            code = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", os.path.join(HERE, "set-resources.ps1"),
                                   "-Exe", os.path.join(out, name + EXE), "-Icon", os.path.join(HERE, "icon.ico"),
                                   "-About", about, "-Version", version()]).returncode
            if code:
                return code
    return 0


sys.exit(main())
