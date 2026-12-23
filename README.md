# Tiki Tour

(Kiwi slang for the scenic, roundabout way.) The Xcode project, bundle id and backup file keep
the original `VanLogbook` / `van-logbook` names so existing data and backups keep working.

Offline logbook for nights in the van: GPS spot, cost (NZD), facilities, rating, photo and notes.
Map of every stay (with route line) and spend per day, per region and per type of spot.

**Van tab (L300):** fuel, services, repairs, WOF, RUC, insurance. Scan the pump screen or a fuel
receipt and on-device text recognition (Vision) fills in total, litres and $/L, checking that
litres × price ≈ total; the odometer can be read from a photo too. Shows L/100 km (full-to-full),
cost per km, and reminders for the next service (km or months), WOF expiry and RUC distance left.
Date reminders are local notifications, which work on a free Apple ID.

## Run it on your iPhone (free Apple ID)

1. Open `VanLogbook.xcodeproj` in Xcode 16 or later.
2. Select the **VanLogbook** target › **Signing & Capabilities** › Team: your *Personal Team*.
   If Xcode says the bundle ID is taken, change `com.donaschmi.vanlogbook` to anything unique.
3. Plug in the iPhone (Developer Mode on: Settings › Privacy & Security › Developer Mode), pick it as the run destination, press Run.
4. First launch only: Settings › General › VPN & Device Management › trust your developer certificate.

Needs iOS 17+. No iCloud, push or other paid capabilities, so a Personal Team can sign it.

## The 7-day thing

Free provisioning expires after 7 days and the app stops opening. Plug in and press Run again:
that reinstalls over the top and **keeps your data**. Deleting the app deletes the logbook, so
use **Logbook › Backup** (photos included) now and then and keep the JSON in Files or on your laptop.
**Backup › Restore from backup file…** brings it back; nights already in the logbook are skipped.
Better: **Backup › Choose a backup folder…** (e.g. in iCloud Drive) once, and the app rewrites `van-logbook-backup.json` there a few seconds after every change.

## What works offline

- Logging a night, GPS fix (slower first fix without signal), photos, stats: fully offline.
- Region: looked up with Apple's geocoder when online; offline it guesses the nearest region
  (editable). Place name is only suggested when online.
- Map: pins and route always show; the base map tiles need data unless that area is cached.

## Languages

English and French, following the iPhone's language. Texts live in `VanLogbook/Localizable.xcstrings`
(and `InfoPlist.xcstrings` for permission prompts); Xcode adds new strings there on build.
To try French without changing the phone: Product › Scheme › Edit Scheme › Run › App Language.

## Layout

- `Models/` SwiftData `Stay` and `VanEntry` models, van stats, camp types, facilities, NZ regions
- `Services/` one-shot GPS, region lookup, photo downscaling, JSON export
- `Views/` logbook list, editor, detail, map, spend charts, export

The export JSON (`StayRecord`) is the hook for later Jekyll / PolarSteps export.
