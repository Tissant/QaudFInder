# QaudFInder Development Log

**English** | [한국어](DEVLOG.ko.md)

> **QaudFInder** — a lightweight macOS file manager that splits one window into 2×2 panes, each showing a different folder.
> Built in November 2026 · Planning & testing: Tissant · Implementation: Claude Code

---

## 1. At a glance

| | |
|---|---|
| Goal | A lightweight Finder alternative: four folders in one window |
| Tech | Swift + SwiftUI; file lists use AppKit (`NSOutlineView`, `NSCollectionView`) |
| Dependencies | **None** (Apple frameworks only) |
| App size | ~**1.8 MB** |
| Code | 15 Swift files + 2 tools, ~3,600 lines |
| Requirements | macOS 27.2 or later |
| Name | `QaudFInder` — originally a typo of *QuadFinder*, kept on purpose as a small mark of distinction |

### Principles we kept throughout

1. **One version at a time** — finish a version, test it by hand, and move on only after it passes.
2. **Build every change** — run `xcodebuild` after every edit and hand over only warning-free builds.
3. **Safety first** — files are only ever **moved to the Trash**; there is no permanent-delete code at all. Tests that change real files run only inside a dedicated test folder.
4. **Stay light** — no third-party packages; UI icons are SF Symbols.
5. **Git history** — a commit per version so anything can be rolled back.

---

## 2. Overall flow

```
[claude.ai chat]  v1 – v2  ──▶  hand-off document
                                   │
[Claude Code]     setup → v3 → v4 → v5 → v6 → icon · windows · installer → v7 → GitHub → 1.1.0
```

| Step | Contents |
|---|---|
| v2 | 2×2 split, view modes, Quick Look, copy between panes, merging (built in chat) |
| v3 | AppKit lists, multi-file drag, keyboard, sorting, active pane |
| v4 | File operations, folder size in the status bar |
| v5 | Sidebar & favorites, Go to Folder, `⌥`-drop to open a folder |
| v6 | Background copying, auto-refresh, hidden files |
| Wrap-up | App icon, new windows open at default folders, install script |
| v7 | File previews, expandable folders in list view, icon size slider |
| 1.1.0 | Open With & Services, path input, favorites cleanup, grid spacing, Settings window & custom shortcuts |

---

## 3. Version by version

### Step 0. Hand-off and setup (claude.ai chat → Claude Code)

- v2 (a single `ContentView.swift`, ~770 lines) was handed over with a hand-off document.
- Work rules, explanation style and the merge spec were moved into Claude Code's instruction file, so every new session reads them automatically.
- Confirmed the project uses **folder-synchronized groups**: any `.swift` file created under `QaudFInder/` is added to the Xcode target automatically.
- **Decision:** keep selecting panes to merge with `⌘`-click on the top bar.

### v3. New list architecture, selection & keyboard

**Why:** in v2, SwiftUI `List` selection conflicted with dragging on macOS, so the list was drawn by hand — which cost us *multi-file drag* and *drag-to-select*. Switching to the same AppKit controls Finder uses brought both back.

| Work | Details |
|---|---|
| File split | `Models/` (data) and `Views/` (UI) |
| List view | `NSTableView` — Name / Date Modified / Size / Kind columns, click-to-sort, remembered column widths |
| Icon view | `NSCollectionView` — rubber-band selection |
| Dragging | Multiple files at once; like Finder, drag on the name to move files, drag on empty space to select |
| Keyboard | Arrows, `⇧`+arrows, `⌘A`, `⌘↓`/`⌘↑`, type-to-select |
| Quick Look | `QLPreviewPanel` wired up directly → browse with arrow keys while the panel is open |
| Active pane | Border on the pane that receives keyboard input, `Tab`/`⇧Tab` to switch |

- **Approach:** shipped the list view first for a mid-version test, then finished the rest — splitting the biggest task to reduce risk.
- **Feedback:** "No delete is inconvenient" → made it the top priority of v4.

### v4. File operations

