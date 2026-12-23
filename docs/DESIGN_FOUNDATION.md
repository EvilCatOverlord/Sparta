# Sparta Design Foundation

**Status:** foundation applied in slice 1 (dark glass); light theme and MSDF
type require renderer work listed below.
**Token source of truth:** `.m10theme` files loaded through
`Accretion/src/theme.ast` (`theme_load`, `theme_color`, `theme_num`,
`theme_reduced_motion`). CSS-like values below are the reference for future
web/Tauri polish surfaces; the native app reads the theme tokens directly.

---

## 1. Design direction

**Calm local workspace, not a developer HUD.** A near-black navy canvas,
two restrained ambient light fields, frosted navy glass panels, cool cyan-blue
accent for action and selection, violet secondary only in ambient depth.
Content is dense enough to navigate many tabs, with clear overlines, strong
page titles, and quiet metadata. Every interactive control has a visible
hover, pressed, and focus-visible state. Decoration never competes with text.

Brand line: **Sparta — local-first documents**. No cloud badges, no account
nag, no fabricated status indicators.

---

## 2. Color tokens

Semantic IDs from `theme.ast`:

| Token | Theme ID | Dark value | Role |
|---|---:|---|---|
| `accent` | color 0 | `#4FA3F7` | primary actions, active tabs, selection, links |
| `accent2` | color 1 | `#8A6CFF` | ambient depth, secondary accents only |
| `glass_tint` | color 2 | `#0E1524` | panel fill base, sidebar, cards |
| `text_primary` | color 3 | `#F0F4FA` | primary prose, titles |
| `text_secondary` | color 4 | `#9FB0C8` | metadata, overlines, inactive labels |
| `text_on_accent` | color 5 | `#FFFFFF` | labels on accent fills |
| `danger` | color 6 | `#E63846` | destructive/error (not yet used in UI) |

Light theme reference (`light.m10theme`): accent `#1F6FE0`, accent2 `#6B4EE6`,
glass_tint `#EAF1FB`, text `#111827` / `#4B5563`, danger `#DC2626`.

Derived surfaces used by the slice-1 native UI:

| Surface | Recipe / value | Notes |
|---|---|---|
| Canvas base | shader base `#0D0F1A` | ambient glows overlay it |
| Canvas glow A | accent, opacity 0.23, top-left | 2DGS Gaussian, large sigma |
| Canvas glow B | accent2, opacity 0.17, bottom-right | 2DGS Gaussian |
| Canvas glow C | accent, opacity 0.07, center | subtle lift behind glass |
| Sidebar glass | glass_tint × 1.05–1.18 + lift, alpha 0.95 | 1 px border `#33476B`/0.58 |
| Card glass | glass_tint × 1.28 + lift, alpha 0.94 | border `#3A4F73`/0.60, soft shadow |
| Preview surface | `#080C14`–`#0B1220`, alpha 0.92 | accent-tinted border for code pages |
| Active / selected | accent × 0.34–0.58, alpha 0.92 | 1.4 px accent stroke, accent-tinted glow |
| Primary button | accent × 0.72, alpha 0.97 | accent + 12–14% stroke, shadow 12/0.30 |
| Ghost button | `#131A29`, alpha 0.94 | accent × 0.52 stroke, no shadow |
| Subtle button | `#121724`, alpha 0.70 | accent × 0.38 stroke |

Rules:
- Never place gray body text on accent fills; labels on accent are white.
- Accent marks **one primary action** per card/row and the current tab/tree
  row. Everything else is glass + border.
- Text glyphs currently render white by shader; `text_secondary` is therefore
  expressed through size, spacing, and placement until colored text lands.
- Light theme must not be exposed until shader glyph color comes from node
  style (otherwise white text fails contrast on light surfaces).

---

## 3. Typography

### 3.1 Slice-1 native implementation

A 5×7 SDF/bitmap HUD glyph table rendered by `accretion_ui.nsl`.
Advance is `0.65 × size`; mixed case and ASCII punctuation are baked in
Accretion (`d1bf8c0`). Text is uppercase/lowercase as authored; no italics,
no multiple weights yet, no wrapping by the engine (Sparta wraps Markdown
and card copy itself). Placement buffer budget: **512 non-space glyphs**.

Type ramp in use (Accretion `scale` values):

| Role | Size | Line box | Usage |
|---|---:|---:|---|
| Display / brand | 32 | 40 | `Sparta` wordmark, hub title |
| Page H1 | 28 | 38 | document page title |
| Markdown H1 | 22 | 32 | `#` heading in preview |
| Hero / card title | 20 | 32 | document card title |
| Markdown H2 | 18 | 28 | `##` heading |
| Sidebar document title | 17 | 24 | document tree header |
| Section / hit title | 16 | 22 | search hit page title |
| Markdown H3 / button | 15–16 | 25–28 | `###`, body scale 15 |
| Body / code | 14–15 | 22–24 | preview prose and `.ast` source |
| Card description | 12 | 18 | wrapped, max 56 characters |
| Metadata, buttons, tabs | 11–13 | 16–34 | overlines, chips, controls |

Word wrap: card copy 33 chars; Markdown body 84 / headings 58; code 94 at
1280 px. These are constants in slice 1 and should become measured wraps
when the text engine lands.

### 3.2 Target MSDF ramp (next typography slice)

Integrate Accretion's `msdf_font.ast` + Nebula `.msdf` packs so the same
roles render with real outlines, weights 400/600, and per-run color:

| Token | Size / line | Weight | Use |
|---|---|---|---|
| `display` | 32 / 38 | 600 | brand, hub title |
| `title` | 26 / 32 | 600 | page title |
| `heading` | 20 / 28 | 600 | Markdown headings |
| `subheading` | 16 / 24 | 600 | card titles, hit titles |
| `body` | 15 / 24 | 400 | prose, controls |
| `code` | 14 / 22 | 400 mono | Asterism source |
| `meta` | 11 / 16 | 500, tracking +0.04em | overlines, metadata |
| `micro` | 10 / 14 | 500, tracking +0.06em | chips, counts |

Story text measure target: 62–78 characters; code 90–100 columns at 1280.

---

## 4. Spacing, density, radii, elevation

- **Base unit:** 4 px. Working scale: 4, 8, 12, 16, 20, 24, 28, 32, 40.
- **Density:** `ui_density` token (1.0 default). Slice 1 uses:
  sidebar padding 18–20, content padding 26, card padding 18, gaps 8–14,
  control heights 26 (chip/clear), 34–40 (buttons/inputs/tabs), 22–24
  (code/body lines).
- **Radii:** from theme — window 12, button 9, menu 7; applied as
  sidebar 0 (flush shell), cards `window + 4` (16), preview `window + 2`,
  small chips/buttons `radius_button`, accent stripe 2.
- **Borders:** 1.0–1.4 px glass strokes; focus uses shader override 2.0 px
  cyan-accent ring; no border-only clickable targets without a fill.
- **Elevation:** card shadow radius `16 + radius_window`, alpha
  `0.55 × shadow_opacity`; primary button 12/0.30; active tab 8–9/0.18–0.20;
  sidebar and preview surfaces flat (no shadow), ambient glow supplies
  depth.
- **Layout shell:** sidebar fixed 236 px; main column: header block,
  1 px accent-tinted rule, section row, fill-height content, optional
  footer. Document shell: top bar, tab strip, page heading, fill-height
  preview scroll.
- **Glass rule:** fill alpha 0.90–0.97 over ambient glows; never stack more
  than two glass layers (page card → button only).

---

## 5. Component state matrix

Required states (implemented ones are marked):

| Component | Rest | Hover | Pressed | Focus-visible | Selected / Active | Disabled |
|---|---|---|---|---|---|---|
| Primary button | accent×0.72 fill, accent stroke | Accretion hover lift (+0.08 RGB) ✓ | Accretion press darken ×0.75–0.8 ✓ | 2 px focus ring, no layout shift ✓ | n/a | 0.45 alpha, no glow, not focusable — planned |
| Ghost / secondary button | `#131A29` glass fill, 52% accent stroke ✓ | hover lift ✓ | press darken ✓ | focus ring ✓ | active variant uses accent×0.46 fill ✓ | planned |
| Subtle / clear button | 70% glass, 38% accent stroke ✓ | hover lift ✓ | press darken ✓ | focus ring ✓ | n/a | planned |
| Tab (breadcrumb / strip) | ghost button | hover lift ✓ | press darken ✓ | focus ring ✓ | active button style, one per strip ✓ | n/a |
| Document card | glass card, border, shadow ✓ | action button reacts; card itself static | button press | button focus ring | n/a | planned |
| Search hit row | glass row, 4 px accent stripe ✓ | bound labels + Open button; row static | Open press | Open focus ring | n/a | n/a |
| Tree row (outliner) | 82% dark fill, subtle border ✓ | static in slice 1 | static | focusable via Tab but no custom ring state beyond Accretion ✓ | accent×0.34 fill + accent stroke ✓ | planned |
| Search input | dark inset fill, accent border, shadow ✓ | n/a | n/a | focus ring + caret — focus ring ✓, caret missing | n/a | planned |
| Link / breadcrumb | same as ghost button | ✓ | ✓ | ✓ | current tab active | n/a |
| Inline AI panel (later) | right dock glass, collapsed by default | | | | | |

Focus rules: visible ring on every focused control; logical tab order is
creation order (hub: search field, clear, card buttons; document: back,
tree rows, breadcrumb, tabs, Open buttons if any); never trap focus outside
modal dialogs. Slice 1 has no dialogs or menus yet.

---

## 6. Motion

Tokens: `animation_speed` (multiplier), `reduced_motion` (0/1), both already
parsed by `theme.ast`. Slice 1 uses scene rebuilds rather than transitions,
so nothing animates; this is reduced-motion-safe by construction. When
incremental updates land, use:

| Token | Duration | Easing | Use |
|---|---|---|---|
| `motion.instant` | 0 ms | linear | reduced-motion replacement |
| `motion.quick` | 120 ms / speed | cubic-bezier(0.2, 0, 0, 1) | hover/press tint, focus ring |
| `motion.standard` | 180 ms / speed | cubic-bezier(0.2, 0, 0, 1) | tab indicator, row selection |
| `motion.emphasized` | 260 ms / speed | cubic-bezier(0.2, 0.8, 0.2, 1) | panel/menu/dialog enter, workspace switch |
| `motion.exit` | 140 ms / speed | cubic-bezier(0.4, 0, 1, 1) | dismiss/popover exit |

Reduced motion (`reduced_motion = 1`): durations become 0, no spring/scale
bounce, no parallax/glow pulse; state changes are instant or a ≤80 ms
opacity cross-fade only. Never gate information behind animation.

---

## 7. SDF iconography

Planned icon set is drawn as analytic 2D SDF primitives / stroked paths
(not font glyphs, not raster sprites), 20×20 box, 1.6 px stroke, round caps
and joins, rendered with the accent or primary text token:

- `document` (page with folded corner), `folder`, `tab` / `subtabs`
  (branching tree), `markdown` (M + down chevron), `asterism` (bracket pair
  with center dot), `search`, `back`, `forward`, `plus`, `more` (ellipsis),
  `close`, `check`, `warning`, `spark` (AI, used sparingly), `pin`.

Slice 1 uses typographic labels only (no emoji, no placeholder icon font).
Buttons that will gain icons (`Back to Hub`, `Clear`, `Open`, AI) keep their
text labels so icon addition is additive and accessible.

---

## 8. Accessibility and keyboard foundation

- All actionable controls use Accretion focusable button/tree/input nodes
  and respond to real hit testing.
- Tab cycles focus (visible ring), Enter opens the first search hit, Esc
  exits, Backspace edits the query; typing is confined to the focused input.
- Contrast: white glyphs on navy glass exceed 7:1; accent fills keep white
  labels. Light theme is deferred until glyph color is token-driven.
- Do not encode selection by color alone in future work: pair with weight,
  icon, or position (active tab also raises shade + border).
- Copy is plain and declarative; no fake latency spinners or invented AI/status
  text. Mode is explicit: `PREVIEW` versus `EDITING / AUTO-SAVED TO <file>`.
- Editor shortcuts are mirrored by visible toolbar buttons (Edit/Preview,
  Undo, Redo, New Tab) so mouse and keyboard paths both exist.
- Planned: screen-reader roles/names from role fields, keyboard activation
  of focused buttons via Enter/Space, adjustable UI density, 200% zoom.

---

## 9. Slice-1 UI polish audit

Implemented:
- Theme-token driven accent/glass/radius/shadow; ambient 2DGS glows.
- Mixed-case readable font + ASCII punctuation via upstream Accretion change.
- Two coherent screens with empty, results, zero-results, deep-nesting and
  code-page variants; focused, hover and pressed states from Accretion.
- Offscreen deterministic renders at 1280×800 for visual review; live
  Wayland frames verified.

Debt visible in screenshots:
- Bitmap HUD letterforms (largest gap to Tauri-grade polish).
- White-only glyphs block light theme and secondary text hierarchy.
- Fixed text wraps and card heights; no responsive breakpoint yet.
- Large empty card body below the CTA; slice 2 can add recent-edit or child
  tab preview when editing metadata exists (do not add fake data).
- 512-glyph budget constrains copy; must be lifted by MSDF text layer.


---

## 10. Slice-2 UI polish audit (editing)

Implemented:
- **Edit/Preview mode switch** in the top bar; active primary button makes
  the primary action obvious. Mode is restated in the page meta line
  (`EDITING / AUTO-SAVED TO start.md` vs `PREVIEW / start.md / PLAIN FILE`).
- **Source editor view:** line-number gutter `> 001  ` (active line) /
  `  002  `, 14 px code rhythm, 22 px line height, 88-column hard wrap with
  continuation indent, visible `|` caret at the exact column, accent-tinted
  frame when editing, dark preview frame otherwise.
- **Undo / Redo buttons** appear only while editing and sit next to
  Preview and New Tab; same actions are available as Ctrl+Z, Ctrl+Y,
  Ctrl+Shift+Z. Autosave removes a separate Save button and the meta line
  reports save failure if a write fails.
- **Two generation sheets** share the card treatment inside the workspace:
  New Tab (Markdown Page primary, Asterism Code secondary, Cancel subtle)
  and New Document (Create Document primary, Cancel subtle). Input focus is
  reasserted after every scene rebuild; input uses the accent focus ring.
- **Asterism diagnostics:** page meta appends `/ SYNTAX OK` or `/ N ISSUES`;
  diagnostic rows begin `! LINE r:c - ...` and are clickable to jump to the
  line in edit mode. Errors are textual, not color-only.
- **Hub growth:** New Document button in the sidebar under All Documents;
  document/tab counts are live; button uses secondary glass styling.
- **Accessibility:** editor shortcuts for arrows/Home/End/Page/Ctrl words
  work; Tab inserts spaces while editing (buttons remain mouse-reachable;
  leaving edit or modal Tab still cycles focus).

Debt visible or known:
- Selection exists in the buffer (Shift+arrows/Ctrl+A) but has no visual
  highlight; cut/copy/paste and IME are not implemented.
- Caret is a static `|` glyph with no blink option or reduced-motion
  behavior (intentionally no motion yet).
- Click-to-caret lands at the start of the wrapped visual chunk, not the
  exact character column.
- Diagnostic state uses the same white glyph style as body text; a later
  colored-text pass should use warning/danger token tint plus an editor
  gutter marker, never color alone.
- Modal sheets replace the page body instead of floating over a dimmed
  scrim; this avoids overlay/portal machinery but is less spatially direct
  than a true centered dialog.
- MSDF typography, light theme, responsive breakpoints and larger copy
  budgets remain the primary polish items for the next slice.

---

## 11. Slice-3 UI additions

- **Top bar growth:** code pages add a secondary `Check` button before
  `New Tab`; every page adds a secondary `Page` button opening the Page
  Actions sheet. Breadcrumb fill region contracts but still fits three-level
  paths at 1280 px.
- **Page Actions sheet:** glass card in the body region with primary
  `Rename Page`, secondary `Move Up` / `Move Down`, a **danger-token** delete
  button (`danger` color 6 blended dark with red-tinted border), and subtle
  `Cancel`. Delete uses a separate confirmation sheet showing the page title
  and explaining child reparenting.
- **Rename sheet:** same card/input treatment as New Tab; input is prefilled
  with the current title and fully selected only at the data level (typing
  appends; Backspace edits). Enter confirms rename as well as clicking Save.
- **Compiler diagnostics:** failure summary renders as a single `!! ...` row
  above the code body using the same white text (danger tint awaits colored
  glyphs); page meta switches to `COMPILER OK` / `COMPILER ERRORS` /
  `CHECKER UNAVAILABLE` when a check applies to the current tab. Editing
  invalidates compiler status and falls back to instant `SYNTAX OK` /
  `N ISSUES` structural meta until the next check.
- **Copy/paste/auto-indent:** no new visuals; behavior only via standard
  Ctrl+C/X/V and Enter; selection is still caret-only visually.

Remaining in this area: visible selection treatment, system clipboard,
debounced idle compile with all diagnostics, color/weight for error states,
and MSDF typography so code and prose stop sharing the HUD pixel font.

---

## 12. Slice-3b editor/compiler polish

- **Visible selection:** selected glyph runs get a translucent accent-tinted
  highlight rectangle behind the text (not behind line numbers/prefixes).
  The highlight uses the same blue glass family as focused controls
  (`theme accent` mixed toward a readable blue, about 62% alpha, 3 px corner
  radius), so it reads as a text selection rather than a second button state.
  The caret remains the brighter insertion marker at the active end.
- **Compiler feedback states:**
  - `CHECK PENDING` — idle debounce armed after an edit.
  - `COMPILING...` — background job running after layout rebuild.
  - `COMPILER OK` / `COMPILER ERRORS` / `CHECKER UNAVAILABLE` — final state
    with `!! CODE: detail` rows (up to six, deduplicated, 100 chars each)
    rendered above the code body in the same white HUD font.
  - Compiler diagnostics are additive to the instant structural rows so a
    user sees both syntactic structure and full phase/check errors.
- **Responsive document measure:** editor chunk columns and preview body /
  heading / code wrap widths shrink with the window. At 1280 px widths match
  the previous caps (88 / 84 / 58 / 94); at 900×700 document editing and
  preview were visually checked with wrapped paragraphs, intact toolbar and
  readable selection overlays. Hub cards still use a fixed three-column row
  and clip long titles at narrow widths.
- **No motion added:** selection and compiler status appear as deterministic
  state changes; no blink/animation until a reduced-motion token exists.
- **Known visual debt:** compiler error tinting still awaits colored glyphs;
  highlight geometry assumes the HUD advance (0.65 × scale) and will be
  replaced by shaped MSDF ranges; very long selections highlight up to 64
  visible chunks.

