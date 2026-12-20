# Sidecar, Whiteboard and screen recording

## Current workflow

Use Print Screen or `qs -p ~/.config/quickshell/pill/init.qml ipc call pill screenshot`.
Spectacle grabs the current monitor, including any open pill panel. The
editor freezes that monitor. `screenshotRegion` reuses the last custom
crop in this session. `captureCancel` leaves the editor.

Drag on a full-screen grab to draw a region. Use the arrow cursor to move
the selection or an annotation. Drag the grips to resize. Press **R** to
draw a new region anywhere while retaining the annotations. **Screen**
restores the whole grab. **Last area** restores the previous custom region.
Drag the dotted handle to move Sidecar out of the way.

**N** places consecutive numbered markers. **P**, **A**, **T**, **V** and
**E** select pen, arrow, text, cursor and eraser. More tools include a
highlighter, straight line and filled rectangle. Pick the colour dot to
change style. **Ctrl+Z** undoes an annotation, **Ctrl+Shift+Z** and
**Ctrl+Y** redo it. Numbering resumes after the largest remaining number.

**Ctrl+C** copies the cropped PNG. **Ctrl+S** saves under
`~/Pictures/Screenshots` and attempts to copy it. The notification can
open the file or send it to Whiteboard. **Board** or **Ctrl+B** skips the
notification and opens the annotated crop on a new page directly. Sidecar
marks become part of the picture. New board strokes stay editable.

## Whiteboard

Tools → Whiteboard or the `whiteboard` IPC command toggles the floating
board. Drag the header to move it and the bottom right corner to resize it.
The frame is the only area that takes pointer input. **Esc** dismisses the
current picker or hides the board. Click the page title to rename it.
**Ctrl+N** adds a page. Use Page Up and Page Down to switch pages.

Slate has a dark canvas. Trace shows the live desktop with any imported
picture at half opacity. The eye hides the picture completely and brings
it back. Use the wheel to zoom around the pointer and middle-drag or hold
Space to pan. Clear removes this page's strokes and leaves the original
image. Undo restores the strokes. The laser fades without entering history.

In Trace, **Capture** temporarily hides the board, grabs the monitor
under the pointer with Spectacle and crops to the four corners. Keep the
pointer on the same monitor until the preview appears. Preview the same
frame with ink, without annotations or as transparent ink. **New page**
keeps the selected composition as a new picture. In Slate, **Export**
offers the current view, the entire page or transparent ink. **Copy**
places image/png on the Wayland clipboard. **Save PNG** writes to
`~/Pictures/Screenshots`.

## Files and dependencies

Install `spectacle`, `wl-clipboard` and `python-pyqt6`. The QML overlay
owns keyboard focus and renders its composite without toolbars. A one-shot
`studiobridge.py` job uses QImage and QPainter for native pixel cropping,
drawing and clipboard output. Preview images and up to 16 clipboard-only
screenshots live under `$XDG_RUNTIME_DIR/pill-studio`. The shell state
directory holds `whiteboard.json` and `board-images/`. These include the
images you send to the board. Hiding or restarting keeps them. Undo stacks
live only in memory.

Recording continues to use `record`, `recordStop` and the existing
`RecordControls`, `RecordCanvas` and `RecordController` components.

## Historical design and recording notes

The notes below document earlier versions, including the retired
screenshot toolbar in the pill. The current editor is described above.

## Original capture architecture

Everything lives in `pill/` (the standalone `capture/` dir was removed). The CONTROLS are a new pill morph;
the FULLSCREEN part is a separate layer window.

- **Controls in the pill** (`win.capCtl` = mode `annotating` || `recConfig`): `captureLoader` shows
  `CaptureToolbar` (screenshot) or `RecordControls` (record); the pill width/height ternaries size to it.
  No REC timer while recording — the pill stays normal; stop via the row-2 capture button or IPC.
- **Fullscreen canvas** (`capWin`, declared BEFORE the pill so the pill stacks on top): `CaptureOverlay`
  (frozen grab + region + annotations) and `RecordCanvas` (transparent region + `WebcamOverlay`). While
  recording its input mask is empty (click-through); the webcam is still drawn (captured into the video).
