# AMS Print Shop — specification

Version 0.1 · 26 Dec 2026. One native SwiftUI app for iPhone, iPad and Mac (one target). Everything in the repository is invented.

## 1. What it is for

The owner prints on a Bambu Lab X1 Carbon (0.4 nozzle, spool box with four places) and prepares prints in Bambu Studio. The app keeps:

1. **Waiting** — things waiting to be printed, in his own order.
2. **Spools** — the spools and roughly how full each is.
3. **Printed** — every print with the settings that worked, what went wrong first, and a photo of the result.

## 2. What he chose (26 Dec 2026)

- How full a spool is: **rough** — Full, Half, Low, Empty, tapped by hand. No grams on a spool, no weighing, nothing taken off per print.
- A print gets in **from its file** (Bambu Studio). No "by hand without a file" in this version.
- A spool carries brand, shop and where it is. **No price**, so no cost figures anywhere.
- A waiting thing carries for whom, a link or file, and his own order. **No "which spool"**, so the list gives no "spool is low" warning.
- A print keeps: spool and material, the settings, time and grams, what went wrong first.
- His 8 prints and 5 spools from before come in once ("Bring in").

## 3. Screens

| Page | Colour | What it shows |
|---|---|---|
| First page | — | Three cards: Waiting (first 3; 9 on a wide window), Spools (all, as discs), Printed (first 3; 6 on a wide window). From 900 points of width the three cards stand side by side. Gear = Settings. Lines about iCloud and saving on top when there is something to say. |
| Waiting | orange | "Add a thing", then every thing. Hold a row and drag it to change the order (the three lines on each row are the sign for it; a line on top says so). |
| A thing (page with Cancel and Save) | orange | Name · For whom (names typed before are buttons) · Where it comes from (Fusion, Download, 3D Builds, Idea) · Link (with "Open the link") · File (Mac: "Pick the file", "Show in Finder") · Note · "I printed it — add its file" · "Remove from the list". |
| Spools | violet | "Add a spool", then one card per spool: disc in the filament's colour, material and colour, brand · kind · place, the four bars, and four buttons Full / Half / Low / Empty (one tap saves). Tapping the top of a card opens the spool. |
| A spool (Cancel and Save) | violet | Material (seven buttons and a field) · Kind · Colour (twelve discs and a name) · How full · Where it is (Box 1–4, Shelf) · Brand · Shop · Note · "Remove the spool". |
| Printed | green | "Add a print from its file", a line on which Bambu Studio file holds what, then a grid of prints: picture, name, day · grams. A print that did not work has a gold cross on its picture. |
| A print | green | Picture · name · for whom, day, "It worked" / "Did not work" · **What worked** (blue): Spool, Layer, Supports, Side down, Profile, Time, Used · **What went wrong first** (gold) · File and link · "Print it again" · "Remove the print" · "Change" in the bar. |
| New print / Change the print (Cancel and Save) | green | What the file gave (and which plate, when it has several) · photo (Take a photo on iPhone and iPad, From Photos, Remove) · Name, Printed on, For whom · It worked / Did not work · Spool (a menu; nothing is picked for him — spools of the file's material come first) · Layer · Supports (None, Normal, Tree; tap again for "not noted") · Side down · Profile · Time · Used · What went wrong first (Enter makes a new line) · Link. |
| Settings | plum gear | iCloud line and "Sync now" · Safety copies · How it works · What's new · version. |
| How it works | — | Six short parts and "Signs in this app" (16 signs). Words only; pictures of the real screens follow (paused for all apps until 31 Dec 2026). |

## 4. Data

One file, `shop.json`, in the Documents folder of the app's iCloud container (`iCloud.com.schabbauer.AMSPrintShop`), format 1:

- `spools[]`: id, meta, material, line, colourName, colourHex, level (`full|half|low|empty`), brand, shop, place (`box1…box4|shelf`), note.
- `things[]`: id, meta, name, forWhom, source (`fusion|download|builds|idea`), link, fileName, note, order.
- `prints[]`: id, meta, name, day (`yyyy-MM-dd`), forWhom, spoolID, spoolText, layerHeight, supports (`none|normal|tree`, absent = not noted), sideDown, profile, seconds, grams, worked, wrongFirst, link, fileName, photo, filePicture.
- `meta`: createdAt, modifiedAt, deletedAt (a removed record stays as a tombstone, so the removal reaches every device).

Rules (all in `Core/`, tested):

- Two copies of the file become one record by record: the newest change wins; equal times are settled the same way on every device.
- A record this version cannot read is kept exactly as it is and written back untouched.
- A file from a newer version of the app is shown but never written; every page with Save then says "Not saved" and stays open.
- A value this version does not know (a level, a place, a source written by a newer version) reads as its default and is written back as it was.
- Spools are listed: in the spool box first (place 1 to 4), then the shelf by name, empty ones last.
- Waiting: `order` is a number; a new thing goes to the end; after a drag every thing gets its place as its number and only the changed ones are saved.
- Prints are listed newest day first.
- "For whom": the names used so far are offered as buttons, most used first.
- A print keeps its spool's words ("PLA Yellow") so it still says them after the spool is removed.
- "Print it again" makes a new thing at the end of the waiting list (name, for whom, link, file name, and a note with the day it was printed). The print stays.
- "I printed it" on a thing saves the thing, asks for the file, and removes the thing from the list in the same save as the new print.

## 5. Reading a print file

A `.3mf` from Bambu Studio is a zip. The app has its own small zip reader (`Core/Zip.swift`: stored and deflated entries; entries with 64-bit sizes are listed but never read) and reads:

| Entry | What |
|---|---|
| `Metadata/project_settings.config` (JSON) | `layer_height`, `enable_support` + `support_type` (tree / normal), `print_settings_id` (profile), `filament_type`, `filament_colour` |
| `Metadata/slice_info.config` (XML) | per plate: `prediction` (seconds), `weight` (grams), `support_used`, and the first filament's type and colour — only in a **sliced** file |
| `Metadata/plate_<n>.png` | the plate's small picture |
| `3D/3dmodel.model` | `<metadata name="Title">`, when it is not empty; else the file's name |

- Checked against real project files written by Bambu Studio 1.9: layer height, supports, profile, material, colour and picture are read. Such a project file holds only the header of `slice_info.config` — **no time and no grams**; the page says so and he types them.
- A sliced file (File › Export › Export plate sliced file, `.gcode.3mf`) is expected to hold time and grams per plate. The format is taken from descriptions and built into the tests; **not yet checked against a real sliced file**.
- With several sliced plates he picks the plate; time, grams, supports and picture follow it.
- What is no zip, a zip that is no print file, or a file cut off in the middle is refused with a plain alert; nothing is saved. Files over 200 MB and empty files are refused, each with its own words. "Stop" under "Reading the file …" gives a read up (a file iCloud never delivers).
- The file is read off the screen's thread, with a "Reading the file …" mark. It is never changed and not kept.
- Ways in: "Add a print from its file" (file picker), a file dropped on the Mac window, and "Open with" from Files or the Finder (not yet tried on a real device; on a Mac with Bambu Studio the app may not be offered there). A file that arrives while a page with Save is open is not taken.

## 6. Photos

- A photo of the result is kept as a JPEG of at most 2048 points on its long side (quality 0.8); the print file's picture is kept as its PNG. Each is one file with a name of its own (`photo-<uuid>.jpg`, `plate-<uuid>.png`), written once and never changed.
- It is written to this device first (the app's own folder) and read back before it counts, then copied to `Photos/` in the app's iCloud folder in the background.
- A photo from another device is fetched from iCloud the first time a screen asks for it; until then the tile shows a cloud with an arrow. The tile asks again after 2, 4, 8 and 16 seconds, and whenever the shared file is read.
- Cancel on the print page removes the photo files made on that page.
- Only file names the app made itself (letters, digits, `-`, `.`, `_`) are ever used as file names.

## 7. Storage safety (taken over from AMS Golf Companion)

Nothing at the start or in everyday use touches iCloud on the screen's thread. This device keeps its own full copy and reads it first. A new device never writes an empty file over the real one; a file that is not downloaded yet is waited for; a damaged file is parked and a person decides; conflict copies from two devices are merged in; a change of Apple account never merges data across accounts. One safety copy a day (60 kept, each read back before it counts); "Put back" restores a copy in a way that holds on every device.

## 8. Bringing old notes in

A file named `Bring in.json` in the app's iCloud folder, in the shape of `shop.json`, is merged in once and renamed `Brought in <day>.json`. Every record keeps the id and time the file gives it: twice is once, and later changes in the app stay. The first page then shows what came in until "Close" is pressed.

## 9. Signs in this app

Orange tray = waiting · violet spool = spools · green seal = printed · green tick = the print worked · gold cross = it did not · blue sliders = the settings · gold bubble = what went wrong first · pink person = for whom · four small bars = how full (four Full, two Half, none Empty) · one gold bar = Low · three lines = hold and drag · chain = web link · page = file · cloud with arrow = photo not on this device yet · grey-blue cloud = iCloud and saving · red triangle = something could not be saved or read. Red is used for nothing else. No teal.

## 10. Known limits (0.1)

- A print needs a file; there is no "add by hand".
- Only Bambu Studio's `.3mf` is read (no plain `.gcode`, no other slicer's files).
- "Print it again" pressed twice makes one waiting thing, not two.
- One photo per print. A photo that is replaced, or whose print is removed, stays as a file in the Photos folder (never deleted, so "Put back" can still show it).
- The way back to a thing's file is kept only on the Mac it was picked on; other devices show the file's name.
- A thing removed on one device and changed later on another comes back (the newest change wins).
- The whole file is written at every save (felt only with thousands of records).
- The Mac has one window.
- Nothing reads the printer or Bambu's cloud; nothing needs an account.

## 11. Tests

- `swift test --package-path Core`: 22 rule tests (merging, safety, bring-in, levels, order, words, links, colours, print files incl. damaged ones); two more run only when a real file is given by `PRINT_FILE=` or `BRING_IN=`.
- `UITests/`: a first start (a thing, a spool, how full), a print saved and shown, a refused save.
- Launch arguments for pictures and tests: `-demo` (invented sample), `-uiTesting` (empty), `-empty`, `-needsUpdate`, `-saveProblem`, `-broughtIn`, `-open waiting|spools|printed|print|failed|settings|guide|whatsnew|copies`, `-sheet thing|spool|newprint`, `-look dark|light`. On the Mac write them joined (`-open:print`).