---

## 13. Slice-3c color, light theme and hub reflow

- **Colored glyphs:** Accretion now stores per-node text color (`+224..239`)
  and reads it into glyph lanes; glyph capacity rose from 512 to 1024, which
  removes the truncated third search action found in the 3b search frame.
  Every visible label is colored: explicit semantic roles are applied first,
  then uncolored labels receive the theme's primary ink so a theme switch
  cannot leave default-white text on a light surface.
- **Role palette:**
  - Primary ink `text_primary`; secondary `text_secondary`; muted is
    secondary at ~66% alpha.
  - Accent (headings, overlines, active affordances) and accent-2
    (alternate headings, lists, declarations).
  - Success green: dark `#62E2A4`-like mint on dark glass, deep green
    `#0E7A47`-like on light paper.
  - Warning amber: warm `#FFC56E`-like on dark, dark amber `#9A5A00`-like on
    light.
  - Danger from the theme `danger` token, slightly lifted in dark mode.
  - On-accent white for filled primary/active/danger buttons; code teal for
    Markdown code blocks and comments muted.
  - Editor facets: Markdown headings accent, list lines accent-2,
    blockquotes secondary, fences muted; Asterism comments muted,
    declarations accent-2, body primary. These are line-level facets; token
    spans and squiggles remain debt.
- **Light theme:** the sidebar `Switch to Light` / `Switch to Dark` button
  swaps `dark.m10theme`/`light.m10theme` from the current path, reloads the
  theme, and rebuilds. Light surfaces use a pale paper base, near-white glass
  cards, soft blue-gray strokes, lower glow opacity, and pale-blue selection
  highlights with dark text. Primary/active/danger buttons keep accent fills
  with white text. The 1280×800 light frames (hub, document preview,
  selection, New Tab) were visually checked; the 900×700 two-column hub and
  document preview were checked for clipping.
- **Responsive hub cards:** card rows shrink from 314 px to a tighter 250 px
  height and reflow 3 → 2 → 1 columns at 1100 px and 760 px width
  breakpoints. The partial last row is padded with invisible spacer slots so
  remaining cards retain their column width. The hub content is not yet
  scrollable; more than two rows in the narrowest layout will overflow
  vertically.
- **Debt:** true MSDF typography, token-level colored spans/error squiggles,
  system clipboard/IME, atomic writes and file watching, and hub scrolling for
  large libraries remain.

---

## 14. Slice-3d syntax spans, hub scroll and external reload

- **Rich color runs:** Accretion nodes carry up to 32 colored spans
  (`acc_text_add_span`, 24 bytes each in a pointer-owned table). The glyph
  builder selects the first span covering a byte, otherwise the node base
  color, so a single label stays one layout/click target while its glyphs
  carry multiple colors.
- **Asterism source palette:** comments muted, brackets accent, declaration
  and call heads (`F`, `C`, `=`, `I`, `L`, `X`, …) accent-2, `[Ch:…]` and
  `{{S:…}}` payloads teal, other code primary. Structural checker error lines
  switch the whole line to danger red and skip spans until the error is
  fixed, giving an immediate gutter-free error cue while diagnostic rows
  stay amber. Markdown source highlights inline backtick spans teal on top of
  line roles.
- **Hub scrolling:** the hub card rows now sit in a transparent clipped
  scroll view (`hub_scroll_node`); the live loop routes wheel deltas to the
  document scroll in document mode and to the hub scroll in hub mode. Card
  rows keep the 250 px height and 3/2/1 column breakpoints. This removes the
  fixed-viewport limit for larger libraries; the scrollbar is not drawn
  because Accretion's scroll view currently only provides wheel scrolling
  and clipping.
- **External edits:** active file checks run at most every 300 ms, only in
  document mode with no modal open. Differences are adopted into memory
  without writing back, the editor reloads with the caret position preserved
  (undo history resets), and code pages invalidate compiler status and
  re-arm the debounced check. The UI shows the new content on the next frame;
  no toast is shown yet.
- **Debt:** token spans are not used in the code preview or Markdown preview
  (line-level roles there), no squiggles, and no workspace/manifest watcher.
  (Atomic writes later gained native rename/fsync in slice 4h; see section
  23.)

---

## 15. Slice-3e durability and workspace refresh

- **Atomic replacement:** every persistent write goes to a sibling
  `<path>.tmp` and is renamed over the target (same-filesystem rename).
  Readers never see a half-written document/manifest; a crash before rename
  leaves only the temp file. Tests check that no `.tmp` remains after saving.
  (Slice 4h later replaced `/bin/mv` with the native `rename` builtin and
  added `fsync_path` temp + parent fsync; see section 23.)
- **Workspace refresh:** at the hub (no modal), a 500 ms signature check
  combines root entry names with each folder's manifest mtime/size. A change
  reloads the workspace store from disk and rebuilds cards/counts/search.
  This catches externally added, removed, or edited documents without
  restarting; changes made while editing a document appear after returning
  to the hub.
- **Feedback:** workspace refresh is silent (no toast); the hub simply
  repaints with the updated cards. Active file reload is also silent; the
  editor content/caret update and code checks show `CHECK PENDING`. A future
  toast/status affordance would make both changes more legible.
- **Debt:** real conflict detection when both the editor and an external
  process write within the poll window, workspace watching while inside a
  document, and system clipboard/IME remain. (Native rename/fsync landed in
  slice 4h; see section 23.)

---

## 16. Slice-4 repository / code workspace

- **Entry points:** hub sidebar gains `Open Repository` between New Document
  and the theme toggle, opening a sheet with folder-path input and
  `Open Folder` / `Cancel`. Failures show a red error line in the sheet
  (`folder path is empty`, `folder not found`, `path is not a folder`).
  `tools/run.sh [frames] [workspace] [theme] [repo]` can launch directly in
  repository mode; Back to Hub still returns to the document library.
- **Folder browser visual:** reuses doc-sidebar geometry (236 px, glass card,
  blue overline, muted captions, theme switch, autosave note). Main area has
  a top bar (`Up` + `New File` on folder listings; `Edit`/`Preview`,
  `Check`, `Rename`, `Delete`, `Files` on a file as applicable), overline `REPOSITORY / FOLDER` or `REPOSITORY / FILE`, large title, and a
  meta line with the full path. Entries are full-width subtle buttons:
  folders accent + `/` suffix, files primary; hidden dot entries are skipped
  and the visible list caps at 48 sorted names. `.` is presented as
  `Local Repository` / `(launch folder)` so command-line repo launches do not
  show a bare dot as the title.
- **File view:** Markdown keeps the existing heading/accent/code-fence roles;
  all other files use the code renderer/editor and Asterism token spans when
  they contain Asterism syntax. Editing uses the same caret/highlight/undo
  engine and atomic autosave; `save_state` drives the meta warning on failure.
  Sizes: ≤16 KiB edit; 16–64 KiB read-only preview (truncated to 16 KiB);
  >64 KiB refused with a red row in the listing.
- **Debt:** no row-level actions, read-only >16 KiB files are not compiled,
  and binary files under the size limits can show as text. (Folders-first
  ordering, compiler checks and watching landed in slice 4b; file sheets in
  slice 4c; folder action sheets in slice 4d; recursive tree/filter in slice
  4e; see sections 17–20.)


---

## 17. Slice-4b repository depth: checks, watchers, folders-first

- **Folder ordering and signs.** Repository listings sort folders before
  files, then alphabetically (ASCII), with hidden dot entries skipped and a
  48-entry visible cap. Folders keep accent text and a `/` suffix; files stay
  primary. The same order drives `rentries`, click indices, arrow/up
  navigation, and the folder watcher's relist so an externally added folder
  jumps to the folder block.
- **Repository compiler chrome.** Editable `.ast` files ≤16 KiB show the
  document editor's `Check` button and
  status suffixes in the meta line: `/ COMPILER OK` (success), `/ COMPILER
  ERRORS` (danger), `/ CHECKER UNAVAILABLE` (warning), `/ COMPILING...` and
  `/ CHECK PENDING` (warning). Read-only files hide `Edit`/`Preview` and
  `Check`, so 16–64 KiB files are clearly preview-only. Preview mode renders
  up to six red `!! CODE: detail` rows above the source, while editing keeps
  the status line only. `Edit`/`Preview` is a true two-way toggle for
  editable files. Other non-Markdown text files stay plain code with token
  spans but no compiler status or `Check` button (`.md` files remain Markdown).
- **Live repository feedback.** While browsing with no modal open, a folder
  listing relists within 300 ms of external adds/removes/renames. An open
  file picks up external edits into the editor, preserves the clamped caret,
  and rechecks code; an idle tick after autosave does not clear the check.
  Removing an open file or growing it past 64 KiB closes back to the listing
  with a red message. Read-only previews refresh from disk on external
  changes without running the compiler.
- **Debt:** read-only >16 KiB files are not compiled, library modules without
  `main` show the compiler's `LOWER_MAIN_MISSING` error, external file
  detection relies on a 1-second mtime + size signature before content
  comparison, and the repository view is not restored when returning from the
  hub. (File create/rename/delete landed in slice 4c; folder actions in 4d;
  recursive tree/filter in 4e; see sections 18–20.)


---

## 18. Slice-4c repository file sheets: New File, Rename, Delete

- **Folder top bar:** `Up` (secondary) and `New File` (primary accent) sit on
  the right. **New File** opens a centered sheet in the main region with a
  blue `NEW FILE` overline, `Create a file in this folder` title, a wrapped
  caption explaining the `.md` / `.ast` / empty defaults, a focused `FILE
  NAME` field, `Create File` (primary) and `Cancel` (ghost), and the hint
  `ENTER CREATES AND OPENS THE FILE`. The created file opens in the editor
  immediately; `.ast` lands with a valid minimal `main` and `COMPILER OK`,
  `.md` with its heading, other names empty.
- **File top bar:** `Edit`/`Preview` (when ≤16 KiB), `Check` (when `.ast`
  ≤16 KiB), `Rename` (secondary), `Delete` (danger red), `Files`. Rename and
  Delete stay available in read-only previews so large text files can still
  be managed. **Rename File** mirrors the document Rename sheet: `RENAME
  FILE` overline, focused field prefilled with the basename, `Save Name`
  primary and `Cancel`, `ENTER RENAMES THE FILE`. **Delete File** mirrors the
  Delete Page confirmation with the basename shown, a warning that disk
  contents are removed, danger `Delete File` and `Cancel` (Enter does not
  confirm destructive delete).