- **Export is signal-driven**: pill toolbar → `CaptureState.requestCopy/Save` → `exportRequested` →
  `CaptureOverlay._export` (grabToImage full composite → `magick` crop to region → wl-copy / save).
- **Capture button** in dashboard row 2 (left of the network glyph): left = screenshot, right = record,
  click-while-recording = stop. IPC (`target: pill`): `screenshot` (full-screen) /
  `screenshotRegion` (reuse last crop) / `record` / `recordStop` / `captureCancel`.
- Grabber = `spectacle -b -n -m` (only one that works on this KWin; swappable via `CaptureState.grabCmd`).
- **Grab captures the pill's CURRENT state, THEN collapses** (so you can screenshot the pill expanded / with a
  menu open, without reaching for another tool): the mode machine goes `idle → grabbing → selecting/annotating`;
  during `grabbing` the pill is left exactly as it was and the grabber fires immediately. The host's collapse
  (open/launcher/focused/ctx → off, so the pill morphs to the toolbar) is keyed on `onModeChanged` and SKIPS
  `grabbing`, so it only runs once the grab has landed. The dashboard capture button also drops its "active"
  tint while `grabbing` so a shot with the dashboard open doesn't catch it lit up.
- Record = `gpu-screen-recorder -w portal` (restore token) with no-hardcode encoder.
  A **selected area** instead uses gpsr's KMS region target: `-w region -region
  WxH+X+Y` (the geometry is a *separate* `-region` arg — it must NOT be put on `-w`,
  which only accepts `window_id|monitor|focused|portal|region|v4l2`; a geometry there
  makes gpsr exit non-zero, which the pill reads as an instant failure and drops back
  to idle). Region capture is KMS, so the portal/restore args are omitted for it.

## ANNOTATION EDITOR (2026-08-20 expansion)

- **Tools**: select / text / arrow / **line** (arrow with no head) / rect / rectFill / **freehand** (draw).
  Line + freehand render as `Shape`s in `AnnItem` (freehand = a `PathPolyline` over `points`, appended on
  drag via `addPoint`, moved by translating every point). rect + rectFill both make an `annType:"rect"`;
  rectFill just starts `filled:true`.
- **Rectangles have stroke AND optional fill**: `filled` + `fillColor` on top of `annColor`/`annWidth`.
  A selected rect can be filled/unfilled and recoloured independently of its border.
- **Contextual style row**: the toolbar is now two rows — tools+history+finish, then a style row that shows
  ONLY what the *target* supports. Target = the selected annotation, else the current tool's draw defaults
  (`CaptureState.attrType` / `cur*`). Colour for everything; stroke width for rect/arrow/line/draw (no longer
  always shown); font size for text; a fill toggle + fill swatches for a selected rect; a delete button when
  one is selected.
- **Undo / redo**: a linear history of scene snapshots lives in `CaptureOverlay` (`_history`/`_hi`; annotations
  are tracked in an explicit `_anns` array, not by scanning children). Any committed edit — create, move
  (drag release), resize (handle release), attribute change, text-edit finish, delete — emits
  `CaptureState.commitHistory()` → `_commit()` (truncates the redo branch, pushes a snapshot). Toolbar
  undo/redo buttons + Ctrl+Z / Ctrl+Shift+Z / Ctrl+Y; `canUndo`/`canRedo` drive the button enable state.

## STATUS

- **Phase 1 (screenshot): implemented + headless-validated.** grab → freeze →
  region → annotate → copy/save; tools select/text/arrow/rect/rectFill + colour +
  width + move/resize/delete.
- **Phase 2 (record): implemented + headless-validated.** transparent overlay →
  optional region → sources (mic + speaker dropdowns) + fps/codec/quality/cursor →
  `gpu-screen-recorder` via the KWin portal (persistent restore token) → SIGINT stop
  → copy file URI + save to `~/Videos`. **Encoder never hardcoded** (`-encoder gpu
  -fallback-cpu-encoding yes`; codec/quality user-selectable). During recording the
  window masks input to just the REC pill so the desktop stays clickable.
- **Phase 3 (webcam): implemented + headless-validated.** A live webcam overlay
  (QtMultimedia `Camera`+`VideoOutput`) rendered onto the record surface so it is
  captured into the recording (gpsr does NOT composite it). Config row: device
  dropdown, size, roundness (via `MultiEffect` mask), opacity, shadow, corner-snap
  + drag. **≥50%-visible collision gate** with a "Record anyway / Reposition" alert
  before recording. The headless harness renders a placeholder (never opens
  `/dev/video*`); the live camera preview is the user's to verify.
- Runs as a standalone Quickshell instance in `capture/`, entry `shell.qml`,
  selectable by name: `qs -c capture`. IPC: `screenshot` / `record` / `recordStop`
  / `cancel`. `capture/check.sh` passes (renders screenshot + record + recording
  stages offscreen). **The live grab, live record, audio/portal, and camera are the
  user's to verify** (agents can't run capture headlessly).
- **Pill integration (first cut): implemented + offscreen-validated.** The capture
  components are copied into `pill/`; `init.qml` gains `CaptureState` + `RecordController`,
  IPC verbs (`screenshot`/`record`/`recordStop`/`captureCancel` on target `pill`), a
  full-screen capture canvas window (declared last → stacks over the pill), and a
  **capture button** in dashboard row 2 (left of the network glyph): left-click =
  screenshot, right-click = record, click-while-recording = stop. `pill/check.sh`
  passes. FIRST-CUT caveats to verify live + iterate: the screenshot toolbar renders
  as a top-centre pill-styled bar over the frozen grab (not yet threaded through the
  pill's geometry ternaries as a true second-row morph); the capture button does
  direct actions (a dropdown menu is the next refinement); REC indicator may overlap
  the resting pill during record.
- **UI refinements (2026-08-03, second round):**
  - The capture morphs (chooser / screenshot toolbar / record settings) now carry a
    standard menu header — a back chevron + serif title (`CaptureHeader.qml`) top-left,
    like every control-panel menu — and the old close/X buttons are gone (the chevron
    cancels the capture: `state.cancel()`; the chooser's chevron just closes the menu).
  - An action burst (volume / brightness / desktop / language) fired **while the
    capture UI owns the pill** no longer strips the controls' background or paints over
    them: the `PillSurface` stays up during `capShow`, and `burstLoader` floats the
    burst mini-pill 8px BELOW the pill instead of centring it over the controls.
  - Record options are **preserved** across recordings: `beginRecord()` no longer clears
    the region (it persists like screenshots), and the sources/quality/webcam settings
    already live in the once-owned `RecordController`, so reopening record restores the
    last setup.
  - Webcam sizing is now **fine + live**: the record panel's discrete S/M/L + □/▢/◯
    segments are replaced by W / H / RADIUS steppers writing `rc.webcam*` directly
    (WebcamOverlay binds them, so changes apply immediately).
  - **8-point resize** (`ResizeHandles.qml` — 4 corner + 4 edge grips, clamped to the
    screen box and a min size) overlays the **record region**, the **webcam**, AND the
    **screenshot region** (annotating). The record region can be **dragged from the
    middle** to reposition (like the webcam); the webcam keeps its own middle-drag
    (`WebcamOverlay`), and the screenshot region is resize-only so its interior stays
    free for annotating (both use `moveEnabled: false`).
- **UI refinements (2026-08-03, third round):**
  - The capture morph is now a **self-contained menu mode, not the pill**: while it is
    up (`capShow`) the resting-pill interactions are all suppressed — click-to-expand,
    right-click deadlines, scroll-to-change-volume, the on-air equalizer, and the
    voice-recorder face + its floating cancel X (`voiceMorph` now excludes `capShow`;
    the take keeps running underneath and returns when capture closes).
  - The webcam **releases /dev/video\*** the moment the record controls close:
    `WebcamOverlay.live` (fed `rec.config || rec.live`) now gates the `Camera`, so the
    device is no longer left powered while the pill is idle.
  - A `gpu-screen-recorder` run that **dies immediately** (portal denied, no encoder,
    stale restore token) no longer masquerades as an instant "Recording saved": a
    non-zero gpsr exit is treated as a failure — `RecordController.failed(why)` fires
    with the captured stderr and the pill shows a "Recording failed" toast instead of
    copying/notifying a phantom file. (If your Record button "instantly saves", read
    that toast — it's the gpsr/portal error to fix.)
- **Two screenshot verbs — full-screen vs region (2026-08-04):** both show the
  controls **immediately** (no region draw needed first), differing only in the
  starting crop, and both let you change it afterwards.
  - **`screenshot`** IPC / "Take screenshot" (`beginScreenshot`, `shotMode="full"`):
    pre-selects the WHOLE screen and jumps straight to `annotating` (toolbar up
    instantly) for a fast full-screen copy / save / annotate.
  - **`screenshotRegion`** IPC / "Screenshot region" (`beginScreenshotRegion`,
    `shotMode="region"`): REUSES the last committed crop (straight to the toolbar);
    draws a fresh one only if there is no previous region.
  - Mechanics: the grabber reads `shotMode` on a clean exit — full sets
    `pendingFull` and `CaptureOverlay._applyFullDefault()` commits
    `Qt.rect(0,0,width,height)`; region goes to `annotating` if `hasRegion` else
    `selecting`. The fullscreen canvas window is mapped/sized AFTER the grab lands
    (and after the frozen image loads), and the exact "now sized" signal is unreliable
    across compositors, so `_applyFullDefault()` runs from a 16 ms **retry timer**
    gated on `pendingFull` (plus instant flag-change / image-ready paths); the timer
    stops itself the moment it commits. This is the robust fix for the live bug where
    the toolbar only appeared after a click (image-ready / width-change alone missed).
  - Changing the crop (either verb): with the SELECT tool, a drag on **empty canvas**
    (not over an annotation, not on a crop grip) draws a fresh region — the
    rubber-band no longer needs the dim outside the crop (there is none at full
    screen). `_annAt()` / `_nearCropBorder()` decide the pass-through; presses on an
    annotation or the region grips still edit them. The toolbar has a single crop
    button: **fullscreen** (`fullscreen` glyph → `selectFullScreen()`, re-selects the
    whole screen via the same `pendingFull` seam, keeping annotations); the old
    `crop_free` "reselect" button was removed (redundant with the empty-canvas drag). `capAutoAvoid()` keeps the top-centre home for a full-screen selection
    (nothing to dodge) instead of fleeing to a corner. `pill/check.sh` PASS.
- **Annotation fixes (2026-08-03, fourth round):**
  - The screenshot region grips no longer steal annotation drags: the region
    `ResizeHandles` now lives INSIDE `annLayer`, declared before the annotations
    (which `createObject` appends after it), so annotations always stack on top and
    win the click. `ResizeHandles`' move area is also `visible:false` when
    `moveEnabled` is off, so it can never intercept (same win for the webcam pass-through).
  - A selected annotation **raises to the top** of the stack via a monotonic
    `CaptureState.nextAnnZ()` (bumped in `AnnItem.onIsSelectedChanged`) — no reparent,
    so the in-place drag grab survives.
  - The **arrow** now draws a real chevron. The second barb's `PathLine` referenced
    `parent.len`/`parent.a`, but a `PathLine` is a non-Item `Path` element with no
    visual `parent`, so those were undefined and only one diagonal line drew; the
    arrowhead now references the `ShapePath` by id (`head.*`).
- **Record-control dropdowns (2026-08-03, fifth round):**
  - Every record dropdown now renders in a **shared `dropLayer` overlay** (the last
    child of `RecordControls`, `z:1000`), instead of each `Select` drawing its own list
    inline — a nested list can't paint above later sibling rows (z only orders within a
    parent), so it used to appear *behind* the controls below it. The open `Select`
    registers as `ctl.openSel`; `dropLayer` draws its list at the mapped position, on
    top of everything, with a click-away catcher.
  - Webcam **roundness is a dropdown** (`10 px` / `20 px` / `Full round` / `Custom…`)
    backed by `RecordController.webcamRoundMode`; `webcamRoundEff` is the applied radius
    (WebcamOverlay reads it), so **Full round tracks the size** (stays circular as W/H
    change) and **Custom** reveals a px stepper editing `webcamRound`.
- **Movable / self-dodging capture pill + image card (2026-08-03, eighth round):**
  - The exported PNG no longer bakes in the crop grips: `CaptureOverlay.exporting`
    hides the region `ResizeHandles` (which live inside the exported `shot`) for the
    `grabToImage` pass, then restores them.
  - Screenshots no longer `notify-send`. When the cropped PNG lands, `CaptureState`
    emits `shotReady(path)` and the host calls `Notifications.postLocal({…})`, which
    pushes a SYNTHETIC card straight onto the active stack — same `NotificationView` +
    water-droplet as any app's — with a live **thumbnail** (via the `image-path` hint)
    and a synthetic `default` action that runs `xdg-open` on body-click. It never
    enters the freedesktop server / history; it just pops, counts down, and dismisses.
  - **The capture pill is movable** so the controls never block the shot:
    - `DragHandler` on the pill (enabled only during `capShow`): buttons still click
      (the handler steals the grab only past the drag threshold). Drop within
      `capSnapY` of the top → dock with wings at the drop x (`capAttached`); drop
      lower → float (`capFloating` → wings off, fully-rounded via `PillSurface`).
      Manual placement sets `capManual`, which locks out auto-avoid for the session.
    - **Auto-avoid** (`win.capAutoAvoid()`, run on region/mode/capShow change): while a
      crop / record region is set and the pill isn't hand-placed, it HUGS the selection
      — if the top-centre home doesn't cover it, stay; otherwise try just above it, then
      BELOW it (the "go below if above collides" rule), then to its right/left, each
      centred on the selection and clamped on-screen; huge selections fall back to the
      least-overlapping clamped spot. Positions near the top dock with wings; the rest
      float.
    - A floating/detached pill draws a UNIFORMLY-rounded rectangle (`PillSurface.rounded`
      → all four corners = the bottom radius) instead of the winged top-attached shape,
      whose top arc was sharp at `wing=0`. The `CaptureHeader` shows a `drag_indicator`
      grip next to the title (and an open-hand cursor) to advertise the drag.
    - The pill uses a manual `x` (not `anchors.horizontalCenter`) so the drag can set
      it; `pillRegion { item: pill }` makes the input mask follow it. Everything resets
      to the top-centre home when the capture ends.
- **Screenshot region redraw (2026-08-03, seventh round):** a persisted crop was
  jumping straight to annotating, so there was no way to draw a *fresh* crop (the region
  felt "stuck"). Now every grab enters **region-select**: the remembered crop shows as
  the starting selection, a plain **click reuses** it (quick same-area shot) and a
  click-**drag replaces** it. The crop-region resize grips are also gated to the SELECT
  tool now, so a creation tool (rect/arrow/text) has the whole crop — edges included —
  free to draw on (the grips no longer eat presses near the border).
  - Follow-up: the crop is redrawable **any number of times**, not just once. The
    rubber-band is now live in annotating too — with the SELECT tool, a drag that
    STARTS on the dimmed area OUTSIDE the crop draws a fresh one (Flameshot-style);
    presses inside the crop (+ a grip margin) and all creation-tool drags fall through
    (via `mouse.accepted = false`) so annotating and the resize grips keep working. A
    plain click on the dim just deselects. `hoverEnabled` stays false so the crosshair
    only shows while dragging and annotations keep their own cursors.
- **Region-record fix (2026-08-03, sixth round):** "Select area" + Record no longer
  errors with *"-region can only be used when -w region is used"*. `buildArgs` now uses
  gpsr's non-deprecated `-w WxH+X+Y` KMS region capture for a sub-region (omitting the
  portal/restore args, which region mode doesn't use) and keeps `-w portal` for
  whole-screen. Verified against the real `gpu-screen-recorder` binary's arg parser.
- Bug fixes (earlier round): annotations are NO LONGER clipped to the region (drawn over
  the whole image; region only crops the exported result via ImageMagick); the region
  PERSISTS across screenshots (next grab reuses it → straight to annotating; "reselect"
  toolbar button re-enters region draw); a new screenshot CLEARS old annotations.
- **DUPLICATION**: capture components now live in BOTH `capture/` (standalone dev +
  the check/harness) and `pill/` (production, deployed with the pill). Keep in sync —
  edit in `capture/`, run `capture/check.sh`, then copy the changed `*.qml` to `pill/`
  and run `pill/check.sh`.
- **Multi-monitor crop fix (2026-09-01):** the grabber (`spectacle -m`) captures only
  the monitor under the cursor, but there is one `capWin` overlay PER monitor (the
  `Variants` over `Quickshell.screens`). Painting that single frozen grab on every
  overlay put a STRETCHED copy of the wrong monitor on the others AND raced the export:
  every `CaptureOverlay` answered `exportRequested`, each did its own `grabToImage` →
  cropped the SAME shared `region` coords → wrote the SAME file, so whichever shell
  finished last won and the crop could land in a **totally different area** — inter-
  mittently, and a monitor hotplug reshuffled `Quickshell.screens` and flipped the
  winner. Fix: exactly ONE overlay is `primary` — `init.qml`'s `root.captureScreenName`
  picks the output whose physical size (`width × devicePixelRatio`) matches the grabbed
  PNG (`frozenW/H`), tie-broken by the focused window's monitor, with a focus/first
  fallback. Non-primary screenshot overlays stay hidden and their `CaptureOverlay`
  skips `_applyFullDefault` + `_export` (guarded on `primary`). Record is untouched
  (transparent, per-screen, no shared grab).
- Remaining refinements: true second-row morph in the pill geometry, per-output
  multi-monitor cropping (record region), restore-annotations button.

## 0. Environment facts (probed 2026-08-03, this machine)

- **grim / wf-recorder / wl-screenrec are DEAD here** — KWin advertises no `wlr-screencopy`
  (`grim` → "compositor doesn't support the screen capture protocol"). Do not use them.
- **Grab path = Spectacle** `spectacle -b -n -m -o <path>` (background, no-notify, current monitor).
  VERIFIED working live (2560×1440 PNG). Earlier "spectacle is dead" was WRONG — it was the test
  shell missing `WAYLAND_DISPLAY`; with the Wayland env (which the running qs instance has and passes
  to the subprocess) spectacle 6.7.3 works. The other paths were tried and REJECTED on this KWin:
    - `org.kde.KWin.ScreenShot2` DBus → `NoAuthorized` (KWin only allows allow-listed callers)
    - freedesktop `Screenshot` portal (`interactive:false`) → Response code 2 (backend refuses)
    - grim → no `wlr-screencopy`
  The grabber is a swappable seam (`CaptureState.grabCmd`, writes to `%o`, file loaded on clean exit);
  `screenshotbridge.py` remains as the portal alternate for machines where the portal works.
- **Record path = `gpu-screen-recorder`** (`extra/gpu-screen-recorder`, official repo). Drives the
  ScreenCast portal (`org.freedesktop.portal.ScreenCast`, present via xdg-desktop-portal-kde),
  hardware-encodes, restore-token capable, takes audio device args. Stop via SIGINT → clean finalize.
- **Webcam preview is feasible** — Quickshell 0.3.0 ships `libquickmultimediaplugin.so` and QtMultimedia
  QML is present, so `Camera` + `VideoOutput` overlay is buildable. Live `/dev/video0..3` present.
- **Audio**: PipeWire, 6 sources / 3 sinks. `Services.Pipewire` works natively in the pill.
  Record a sink's `.monitor` source for speaker capture.
- **Clipboard**: `wl-copy` present. Image → copy bytes. Video → `wl-copy --type text/uri-list` with `file://…`.
- **KWin gotcha**: Meta+Q / Alt+F4 while a layer surface holds the keyboard KILLS the pill
  (see quickshell-kwin-constraints memory). This tool is mouse-driven; only the hotkey trigger + Escape
  use keys, and the overlay releases keyboard focus otherwise. Do not grab Meta+Q/Alt+F4.

