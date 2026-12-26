# AMS Print Shop

A 3D printing companion for iPhone, iPad and Mac: what is waiting to be printed, the spools and how full they are, and every print with the settings that worked and a photo of the result. One native SwiftUI app.

- `Core/` — the rules (PrintCore): the data, merging, reading a Bambu Studio print file (.3mf), bringing old notes in. Tested with `swift test --package-path Core`.
- `App/` — the screens, the iCloud storage and the photos.
- `UITests/` — three screen tests.
- `Docs/SPEC.md` — the written specification.
- `Tools/` — icon, release and TestFlight-notes scripts.

Build: `xcodegen generate`, then open `AMSPrintShop.xcodeproj`.

Everything in this repository is invented: no real spools, prints, photos or print files.