- **Validation and feedback:** names are validated in the open sheet — empty,
  >120 bytes, leading dot, `/`, `\` or NUL, and existing-target collisions
  (`file already exists`) appear as a red line above the hint without closing
  the sheet. `Rename` to the same basename closes cleanly as a no-op.
  Filesystem failures (`unable to rename file`, `unable to delete file`)
  stay in the sheet; `Cancel` (action 13) clears the repo message and modal
  string. Successful New File/Rename/Delete closes the sheet and rebuilds the
  file view or refreshed folder listing.
- **Compiler scope:** only `.ast` files carry compiler chrome/checks
  (editable ≤16 KiB); other non-Markdown files open as plain code with token
  spans and Rename/Delete/Files but no Check button and no auto compile, so
  creating `notes.txt` or opening JSON/shell files does not produce false
  Asterism diagnostics.
- **Debt:** rename/delete act on the open regular file or current folder
  (no row-level menu or multi-select; folder delete is empty-only); sheet
  lmsg is not announced beyond the red line. Shell file helpers were replaced
  by native `rename`/`unlink`/`rmdir`/`fsync_path` builtins in slice 4h (see
  section 23); folder sheets landed in slice 4d (see section 19).


---

## 19. Slice-4d repository folder sheets: New Folder, Rename Folder, Delete Folder

- **Folder top bar:** inside the repository workspace the folder view shows
  `Up` (secondary), `New File` (primary accent), `New Folder` (secondary),
  and — only when the current folder is not the repository root —
  `Rename Folder` (secondary) and `Delete Folder` (danger red). The buttons
  fit on one row at 1280×800 and use the same label sizing as file view
  actions (`repo-folder.png`). The root hides folder rename/delete and `Up`
  stops there so the workspace boundary is stable.
- **New Folder sheet:** mirrors New File with a blue `NEW FOLDER` overline,
  `Create a folder here` title, caption reminding users to avoid slashes and
  leading dots, focused `FOLDER NAME` field, primary `Create Folder` and
  ghost `Cancel`, plus `ENTER CREATES THE FOLDER`. Creating closes the sheet
  back to the current listing with the new folder sorted into the folder
  block; it does not auto-enter.
- **Rename Folder sheet:** mirrors Rename File: `RENAME FOLDER` overline,
  focused field prefilled with the current folder basename, `Save Name` and
  `Cancel`, hint `ENTER RENAMES THE FOLDER`. A same-name save closes as a
  no-op; a valid rename moves the folder in its parent, updates the current
  path in place, and reloads that folder's listing (empty for a fresh
  folder).
- **Delete Folder sheet:** mirrors Delete File with a danger `Delete Folder`
  button and the folder basename. The copy states the **empty-only** rule:
  non-empty folders keep the sheet open with a red `folder is not empty`
  line; `Cancel` clears the sheet and repo message. Deleting an empty folder
  returns the browser to the parent listing with the folder gone.
- **Validation reuse:** folder names use the same rules as file names
  (non-empty, ≤120 bytes, no leading dot, no `/`, `\` or NUL); existing
  targets show `already exists`, filesystem failures stay in the sheet, and
  the repository root cannot be renamed or deleted even via direct helper
  calls.
- **Debt:** folder actions act only on the current folder (no per-row menu or
  multi-select); non-empty folder deletion is intentionally refused rather
  than recursive. The `/bin/mv`, `/bin/rmdir` dependency was removed by
  native builtins in slice 4h (section 23); recursive tree/filter landed in
  slice 4e (section 20).

---

## 20. Slice-4e repository tree/filter + CosmOS portability boundary

- **Browse strip:** folder view keeps the heading and adds a compact row
  between heading and scroll surface: muted uppercase `FILTER` label, a
  36 px-high text input bound to the filter query, an `All Files` /
  `Folder View` toggle (active style while in tree mode), a ghost `Clear`
  button only when the query is non-empty, and a right-side status caption
  (`FLAT FOLDER`, `RECURSIVE TREE`, or `... / FILTER: query`). It uses the
  same table-like row rhythm as the hub search strip and only appears in
  folder view (not while a file is open or a modal sheet is shown).
- **Tree view:** recursive listings reuse the existing fill-width subtle
  entry rows. Folder paths remain accent-colored with a `/` suffix, file
  paths use primary text, and relative paths read like a compact tree
  (`asterism-guide/forms.md`, `design-atlas/tokens.md`). Clicking a nested
  file opens it in place with the tree preserved behind `Files`; clicking a
  folder enters it in flat folder view with the filter cleared. Empty states
  distinguish an empty folder, no filter matches (`No matching entries`) and
  an empty tree (`No files in this folder tree`).
- **Filter feedback:** filtering is live per keystroke with focus preserved
  through each rebuild; Backspace trims the query; Clear empties it and
  returns focus to the input. Case-insensitive ASCII substring matching is
  intentionally simple and predictable (no glob/regex syntax to explain).
  Caps (120 tree rows, 64 queued folders, 48 flat entries, 120-byte query)
  keep scans bounded and are reflected in the scrollable listing.
- **CosmOS boundary:** `docs/COSMOS_PORTABILITY.md` is the bridge document
  between this Linux Wayland/Vulkan build and a future CosmOS Ring-3 port.
  `tools/portability_check.py` is the guard: core modules stay presentation
  free, shell commands and `/tmp` scratch paths stay in named helper seams,
  and `--report` prints the live boundary inventory. It began as a static
  audit and bring-up order; slice 4n first executed the four headless core
  modules as a native CosmOS Ring-3 ELF over a bounded in-RAM runtime adapter
  (section 29), and slice 4o persists that filesystem in RDFS v2 Object 3
  across QEMU reboots (section 30). Presentation/UI and compiler jobs on
  CosmOS remain future adapters.
- **Debt:** filter is substring only; tree rows are a flat sorted
  relative-path list rather than collapsible nodes; no keyboard row
  navigation in the filter results yet. (Deep recursive tree watching and the
  hidden-entry toggle landed in slice 4g; see section 22.)

---

## 21. Slice-4f editor polish: find-in-page and word delete

- **Find bar placement:** while editing a document page or a repository text
  file, a 44 px strip sits between the page heading and the source surface.
  It follows the browse-strip rhythm: muted `FIND` label, focused query input
  (same glass field style as search/filter), a compact status label
  (`TYPE TO FIND`, `NO MATCHES` in danger red, or `i / N MATCHES` in
  secondary ink), and `Prev` / `Next` secondary buttons plus a ghost `Close`.
  The toolbar gains a `Find` button only while editing (and only for
  editable ≤16 KiB repository files). The strip never appears in preview or
  behind a modal sheet.
- **Selection and navigation:** the active match is selected with the normal
  translucent selection overlay and caret-following scroll, so the result is
  visible without extra decoration. Enter/Shift+Enter and Prev/Next wrap
  around the buffer, and the query field keeps focus through each rebuild
  (including after navigation) so repeated typing or stepping never leaks
  keys into the document. Typing starts from the first match; opening with
  Ctrl+F starts at the caret. Escape closes the bar and collapses the
  selection to its end, leaving the query for next time; when the bar is not
  open Escape continues to close the window.
- **Word delete:** Ctrl+Backspace/Ctrl+Delete use the existing word-motion
  boundaries and one undo checkpoint, deleting an active selection first if
  present. No new visual chrome is required.
- **Debt:** substring search only (ASCII case-insensitive, no regex or
  whole-word toggle), 120-byte query cap, editing-only, no persistent match
  list beyond count/index; toolbar row now carries Find/Undo/Redo/Check/New
  Tab/Page and can crowd narrow windows.


---

## 22. Slice-4g repository depth II: deep tree watching + hidden entries

- **Show Hidden affordance:** the repository sidebar adds a full-width
  `Show Hidden` / `Hide Hidden` button between the description and the theme
  toggle. It keeps the repository view controls in the sidebar (away from the
  already dense folder top bar and browse strip) and uses the same secondary
  button style; the label flips when dot entries are visible. Flat and tree
  listings include hidden dot folders/files (for example `.sparta` and
  `.sparta/manifest.json`) while always skipping `.` and `..`; the flag
  persists across folder navigation and resets to hidden when opening a
  repository.
- **Deep watching feedback:** recursive tree view now refreshes itself within
  the 300 ms repository watch gate when files/folders are added, removed or
  renamed inside nested subfolders. The watcher compares a bounded recursive
  signature (directory markers + relative path bytes + entry type/name
  bytes, capped at 120 entries and 64 queued folders) and relists through the
  same tree scan, so filter and sort order remain consistent. Flat mode keeps
  the existing top-directory hash.
- **Debt:** hidden entries count toward the 48/120 caps; changes beyond the
  bounded signature caps are not watched; rename/delete still act on the open
  file/current folder rather than a selected row; no collapsible tree nodes
  or keyboard row navigation yet.


---

## 23. Slice-4h durable native persistence (upstream builtins + Sparta wiring)

- **Upstream AsterismLang (`664d4a1`):** adds `rename(old,new)`
  (`renameat(264)`), `rmdir(path)` (`unlinkat(263, AT_REMOVEDIR)`),
  `fsync_path(path)` (openat(257)+fsync(74)+close) and zeroes the flags
  register before `unlinkat` in `unlink` so file cleanup/deletion no longer
  depends on a stale `rdx`. The self-hosted compiler was rebuilt through
  `tools/build_native.sh`, certified byte-identically for two generations,
  and the full 255-case native manifest passes (including the new
  `fs_builtins_smoke` test).
- **Sparta store writes:** `sp_write_file` remains sibling-temp, now closes
  the temp, fsyncs it with `fsync_path`, renames with the native `rename`
  builtin, fsyncs the parent directory best-effort, and unlinks the temp on
  any write/fsync/rename failure. No `/bin/mv`; readers still see either the
  old or the complete new file.
- **Repository actions and compiler cleanup:** `spa_mv` → native `rename`,
  `spa_rm_one`/`spa_rm` → native `unlink`, `spa_rmdir` → native `rmdir`, each
  best-effort fsyncing the affected parent directory after success. Compiler
  temp cleanup now uses native `unlink`; only `/bin/sh` compiler checks and
  `/bin/sleep` test waits remain as host commands.
- **Verification:** `test_core` adds durable overwrite/truncation checks (no
  `.tmp` left), rename-over-directory failure cleanup, and missing-parent
  failure; all prior core/UI/repo tests exercise the native helpers;
  `tools/portability_check.py` narrows shell confinement and adds
  `rename`/`rmdir`/`fsync_path` to the documented core builtin seam.
- **Debt:** parent-directory fsync is best-effort (failure does not roll
  back the saved file); at this slice the editor still had no system
  clipboard, IME, mouse-drag selection or true MSDF typography, and CosmOS
  Ring-3 still needed the native adapter backend behind these builtins.
  (Diagnostic squiggles landed in 4i — section 24; mouse drag in 4j — section
  25; system clipboard in 4m — section 28; headless Ring-3 core in 4n —
  section 29; IME/MSDF and persistent CosmOS adapters remain.)


---

## 24. Slice-4i diagnostic squiggles, repo structural checker and exact-column jumps

- **Where squiggles appear:** structural checker errors (unmatched closing or
  unclosed opening brackets) now draw a red three-segment zigzag underline
  beneath the offending glyph in both the document Asterism source editor and
  the repository `.ast` editor. The mark uses the theme error role (role 8)
  so it follows dark/light switching, and is clamped to the label's scroll
  clip so scrolling hides offscreen marks cleanly.
- **Overlay pipeline:** `ap+272` stores a 512-byte table of up to 16
  diagnostic records (`lid`, label glyph index). `spa_edit_render` maps each
  checker `(line,col)` to the wrapped chunk label that contains it, adjusts
  for wrapping and for any inserted caret `|`, and records the glyph index
  after the 7-character gutter prefix. The shared overlay pool (selection +
  squiggles, 64 nodes / 250 scene nodes) now allocates through
  `spa_ov_alloc`, is reset at the start of every `spa_sel_overlay` pass, and
  hides unused nodes after drawing. Squiggle segments bind the chunk's
  action-20 caret mapping so clicks on the underline do not get swallowed.
- **Repository parity:** editing repository `.ast` files now runs
  `ast_check_into` on the editor text on each rebuild, rendering instant
  `! LINE r:c - message` rows above the editor (ahead of compiler diagnostics
  when present) and driving the same red error-line role 8 + squiggle marks.
  Previously only document code pages ran the local structural checker.
- **Exact-column jump:** diagnostic rows bind action 21 with
  `arg = line<<16 | col`. Clicking enters edit mode if needed, decodes line
  and column, clamps `col-1` to the line length, and places the caret at that
  exact offset. This replaces the old line-start-only jump.
- **Caret-glyph shift bug fixed:** the end-of-line caret insertion branch in
  `spa_edit_render` previously had a multi-statement `I` branch without a
  `Seq`, so its else assignment ran at non-end caret positions and could
  shift selection/squiggle offsets by the chunk length. Wrapping both
  assignments in `Seq` keeps `coff` correct; `selection.png` and
  `light-selection.png` shifted pixel-wise as a result, and the repo test
  asserts the squiggle glyph index moves from 7 to 8 when the caret arrives
  before the error glyph.
- **Verification and visual:** `--ui-test` checks document marks and clearing;
  `--ui-test-repo` checks repo marks, action-21 row click (arg 65537), caret
  placement and glyph shift; `tools/check.sh --gpu` adds mode 14 (insert `]`
  at line 2 start of `Document Shape` in a disposable shot workspace) for
  `docs/screenshots/squiggle.png` (22 frames total). The first frame shows
  `LINE 2:1 - unmatched closing bracket`, the red line, and the zigzag under
  the leading `]`.
- **Debt:** compiler diagnostics still have no line/column payload so they
  get neither click-jump nor squiggles; structural squiggles are capped at
  16 marks sharing the 64-node overlay pool with selection highlights;
  Mac-style auto-pairing/diagnostic quick-fix UI, system clipboard/IME, true
  MSDF typography and the CosmOS Ring-3 backend remain. (Mouse drag selection
  landed in slice 4j; see section 25.)


---

## 25. Slice-4j exact-column mouse caret and drag selection

- **Layout records for every chunk:** `spa_edit_render` now appends a 16-byte
  record for every rendered label chunk (`lid`, buffer chunk start/end, caret
  display offset) into `ap+192` instead of only selected chunks. Selection
  highlights still intersect each record with the selected byte range, while
  the same table gives pointer hit-testing every visible/wrapped row and
  chunk without scanning scene text. Unused capacity remains 512 records.
- **Pointer-to-offset mapping:** `spa_editor_offset_at(ap, px, py)` chooses
  the vertically nearest chunk row after clamping pointer Y to the label's
  scroll clip; X is rounded to the nearest 9.1 px glyph boundary measured
  from `lx + 10 + 7*9.1` (7 gutter chars), using threshold comparisons so no
  float-to-int cast is needed. The display boundary is translated through
  the chunk's caret `|` offset (`coff`) back to a buffer byte offset and
  clamped to `ed_len`. Wrapped chunks are ordinary records in the same list,
  so drag mapping works across wrapped rows; the caret glyph before/within a
  chunk shifts boundaries correctly.
- **Drag state and live loop:** `ap+280` (`drag_active`) is set by
  `spa_editor_drag_begin` only when mode is document/repository, editing is
  on, no modal is open, and the pointer-down hit node maps to click action
  20. Begin maps the pointer to an exact byte offset, places caret=anchor
  with `ed_set_caret`, and the live loop rebuilds. While moving,
  `spa_editor_drag_move` calls `ed_set_caret_keep` (anchor preserved; works
  forwards or backwards) and only returns 1 when the caret offset changes;
  the live loop then rebuilds and refreshes its `ui` pointer. On button up,
  `spa_editor_drag_end` applies the final pointer offset, clears the flag,
  and the loop suppresses the legacy action-20 click (which would otherwise
  jump back to the chunk start) and rebuilds; non-editor clicks keep the
  existing `spa_handle_click` path. A click without movement now places the
  caret at the exact column instead of the chunk start.
- **Testing and visual:** `spa_ui_drag(ap, ui, x0, y0, x1, y1)` mirrors the
  live down/move/up sequence through the same drag helpers. The UI test finds
  the `Start Here` line-3 chunk (`arg=14`) label bounds, drags across
  `Sparta` (`x = gx+1` to `gx+63.7`, accounting for the caret glyph inserted
  after beginning the drag), and asserts selection bytes 14..20 equal
  `Sparta` before collapsing the caret back to 0. `spa_shot` mode 15 repeats
  a similar drag across `Sparta keeps` on the real workspace for
  `docs/screenshots/drag-select.png` (23 GPU frames total).
- **Debt:** pointer mapping assumes the 7-glyph gutter and monospace 9.1 px
  advance (must be revisited for true MSDF text); selection highlights and
  squiggles share the 64-node overlay pool; system clipboard/IME, MSDF
  typography and the CosmOS Ring-3 backend remain. (Drag auto-scroll and
  double-click word selection landed in slice 4k; see section 26.)


---

## 26. Slice-4k double-click word selection, drag auto-scroll and minimal scroll

- **Upstream button timestamp:** Nebula now stores the Wayland left-button
  `time` argument in NrtWl `+844` and exposes `nrt_wl_btn_time(wl)` (cleared
  with the other input edges). Double-click timing therefore uses the
  compositor's millisecond event timestamp instead of a host clock; the
  CosmOS input bridge only needs to supply the same timestamp on pointer
  button events.
- **Double-click word selection:** `spa_editor_pointer_down(ap, hit, px, py,
  now_ms)` replaces the direct drag-begin call from the live loop. It gates
  on the same editor conditions, maps the exact offset, and compares against
  the last editor click (`ap+284` ms, f32 coordinates at `+296/+300`). A
  second press within 420 ms and 6 px axis distance calls
  `spa_editor_select_word(ap, off)`: it materializes the buffer text, requires
  an `ed_is_word` byte (ASCII alnum, `_` or `-`), scans to the word boundaries
  with stop flags, and calls `ed_select_range`. Success sets drag state 2
  (awaiting button-up); `spa_editor_drag_end` clears state 2 without
  remapping and returns 1 so the up click is suppressed and the selection
  stays. Normal presses still enter state 1 and store the click sample.
- **Drag auto-scroll:** `spa_editor_autoscroll(ap, ui, px, py, now_ns)` runs
  once per live frame. It only acts in drag state 1, takes the scroll clip
  from the first chunk label, ignores pointers inside the clip, throttles to
  40 ms via `ap+288`, scrolls ±26 px (22 px row + 4 px panel gap) with
  `acc_on_scroll` (layout re-solve), and maps the clamped pointer to the edge
  visible row through `spa_editor_drag_move`; it reports 1 when scroll or
  caret changed so the loop rebuilds and refreshes `ui`. This replaces the
  4j limitation where dragging past the viewport simply clamped to the edge.
- **Minimal caret-follow scroll:** `spa_edit_scroll` previously always set
  `target = 22 * max(0, vis-3)`, which snapped wheel-scrolled/auto-scrolled
  views back and ignored the 4 px gap between 22 px label rows. It now reads
  the scroll view's current offset and height, uses the true 26 px pitch, and
  only moves when the caret row leaves a one-row margin: upward to
  `max(0,row-26)` or downward to `rowbot-(vh-26)`, otherwise preserving the
  current scroll. This keeps drag auto-scroll and wheel scrolling stable
  across rebuilds.
- **Verification:** `--ui-test` simulates a single click followed 300 ms
  later by a second same-point click on `Sparta` (state 2 then 0, selected
  bytes 14..20, text `Sparta`, `dblclick=1`). `--ui-test-repo` writes a
  generated 90-line `longtest.md`, begins a drag on line 1, calls autoscroll
  six times at 50 ms intervals with the pointer below the scroll clip,
  asserts a positive scroll offset, selection beyond byte 60, and positive
  scroll offset retained after drag-end + rebuild (`autoscroll=1`), then
  deletes the file. All 23 GPU frames remain pixel-identical to slice 4j.
- **Debt:** auto-scroll is discrete per 40 ms frame with no inertia; system
  clipboard/IME, MSDF typography and the CosmOS Ring-3 backend remain.
  (Triple-click line selection and word-granularity drag landed in slice 4l;
  see section 27.)


---

## 27. Slice-4l selection model: Shift+click, word drag, triple-click line

- **Shift+click range extension:** live pointer-down now calls
  `spa_editor_pointer_down_mod(ap, hit, px, py, now_ms, shift)` where Shift
  comes from `nrt_wl_kbd_mods(wl)` bit 1. When Shift is held on an editor
  chunk hit, it maps the pointer to the exact offset and calls
  `ed_set_caret_keep` so the existing selection anchor stays fixed while the
  caret jumps to the click, then enters char-drag state 1. The click sample
  is cleared so a shifted click never counts toward double/triple click.
- **Click-count state:** the click sample now stores a count at `ap+304`
  beside the last time and f32 coordinates. Same-point presses within 420 ms
  and 6 px increment the count (2 = word, 3 = line). Double-click success
  keeps the sample at count 2 so a third press still in the window becomes a
  triple click; triple-click and shifted clicks reset the sample to -1/0.
- **Word-granularity drag:** double-click selects the ASCII word
  (alnum + `_`/`-`) via `spa_editor_word_at`, which stores the word bounds as
  drag anchors at `ap+308/+312` and selects it. Drag state 2 then uses
  `spa_editor_drag_move` to map the pointer, find the word under it (or the
  byte immediately after a word's last byte), and select
  `min(anchor_start, word_start) .. max(anchor_end, word_end)` in either
  direction; movement over whitespace leaves the selection unchanged and
  moving back over the original word shrinks to that word. Drag auto-scroll
  accepts states 1 or 2 at this slice (4m adds state 3), so word drags also
  scroll at clip edges.
- **Triple-click line selection:** the third same-point press calls
  `spa_editor_select_line`, which resolves the 0-based line at the pointer,
  computes `ed_line_start`/`ed_line_end_of`, includes the trailing newline
  when present, and selects the whole line (state 3). At this slice state 3
  ignores drag movement; slice 4m extends it into line-granularity drag (see
  section 28), while `spa_editor_drag_end` still clears state 2/3 without
  remapping so the selection survives button-up while the click is
  suppressed.
- **Verification:** `--ui-test` checks Shift+click from caret 20 to 26 gives
  `" keeps"`; double-click selects `"Sparta"` at state 2; word-drag to the
  end of `"keeps"` extends to `"Sparta keeps"` (14..26) and persists after
  button-up; third click within 420 ms selects line 3 bytes 14..66 (52 chars,
  starts with `S`, ends in newline) at state 3, then states clear to 0
  (`shift=1 dblclick=1 wordrag=1 triple=1`). Repo autoscroll and all prior
  tests remain passing. All 23 GPU frames remain pixel-identical.
- **Debt:** word rules are ASCII alnum/`_`/`-` only; multi-click tolerates
  only 6 px pointer drift and 420 ms gaps; IME, MSDF typography and the
  CosmOS Ring-3 backend remain. (Line-granularity drag and system clipboard
  landed in slice 4m; see section 28.)


---

## 28. Slice-4m system clipboard and line-granularity drag

- **Upstream clipboard in Nebula (`74d0ffd`):** `wl_surface.ast` binds
  `wl_data_device_manager` v1 once a seat and manager exist and creates a
  `wl_data_device` with listeners for data offers and selection. Offer mime
  strings are folded into a bit mask preferring `text/plain;charset=utf-8`,
  `UTF8_STRING`, `text/plain;charset=UTF-8`, then `text/plain`; selection and
  offer changes update a revision counter at NrtWl `+1252`, and superseded
  offers are released with the destroy request. Keyboard enter/key and
  pointer button callbacks record the latest Wayland input serial
  (`+1248`) for `set_selection` and `accept`.
  `nrt_wl_clip_copy(wl, text)` copies up to 32767 bytes into a lazily
  allocated 32 KiB buffer (`+1208`), creates a `wl_data_source` with MIME
  offers, calls `set_selection` using the latest serial and flushes; its
  `send` callback loops libc `write` over the stored bytes and closes the fd,
  while `cancelled` destroys a superseded source. `nrt_wl_clip_paste_str(wl,
  cap)` creates a pipe (`pipe2(O_CLOEXEC)`), calls `accept` + `receive` on
  the selected offer, roundtrips to flush the fd (and dispatch our own
  source.send on self-paste), closes the write end, then polls/reads up to
  `cap-1` bytes (300 ms first wait, 40 ms slices, 64-poll/32767-byte cap),
  NUL-terminates, duplicates with libc `strdup` and returns; `nrt_wl_str_free`
  releases it with libc `free`. `nrt_wl_clip_has`, `nrt_wl_clip_rev` and
  `nrt_wl_input_serial` expose state. Upstream AsterismLang (`d484204`) adds
  `pipe2`, `strdup` and `free` to the closed libc Ext list; the compiler was
  rebuilt and certified exact seed→G1→G2 with 255/255 native tests.
- **Sparta integration:** `spa_clip_copy` and `spa_clip_cut` populate the
  internal clipboard and, when `ap+40` is a live window, call
  `nrt_wl_clip_copy` with the selected range text (system copy failure is
  ignored). `spa_clip_paste` first calls `nrt_wl_clip_paste_str(wl, 16384)`
  when a window exists, inserts non-empty text with `ed_insert_str`, frees
  the temporary string and returns that result; with no system text offer or
  no live window (all headless suites) it falls back to the internal
  clipboard unchanged. This keeps `Ctrl+C/X/V` working with desktop apps
  while preserving deterministic no-Wayland tests.
- **Line-granularity drag (state 3):** `spa_editor_line_at(ap, off)` resolves
  the whole 0-based line (`ed_len`, `ed_line_of`, `ed_line_start`,
  `ed_line_end_of`), includes its trailing newline when present, stores
  bounds at `ap+316/+320` and returns 1. `spa_editor_select_line` now calls
  it, stores the original line bounds as the drag anchor at `ap+308/+312`
  and selects the line. `spa_editor_drag_move` state 3 maps the pointer
  offset, resolves the line under it, unions the anchor and pointer line
  bounds (`min(start)..max(end)`), selects when changed and returns 1 in
  either drag direction; moving back onto the anchor line shrinks to that
  line. State 3 no longer ignores drag movement, autoscroll accepts states
  1/2/3, and button-up clears state 3 without remapping so the final range
  stays. Word drag (state 2) still uses the same `+308/+312` anchor slots.
- **Verification:** `--ui-test` (`... triple=1 linedrag=1`) triple-clicks
  `Start Here` line 2 (bytes 14..66), locates the line-4 chunk containing
  byte 70, drags there in state 3, asserts selection 14..111 (97 bytes, byte
  52 is the blank-line newline, contains `- One tab`), drags back to the
  anchor pointer and asserts 14..66, drags to line 4 again and ends the drag
  (state 0, selection still 14..111), then collapses for the existing tests.
  Headless internal clipboard checks still pass. Live KDE Wayland checks
  (outside `check.sh`): self copy/paste in one Sparta window, a second Sparta
  window pasting the first's selection, and the second window replacing the
  selection causing the first source to be cancelled cleanly. All 23 GPU
  frames remain pixel-identical; the portability boundary still reports
  `core_pure=1 shell_confined=1 wayland_confined=1` (the clipboard helper
  calls live inside Nebula's `wl_surface.ast`, not `src/core`).
- **Debt:** selection text only (no rich formats, images or DnD); copy caps
  at 32 KiB and paste at 16 KiB; paste blocks up to the poll window waiting
  for external sources; line drag works on logical `\n` lines rather than
  wrapped visual rows; IME, true MSDF typography and the CosmOS Ring-3
  adapters remain. (Headless core bring-up landed in slice 4n; see
  section 29.)


---

## 29. Slice-4n CosmOS Ring-3 headless core bring-up

- **Sibling symlink and upstream reuse:** `deps/cosmos -> ../../CosmOS`
  tracks the sibling checkout. No CosmOS kernel edit or fork was needed:
  `src/cosmos/sparta_core_r3.ast` is compiled with the existing
  AsterismLang `--emit-ring0-object` lane, linked with upstream
  `user/crt0_r3.S` + `user/user.ld`, and booted through the existing
  `mkrdfs` RDFS v2 image + K94 `-nvbt` kernel path (`nvme_boot_exec.ast`
  loads Object 2 and spawns it with handle 0 = `rdfs_srv` endpoint).
- **Runtime shim (`src/cosmos/runtime.ast` + `runtime_asm.S`):** imported
  into the same compilation unit as the core modules so `rt_*` fixups bind
  locally and only one `asterism_ring0_init_strings` exists. It implements
  the string/pointer runtime calls lowered from builtins: `rt_ptr_alloc`/
  `rt_ptr_free` over a 64 MiB demand-paged arena at `0x8300000000` via
  `sys_vm_reserve` (bump allocation, top-rewind free), `rt_strlen`,
  `rt_byte`, `rt_chr`, `rt_cat`, `rt_sub`, `rt_at`, and a no-op accepting
  `rt_region_activate` (managed region guards are off in ring0 object mode).
  `runtime_asm.S` defines `rt_streq` in ~20 instructions because
  AsterismLang reserves that intrinsic alias and rejects a same-named
  Asterism function; `crt0_r3.S` supplies pointer load/store helpers,
  `rt_str_ptr` and the `sys_*` syscall wrappers.
- **Bounded in-RAM filesystem adapter:** static BSS tables hold up to 128
  entries, 32 open handles, and root `/`; files allocate/reuse a 64 KiB
  buffer. `rt_mkdir`, `rt_unlink`, `rt_rename`, `rt_rmdir`, `rt_stat_mode`
  (16384 dir / 32768 file / -1 missing), `rt_dirent` (direct children in
  insertion order, dot-free), `rt_readfile`, `rt_bopen`, `rt_bwrite_buf`,
  `rt_bclose`, and `rt_fsync_path` implement the builtin-compatible surface
  used by `store.ast`/`editor.ast`. This is a bring-up adapter, not RDFS
  persistence: data is volatile, capped, and rebuilt empty each boot.
- **Core gate (`src/cosmos/sparta_core_r3.ast`):** `r3_main` checks the real
  `editor.ast` (text, line count, range selection, checkpointed delete +
  undo, insert/undo/redo, case-insensitive find + match count, word delete +
  undo, `ed_save_file`/`ed_load_file` line), `asterism_check.ast` (valid,
  unmatched `]`, two unclosed brackets with line/column/code, compiler-log
  dedupe), `store.ast` (mkdir, `sp_create_doc`, nested `sp_tab_add`,
  `sp_tab_set_body`, `sp_save_doc`, manifest/temp checks, reset +
  `sp_load_workspace`, hierarchy, search body/case/title-score/empty,
  rename, delete reparenting, save/reload and re-search). Failures log
  numeric codes via `sys_log`; success logs `[SPARTA-R3] core_ok=1`.
- **Tool + audit:** `tools/cosmos_check.sh` (or `tools/check.sh --cosmos`)
  compiles one ring0 object, assembles the helpers, links a 121 KiB EXEC at
  `0x8000000000`, builds upstream `mkrdfs`, writes a 16 MiB NVMe image with
  the ELF as Object 2, copies `deps/cosmos/build/kernel.elf` to
  `kernel-nvbt.elf`, runs QEMU (KVM when `/dev/kvm` is accessible; `QEMU=`
  override), requires `[ASTR-K94] nvme_rdfs_boot_exec=OK` and
  `[SPARTA-R3] core_ok=1` with QEMU status 1 (guest exit 0), and prints
  `ok sparta_cosmos_r3`. `tools/portability_check.py` now audits
  `src/cosmos/*.ast`: allowed imports (`runtime.ast` + four core modules),
  only `sys_vm_reserve`/`sys_log`/`sys_log_str` Exts, no host OS calls or
  `/bin`/`/tmp` paths.
- **Debt:** at this slice the RAM FS was volatile and limited (128 entries,
  64 KiB files, 32 handles, no symlinks/permissions/mtime); RDFS v2 currently
  lacks a general path delete/list/stat surface, so a persistent adapter
  needs deliberate design. (Slice 4o adds an SPFS v1 snapshot persisted in
  RDFS v2 Object 3 across reboots; see section 30.) Compiler checks/jobs, UI
  presentation, input/clipboard/IME, and theme asset loading are still
  Linux-side; editor clipboard tests in Ring-3 are not exercising the live
  Wayland selection (headless core does not call app functions).


---

## 30. Slice-4o RDFS v2 persistence for the Ring-3 core + K94 boot fix

- **Upstream CosmOS K94 wait bug (`e6797ec`):** `user/nvme_boot_exec.ast`
  polled `PROC_OP_WAIT_NOHANG` and treated any `>= 0` result as child exit.
  `proc5_wait_nohang` returns `0` both for "child still live" and "child
  exited 0", so the parent could proceed to unmap SHM, send rdfs_srv
  shutdown and exit while the child had barely started; any child that used
  handle 0 (rdfs endpoint) then got `-9` disconnected errors. The parent now
  blocks in `PROC_OP_WAIT` (`sys_proc_op:1:pid:0`) before shutting down
  rdfs_srv. The kernel/ELF were rebuilt and the fix is committed upstream.
- **Snapshot format and writer (`src/cosmos/runtime.ast`):**
  - `RfsHdr` gains `xva`, `xshm`, `rdfs`, `dirty`; ring-3 Ext declarations
    add `sys_ipc_call` and `sys_shm_op`.
  - Every mutating FS helper (`rfs_add`, `bopen`, `bwrite_buf`, `unlink`,
    `rename`, `rmdir`) sets `dirty=1`. `rt_fsync_path` validates existence as
    before, then if `rdfs != 0` and `dirty != 0` calls `rfs_save`; a failed
    save makes `fsync_path` return 0. `sp_write_file`'s temp-fsync and
    parent-fsync therefore each persist a snapshot, including the rename
    result on the second commit.
  - `rfs_save` computes total size `16 + Σ(12 + plen+1 + dlen)` for live
    non-root entries (cap 1 MiB), allocates a serialization buffer, writes
    header `[magic 0x53465053, version 1, count, reserved]` and entries
    `[kind, plen+1, dlen, NUL path, data]`, then writes RDFS Object 3
    (`m0=(3<<8)|11`, `m1=(blk<<16)|nblks`) in up-to-16-block chunks through
    the attached 64 KiB SHM window (zeroing each chunk first), and finishes
    with `TXG_COMMIT` (`op 8`). Success clears `dirty`; any nonzero RDFS
    reply or commit ≤0 fails.
- **Snapshot loader (`rfs_load` called from `rfs_init` before `ready=1`):**
  pings handle 0 (`op 0` expects `0x52444632`), attaches SHM (`op 10`),
  maps RW at `0x8040000000` via `sys_shm_op(1, h, va)`, reads Object 3 size
  (`op 13`, must be 17..1 MiB), streams blocks via `op 12` into a heap
  buffer, checks magic/version/count ≤128, validates each entry with
  `rfs_ent_ok` (kind 1/2, path 1..240 incl NUL, data 0..65536, in-bounds),
  calls `rfs_add` for each path and allocates/copies file data buffers, and
  leaves `dirty=0`. A blank/zero initial Object 3 (magic mismatch) leaves
  the FS fresh; malformed snapshots roll `n` back to 1 (root only).
- **Boot image + two-boot gate (`tools/cosmos_check.sh`):**
  - `mkrdfs` now gets `sparta_core.elf` as Object 2 and a sparse zero
    `sparta_store.bin` (4096 bytes) as Object 3.
  - Boot 1 runs `sparta_core_r3.ast` phase A: root `/ws` absent →
    `stat_mode` triggers init/load (blank) → creates `mkdir /ws`, runs the
    editor/checker/store/search suite, saves docs and commits each write via
    `fsync_path`. It logs `[SPARTA-R3] core_ok=1` and `new_ok=1`; the QEMU
    NVMe image md5 changes.
  - Boot 2 starts a new QEMU process on the same image; `stat_mode("/ws")`
    loads Object 3 from NVMe (verified count=8, n=9 with root), phase B
    reloads the workspace and asserts document/tab titles, kinds, parent/
    depth links, body contents, editor.txt marker text, search hits/scores
    and manifest/page file modes. It logs `core_ok=1` + `reload_ok=1`.
  - Both boots must show `[ASTR-K94] nvme_rdfs_boot_exec=OK`, QEMU exit 1
    (guest exit 0), and no `core_FAIL`; the script checks that the CosmOS
    kernel is newer than `user/nvme_boot_exec.ast`.
- **Audit:** `tools/portability_check.py` permits the two new Exts on
  `src/cosmos/*.ast` and its report now shows `sys_ipc_call=1, sys_log=1,
  sys_log_str=1, sys_shm_op=1, sys_vm_reserve=1`.
- **Verification:** `tools/check.sh --gpu --cosmos` passes all Linux suites,
  23 GPU frames, and prints `ok sparta_cosmos_r3 (CosmOS Ring-3 headless
  core + RDFS reboot persistence gate passed)`; existing tracked screenshots
  are pixel-identical; live Wayland smoke exits 0 in dark, light and repo
  modes.
- **Debt:** one whole-FS snapshot object rather than per-file RDFS objects;
  capped at 1 MiB/128 entries/64 KiB files/32 handles; no symlinks, perms,
  mtimes, crash-consistency beyond the single atomic TXG commit, or RDFS
  path namespace mapping; every `fsync_path` writes the whole snapshot;
  compiler jobs, UI/presentation, clipboard/IME and themes remain Linux-side.

## 31. Slice-4p uncapped dynamic storage (no artificial limits)

The founding requirement is *unlimited* documents, tabs, nesting, and page
size (a 300+ document account must load whole). Slice 4p removes every
artificial storage cap properly — dynamic arrays, not bigger constants —
while keeping deliberate budget/display gates (compiler ≤16 KiB, preview
first-16 KiB display, hub top-64 ranked hits, overlay pools) documented as
such.

- **Store (`src/core/store.ast`):** fixed `[R:sp_tabs:512]` / `[R:sp_docs:64]`
  regions replaced by doubling `ptr_alloc` arrays owned by `SpState`
  (`docs`/`tabs`/`hits` pointers + capacities; SpTab stride 64, SpDoc/SpHit
  stride 32). ~180 typed-region accesses became inline `ptr_load/store`
  with `sp_as_str` (typed-region roundtrip) for string reads and `str_ptr`
  for writes. Growable Asterism regions were evaluated and rejected for
  the store (writes outside an active scope fault; `region_alloc` bases do
  not match dense indices after deletes/resets). `sp_reset` frees arrays.
  `sp_save_doc` now streams manifest pieces to the temp file
  (`sp_fd_put`) instead of concatenating the whole manifest in the string
  arena (O(manifest²) arena bytes capped tab counts in practice), and
  `sp_write_file_buf` writes raw buffers atomically for editor autosave.
- **Search (`src/core/search.ast`):** dynamic top-K hit array
  (`sp_ensure_hits` sizes it to the caller's limit; insertion is top-K
  against the live capacity). The hub still requests/renders the top 64.
- **Editor (`src/core/editor.ast`):** 128-byte header with growable text
  (`ed_ensure_cap`, doubling) and growable undo/redo snapshot-pointer
  stacks; snapshots are variable-size allocations
  (`[len][caret][8 reserved][bytes]`). Range/line/full-text extraction is
  divide-and-conquer (`ed_range_rec`, ≤64-byte leaves) instead of
  per-character concatenation, and `ed_equals_str` compares buffer-directly
  so watchers never materialize large buffers in the arena.
- **App (`src/app.ast`):** repository listings moved from the
  newline-joined `rentries` string (per-insert rebuilds exhausted the
  arena; scan gates capped flat at 48 / tree at 120 entries) to a growable
  entry-pointer array with parallel is-dir flags (insert compares stored
  flags; `spa_repo_entries_str` materializes the old format only for
  tests). Tree scans no longer descend symlinked directories. Files of
  any size open editable (the >64 KiB reject and 16–64 KiB read-only
  preview are gone); repo autosave writes the editor buffer directly;
  watcher adoption uses `ed_equals_str`; word-at reads buffer bytes
  directly. Remaining fixed loops became len/count-driven (workspace sig,
  preview renderers, chunk counting via division, unique-name probing,
  repo dir scans).
- **Proof (`tests/test_nocaps.ast` + repo UI section 12):** creates 320
  documents and a 600-deep tab chain, reloads from disk, verifies depth
  599, retains 400 search hits, deep-title top hit, and edits/saves/
  reloads a 160 KiB page byte-for-byte; repository flat listing grows by
  150 files and tree by a populated subdirectory beyond the old caps.
- **Upstream fix exposed:** the manual arrays store negative i32 sentinels
  (parent = −1) read back via `ptr_load32`. CosmOS `crt0_r3.S`
  zero-extended `rt_ptr_load32` (`movl`) where the native Asterism runtime
  sign-extends (`movsxd`), turning −1 into 4294967295 and crashing the
  Ring-3 gate in `sp_chain_depth`. CosmOS upstream now uses `movslq`;
  the two-boot gate passes again.
- **Verification:** `tools/check.sh --gpu` passes (6 headless suites +
  `test_nocaps`, UI/repo UI tests, portability, 23 GPU frames; 10 tracked
  screenshots refreshed for JIT Run/GUI buttons and the updated repo
  sidebar copy, the rest pixel-identical), live Wayland smokes exit 0
  (hub dark, repo launch, light), and `tools/cosmos_check.sh` passes the
  two-boot RDFS persistence gate (Photon by default, QEMU preserved).
- **Debt:** CosmOS runtime FS/SPFS caps (128 entries, 1 MiB snapshot,
  64 KiB files) remain and need a dynamic-FS follow-up before the core can
  hold 320 docs on CosmOS; hub/sidebar render retained nodes for every
  document/tab (virtualization deferred); `ed_range_text` on huge ranges
  is O(n log n) arena allocations, and Nebula clipboard paste internally
  caps at 32767 bytes.

## 32. Slice-4q render virtualization (hub / sidebar tree / breadcrumbs)

Uncapped storage (4p) still built retained Accretion nodes for every
document/tab/page line, so a 320-doc hub or 600-tab sidebar exceeded the
scene budget and deep-chain breadcrumbs overflowed the heading row. Slice
4q windows all three lists; scene node counts now depend on the viewport,
not the workspace size.

- **Hub cards (`spa_hub_cards`):** render `vis` rows (window-height/260 + 4,
  clamped 4–16) starting at the stored row `ap+412`, with single spacer
  panels above/below whose pitch-inclusive heights (260px rows + 10px
  gaps, boundary-gap compensated) keep total content height — and thus
  the scrollbar range — exact. Live wheel scrolling recomputes the start
  from the node offset, rebuilds, and restores the offset
  (`acc_scroll_set` + layout solve).
- **Sidebar tree (`spa_tree_emit_window`):** the recursive emit became a
  flat DFS window: `spa_tree_find`/`spa_tree_index` walk the tree with
  allocation-free traversal state in `ap+424..444` (the old `spa_tree_emit`
  recursion is gone; `spa_tree_row` renders one row). The window
  (`ap+408`, vis = height/34 + 8 clamped 12–80, 34px pitch) auto-centers
  on the current tab after a doc/tab change (`ap+448/452` tracking) and
  sets a restore-pending flag (`ap+456` + offset `ap+420`) applied at the
  end of `spa_build` after layout solve. Wheel events over the sidebar
  (x < 252) scroll the tree and rebuild the window the same way; wheel
  elsewhere in doc mode still scrolls the editor/repo view. Row
  indentation is capped at depth 6 (`spa_indent`) so deep titles stay
  visible.
- **Breadcrumbs (`spa_breadcrumbs`):** past 7 ancestor levels, render the
  root, an ellipsis, and the last five ancestors (`spa_crumb` helper)
  instead of one button per level.
- **Proof:** UI-test section 17 builds 40 extra docs and an 80-deep tab
  chain in the harness workspace and asserts hub window presence/absence
  (doc 0 vs doc 39), bounded scene node count (< 400), sidebar auto-center
  start (49) with exactly the window row count (31 outliner rows), and
  manual start 0. Shot/live checks against the 320-doc / 600-tab nocaps
  workspace render the first hub window and the deep-tab sidebar window
  correctly; small-fixture shots remain pixel-identical to tracked PNGs.
- **Debt:** the editor view still renders every line/chunk of the open
  page (a 160 KiB single-line page attempts ~1900 chunk labels; Accretion
  simply refuses nodes past its budget) — editor virtualization interacts
  with selection records, mouse hit-testing, and caret-follow scroll and
  is the next rendering slice; CosmOS dynamic FS/SPFS v2, compiler job
  service, presentation/input/themes, IME, and true MSDF typography
  remain (IME/MSDF upstream-bound).

## 33. Slice-4r editor render virtualization

The last retained-node firehose was the edit view itself: every line and
wrapped chunk of the open page became a label (plus a selection record),
so a 160 KiB single-line page attempted ~1900 labels and hit Accretion's
node budget silently.

- **`spa_edit_render` windows by chunk rows, anchored on the caret.** A
  counting prelude sums `spa_chunks(ed_line_len)` over all lines
  (O(file) in line lengths, no text materialized) to get total rows, the
  caret row, and the line range intersecting the window
  (`vis` = height/26 + 16 clamped 40–160 rows, centered on the caret
  row). Only those lines are materialized (`ed_line_text`), and only
  chunks inside the window are labeled, via per-line `clo/chi` clamp
  indices into the existing chunk loop. Top/bottom spacer panels
  (26px pitch = 22px row + 4px gap inside the pad-18 scroll content,
  boundary-gap compensated exactly as the hub/sidebar spacers) preserve
  absolute row positions, so `spa_edit_scroll` caret-follow math,
  absolute scroll offsets, and `spa_editor_offset_at` nearest-record
  hit-testing keep working unchanged; selection/diagnostic overlays
  simply cover the rendered window (dragging past the edge autoscrolls
  and rebuilds recentered on the caret, as before). Selection records
  are now bounded by the window (≤160) instead of the 512-record cap.
- **Proof:** UI-test section 18 writes a 400-line page into the deep
  chain tab, moves the caret to the end, and asserts bounded selection
  records (< 200) with chunk 0 absent, then caret-to-start brings chunk
  0 back. The 160 KiB single-line nocaps page renders its first window
  in edit mode (shot mode 2 on the deep tab); small-page shots remain
  pixel-identical to tracked PNGs.
- **Debt:** CosmOS dynamic FS/SPFS v2 (128-entry/1 MiB/64 KiB runtime
  caps), compiler job service, presentation/input/themes remain;
  IME/MSDF remain upstream-bound; wheel-scrolling far from the caret
  shows spacer until the caret moves (window re-anchors on caret).

## 34. Slice-4s CosmOS dynamic filesystem

The Ring-3 runtime FS (`src/cosmos/runtime.ast`) was the last fixed-capacity
store: SoA BSS lane regions held 128 entries and 32 handles, file buffers
were fixed 64 KiB, and the SPFS snapshot was capped at 1 MiB — so the
uncapped Linux core (320 docs) could not be represented on CosmOS at all.

- **Dynamic arrays:** entries moved to a doubling `ptr_alloc` array of
  40-byte records (kind/plen/dlen/cap i32 at +0..12, path/data pointers at
  +16/+24) and handles to a doubling i32 array, both rooted in the
  `RfsHdr` region (`ents`/`hidx` pointers + `ecap`/`hcap`). All former
  lane-region accesses (`[M:rfs_kind:i]` &c.) became `rfs_g*/rfs_w*`
  accessor calls (`@28`); `rfs_ensure_ents`/`rfs_ensure_handles` (`@29`)
  zero-fill and copy on growth exactly like the slice-4p store arrays.
  `rfs_add` grows instead of rejecting at 128; `rt_bopen` grows the
  handle table when full.
- **Growable files:** `rt_bwrite_buf` doubles the data buffer until the
  write fits (initial allocation 4 KiB instead of 64 KiB); `rfs_ent_ok`
  drops the 64 KiB data cap; snapshot load allocates exact-size buffers.
- **Snapshot budget:** the SPFS v1 *format* is unchanged (magic/version/
  count header, `[kind, plen+1, dlen, path, data]` entries — old snapshots
  still load), but the 1 MiB total cap became a 16 MiB arena budget and
  the SHM block-transfer loops are guarded by block count rather than a
  64-iteration bound, so snapshots stream to whatever the heap allows.
- **Proof:** `sparta_core_r3.ast` grows the gate — phase 1 writes 200
  files plus a 160 KiB file (checks 701/702, previously impossible:
  entry 129 and byte 65537 both rejected); phase 2 after a fresh boot
  counts ≥202 `/ws` entries and re-reads the 160 KiB file and `f199.txt`
  (checks 710–712). `tools/cosmos_check.sh` passes (Photon default).
- **Debt:** compiler job service, Accretion-B presentation/input, clipboard/
  IME and theme assets remain unbridged on CosmOS; per-file RDFS objects
  (vs the whole-FS snapshot) still need upstream RDFS path operations;
  wheel-scrolling far from the caret shows spacer until the caret moves.

## 35. Slice-4t repository listing virtualization

The repository browser was the last unbounded retained-node list: every
flat/tree entry became a button (190-entry scale folders already meant
~400 nodes before chrome). It now renders like the hub/sidebar windows.

- **`spa_repo_listing` (extracted):** the listing render moved out of the
  giant `spa_build_repo` into its own function (which also keeps the
  build functions under the compiler's per-function MIR vreg budget).
  It renders `spa_repo_vis` rows (height/38 + 8, clamped 16–80; 38px
  pitch = 34px button + 4px gap in the pad-18 scroll content) starting
  at the stored entry index `ap+464`, with pitch-exact top/bottom spacer
  panels; the start is clamped and stored back on every render, and
  `spa_repo_open` resets it to 0.
- **Live wheel:** in mode 2 with no file open, wheel events scroll the
  listing, recompute the window start from the absolute offset, rebuild,
  and restore the offset. (An extracted `spa_repo_wheel` helper was tried
  first and reverted: its mere presence perturbed upstream MIR layout
  enough to flip two sec11 find-in-page asserts in the repo UI test —
  the inline live-loop version is deterministic across repeated runs.
  Worth an upstream look if the compiler grows a layout-sensitivity
  regression test.)
- **Proof:** repo-UI sec12 extension builds the flat view over the
  190-entry scale folder and asserts entry 0 present / entry 150 absent
  with bounded scene nodes (< 400), then start=150 flips both. Small
  listings (all existing shots) remain pixel-identical.
- **Debt:** compiler job service, Accretion-B presentation/input/themes,
  IME and true MSDF typography remain; per-file RDFS objects still need
  upstream RDFS path operations.

## 36. Slice-4u recursive folder delete

Delete Folder was empty-only (`spa_rmdir` on a non-empty directory always
failed), forcing users to empty folders by hand. It now removes whole
subtrees:

- **`spa_rm_r`:** recursive removal over native `unlink`/`rmdir` (with
  parent fsyncs via the existing helpers). The dirent cursor does not
  advance past a deleted entry (indices shift on removal) and skips
  `.`/`..`; symlinks are unlinked without following (readlink check
  before recursing), so a tree containing a link to a sibling folder
  cannot delete through it. The walk aborts at the first failed removal
  instead of spinning. `spa_repo_delete_folder` keeps its root/parent
  guards and confirmation sheet (copy updated: folder *and everything
  inside it* are permanently removed); the empty-only pre-check is gone
  (`spa_repo_dir_empty` remains for other callers/tests).
- **Proof:** repo-UI sec9 builds `deltest/sub/f.txt` + `deltest/top.txt`
  + a symlink `deltest/link -> renameddir`, deletes `deltest` through
  the real modal buttons, and asserts the subtree is gone, browsing
  returned to the parent, and the symlink target still exists.
- **Debt:** row-level repo actions (rename/delete without entering),
  compiler job service, Accretion-B presentation/input/themes, IME and
  true MSDF typography remain.

## 37. Slice-4v repository row-level actions

Rename/Delete previously required opening a file (or entering a folder)
first, because the sheets/handlers were wired only to `rfile`/`rpath`.
Listing rows now carry their own actions:

- **Row layout:** each virtualized listing row is a horizontal panel with
  the open button (fill), a 64px Rename button (action 60), and a 64px
  Delete button (action 61), all bound to the entry index. Pitch and
  window math are unchanged (row panel is still 34px in the 38px pitch).
- **Target context:** new `SpaStrings.rowtgt` holds the chosen row's full
  path; `spa_repo_pick` falls back to `rfile`/`rpath` when empty.
  `spa_repo_row_act` (actions 60/61) resolves the entry, stats it, sets
  `rowtgt` + prefilled modal basename, and opens the file/folder sheet
  (8/9/11/12) exactly as the open-file/folder buttons do. The four
  rename/delete handlers were generalized through `spa_repo_pick` with a
  `wasrow` flag: row operations keep `rfile`/`rpath` untouched, refresh
  the listing, and clear `rowtgt` on success/no-op; open-file/folder
  flows clear it when their sheets open, as does Cancel and repo open.
  Delete-confirmation sheets display the picked target's basename.
  (`spa_repo_rename_file` tier bumped 20→21 for the new `spa_repo_list`
  call on the row path.)
- **Proof:** repo-UI sec13 creates `rowdel.txt` and `rowdir/in.txt`,
  scrolls the window to the row, clicks Rename (sheet 8, prefilled),
  renames to `rowdel2.txt` (old gone, `rfile` still empty), clicks
  Delete (sheet 9) and removes it; then folder-row Rename (sheet 11) to
  `rowdir2` and Delete (sheet 12) removes the subtree with `rpath` still
  at the root. Repo-list/tree/filter/folder screenshots refreshed.
- **Debt:** multi-select remains unimplemented; compiler job service,
  Accretion-B presentation/input/themes, IME and true MSDF typography
  remain (IME/MSDF upstream-bound).

## 38. Slice-4w CosmOS compiler check-job contract

Linux compiler checks shell out to host `asterism-s2` (sync and debounced
job with done-marker polling). CosmOS has no host shell and no compiler
binary, but the Ring-3 core already carries the native structural checker
used for editor squiggles. Slice 4w defines and implements the check-job
*contract* on the native checker, in the exact log/status shape the Linux
state machine (`spa_compile_apply` + `ast_parse_diags`) consumes, so a
future service process can replace the implementation without touching
callers.

- **`rt_job_check(path) -> status`** (in `src/cosmos/runtime.ast`, which
  now imports `../core/asterism_check.ast` — already whitelisted): reads
  the RAM-FS file, runs `ast_check_into`, stores the formatted log in the
  header (`joblog`/`jobstat`), and returns 1 (ok), 2 (errors), or 3
  (unavailable: missing/non-file or checker allocation failure).
  **`rt_job_log()`** returns the log: per diagnostic
  `[ERR:<CODE>] [PHASE:check] [FILE:<path>] [FAIL:<msg> line L col C]`
  with host-compiler code names (`PARSER_EXTRA_CLOSING_BRACKET`,
  `PARSER_UNCLOSED_BRACKET`, `UNKNOWN_OP`, …), terminated by
  `[ERR:CHECK_FAILED]` — parseable by `ast_parse_diags` unchanged.
  Helpers: `rt_p2s` pointer→string roundtrip (same trick as store's
  `sp_as_str`), `rt_i2s` decimal formatting over `rt_cat`/`rt_chr`.
- **Proof:** gate phase 1 writes `job_ok.ast` (status 1, empty log),
  `job_bad.ast` (`]` → status 2, log contains the extra-closing code and
  parses to non-empty `ast_parse_diags` output), and checks a missing
  file (status 3); phase 2 re-runs the job on the persisted broken file
  after reboot (status 2, same code). Linux `check.sh` green including
  the portability audit for the new import.
- **Debt:** the job still executes in-process; moving it to an IPC
  service process (log + exit marker over `sys_ipc_call`) awaits a
  service-spawn path in the guest. Full `asterism-s2` compilation cannot
  run in-guest; the native checker is the CosmOS check semantics.
  Presentation/input/themes, IME and MSDF remain.

## 39. Slice-4x Accretion stub for Ring-3

Presentation is the last unbridged boundary: the app is written against
Accretion's retained-node API, but Ring-3 has no renderer. Slice 4x lands
the headless half of that boundary — a stub implementing the Accretion
*scene/layout/input* semantics the app's logic depends on, with paint
stubbed out — so UI state logic can run and be tested in-guest.

- **`src/cosmos/acc_stub.ast`:** manual node array (320-byte records)
  mirroring the real Accretion field offsets the app reads (kind@8,
  visible@28, z@32, focusable@36, pos@48/52, solved rect@72–84, clip
  @104–116, flags@180, text len@200, scroll@204/208, depth@212, text
  buf@216), ctx fields (count@8, down/active@80/84, focus@88, pointer
  @96/100/104). Layout solver: absolute/row/column modes, fixed/fill/
  percent/auto sizing (intrinsic bottom-up pass for mode 3), scroll-view
  content height + offset translation, clip-rect propagation. Hit-test
  (visible + z-order + rect/clip containment), pointer down/up click
  semantics (active-node match, toggle/outliner flag flip), scroll
  set/on-scroll with clamping, focus-on-focusable-down, and text-input
  buffer editing (`acc_on_char`/`acc_on_backspace`) mirror
  `input.ast`/`layout.ast`/`scene.ast`. Paint-only setters
  (fill/stroke/shadow/radius/text-color/spans/glow/image) are accepted
  no-ops. Tier numbers mirror Accretion's so a future app build against
  the stub type-checks unchanged.
- **Float support:** the shim asm gained `rt_u32_as_f32`/`rt_f32_bits`
  bitcast helpers (the `rt_f64_bits` pair already existed in CosmOS
  crt0). Slice 4y corrected the conversion contract (see §40):
  `f32_bits` takes an f64 payload, so `acc_store_f32` passes its f64
  argument straight through and `rt_f32_bits` does `cvtsd2ss` first,
  exactly like the native runtime and Nebula's `nrt_store_f32`.
- **Proof:** gate sections 5d/6d build a sidebar+main+scroll-view tree
  with buttons and a text input in both boots: layout rects resolve,
  pointer down/up clicks button 2, scrolling shifts content, clicking
  the input focuses it, typing/backspace edit its buffer. The
  portability audit now whitelists the stub (and its gate consumer) for
  `acc_*` identifiers.
- **Debt:** driving the real `src/app.ast` UI logic on the stub needs
  the `nrt_*` window/GPU surface stubbed or factored out (the app's
  compiler shell-outs/JIT fork/clipboard paths are Linux-seam code);
  paint remains absent (no renderer); job-service process over IPC,
  themes, IME (no `zwp_text_input` in Nebula yet) and MSDF typography
  (pipeline exists in Accretion `micro10_shell`/`msdf_font.ast` +
  Nebula `msdf_atlas`, not in the `renderer_nebula` label path) remain.

## 40. Slice-4y real app logic on the Ring-3 stub (host-proven; guest blocked upstream)

Slice 4y drives the real application state logic — hub build, card click,
document open, Edit toggle, typing through `spa_process_key`, Back —
against the exact CosmOS Ring-3 Accretion/Nebula stub surface, and
proves it in `tests/test_appstub.ast` (`ok sparta_appstub`). The same
code linked into the CosmOS guest currently dies before `r3_main`
(verified with an entry `sys_log` probe that never fires; the fault is
in `asterism_ring0_init_strings` at app scale, exit before main), so
the in-guest app smoke is deferred to an upstream compiler/crt0 fix
while every stub semantic is proven host-side with the identical
Asterism sources.

- **App split:** `src/app.ast` is now the thin Linux wrapper
  (renderer/theme/Wayland imports + `main`); all shared logic moved
  verbatim to `src/app_core.ast`, and `jit_preview.ast` is imported by
  the wrapper only. Import order is preserved, so Linux behavior is
  unchanged: `--ui-test`, `--probe` and all 23 GPU shots are
  pixel-identical (AE 0) after the split.
- **`src/cosmos/nrt_stub.ast` (new):** the 40 `nrt_*` symbols plus 5
  `theme_*` symbols `app_core` calls, with real `nrt_zero` /
  `nrt_parse_int` and a theme stub honoring dark/light by the
  `light` path substring (mode at ctx+8, mirroring `theme.ast`).
  Window/GPU/clipboard calls are inert; compiler/JIT paths degrade to
  their documented "unavailable" results (`spa_jit_run_file` writes a
  `STATUS=1` file, `jit_compile_file`/`jit_preview_*` return 0,
  `spa_gui_f2i` truncates via an accumulator recursion). Missing
  `acc_gpu_*` / `acc_focus_next` / `acc_text_color_explicit` stubs were
  added here; glow nodes are invisible in the stub solver.
- **Ring-3 process intrinsics:** `src/cosmos/runtime.ast` gained
  `rt_argc`/`rt_argv` (empty argv), `rt_clock_ns` (monotonic 1 ms/call
  counter for watcher gates), `rt_getpid`, `rt_proc_spawn` (always
  fails: no host processes in-guest), `rt_wait_status`, `rt_put`,
  `rt_readlink`/`rt_symlink` (none: the RAM FS has no symlinks),
  `rt_stat_mtime` (none) and a real-length `rt_stat_size`.
- **Float conversion bug found and fixed:** the stub's original
  `acc_store_f32` piped the f32 returned by `acc_f64_to_f32` through
  `f32_bits`, which reinterprets the low 32 bits as f64 and produced
  0 — every solved rect read back 0 host-side (the 4x gate smoke
  clicked by node id, not hit-test, so it stayed green). Verified
  contract: `f32_bits` takes an f64 payload (native `rt_f32_bits`
  does `cvtsd2ss` first; Nebula's `nrt_f32_to_u32` is
  `f32_bits(v) & mask` for `v:f64`). The stub now mirrors that
  (`acc_store_f32` = `ptr_store32(..., f32_bits(v))`,
  `acc_f64_to_f32` = `u32_as_f32(f32_bits(v))`), and the Ring-3 asm
  helper gained the missing `cvtsd2ss`. Host round-trips
  (1280.0, 236.5, -3.5) and the full appstub flow verify it.
- **Proof:** `tests/test_appstub.ast` imports `acc_stub` + `nrt_stub`
  + `app_core`, activates `spa_strings`, loads the fixture workspace
  and runs hub → card (kind-filtered button) → doc mode → Edit →
  `editing=1` → type → Back → hub, all through the app's own
  `spa_build`/`spa_find_node`/`spa_ui_click`/`spa_process_key` with
  stub layout + hit-testing. `tools/check.sh`, `--gpu` (shots
  unchanged) and `tools/cosmos_check.sh` (4x gate sections 5d/6d
  unchanged) all pass.
- **Debt:** in-guest `--ui-test` awaits the upstream ring0
  string-init fix at app scale; check-job *service process* over IPC,
  Accretion-B presentation/input/themes, IME and MSDF typography
  remain.

## 41. Slice-4z check-job service process over IPC

The 4w check-job contract now executes in a separate Ring-3 service
process instead of only in-process:

- **`src/cosmos/sparta_check_svc_r3.ast` (new):** a tiny standalone
  Ring-3 ELF (crt0 + runtime shim + the shared checker body). It maps
  the SHM cap it is handed (child handle 1), then loops on
  `sys_ipc_recv` on its endpoint cap (child handle 0): op 0 runs one
  job from the SHM block (+0 content_len, +8 path_len, +16 path,
  +512 content) and replies the status, with the diagnostic log at
  +8192/+8200; op 1 replies 0 and exits so the parent can reap it.
- **Parent side (`src/cosmos/runtime.ast`):** `rt_job_check_src`
  (extracted from the old `rt_job_check` body) is the shared checker;
  `rt_job_svc_ensure` lazily streams the service ELF from RDFS
  Object 4 (located via the boot manifest entry 2, validated by ELF
  magic), creates a 4-page SHM block + endpoint, and spawns it via
  `sys_proc_spawn_elf_caps`; `rt_job_svc_run` performs one IPC job;
  `rt_job_svc_stop` shuts it down and waits. `rt_job_check` tries
  the service first and falls back to the in-process body on any
  transport failure (no Object 4, spawn/map/call failure, content
  over the 7000-byte SHM limit); `hdr.jobvia` records service use.
  The caller contract (status 1/2/3 + `rt_job_log`) is unchanged.
- **Gate (`tools/cosmos_check.sh`, sections 5e/6e):** the service ELF
  is linked and packed as RDFS Object 4; both boots prove lazy
  spawn, ok/broken/missing jobs, `jobvia=1`, and clean shutdown
  (op 1 + wait). The portability audit whitelist gained the
  `sys_ep_create` / `sys_proc_spawn_elf_caps` / `sys_ipc_recv` /
  `sys_ipc_reply_to` / `sys_proc_op` ring-3 Exts.
- **Checker-strictness fallout (same slice):** the rebuilt
  `asterism-s2` now rejects assignments to a name that is a loop
  variable elsewhere in the function (`LOOP_VAR_ASSIGN`). Sparta's
  core renamed its `d` loop vars/locals (`di`/`dv`) in
  `store.ast`/`editor.ast` (behavior unchanged; Linux suites + GPU
  shots identical). Upstream CosmOS `rdfs_v2/index.ast` got the
  same one-local rename (`t`→`tt` in `idx_stage`, commit `9183aa0`)
  so `mkrdfs` compiles again.
- **Debt:** Accretion-B presentation/input/themes, IME and MSDF
  typography remain; the app_core in-guest smoke still awaits the
  upstream ring0 string-init fix from §40.

## 42. Slice-5a real app logic in-guest (Ring-3 stack diet)

The 4y blocker is gone: an app_core-sized TU now boots in Ring-3
(entry probes verified; the earlier failure was in the boot path at
that time, and the current kernel/compiler build handles it). The
headless gate therefore drives the real app flow in-guest — gate
sections 5f/6f (`r3_app_smoke` in `src/cosmos/sparta_core_r3.ast`):
activate `spa_strings`, load `/ws`, build the hub on the
Accretion/Nebula stub, click a doc card (kind-filtered button),
open Edit, type through `spa_process_key` (editor length grows),
and return via Back — in both boots. Click results are coded
assertions (base+8/9/10), not silent increments.

- **Stack diet (gate-only):** the 32 KiB Ring-3 spawn stack
  overflowed in the layout recursion (`r3_main`'s frame alone was
  17 KiB). The gate now splits into a tiny dispatcher
  (`r3_main`, 0x1c0) calling `r3_phase1`/`r3_phase2` helpers, with
  phase 1's second half in `r3_tail1`; peak usage during app calls
  drops by ~10 KiB and fits. (Raising the kernel spawn stack to
  16 pages was tried and reverted: the kernel rebuild is currently
  blocked by unrelated WIP in the CosmOS tree, and the gate diet
  suffices. Real Ring-3 apps will still want the larger stack
  upstream.)
- The portability audit now permits the gate's stub calls
  (`nrt_zero`, `theme_load`) exactly, keeping other `nrt_*`/`theme_*`
  identifiers banned in Ring-3 sources.
- **Debt:** pixels (Accretion-B presentation over gpu_srv), real
  theme assets in-guest, IME (no `zwp_text_input` in Nebula yet),
  MSDF typography, and AI remain.

## 43. Slice-5b real theme assets in-guest

Theme assets are the last bring-up item that fits inside the stub
world (pixels still need a presentation backend):

- **Upstream Accretion (`760bc4a`):** the pure `.m10theme` parser
  split out of `theme.ast` into `src/theme_core.ast` (only
  `mem.ast` beneath it; no vk_hal/renderer imports). `theme.ast`
  keeps the GPU token-region upload and imports the core. Linux
  behavior verified unchanged (full check + GPU shots identical).
- **Guest link:** the gate TU imports `theme_core` (hence real
  `mem.ast`: `nrt_zero`, `nrt_parse_int`, `nrt_streq`,
  `nrt_store_f32`, …) instead of the 4y theme stubs, which were
  deleted from `nrt_stub.ast` together with its `nrt_zero` /
  `nrt_parse_int` / `nrt_fail` / `nrt_write_ppm_rgba8` duplicates.
  `runtime.ast` gained the five `rt_*` symbols mem.ast's host
  helpers reference — a real decimal `rt_num` (theme scalars flow
  through it), a real bounded `rt_cstr_len`, and inert
  `rt_bput`/`rt_bopen_read`/`rt_bread` EOF stubs — plus
  `rt_rdfs_fetch` (stream any RDFS object into a heap buffer).
- **Delivery + proof:** `dark.m10theme`/`light.m10theme` ride the
  boot image as RDFS Objects 5/6; gate phase 1 streams them into
  the RAM filesystem (persisted via Object 3 for boot 2), the app
  smoke loads the real dark theme, and sections 5g/6g (`r3_theme_check`)
  assert exact token bit patterns (accent/text_primary colors,
  radius_window) and modes for both themes in both boots.
- **Stack diet continues:** real theme getters inside `spa_build`
  plus the larger TU pushed peak usage over the 32 KiB Ring-3
  stack again in layout recursion. Gate-side, the app smoke split
  into sequential halves (`r3_app_smokeA`/`B`) and phase tails
  became sequential helpers; stub-side, `acc_solve_kids` merged
  into `acc_solve_node` and the absolute-placement branch became
  `acc_place_abs` (solve_node frame 0x4b0 → 0x2d0). The upstream
  16-page spawn stack remains the right long-term fix when the
  kernel tree is buildable again.
- **Debt:** Accretion-B presentation/input (pixels over gpu_srv),
  live theme *switching* visuals (parser + tokens proven; paint is
  stubbed), IME, MSDF typography, and AI remain.

## 44. Slice-5c presentation over gpu_srv (pixels in-guest)

The stub UI now presents real frames through CosmOS's hardware GPU
service — the Accretion-B presentation seam at protocol level:

- **Kernel (upstream CosmOS `073da0a`):** the `-nvbt` boot branch
  runs `gpu_pci_discover` and grants the kind-13 GPU device cap
  into the boot-exec vspace (best-effort: no GPU, no cap, boot
  unchanged); `nvme_boot_exec` forwards it to its child as
  capframe slot 1 when present (kind-checked via `cos_cap_kind`).
- **Gate (`r3_present`, §5h/§6h by base codes 850/870):** spawns
  `gpu_srv` (RDFS Object 7, built from CosmOS `user/gpu_srv.ast`)
  with the inherited GPU cap in slot 0 and a fresh endpoint in
  slot 1, then speaks its protocol: GET_INFO (op1: kind +
  display size), ATTACH_SWAPCHAIN (op2: SHM cap transfer),
  renders the stub scene hit-tested at scaled coordinates into
  the 64x64 ARGB swapchain (color by node kind from dark-theme
  tokens), PRESENT (op3 -> fence), QUERY_FENCE (op4), then
  SHUTDOWN (op99) with a bounded child-state poll/reap asserting
  exit 81. Photon runs with `--vgpu` (VirtIO-GPU 640x480; QEMU
  gets `-device virtio-gpu-pci`, untested locally — no QEMU here).
  Without a GPU cap the section skips cleanly.
- **Stack diet (again):** phase helpers became sequential
  (`r3_phase1a`/`r3_tail1`/`r3_tail1b`, `r3_phase2a`/`r3_phase2b`)
  and the app smoke split into sequential halves, keeping peak
  frame along the present path inside the 32 KiB Ring-3 stack.
- **Debt:** full-resolution swapchain (gpu_srv's is 4-page/64x64;
  the top-left 16x16 is what its present path transfers today),
  real Accretion-B rendering (SDF/MSDF glyphs instead of the
  kind-color rasterizer), live input devices, IME, MSDF
  typography, and AI remain.

## 45. Slice-5d guest input pump (keyboard + mouse)

`src/cosmos/guest_input.ast` drains the kernel input queue
(`SYS_INPUT_POLL`: injected events first, then i8042 hardware
events as `(type<<8)|byte`) into the same handlers the Linux live
loop uses:

- **Keyboard:** PS/2 set-1 make codes equal evdev keycodes for the
  base set, so makes dispatch straight to `spa_process_key` with
  locally tracked mods (bit0=ctrl, bit1=shift); break codes only
  update modifier state; `0xE0`-prefixed arrows map to evdev
  103/105/106/108. The drain stops at the first empty poll so
  stray hardware bytes can't desync mouse assembly.
- **Mouse:** 3-byte PS/2 packets (sync bit3, buttons/sign bits,
  dx/dy two's complement, dy positive = up) accumulate into a
  clamped pointer; motion calls `acc_on_pointer_move`, left-button
  edges mirror the live loop (`acc_on_pointer_down` +
  `spa_editor_pointer_down_mod`, up -> `acc_on_pointer_up` +
  `spa_editor_drag_end` + bound `spa_handle_click`).
- **Proof (gate §5i/§6i by base codes 900/920):** inject set-1
  events for `x`, shift+`z` into the editing app: pump returns
  >=3 makes, editor grows by 2, buffer contains `x` and shifted
  `Z`; then a mouse packet (dx=10) lands the stub pointer at
  f32 x=10.0 in the ui ctx. Both boots, repeated runs.
- Runtime gained `sys_input_poll`/`sys_input_inject` Exts
  (audit-whitelisted); the pump state is one region record.
- **Debt:** hardware input devices in the gate VM (proof above is
  via the kernel queue/inject path, which is also where a real
  i8042 or virtio-input backend lands), IME (needs upstream
  `zwp_text_input` + commit/preedit plumbing), MSDF typography,
  and AI remain.

## 46. Slice-5e Nebula text-input v3 + Sparta IME wiring

Nebula gains a hand-rolled `zwp_text_input_manager_v3` client
(unstable-v2 wire, as advertised by KWin at version 2; upstream
Nebula commits `2c24a29`..`4da8121`, synced into Accretion's nested
checkout):

- **Interface descriptors** for the manager and text-input objects
  are built in the xdg arena at init (messages, types arrays,
  strings, listener table at fixed offsets), following the
  existing xdg/clipboard construction patterns. Wire subset:
  enable/disable, set_surrounding_text, set_cursor_rectangle,
  commit; events enter/leave/preedit_string/commit_string/
  delete_surrounding_text handled, done/action/language/
  preedit_hint stubbed no-op. Bind uses the same convention as the
  existing binds (args[1] carries the interface name pointer —
  libwayland's validate_bind rejects a raw interface pointer
  there, discovered live against KWin).
- **API** (`nrt_wl_ime_*` @12-13): available/ensure (lazy
  get_text_input on the seat), set_focus (enable + cursor rect /
  disable), set_surrounding, commit (flush), poll_commit (strdup
  ring of 8), preedit_str/len/cursor, poll_delete (packed
  before/after), active (entered flag). Callbacks are tier-1 with
  string args as i64 pointers (CB_ABI).
- **Sparta live loop**: `spa_ime_sync` runs each frame — enables
  text input while editing/moding, mirrors editor text+caret as
  surrounding text on change (+commit), applies commit_string
  inserts and delete_surrounding_text removals to the editor,
  tracks preedit into `SpaStrings.imepre` (shown in the doc meta
  line as ` / IME: <preedit>`; inline-at-caret preedit rendering
  is future work). Guest links inert stubs from `nrt_stub`.
- **Verification:** live KWin runs survive bind/enable/
  surrounding/commit traffic (no protocol disconnect), GPU shots
  unchanged, full Linux check + CosmOS gate green. No IME engine
  is installed in this environment, so commit/preedit *inbound*
  events are code-reviewed but not yet exercised end-to-end;
  they activate automatically when e.g. fcitx5 is present.
- **Debt:** inline preedit at caret, modal-field commit routing,
  full-resolution presentation, MSDF typography, AI.

## 47. Slice-5f MSDF typography in the label path (opt-in)

True MSDF text is now available in the production label path,
off by default so existing rendering is bit-identical:

- **Accretion (`67b77ea`, this lane coordinated around the
  constraints WIP):** `accretion_ui.nsl` gains an MSDF glyph
  branch (per-codepoint plane bounds + atlas rects from
  `msdf_meta`, bilinear RGB atlas sampling, median coverage via
  `msdf_cov`, screen px-range from pack metrics) selected by
  `msdf_on`/`atlas_*` params, alongside the unchanged 5x7 HUD
  branch. `renderer_nebula` creates/binds the meta+atlas BDA
  regions and exposes `acc_gpu_set_msdf_font` (uploads via
  `msdf_font_upload_meta/atlas`). `text.ast` shapes with pack
  advances/kerning/measure when `acc_set_msdf_font(ctx, font)`
  is set (ctx+200), writing the same glyph records.
- **Sparta:** opt-in via shot mode 17 (hub scene with the
  micro10 pack; screenshot in `docs/screenshots/msdf-hub.png`)
  or an optional 7th live arg (pack path). The font pointer
  rides ap+488: `spa_build` applies it to each new ui ctx, and
  shot/live apply it to the GPU context after creation. Guest
  links inert stubs (`acc_set_msdf_font`, `spa_msdf_try_load`,
  `spa_msdf_gpu_apply`).
- **Verification:** default shots pixel-identical (AE 0, MSDF
  off), mode-17 shot renders real MSDF text (pixel stats sane,
  ~1.5% pixels differ from HUD hub), live run with a pack arg
  clean, UI test + CosmOS gate green. Note: builds were flaky
  this slice while the parallel Accretion lane had
  `constraints.ast` mid-edit; final verification ran on a
  consistent tree.
- **Debt:** MSDF as default (needs layout-metric migration for
  all views + shot refresh), inline IME preedit at caret,
  full-resolution presentation, AI.

## 48. Slice-5g AI panel (mock-proven transport, three adapters)

The deferred AI want (SPEC section 8) is now implemented as a
GUI-only panel (modal 9, sidebar button, actions 62-72):

- **Config (GUI-only):** `<ws>/.sparta/ai.json` holds provider
  (0 OpenAI-compatible / 1 Anthropic / 2 Ollama), reasoning
  effort, attach toggle, base URL, model, and API key. The
  panel loads it on open and saves on provider change, send,
  and close. No env vars, no CLI, no config files elsewhere.
  Effort is per-workspace for now (per-model effort is debt).
- **Transport:** a detached `curl` subprocess job (the
  compiler-job pattern): request body/headers go to scratch
  files (`/tmp/sparta_ai<tag>.json/.hdr`, so the key never
  sits in argv), stdout streams to `.out`, stderr to `.err`,
  then an exit marker (`__SPARTA_EXIT:<n>`) and a done file.
  `spa_ai_tick` polls per frame from the live loop and
  rebuilds on change. Stop marks the job cancelled
  (generation bump; the curl child itself is not killed yet).
- **Adapters:** OpenAI `reasoning_effort` (xhigh/max clamp to
  high; SSE `delta.content`), Anthropic
  `thinking.budget_tokens` [1024/4096/16000/32000/64000] with
  `max_tokens = budget+4096` at effort >= 2 (`text_delta`
  only, thinking deltas ignored), Ollama
  `options.num_predict` [1024/4096/16384/32768/-1] (NDJSON
  `message.content`). Base URLs normalize (trailing slash,
  `/v1` appended for providers 0/1 when missing).
- **Context:** attach sends the current tab body (<= 32 KiB)
  wrapped as `[Current document] ... [Request] ...`;
  otherwise only the prompt. Output stays proposed text
  until Apply inserts it at the editor caret.
- **JSON handling:** hand-rolled escape/decode helpers
  (`spa_ai_jesc`/`spa_ai_jstr_at`); `\uXXXX` decodes BMP code
  points (non-ASCII becomes `?`), surrogate pairs are not
  combined yet.
- **Guest:** the panel and config work over the Ring-3 RAM
  FS; transport returns unavailable in-guest until the
  CosmOS HTTP/TLS backend lands (the two-boot gate passes
  with the AI code linked).
- **Verification:** new `tests/mock_ai_server.py` (three
  provider shapes on 127.0.0.1:18765, saves the last request
  body) driven by UI-test section 19: send/stream/apply on
  provider 0 (asserts `reasoning_effort` and attached
  context in the captured request, `Hello mock world`
  lands in the editor), Anthropic `thinking`, Ollama
  `num_predict`, and stop/cancel on a slow model.
  `./tools/check.sh`, `--gpu` shots, the CosmOS gate, and a
  live 3-frame smoke all pass.
- **Compliance fixes ridden along:** the upstream
  fail-closed `DROPPED_STATEMENT` checker and SSA MIR
  dominance landed mid-slice and exposed long-tolerated
  bracket sloppiness. Fixed properly (not widened): loop /
  branch closes in `core/store.ast` (skip-compound/value,
  parse chain tier bumps), `app_core` (IME commit loop now
  closes before the preedit sync, `bp` gets a dominating
  definition, preview-meta/diag/pointer/rm sites), and a
  `Seq` wrap in `tests/test_jit_preview.ast`; guest-input
  tiers bumped for the gate. Also adopted upstream's
  `msdf_font_load` -> `acc_msdf_load` rename in the wrapper.
- **Debt:** killing the curl child on stop, per-model
  effort and credentials, `\u` surrogate pairs, in-guest
  transport, full-resolution presentation.

## 49. Slice-5h guest AI transport over net_stack_srv (Photon-proven)

The AI panel now works in-guest over plain HTTP:

- **Architecture:** `spa_ai_send` dispatches body-building as
  before, then calls the `spa_ai_guest_send` hook. Linux and
  the host appstub define it as return-0 (curl path); the
  guest implementation lives in `src/cosmos/guest_ai.ast`
  (gate-linked only, Exts inherited from `runtime.ast`).
  When the gate stores a `net_stack_srv` endpoint (+1) at
  ap+492, the hook runs one synchronous HTTP/1.1 POST over
  the service IPC ops (attach SHM / DNS / connect / send /
  recv / close), tokenizes the whole reply with the shared
  adapter extractor, and sets the same done/error status
  strings as the Linux path. No endpoint configured -> falls
  through to the curl path, which reports transport
  unavailable in-guest. HTTPS is debt (tls13 client next).
- **Gate:** new `r3_ai_guest` phase (boots 5j/6j, bases
  950/970) spawns `net_stack_srv` (RDFS Object 8) with the
  endpoint in slot 0, waits for DHCP, configures Ollama
  against `http://10.0.2.2:18765` (Photon SLIRP aliases the
  gateway to host 127.0.0.1; `tools/cosmos_check.sh` runs
  `tests/mock_ai_server.py` on the host with a trap-guarded
  lifecycle), sends, and asserts the streamed token lands in
  `airesp` with aistat `done`. Boot timeout default raised
  to 240 s for the DHCP/connect polls.