## 1. The load-bearing architecture: the file seam

Agents **cannot run any live capture** (no session in sandbox: portal grab, gpsr, and camera are all inert).
So the build is split by a file seam:

```
  [LIVE, user-only]                 [FILE SEAM]        [HEADLESS, agent-testable]
  portal Screenshot  ──────────►  /tmp/cap-*.png  ──►  region select · annotate · crop · export · wl-copy
  gpu-screen-recorder ─────────►  /tmp/rec-*.mp4  ──►  finalize · region-crop (ffmpeg) · copy · progress notif
  Camera → /dev/video0            (live preview)  ──►  webcam overlay UI built vs module, gated on user's live check
```

- **Agents build & validate everything right of the seam** against fixtures — a fake-desktop PNG for the
  screenshot editor, a stub file for the finalize/copy flow. Never run live capture.
- **User validates the three live seams**: the portal grab, the gpsr record, the webcam `/dev/video0` open.

## 2. Modes & flow

### Screenshot (grab-first, full-screen-first)
1. Hotkey / IPC `screenshot` fires → **immediately** portal-grab the full screen to `/tmp/cap-<ts>.png`
   (resting pill baked in — accepted). No overlay is up yet, so nothing to hide.
2. Show `CaptureOverlay` fullscreen = the frozen PNG. The WHOLE screen is pre-selected and the pill
   **morphs to the tool row immediately** (fast full-screen copy/save/annotate — no region draw needed).