| Feature | Shortcut / how |
|---|---|
| Move to Trash | `⌘⌫` (never permanent; *Put Back* works) |
| Rename | `Return` → inline editing, base name selected |
| New folder | `⇧⌘N` → starts in rename mode |
| Copy / paste | `⌘C` / `⌘V` (works with Finder too) |
| Move | `⌥⌘V`, or press `⌘` after starting a drag |
| Copy path | `⌥⌘C` |
| Context menu | Open, Quick Look, Rename, Copy, Trash, Copy Path, Show in Finder |
| Shared refresh | Other panes showing the same folder update too |

- **Feedback applied:** the status bar's "XX GB available" (identical in every pane, so useless) became the **size of the current folder**, summed over subfolders **in the background** with a "Calculating…" state.
- `Return` changed from *open* to *rename* (same as Finder). Open is double-click, `⌘↓` or `⌘O`.
- **Verification:** new folder, rename, copy, move and "copy into itself" guards were tested automatically in a temporary folder instead of real files.

### v5. Sidebar and navigation

- **Drop rules finalized**

  | Drag | Drop on | Result |
  |---|---|---|
  | Sidebar item | Pane | The pane opens that folder |
  | Files / folders in a pane | Another pane | Copy (press `⌘` after starting the drag → move) |
  | Folder + **`⌥`** | Another pane | The pane opens that folder |
  | Folder in a pane | Sidebar | Added to favorites |
  | Files from Finder | Pane | Copy |

- Collapsible sidebar (`⌃⌘S`) with 5 default favorites (Desktop, Documents, Downloads, Home, Applications)
- Add favorites by drag & drop or right-click, reorder by dragging, remove via right-click — all saved
- `⇧⌘G` Go to Folder: absolute paths, `~` paths, relative paths, and file paths (selects the file)

### v6. Finishing touches

| Feature | Details |
|---|---|
| Background copying | The app stays responsive while copying large files; jobs queue up |
| Progress | Bottom-right panel: `1.2 GB / 4 GB · 30% · 1 waiting`, ⓧ to cancel |
| On cancel | Partially copied items go **to the Trash** |
| Move across disks | After copying, the original goes **to the Trash** |
| Quit confirmation | `⌘Q` during a copy → "Keep going / Cancel and quit" |
| Auto-refresh | Changes made by other apps appear within 0.4 s |
| Hidden files | `⇧⌘.` per pane, shown dimmed, setting saved |

- Background copying was the biggest task, so we first wrote a tiny test program to confirm how macOS's `copyfile` reports progress and handles cancellation.

### Wrap-up. Windows · icon · installer

- **Multiple windows:** `⌘N` works, but every window shared the same saved pane state → new windows start at the default folders; only the first window saves its state.
- **App icon:** 2×2 folders on blue, with the top-left yellow folder standing for the active pane — drawn in Swift code, no design tools (`Tools/make-icon.swift`).
- **Installer:** `./Tools/install.sh` builds a Release version and installs it into Applications; the previous version goes to the Trash.

### v7. Previews · expandable folders · icon size

Three requests after a few days of real use.

| Feature | Details |
|---|---|
| File previews | Images, PDFs, videos and documents show content thumbnails (`QuickLookThumbnailing`) — default icon first, swapped in when ready, cached |
| Expandable folders | List view moved to `NSOutlineView`: a `›` left of each folder icon expands it in place; `→`/`←`; expansion survives refreshes |
| Icon size slider | `⌘`-click the icon-view button → popover with a continuous slider: Small 50% · Normal · Big 150% · Huge 200%; applied instantly, **per pane**, resets to Normal on relaunch |