- **Ring-0 lowering quirk:** a loop-carried local updated
  inside a nested branch (`start`/`respoff` in the line
  tokenizer) read back as the loop variable in ring0-object
  code (host native lowering is unaffected; Linux tick uses
  the same pattern fine). Worked around by recomputing each
  line start with a backward-scan helper (`ga_ls`) instead
  of carrying state. Worth an upstream compiler look.
- **`net_tcp_recv` ambiguity:** the service returns 0 both
  on EOF and on poll timeout, so the guest recv loop retries
  zero-length reads (16x) before declaring EOF.
- **Upstream fixes ridden along (separate commits):**
  CosmOS - nvbt boot path now runs `e1000e_init_and_test`
  (it never did, so MAC cache stayed 0 and the net service
  exited 1 under Photon; QEMU masked it via its default
  MAC), net_stack_srv poll/serve loops: bare `[Break]`
  6th-arg items deleted (executed by the new lowering,
  service died after one request), serve loop wrapped in
  `Seq` with conditional break on shutdown and bound
  raised 2e9->4e9; DROPPED_STATEMENT sites fixed in kernel
  (mm/sched/vmem/irq/cap/amdvi) and micro10 (fb_smoke_wm,
  nebula_ui, nebula_hal, hal_v2_vectors, msdf_font).
  Photon - DROPPED sites in devices/lab/net/snapshot/vcpu.
  Note: `make build/kernel.elf` still trips on
  fb_smoke_wm.elf link (`rt_*` undefined); the shipped
  kernel.elf here was relinked manually from existing
  objects (kmain.o rebuilt, dummy fb blob) - the proper
  fix is an upstream link rule/acc_rt gap for their lane.