3. To crop: with the SELECT tool, click-drag on empty canvas to rubber-band a fresh region (redrawable
   any number of times); the crop grips fine-tune it. The dim appears once the region is sub-full-screen.
4. Annotate on the frozen image: tools = **text, arrow, rectangle (stroke), rectangle (filled)** [phase 1].
   Placed annotations are a **vector scene**: select, move, delete. Color + stroke-width picker.
5. Finish: `Ctrl+C` / copy button → copy cropped-image bytes to clipboard.
   `Ctrl+S` / save button → write `~/Pictures/Screenshots/<ts>.png` **and** copy. Escape cancels.
   Copy always happens on any finish (so it's immediately pasteable).

### Screen record (no grab)
1. Hotkey / IPC `record` → show `CaptureOverlay` **fully transparent** (live desktop shows through).
2. Configure via the overlay + pill morph:
   - Region select (click+drag) OR whole-screen (default).
   - **Screen** (which output): portal picker via restore-token; if token invalid → button shows
     "click to select" placeholder (best-effort; may reappear after a KWin/portal update — accepted).
   - **Mic** toggle → dropdown of sources, sane default auto-selected.
   - **Speaker** toggle → dropdown of sink monitors, sane default auto-selected.
   - **Webcam** toggle → third row: device, position (drag), roundness, shadow, opacity.
     `WebcamOverlay` renders live and STAYS during recording (baked in — wanted).
3. **Record button** (height = two action rows + margin). On press:
   - Collision check: if webcam enabled and <50% of it is on-screen → blocking alert, prevent start,
     let user reposition, re-confirm.
   - Hide all tools/controls (pill reverts to resting state — resting pill baked into video, accepted).
   - Start `gpu-screen-recorder` on the chosen output with mic/speaker args → `/tmp/rec-<ts>.mp4`.
4. Stop: pill's **screen-tools menu → "stop & save"**, or IPC `recordStop` → SIGINT gpsr → finalize.
   - Region record = record full output then `ffmpeg` crop to the region (extra pass → progress notif).
   - On finish: copy the file as `text/uri-list` so it's pasteable; save to `~/Videos/<ts>.mp4`.

## 3. Components

New dir `quickshell/capture/` (built/tested headless; sibling of `pill/`, `emaqs/`):

- `CaptureState.qml` — mode machine (idle / shot-select / shot-annotate / rec-config / recording),
  region rect, active tool + style (color/width), annotation model, record options
  (output/restore-token, mic{on,dev}, speaker{on,dev}, webcam{on,dev,x,y,round,shadow,opacity}), signals.
- `CaptureOverlay.qml` — fullscreen transparent layer-shell window, **above normal windows, below the pill**.
  Screenshot role: frozen PNG + dim mask + rubber-band + `AnnotationScene`.
  Record role: transparent + rubber-band + `WebcamOverlay` + collision check.
- `AnnotationScene.qml` + `AnnText.qml` / `AnnArrow.qml` / `AnnRect.qml` — vector items with move/select/delete
  handles. Export = render the scene over the cropped image to PNG.
- `WebcamOverlay.qml` — live `Camera` + `VideoOutput`, draggable, styled (roundness/shadow/opacity).
- `screenshotbridge.py` — portal `Screenshot` (non-interactive) handshake; prints saved PNG path.
  **Swappable seam**: `CaptureState` calls one `grab(path)` entry point; the grabber is selected by a
  single `grabCmd` string so the portal impl can be replaced (spectacle/ScreenShot2 helper/other) with
  no editor changes. If the portal proves flaky live, swap `grabCmd` — do NOT relentlessly debug it.
- `recordbridge.py` — build + run `gpu-screen-recorder`; on stop finalize, ffmpeg-crop for region,
  `wl-copy` the result, emit progress lines for the notification. (Consistent with winbridge/orgbridge pattern.)

Pill integration (`quickshell/pill/`):
- Capture morph: tool row (screenshot) / record-option rows (record) in the expanded pill.
- New **menu icon button left of the network icon** → `CaptureMenu`: default = Screenshot / Screen record;
  while recording = Stop & save.
- IPC verbs on `IpcHandler pill` (or new target `capture`): `screenshot`, `record`, `recordStop`, `cancel`.
- **Progress notification**: no timer, dismissable, progress bar, auto-dismiss on done. App-side (pill owns
  the NotificationServer). Used for the record finalize/crop pass (screenshots are instant).

## 4. Test harness (agents)

`quickshell/capture/check.sh` (extends the `screenshots/`/`check.sh` pattern):
- Generates a **fake-desktop PNG fixture** (ImageMagick/ffmpeg gradient + shapes) as the frozen capture.
- Loads `CaptureOverlay` in the screenshot role over the fixture in an offscreen `qs` (FloatingWindow/Scope harness).
- Agents validate: region rubber-band, each annotation tool, select/move/delete, crop math, PNG export,
  `wl-copy` invocation (stubbed), the pill morphs (via animate.sh-style capture).
- Agents DO NOT run: portal grab, gpu-screen-recorder, live camera. Those print a clear "user-only" skip.
- Never touch the live pill config or run any `deploy.sh` (user deploys himself — per repo memory).

## 5. Phasing

- **Phase 1 — Screenshot**: grab bridge, freeze overlay, region select, annotation editor
  (text/arrow/rect stroke+filled, color+width, move/select/delete), copy+save, pill morph + tool row,
  menu button, IPC `screenshot`/`cancel`, fake-desktop test harness.
- **Phase 2 — Record**: transparent overlay region select, record-option rows (screen+restore-token,
  mic dropdown, speaker dropdown), `recordbridge.py` + gpu-screen-recorder, stop via pill menu + IPC
  `recordStop`, region crop via ffmpeg, copy file uri, progress notification.
- **Phase 3 — Webcam** (may slip; user validates live): `WebcamOverlay` live preview, positioning/styling,
  ≥50% collision gate. Built against the QtMultimedia module headless; live camera open is user-only.
- **Phase 2.5 (optional)** — extra annotation tools: line, pen/freehand, highlighter.

## 6. Install prerequisites

- **`gpu-screen-recorder`** (`sudo pacman -S gpu-screen-recorder`) — the ONLY required install.
  **NEVER hardcode the HW encoder** (user swaps hardware) — default to gpsr auto-detect; expose
  encoder/codec/quality as selectable options in the record settings row (second row → settings menu).
- Already present, no action: `xdg-desktop-portal-kde` (grab + screencast), `pipewire`, `wl-clipboard`,
  `ffmpeg`, Quickshell QtMultimedia plugin.

## 7. Open/assumed decisions (correct me if wrong)

- Save dirs: screenshots → `~/Pictures/Screenshots/`, videos → `~/Videos/`, timestamped names.
- Always copy on any finish (image bytes / video uri) so it's immediately pasteable.
- Phase-1 annotation tools exactly: text, arrow, rectangle-stroke, rectangle-filled (+ color & width).
  Line/pen/highlight deferred to 2.5.
- Region-record = gpsr **native KMS region capture** — `-w WxH+X+Y` directly (NOT the
  deprecated `-region`, which only works with `-w region` and errored against `-w portal`).
  Region mode uses KMS, not the portal, so the portal/restore-token args are omitted for
  it; whole-screen still goes through `-w portal`. (Earlier plan assumed a post ffmpeg
  crop; gpsr does it natively, so no crop pass is needed.)
- Resting pill baked into screenshots AND recordings is accepted/expected.