- **Decisions:** icon size is per pane; the `›` sits left of the icon, like Finder.
- **Fix:** Quick Look closed when moving with arrow keys in icon view (see #9 below).

### 1.1.0. Convenience features + Settings window

The first version after the public release (Release v1.0). From here on, version numbers follow `major.minor.patch`, so the version after v7 is **1.1.0** (new features bump the middle number). It was built in two stages with a test in between.

| Stage | Feature | Details |
|---|---|---|
| 1 | Open With | Context submenu: the default app "(default)" on top, other apps, then "Other…". With several files, only apps that can open all of them |
| 1 | Services | The list and icon views tell macOS they can hand over the selected files (`validRequestor`, `writeSelection`), so other apps' services appear in the context menu like in Finder |
| 1 | Path input | The *Go to Folder* toolbar button and sheet are gone; double-click the path at the top of a pane (or `⇧⌘G`, Go menu) to edit it in place |
| 1 | Favorites cleanup | Stored as bookmarks instead of path strings, so renamed folders are followed. Folders in the Trash or gone from a connected disk are removed; folders on a disconnected drive (`/Volumes/…`) stay, dimmed. The old list is migrated on first launch |
| 1 | Grid spacing | 50–150% slider under the icon size slider; scales the visible spacing (name margin, gap between items, gap between rows) |
| 1 | Icon size | Extended to 50–300% with six evenly spaced ticks. Above 200% previews are regenerated at a larger size; the preview cache is capped at about 200 MB |
| 2 | Settings window | `⌘,` or the gear button. Tabs: General (start folder per pane) / View / File operations (confirm Trash, folder size, default drag action) / Sidebar / Shortcuts / Advanced (reset). Defaults match 1.0 behavior |
| 2 | Custom shortcuts | Ten actions can be rebound. Plain letter keys, keys used by macOS and keys already in use are rejected. Fixed shortcuts and mouse gestures are listed in the same tab |

- **Changes after testing:** the slider popover covered too much of the window, so it shrank to 60% width and about half the height → text 10% larger → evenly spaced ticks instead of labels for icon size → path editing on double-click instead of a single click.
- **Moved to the next version:** "Layout at launch (columns × rows, up to 6 panes)" goes into 1.2.0 (free splitting), which rebuilds the pane structure.

### 1.2.0. Free splitting

The "four fixed panes, two shown merged for a while" structure became a **layout tree** (split an area left/right or top/bottom, then split either side again). Because this rebuilds the core structure, the design was reviewed as a document first, and the layout math (`PaneLayout`) was checked with a small test program (23 checks) before it went into the app. Built in two stages with a hands-on test in between.

| Stage | Feature | Details |
|---|---|---|
| 1 | Split | `⌘`-click the active pane's top bar → *Split Left/Right* / *Split Top/Bottom* at its top-left. The new pane opens the same folder and view mode. Up to 6 panes; a notice if the pane is too narrow |
| 1 | Merge | `⌘`-click a pane next to the active pane → *Merge* right away. Any two panes that form a rectangle, even with different folders, down to one pane. Panes that can't be merged don't react. The unmerge button is gone |
| 1 | Drawing | Instead of nested SplitViews, panes are placed at computed positions and the dividers are drawn directly → splitting or merging keeps the other panes' lists and scroll positions |
| 2 | Remember layout | The tree and divider positions are saved as `layout.tree` (JSON). Pane keys (`pane0`…) are reused, so 1.1.0 pane state carries over without a reset |
| 2 | Startup layout | Settings → General: *Last layout* / *This grid*, 1–3 columns × 1–3 rows (no 3×3), click a preview cell to pick its start folder, 6 start folders |
| 2 | Active-pane folder size | Only the active pane computes its folder size, so many panes cost almost nothing at launch. A finished value stays while the pane shows that folder |

- **Changed from the plan:** merging allows "any two panes that form a rectangle" instead of "only a pair split from each other"; otherwise top/bottom merging in a 2×2 grid would be impossible, a step back from 1.1.0. Dividers that are slightly off (within 4%) are snapped when merging.
- **Changes after testing:** with an active pane, one `⌘`-click on an adjacent pane shows *Merge*; panes that can't be merged are ignored without a notice → fixed panes being clipped on both sides when the window shrank (the area was measured by its own fixed-size panes); the window can no longer shrink below the layout's minimum size.

### 1.3.0. Info window

`⌘I` (or *Get Info* in the context menu) opens QaudFInder's own **read-only** info window. Finder's own info window can't be called officially, and the AppleScript route would need a permission prompt that can reappear after every reinstall.

- Shows: icon, name, size (folders are measured in the background with the same calculation as the status bar, even when the status-bar setting is off; closing the window cancels it), kind, location, created / modified / last opened, item count (folders), default app (files), resolution (images), alias or link target, hidden, owner and read/write access as text.
- Several items → one window with the total size, counts of folders and files, and the common kind and location.
- `⌘I` on an item whose window is already open brings that window to the front. `esc` closes it.
- Nothing is edited or stored; there is no comment, lock or permission editing. The shortcut can be changed in Settings → Shortcuts.

### 1.4.0. Folder icons

Right-click a folder → *Change Icon…* opens a sheet with three tabs. It uses only the official `NSWorkspace.setIcon` (the same thing as pasting an icon in Finder's *Get Info*): macOS stores a hidden `Icon` file in the folder, so the icon survives copying the folder to another Mac. *Reset* passes `nil` to the same function — there is no code that deletes files.

- **Color**: keeps the folder shape and changes only the color (9 fixed colors; *amber* is a darker yellow so white-on-yellow problems don't come back).
- **Icon**: the symbol alone in the chosen color, outline or filled, 56 symbols in 9 categories from Phosphor Icons (MIT). Symbols drawn small on top of a folder were unreadable in list view (16 px), so the folder shape was dropped for this tab and the symbol fills 88% of the icon.
- **Image**: file chooser, drag & drop, `⌘V` (a copied image, or the icon of a copied file or folder). Non-square images are never cropped; large ones are scaled down to 1024 px so the hidden file stays small. Files over 50 MB or not readable as images are refused.
- Several folders at once; `⌘Z` while the app is running; *Reset to Default Icon*.
- Blocked: apps and packages (the app's signature could break), system folders, read-only or network volumes, folders without write permission. Warned first: external disks, iCloud Drive, git repositories (the hidden `Icon` file may be synced or committed, and shows as `Icon?` on Windows).
- Panes showing the folder redraw immediately: `FileItem` carries an icon stamp so a changed icon counts as a change.
- Phosphor artwork is embedded as text (`PhosphorData.swift`) instead of resource files, so it needs no image files and no packages. No default shortcut; assign one in Settings.

Why not SF Symbols? The SF Symbols license allows symbols for UI mockups of apps on Apple platforms, but forbids using them as content, images or clip art, or in app icons and logos. Saving a symbol as an image file inside folders (which then travel to other computers) did not fit, so we switched to Phosphor.

### 1.4.1. App icons in *Open With*, Dock menu, About text

The apps listed under *Open With* had no icon: this macOS ignores the menu item's image, so the icon is now inserted in front of the title text (as a text attachment). Also fixed garbled characters in the About window (the credits file lacked a UTF-8 declaration) and added *New Window* to the Dock icon's right-click menu.

### 1.4.2. Instant refresh

Auto-refresh used a single-folder watcher, so it missed changes inside expanded subfolders and changes to file contents (size, modified date). It now uses FSEvents (macOS's built-in folder-tree change notification) on the whole shown folder. To stay light: events are gathered for 0.3 s, a refresh happens at most once per second, and the folder size is recomputed at most every 10 s during auto-refresh. The root `/`, `/Volumes` and network disks keep the old single-folder watcher. Also fixed the Dock menu's *New Window* when chosen from another Space (it now opens the window with SwiftUI's `openWindow`).

### 1.5.0. Two list views and choosable columns

The list view now has two styles, remembered per pane. **Simple** shows only the name column. **Detailed** is the previous list. Press the list button with ⌘ held to switch between them (plain click still toggles icon ↔ list). In Detailed view, right-click the column header to check which columns to show: Date Modified, Date Created, Date Last Opened, Date Added, Size, Kind, Version (Version has a value only for apps and packages). Saved choices are stored per pane (`pane{i}.listDetail`, `pane{i}.columns`); the old saved value `list` still means Detailed, so nothing changes after updating. Columns that need iCloud info or tags are left out for now.

---

## 4. Problems and solutions

| # | Problem | Cause | Fix |
|---|---|---|---|
| 1 | Build errors around `ObservableObject` | Recent Xcode checks module imports strictly | Add `import Combine` in every file that needs it |
| 2 | Dragging in a SwiftUI list selected a range instead | `List(selection:)` + `.onDrag` conflict on macOS | Switched to AppKit `NSTableView` / `NSCollectionView` |
| 3 | `open` error in the folder-watching code | Name clash with the `PaneModel.open(_:)` method | Call `Darwin.open` / `Darwin.close` explicitly |
| 4 | Cancelled copies reported success | `copyfile` returns 0 even when the callback aborts | Track cancellation separately; move partial items to the Trash |
| 5 | `self captured before all members were initialized` | A closure used a property before `init` finished | Compute into a local variable first |
| 6 | Icon added, but the Dock showed a blank icon | The Dock cached the icon-less first launch | Re-register with `lsregister -f` and relaunch (or `killall Dock`) |
| 7 | A dent where each folder's tab meets its body | Rounded corners of the tab and body overlapped | Draw the tab overlapping deeper into the body |
| 8 | Saved state mixed up across windows | State was keyed only by pane number (0–3) | Only the first window saves (`WindowPanes`); others start fresh |
| 9 | Quick Look closed on arrow keys in icon view | The collection view reports "deselect → select" in two steps, so the selection looks empty for a moment | Defer the Quick Look refresh by one run-loop turn and use the final selection |
| 10 | Shortcuts recorded with a Korean input source showed as "⌥⌘ㅅ" | The typed character depends on the input source | Derive the English letter from the key position (as Finder menus do) |
| 11 | Services appear directly in the context menu instead of under "Services ▸" | macOS inlines services when there are only a few | Expected behavior; unwanted items can be turned off in System Settings → Keyboard → Keyboard Shortcuts → Services |
| 12 | Shrinking the window clipped the panes on both sides | The pane area was measured by the fixed-size panes inside it, so it never saw the smaller size | Measure the outer size with `GeometryReader`; window minimum size follows the layout (`windowResizability(.contentMinSize)`) |

---

## 5. Decisions made along the way

| When | Decision |
|---|---|
| Setup | Keep `⌘`-click on the top bar for merging |
| After v3 | Make Move to Trash (`⌘⌫`) the top priority of v4 |
| Before v4 | Status bar: disk free space → current folder size |
| Before v5 | Folder + `⌥` drop = the pane opens that folder |
| Wrap-up | New windows start at default folders / keep the name `QaudFInder` / icon first, then installer |
| v7 | Icon size per pane, `›` left of the icon |
| Release | MIT license, English & Korean docs, public repository |
| 1.1.0 planning | Free splitting (split any pane, remove the unmerge button), bring back Get Info and archive/extract, `major.minor.patch` version numbers |
| 1.1.0 | Path editing on double-click, Shortcuts tab in Settings, at most 6 panes (9 is too small on a laptop screen) |
| 1.2.0 | Merge any two panes forming a rectangle, *This grid* always uses the start folders, panes 5–6 default to Home, no max-pane setting and no keyboard splitting, one `⌘`-click next to the active pane to merge |
| 1.3.0 | Own read-only info window instead of Finder's (no permission prompt), several items → one window with totals, same item again → bring the open window forward, permissions shown as text only |
| 1.4.0 | Folder icons via three tabs (Color / Icon / Image), Phosphor instead of SF Symbols (license), symbol-only icons (no folder shape) because symbols on a folder were unreadable at list size, amber added next to yellow, no automatic backup of the old icon (`⌘Z` only while the app runs), network disks blocked |

**Intentionally left out:** permanent delete, batch rename, tags, tabs, recursive search (`⌘F`), NAS connections.
(Archive/extract and Get Info (`⌘I`) were brought back during 1.1.0 planning → Get Info shipped in 1.3.0, archive/extract postponed.)

---

## 6. Possible next steps

- Undo (`⌘Z`) — for now, *Put Back* from the Trash
- Auto-refresh for expanded subfolders changed by other apps (use ⟳ for now)

---

## 7. Looking back

- **Small steps, checked every time:** every version followed "build → compile → hands-on test → commit", so problems were always easy to trace.
- **Safety nets before risky features:** every destructive action goes through the Trash, so mistakes can be undone.
- **Try unfamiliar tech in isolation first:** features like copy progress were proven in a tiny test program before touching the app.
- **Real use sets the priorities:** "no delete", "useless disk-space label", "I need previews" — each became the top item of the next version.