- **Verification:** `./tools/check.sh` (+gpu earlier),
  `./tools/cosmos_check.sh` both boots under Photon with
  the host mock live (guest request captured by the mock,
  token `Hello mock world` assembled in-guest), live smoke
  unaffected.
- **Debt:** HTTPS via tls13_https_cli, streaming (non-
  blocking) guest recv, Photon fb_smoke_wm link rule,
  compiler loop-carried local aliasing in ring0 lowering.

## 50. Slice-5i housekeeping + MSDF font packs (office faces)

- **Housekeeping:** SPEC section 10 items 3/8 refreshed (IME
  wiring shipped in 5e, AI shipped in 5g; remaining-ahead list
  rewritten), README intro updated, and the dual-format /
  WYSIWYG / agent-presence / online-backup roadmap recorded
  as SPEC section 11: code documents stay plain `.md`/`.ast`
  with checkers, office documents get a formatted WYSIWYG
  model (families/sizes, bold/italic/underline, alignment,
  headings), one workspace with a side toggle, plus an
  agent-first presence record (who edits what, heartbeat,
  soft locks) before human collaboration, and deferred
  online backup (local files stay authoritative).
- **Fonts:** 11 MSDF packs baked from Google Fonts TTFs with
  `Accretion/tools/gen_msdf_pack.py` into `fonts/`: Abhaya
  Libre Regular/Medium/Bold/ExtraBold, Alegreya SC
  Regular/Medium/Bold, Aref Ruqaa Ink Regular/Bold, Aref
  Ruqaa Bold, Asul Bold. ASCII-printable charset (95 glyphs,
  as micro10; kern pairs 0 in these TTFs). Shot modes 21-31
  preview each pack on the hub scene (mode 22 shot saved as
  `docs/screenshots/font-abhaya-medium.png`); all render with
  sane pixel stats (~1.5% AE vs HUD, like micro10).
- **Debt:** MSDF as default (needs editor metric migration
  off the 9.1px assumption), extended-script charsets
  (Arabic for Ruqaa faces needs text-engine shaping), italic
  packs, WYSIWYG format itself, agent presence, backup.

## 51. Slice-5j MSDF as the default typography (metric migration)

The HUD bitmap is no longer the default on Linux: live runs
and all shot modes load `fonts/abhaya-libre-medium.msdf`
when no explicit pack is given (argv7 / shot 17 / 21-31
still override; guest keeps HUD via the return-0 stub, and
a missing pack file also falls back to HUD). Tracked
screenshots regenerated (hub AE ~1.6% vs the HUD shots).

- **Measured metrics** (`spa_text_w`/`spa_gutter_w`/
  `spa_seg_w`/`spa_col_at`): widths sum pack advances +
  kern pairs exactly as `acc_text_place_run_msdf` lays
  glyphs out (caret `|` glyph included in segment widths),
  falling back to the old `0.65*size` grid when no font is
  loaded, so headless/UI tests (font 0) are bit-identical.
- **Editor migration:** `spa_edit_cols` derives columns
  from the pack's `m` advance at size 14 (clamped as
  before, minus the same 7-char gutter allowance); mouse
  offset mapping accumulates per-glyph advances through
  the chunk (half-advance thresholds, caret glyph aware);
  selection overlay and diagnostic squiggle X positions
  measure segment prefixes; IME caret rect measures the
  caret-line prefix. Chunking stays char-count based in
  the shared core (guest-safe); rows wrap conservatively
  by the `m` advance.
- **Verification:** build + full `check.sh` (HUD-path UI
  tests unchanged), `--gpu` shots (23 frames, new MSDF
  defaults), live 3-frame smoke with the default pack,
  CosmOS two-boot gate (guest HUD unchanged).
- **Debt:** gutter width assumes the 3-digit line-number
  prefix (pre-existing approximation, now font-measured);
  diag squiggle X ignores the caret-glyph shift; IME rect
  remains approximate and inbound IME still untested
  end-to-end; extended-script charsets in packs.

## 52. Slice-5k agent presence (heartbeat records)

Documents now carry a lightweight presence record so the
user and AI agents avoid stepping on each other:

- **Own record:** `<ws>/.sparta/presence/sparta-<pid>.json`,
  rewritten by `spa_pres_write` when the open doc/tab
  changes or every 4 s (driven from `spa_ws_tick`): id,
  kind `user`, doc/tab ids, tab file path, activity
  (`viewing`/`editing` from the edit flag), and `ts`
  (clock seconds). The directory is created on first write;
  `spa_cleanup` unlinks the record on exit.
- **Reading:** `spa_pres_count` scans the presence
  directory for other instances' fresh records (age <= 30 s
  by `ts`, own file excluded) whose JSON names the same tab
  path; the count is cached at ap+500 (refreshed with the
  heartbeat) and shown in the document meta line as
  `/AGENTS: N` when nonzero. External agents use the same
  files plainly (mtime/`ts` staleness, substring tab match).
- **Scope v1:** same-tab awareness only; hub presence and
  cross-tab summaries are follow-ups, as are records from
  the guest build (the code paths are shared, dirent/readfile
  exist in-guest, but the gate does not assert them).
- **Verification:** UI-test section 20 (own record written
  with kind/path, fresh seeded agent counted, stale seed
  ignored, self excluded, count drops after unlink), full
  `check.sh`, CosmOS two-boot gate, live smoke.

## 53. Slice-5l office documents stage 1: .rich format + rendered view

First stage of the dual-format workspace (SPEC section 11):
office tabs (kind 3, `.rich` files) coexist with code/markdown
tabs in the same doc tree; the page-kind label reads OFFICE
PAGE. Editing is source-text based for now (the existing
editor on the `.rich` file, autosave as usual); the rendered
view is the WYSIWYG surface, and inline rich editing is the
next stage.

- **Format** (`src/core/rich.ast`, shared host/guest):
  line-based directives `@doc font=<key>`, `@h1/@h2/@h3`,
  `@p`, `@quote`, `@li`, optional `align=left|center|right`;
  content lines join into blocks; blank line ends a block.
  Inline runs: `**bold**`, `*italic*`, `__underline__`
  (non-nested toggles). `rich_parse` fills a region buffer
  (kind/align/text per block + doc font key).
- **Rendering** (`spa_rich_render`): per block, segments are
  parsed, words wrapped by measured pack widths
  (`spa_text_w`), and lines emitted as row panels of segment
  labels (heading sizes/roles, alignment via measured
  spacer panels, bullet prefix for list items, block gap
  spacers). Per-doc family: `@doc font=` switches the loaded
  pack (abhaya/alegreya/aref/asul map to `fonts/*.msdf`,
  cached in SpaStrings.docfont; applies from the next frame
  after a doc switch). Bold currently renders in the brighter
  title role and underline is parsed/preserved but not yet
  drawn — per-run family/weight switching needs multi-font
  Accretion contexts (recorded debt, with inline editing).
- **Creation:** New Tab sheet gains an Office Page button
  (action 73 -> `spa_create_tab` kind 3); skeleton body is
  `@doc font=abhaya` + `@h1 <title>` + empty paragraph.
  `sp_kind_for` maps `.rich` to kind 3 everywhere
  (manifest load, search).
- **Verification:** UI-test section 21 (create/kind/parse
  counts/render build/source-edit save roundtrip), shot
  mode 32 fixture (`docs/screenshots/rich-office.png`),
  full `check.sh`, CosmOS two-boot gate (compile path;
  guest renders fallback HUD metrics via stubs).
- **Debt:** inline WYSIWYG editing (caret across runs,
  formatting toolbar), per-run fonts/weights (Accretion
  multi-font contexts), underline rendering, workspace-level
  office/code side toggle, extended-script charsets.

## 54. Slice-5m WYSIWYG stage 2: block ops, toolbar, underline

Second stage of the office format: the rendered view becomes
editable at block granularity. Clicking a block selects it
(row panels bind action 74, selection stored at ap+508 as
block+1, selected row gets card styling); a toolbar row
(actions 75-83) appears above the page in office preview
(B / I / U toggles, Align cycle, Head kind cycle,
Font cycle abhaya->alegreya->aref->asul, A-/A+ size,
Text block edit). `spa_rich_op` applies the operation to
the selected block in the block buffer and re-serializes
the whole document (`rich_serialize`, new `size=N`
directive param with per-kind defaults 26/21/17/14,
clamped 10..40), then `sp_tab_set_body` + `sp_save_doc`.
Bold/italic/underline toggles flip the flag bit on every
segment of the block and re-emit markers per segment
(`spa_rich_seg_text`: open `**`/`*`/`__`, close reverse).
Text opens modal 12 (`spa_modal_rich_block`, action 84
save): the block's plain-concatenated text is edited and
saved back as a single segment preserving the first
segment's flags.

- **Underline rendering:** underlined words are recorded
  during line emission (`spa_rich_u_push`, RichU region:
  row/dx/dy/w in whole pixels — `spa_gui_f2i` clamps at
  4096, so no fixed-point scaling) and drawn after layout
  solve by `spa_rich_u_overlay` through the shared overlay
  pool (role-1 text color, clipped to the row's scroll
  clip), called from `spa_build` in office preview and
  guarded to preview-only at the top of the overlay.
  Cumulative measured-advance drift can offset a long
  line's underline by a few pixels (recorded debt).
- **Layout fixes found while landing this:** rich rows
  and the toolbar row used zero-height panels (invisible
  in both live and shot modes — the 5l shot-32 fixture
  in fact rendered the hub, because mode 32 fell into
  the `>=21` font-preview hub rule; fixed, and the
  screenshot now shows the real office page with
  toolbar); segment labels in a row need natural widths
  (`acc_set_size` wm=0 with the measured word width,
  spaces likewise); `rich_parse` no longer prefixes a
  space to a directive block's first content line (it
  accumulated one space per serialize round-trip);
  `rich_serialize` bracket structure repaired (the size
  line's extra close had ended the loop body early and
  every append was dropped, returning the local name
  string "out").
- **Verification:** UI-test section 22 (select block 2,
  bold/italic/underline/align/kind/font/size ops asserted
  via re-parse + body search, block-edit modal save
  roundtrip asserting preserved `__` flags, RichU record
  count after build), shot mode 32 regenerated
  (`docs/screenshots/rich-office.png`: toolbar, centered
  heading, wrapped paragraph, quote, right-aligned list
  item, underline under the underlined word), full
  `check.sh`, live Wayland 3-frame smoke, CosmOS
  two-boot gate.
- **Debt:** true inline caret editing across runs,
  per-run family/weight packs (Accretion multi-font
  contexts), underline x drift, workspace-level
  office/code side toggle, extended-script charsets.

## 55. Slice-5n multi-font MSDF: combined packs + per-node font slot

Upstream Accretion slice (with the Sparta wiring): one ctx can
now shape with several MSDF packs at once. `acc_msdf_merge`
combines singles/combined packs (max 4 subs, equal pxr/apem)
into a combined pack: subs keep their own buffers and metrics
(borrowed ptrs), the combined struct carries a merged record
table plus stacked-atlas metadata (per-slot atlas yoffsets,
max used width). `acc_msdf_sub` resolves slots;
`acc_msdf_adv_px`/`glyph_idx` accept slot-biased codepoints
(slot*128+cp, clamped), `measure`/`kern` delegate to sub 0.
Meta upload writes 128 entries per slot (region created at
512 in `acc_gpu_create`; shader masks cp to 9 bits), atlas
upload copies each sub's cropped rows (source stride is the
pack's used width, not its header atlas width) into one
stacked region. Per-node selection: `acc_set_text_font_slot`
stores a slot byte at node+242; `acc_text_build_all`
resolves it against the ctx font (bias via ctx+208) and
shapes that node's run with the sub's advances/kerning and
biased glyph cps. HUD path and single-pack contexts are
unchanged (slot ignored).

Sparta wiring: `spa_msdf_try_load2` loads a regular+bold pair
as a combined pack (Linux wrapper; guest stub returns 0 and
renders HUD metrics). Defaults and the rich `@doc font=`
family switch now load pairs (abhaya/alegreya medium+bold,
aref ink-regular+bold, asul single bold). Rich emission sets
slot 1 (bold) for bold-flagged segments and heading roles,
slot 0 otherwise. `spa_build` applies the ctx font after
building the doc (so a same-build family switch takes
effect) and re-uploads GPU meta/atlas when ap+488 changes
(tracked in SpaStrings.gpufont; shot mode applies after its
build too) — the GPU regions previously kept the startup
font across family switches.

- **Verification:** Accretion `test_m1_host` merge section
  (sub resolution, biased adv/glyph delegation, measure
  delegation, combined destroy leaving subs alive), Sparta
  UI-test section 22 slot-node assert, shot 32 regenerated
  (bold word and headings render in the real bold pack),
  full `check.sh` + `--gpu`, live Wayland smoke, CosmOS
  two-boot gate (guest stubs: slot byte stored, HUD metrics).
- **Debt:** italic/bold-italic slots (no italic TTFs baked
  yet — slot 2/3 reserved), bold-aware Sparta-side measuring
  for rich layout (slot-0 metrics currently; a few px drift
  possible on long bold runs), extended-script charsets.

## 56. Slice-5o italic slots: Alegreya italic/bold-italic packs

Font slots 2/3 (italic, bold-italic) wired end to end.
Abhaya Libre and Aref Ruqaa have no italic faces upstream,
so only Alegreya SC gains real italics: static
MediumItalic (500) and BoldItalic (700) TTFs from
google/fonts baked with `Accretion/tools/gen_msdf_pack.py`
(`build_pack`; kern table absent in these TTFs, packs carry
kern=0) into `fonts/alegreya-sc-italic.msdf` and
`fonts/alegreya-sc-bolditalic.msdf`.

- **Loading:** `spa_msdf_try_load4` (Linux wrapper, guest
  stub 0) loads up to four packs and merges the chain
  (merge flattens combined packs). The rich `@doc font=`
  switch now loads quadruples: alegreya = medium + bold +
  medium-italic + bold-italic; abhaya/aref stay pairs, asul
  single. Combined atlas for alegreya: ~505 x 424 texels,
  within the 262144-texel region.
- **Emission:** rich segment slot = bold-bit + 2*italic-bit
  (headings force the bold bit). Slots beyond the pack's
  sub count fall back to sub 0 in placement, so italic runs
  in abhaya docs render in the regular face (no synthetic
  oblique).
- **Verification:** shot mode 33 (`docs/screenshots/
  rich-alegreya.png`: slanted italic, upright bold, slanted
  bold-italic in one line), UI-test section 22 slot-3 node
  assert, full `check.sh`, live smoke, CosmOS two-boot gate.
- **Debt:** synthetic oblique for faces without italics,
  bold/italic-aware Sparta-side measuring (slot-0 metrics),
  extended-script charsets.

## 57. Slice-5p slot-aware rich measuring

Rich layout now measures words with the same font slot that
will shape them. `spa_text_w_slot` resolves the sub-font via
`acc_msdf_sub` (slot 0 = the combined pack's delegate, as
before) and measures advances+kerning from it; `spa_text_w`
delegates with slot 0 (editor/hub callers unchanged).
`spa_rich_render`'s wrap loop and `spa_rich_emit_line`
(line-width pre-pass and per-word widths) compute the same
slot formula used at emission (bold bit or heading role,
plus 2*italic bit) and measure with it. Inter-word space
segments are their own slot-0 labels, so space widths stay
slot-0 measured. This removes the drift where bold/italic
words were laid out with regular-face widths (underline
offsets and wrap points now track the shaped advances).

- **Verification:** UI-test section 22 asserts sub-pointer
  inequality and slot0-vs-slot1 measure difference on the
  loaded alegreya quad; shots 32/33 regenerated (AE vs
  previous fixtures ~0.1%, spacing-only); full `check.sh`,
  live smoke, CosmOS two-boot gate (guest stub sub returns
  the ctx font, metrics fall back as before).
- **Debt:** inline caret editing across runs, synthetic
  oblique for faces without italics, extended-script
  charsets, guest HTTPS, IME inbound E2E.

## 58. Slice-5q rich inline caret (stage 1)

The rendered office view is now directly editable at caret
grain. Emission records every word label in the RichC map
(lid -> block/seg/word-start/row/flags/slot, pushed from
`spa_rich_emit_line` with the block index passed through).
Clicking a word in office preview (`spa_rich_caret_begin`,
hooked in the live pointer-down path before the editor
drag) maps the click x to a character offset with the
word's slot advances (midpoint rule) and places the caret
(block, seg, char offset), also selecting the block for
toolbar ops. A caret bar overlay (shared overlay pool,
after layout solve in `spa_build` preview and in
`spa_sel_overlay` on scroll) draws at the caret position.

Typing routes through `spa_rich_key` (hooked in
`spa_process_key` ahead of the editor branch, ctrl combos
swallowed stage 1): printable characters insert into the
caret's segment (inheriting its flags), Backspace/Delete
edit within the segment and merge across segment
boundaries, Left/Right cross segments, Home/End go to
block ends, Enter splits the block via new core
`rich_insert_block` (kind 0). Every mutation re-serializes
the document and saves, like toolbar ops. IME sync treats
the live caret as focused: commits insert as rich text,
delete-surrounding repeats back/forward edits, surrounding
sync is skipped (stale editor buffer).

- **Verification:** UI-test section 23 (place by word node,
  type/backspace/home/end/enter-split asserts via re-parse,
  deactivate on miss), shot mode 34 (`docs/screenshots/
  rich-caret.png`: selected paragraph + caret bar), full
  `check.sh` + `--gpu`, live Wayland smoke, CosmOS gate
  (guest compiles the caret paths against stubs; no
  pointer/key injection asserted there).
- **Debt:** no undo/redo or selection/drag in rich caret
  mode, no caret blink, Up/Down movement, typing `*`/`_` is
  re-interpreted as run markers on re-parse, editor buffer
  not synced after rich edits (reload on Edit toggle).
  Also fixed en route: `rich_ensure` growth dropped the
  len/size fields of copied block records.

## 59. Slice-5r rich caret stage 2: selection, drag, undo/redo

The inline caret gains a full selection model and history:

- **Anchor/selection:** begin (click) anchors anchor=caret;
  Shift+click extends without re-anchoring; pointer drag
  (`spa_rich_drag_move`, hooked in the live move path,
  `spa_rich_drag_end` on button-up) moves the caret end.
  Shift+arrows/Home/End extend (move sets the anchor to the
  old caret when collapsed); plain arrows/Home/End collapse
  the anchor to the new caret. Word jumps (Ctrl+Left/Right)
  move by RichC record order; Ctrl+A selects the block.
- **Replace/delete:** typing, Backspace, Delete, and Enter
  first delete a non-empty selection (`spa_rich_sel_take`:
  single-block segment splice or multi-block splice +
  new core `rich_remove_range`). Selection rendering in
  `spa_rich_caret_overlay` draws per-word overlay rects in
  the editor selection colors (gaps between words are not
  filled — stage-2 simplification).
- **Undo/redo:** growable snapshot stacks in the RichC
  region (body string pointers; bodies are immutable and
  never freed). Every mutating helper snapshots first
  (selection-take counts as the snapshot for replace ops);
  Ctrl+Z / Ctrl+Shift+Z / Ctrl+Y route in `spa_rich_key`
  (other Ctrl combos still swallowed). Undo/redo restore
  via `sp_tab_set_body` + save, then clamp caret/anchor.
  `spa_rich_push_undo` takes a clear-redo flag so `redo`
  itself does not wipe the redo stack.
- **Verification:** UI-test section 24 (shift-extend
  replace, undo/redo round-trip, drag anchor/caret asserts,
  Ctrl+A + Backspace + undo), shot mode 35
  (`docs/screenshots/rich-select.png`: dragged selection
  rects + caret), full `check.sh` + `--gpu`, live smoke,
  CosmOS two-boot gate.
- **Debt:** no caret blink, no Up/Down movement, selection
  rects are per-word (no inter-word fill), IME delete
  around rich caret repeats single-char ops, editor buffer
  sync after rich edits, synthetic oblique, extended
  charsets, guest HTTPS.

## 60. Slice-5s guest HTTPS: TLS 1.3 transport for the AI panel

Guest AI transport gains HTTPS: `spa_ai_guest_send` branches
on the `https://` scheme to `ga_https_send`, which imports
the upstream CosmOS micro10 TLS cores (`tls13_core` +
`x25519_core`, pulling `bcrypt_core`/`m10_vm`) read-only into
the Ring-3 TU and adapts `user/tls13_https_cli.ast` (RFC 8446
handshake verbatim: ClientHello with dynamic SNI from the
URL host, X25519 key schedule, encrypted flight decrypt to
ServerFinished, client Finished, then the same HTTP/1.1 POST
the plain path sends, sealed in <=8 KiB app records and
received/decrypted to the shared `ga_finish` tail). The
128 KiB arena is reserved once at the cli's VA/layout;
transcript/keys live at the cli's kb offsets. `sys_clock_ns`
added to the Sparta runtime Exts; the duplicate
`sys_vm_reserve` declaration was deduped the upstream way
(canonical decl in `m10_vm.ast`, imported by `runtime.ast` —
the same resolution libcosmos_base documents). Portability
audit allowlists extended for the micro10 imports and the
clock Ext; guest_ai avoids `nrt_zero` (strict branch) with
explicit zero loops.

**Server authentication is not performed** (no certificate
chain or CertificateVerify validation — matching the
upstream cli): Finished/transcript integrity still binds
the channel, but a MITM with its own keypair can
impersonate the endpoint. Documented in code; revisit if a
trust-anchor store lands upstream.

- **Verification:** gate phases `r3_ai_guest_tls` (bases
  980/990, both boots) against `tests/mock_ai_server.py`
  over TLS with a locally generated self-signed cert
  (openssl, SAN IP 10.0.2.2) on 18443: send==1, token in
  airesp, aistat done, job 0, net service reaped exit 100.
  Full `check.sh` (portability updated), CosmOS two-boot
  gate.
- **Debt:** certificate verification/trust anchors,
  ALPN, session resumption, synthetic oblique, extended
  charsets, IME inbound E2E.

## 61. Slice-5t rich caret polish: blink, vertical movement, continuous selection

- **Blink:** the caret bar draws only in the on-phase of a
  530 ms clock (`clock_ns/530M % 2`), tracked via the new
  `SpaStrings.caretphase` field; the live loop rebuilds on
  phase change while the caret is live so the blink
  advances. Shot mode 34 may capture the off phase
  (fixture not in check.sh).
- **Up/Down:** `spa_rich_move_vert` (inlined into
  `spa_rich_key` after a standalone version proved
  unreliable to call) finds the caret word via the RichC
  records, computes its x, picks the nearest word in the
  adjacent rendered row, and re-places via
  `spa_rich_caret_at`. Shift extends the selection; plain
  arrows collapse the anchor. At the first/last row the
  caret stays.
- **Continuous selection:** overlay rects now clamp to the
  selected character range inside each word (measured with
  the word's slot) and extend across the inter-word gap to
  the next word in the same row when the selection covers
  the word end, so dragged selections read as one run.

- **Verification:** UI-test section 25 (Down at last line
  stays, Up moves, Down returns), full `check.sh` +
  `--gpu`, live Wayland smoke, CosmOS gate.
- **Debt:** selection anchor semantics for plain Left/Right
  collapse to the new caret (not selection edge), synthetic
  oblique, extended charsets, IME inbound E2E, certificate
  verification, workspace office/code toggle.

## 62. Slice-5u synthetic oblique packs (Abhaya/Aref/Asul italics)

Faces without designed italics now get synthetic obliques:
outlines sheared 12 degrees with fontTools pens
(`TransformPen` over `RecordingPen` replay into
`TTGlyphPen`, composites flattened correctly), baked with
`gen_msdf_pack.build_pack` into
`fonts/abhaya-libre-italic.msdf` (Medium oblique),
`abhaya-libre-bolditalic.msdf` (Bold oblique),
`aref-ruqaa-ink-italic.msdf` (Regular oblique),
`aref-ruqaa-bolditalic.msdf` (Bold oblique), and
`asul-bolditalic.msdf` (Bold oblique). Advances are
unchanged (standard synthetic oblique). Family quads in
the rich `@doc font=` switch now fill all four slots for
every family (asul: bold/bold/oblique/oblique).

- **Verification:** shot mode 36
  (`docs/screenshots/rich-abhaya-italic.png`: slanted
  italic + slanted bold-italic in Abhaya), full
  `check.sh`, CosmOS two-boot gate (guest loads packs via
  the same quad path; HUD metrics in-guest).
- **Debt:** designed italics preferrred where they exist
  (Alegreya keeps true italics), certificate verification,
  IME inbound E2E, extended charsets, workspace toggle.

## 63. Slice-5v workspace office/code side toggle

`SpaStrings.side` (0=all, 1=office, 2=code) filters the
document tree and the doc-view tab strip via
`spa_side_visible` (office = md/rich kinds, code = .ast
kind; md counts as office). A "Side: All/Office/Code"
button (action 85) in the document sidebar cycles the
filter and rebuilds. Tree windowing still walks the full
flat tab list (filtered rows are skipped, spacers use
unfiltered totals — stage-1 simplification); hub cards
are not filtered yet.

- **Verification:** UI-test section 26 (predicate matrix,
  button cycle 0->1->2, Code-side tree contains the .ast
  tab row and not the office tab row), full `check.sh`,
  live smoke, CosmOS gate.
- **Debt:** hub card filtering, certificate verification,
  IME inbound E2E, extended charsets.

## 64. Slice-5w guest HTTPS server authentication

`src/cosmos/guest_tls_verify.ast` (gate-only TU, imported by
`guest_ai.ast`) verifies the TLS 1.3 server flight before app
traffic keys derive: the first leaf certificate must carry an
EC P-256 SPKI (OID 1.2.840.10045.2.1 + 1.2.840.10045.3.1.7,
uncompressed point) and a SAN dNSName/iPAddress matching the
configured host/IP; the CertificateVerify signature
(ecdsa_secp256r1_sha256, DER SEQ of r/s) is verified under the
leaf key over SHA256(transcript up to CertificateVerify).
Flight errors 24 (certificate/host) and 25 (signature) abort
before Client Finished. Field arithmetic is 16-bit-limb
schoolbook with word-level Solinas folding for p (bit-serial
reduction for n), Jacobian a=-3 double/add, Fermat inverses.
No chain/trust-anchor validation: first-contact trust stays
the user's explicit endpoint choice; impersonation by another
key/host is rejected. Supersedes the section-60 no-verify note.

Bugs found by staged host vectors (`tests/test_tls_verify`,
openssl EC cert/signature): Ch literal strings drop NUL bytes
(constants are unrolled limb stores, never Ch binary);
addmod carry-out overflow; per-limb Solinas non-convergence
(word-level fold instead); SPKI pubkey base off-by-one;
OID byte order; TBSCert skip count.

- **Verification:** `tests/test_tls_verify` (auth ok, wrong-IP
  reject, IP-SAN host cover, tampered-sig reject, pubkey
  extraction, bad-hash reject), full `check.sh`, live smoke,
  CosmOS two-boot gate now with an EC P-256 mock cert
  (HTTPS phase asserts token+done in-guest).
- **Debt:** hub card filtering, IME inbound E2E, extended
  charsets, trust-anchor store for chain validation.

## 65. Slice-5x hub side filtering

`spa_hub_cards` now filters doc cards by the workspace side:
`spa_doc_side_ok` keeps a doc when it has at least one tab
visible under the current side (tab-less docs show only in
the All view). The filtered doc-id list is built per render
(`ptr_alloc`, ids in store order) and the virtualized grid's
row math, spacers, and window clamp all run over the filtered
count. Search hits stay unfiltered (explicit query). The
Documents count label still shows the unfiltered total.

- **Verification:** UI-test section 27 (code-only doc card
  present only in Code view, office-only doc only in Office
  view, both in All; hub window jumped via ap+412), full
  `check.sh`, live smoke, CosmOS gate.
- **Debt:** IME inbound E2E, extended charsets, trust-anchor
  store, hub count label filtered count.

## 66. Slice-6a online backup (git remote)

Backend chosen by user: git remote, manual + daily cadence.
`SpaBk` region (remote/branch/node ids/job/loaded) +
`SpaStrings.bklast/bkstat`. `spa_bk_start` mirrors the AI
detached-job pattern (`/tmp/sparta_bk<pid>.*` scratch,
`__SPARTA_EXIT` marker, `spa_bk_tick` poll): guest hook first
(`spa_bk_guest_send` — Linux/appstub stub 0, guest_ai stub
reports unavailable), ensure `.gitignore` (ai.json,
backup.json, presence/), `git init -b <branch>`, local
identity, `sparta-backup` remote add/set-url, add+commit,
local-path remotes get a bare init when missing, push
`HEAD:<branch>`. `spa_ws_tick` polls the job and starts a
daily backup when 24 h passed since `bklast` (persisted in
backup.json; the daily trigger only arms after a first
successful backup, never on first launch). Modal 13 panel +
sidebar button (action 86),
Save (87) / Back up now (88). Portability: `spa_bk_start`
allowed `/bin/sh`+git, scratch confined.

- **Verification:** UI-test section 28 (config roundtrip,
  live job to a local bare remote `../bkbare`: .gitignore
  contents, workspace + bare `refs/heads/main`, bkstat
  pushed), full `check.sh`, live smoke, CosmOS gate (guest
  hook compiles; transport unavailable in-guest by design).
- **Debt:** guest git transport, backup restore UI, IME
  inbound E2E, extended charsets, trust-anchor store.

## 67. Slice-6b backup restore UI

Two-phase restore in the Backup panel (action 89):
`spa_bk_restore_press` starts a fetch/analyze job (kind 1:
`git fetch`, marker lines for remote sha/behind/ahead/dirty/
changed counts parsed by `spa_bk_parse_after`); the tick
composes the status text and arms the confirm when the remote
differs or the tree is dirty. A second press (kind 2) stashes
current work including untracked files (`git stash -u -m
sparta-restore-safety` — recoverable from the CLI, and
git-ignored secrets/config survive), then `git reset --hard`
to `sparta-backup/<branch>`; the tick clears `wssig` so the
watcher reloads the workspace. Scratch paths are cached in
`SpaBk` at job start (per-iteration path cats in the busy
poll exhausted the string arena in tests). Jobs dispatch by
`SpaBk.kind` in `spa_bk_job` (0 backup / 1 fetch / 2 restore);
Save/Back up now/open/load disarm.

- **Verification:** UI-test section 29 (dirty file created,
  fetch arms with dirty count in status, confirm restores:
  dirty file stashed away, `refs/stash` exists, status
  restored, disarmed), full `check.sh`, live smoke, CosmOS
  gate (tier chain bumped for the guest TU).
- **Debt:** guest git transport, IME inbound E2E, extended
  charsets, trust-anchor store, stash-pop UI.

## 68. Slice-6c stash list / pop / drop

Backup panel gains a stash section: `spa_bk_job` kinds 3
(pop), 4 (drop), 5 (list) join 0/1/2. List output lands in
`SpaBk.stashlist` and renders under the panel; opening the
panel kicks a list job. Pop/drop act on `stash@{0}`, then
auto-refresh the list (kind 5 completion does not touch the
status text, so "stash popped/dropped" survives); pop
success clears `wssig` for watcher reload. Conflicts surface
through the existing failed-status path with the stash kept.

Gate note: the bk3 binary initially failed the CosmOS gate
(guest exit 5 after new_ok) deterministically while the
pre-bk3 tree passed — bisecting showed the panel stash
section's presence flipped it, and ELF size varies ±5 KB
per build, i.e. the known 32 KiB gate-stack margin is
layout-sensitive. Shrinking the duplicated §28–30 wait loops
into one `t_bk_wait` helper restored a stable pass (×2);
the upstream 16-page spawn stack remains the proper fix.

- **Verification:** UI-test section 30 (list shows the safety
  stash, pop restores the stashed file and refreshes the
  list empty, re-stash via kind 2, drop removes it), full
  `check.sh`, live smoke, CosmOS gate ×2.
- **Debt:** guest git transport, IME inbound E2E, extended
  charsets, trust-anchor store, upstream gate stack size.

## 69. Slice-7a Latin-1 charset coverage

Accretion stride 128→256 per font slot: meta upload loops
cp 0..255 (region count/base), combined-pack slot extraction
(cp&1023)>>8 with lut cp&255, measure clamp widened to 255,
text bias slot*256, meta region 512→1024 entries, shader
cp mask 511→1023 (spv/nref rebuilt via nebula-slc +
spirv-opt). Atlas region capacity 262144→524288 texels:
four stacked new atlases (~452k texels) overflowed the old
capacity and corrupted the heap in shot37. Pack generator
charset is now cp 32..255 (baker skips DEL/C1, 191 glyphs);
its kern assert was relaxed (current baker emits its own
kern table, which the generator rewrites regardless) and
the pack-size cap raised to 1 MiB. All 18 Sparta packs and
Accretion's micro10 packs rebuilt. Text stays single-byte
oriented in placement and Sparta measuring, so Latin-1
bytes render/measure as Latin-1; full UTF-8 decoding is a
later slice. Asul lacks NBSP (loader '?' fallback).

- **Verification:** Accretion test suite, UI-test section 31
  (sub0 glyph_n 191, é advance/glyph resolve, combined
  biased-cp resolve), shot37 (`rich-latin1.png`), full
  `check.sh`, live smoke, CosmOS gate.
- **Debt:** UTF-8 decoding in placement/measuring, Greek/
  Cyrillic planes (cp > 255 needs a wider stride), guest
  git transport, IME inbound E2E, trust-anchor store.

## 70. Slice-7b UTF-8 decoding + test-code split

`acc_utf8_decode` (Accretion) and `spa_utf8_decode` (Sparta)
decode one codepoint as packed (cp<<3)|step; invalid or
truncated sequences fall back to the raw byte as Latin-1
(step 1), so single-byte texts are unchanged. MSDF/HUD
placement, `acc_msdf_measure`, `spa_text_w_slot` (incl. HUD
fallback counting codepoints), `spa_seg_w`, `spa_col_at`,
and rich `spa_rich_caret_at` walk codepoints with a
next-byte guard (spans and caret offsets stay byte-based);
cp > 255 clamps to '?' for advance/emit. `spa_col_at` (and
its HUD fallback) now returns byte offsets;
`spa_editor_offset_at` simplifies to clamping that offset.
Editor chunking can still split a multibyte char across
chunks (decode falls back per chunk; caret mapping stays
byte-consistent).

Structural: `spa_ui_test`, `spa_repo_ui_test`, `spa_shot`,
`t_bk_wait` moved from app_core.ast to new Linux-only
`src/app_test.ast` (imported by app.ast only). The gate ELF
was crossing the 1 MiB boot-exec limit as test code grew
(1054080 bytes, gate exit 5); without test code it is
907152 bytes with wide margin.

- **Verification:** Accretion test_m1_host (+UTF-8 asserts)
  and test_m1_pipeline (identical metrics), UI-test section
  32 (UTF-8 é measures as one cp), shot38
  (`rich-utf8.png`), full `check.sh`, live smoke, CosmOS gate.
- **Debt:** Greek/Cyrillic planes, editor chunk-boundary
  multibyte splits, guest git transport, IME inbound E2E,
  trust-anchor store.
