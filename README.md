<div align="center">

<img src="VanLogbook/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="128" alt="Tiki Tour app icon: a campervan in front of mountains at sunset">

# Tiki Tour

**An offline logbook for van life in New Zealand.**

Where you slept, what it cost, and what the van needs next. All of it stays on your iPhone.

![iOS 17+](https://img.shields.io/badge/iOS-17%2B-e87a34)
![Xcode 16+](https://img.shields.io/badge/Xcode-16%2B-46345c)
![Languages: English, French](https://img.shields.io/badge/languages-EN%20%7C%20FR-79a9d1)
[![License: PolyForm Noncommercial 1.0.0](https://img.shields.io/badge/license-PolyForm%20Noncommercial-28203a)](LICENSE.md)

</div>

*Tiki tour* is Kiwi slang for taking the scenic, roundabout way.

> [!NOTE]
> Tiki Tour is not on the App Store or TestFlight. For now you build it yourself with Xcode, and a free Apple ID is enough.

## Features

**Logbook**
- Save each night with its GPS position, cost, type of spot, facilities, rating, photo and notes.
- Log several nights at the same spot in one go.
- Pick a photo from your library and its date and location fill in the entry.
- Turn on an evening reminder that skips nights you have already logged.

**Map**
- See every night and van stop on one map, joined by your route.
- Filter pins by type of spot or van cost.

**Van**
- Scan a fuel receipt or pump screen to fill in the total, litres and price per litre. The text is read on the phone.
- Track fuel, services, repairs, WOF (warrant of fitness), RUC (road user charges) and insurance.
- Follow L/100 km, cost per km and what is due next. Service and WOF dates also send a notification.

**Spend**
- Compare the last 7 days, the last 30 days or the whole trip.
- Break costs down by day, region, type of spot and van expense.

**Backup**
- Export and restore everything, photos included, as one JSON file.
- Choose a folder in Files once, and the app refreshes the backup there after every change.

## Offline and private

There is no account, no analytics and no Tiki Tour server. Entries are stored on the phone.

| | Without signal |
|---|---|
| Logging, photos, receipt scanning, stats | Works fully |
| GPS position | Works, though the first fix can be slower |
| Region | Guessed from the nearest region, and you can change it |
| Place name suggestion | Needs a connection |
| Map | Pins and route always show; background tiles need a connection unless cached |

When you are online, Apple's services provide the map and look up place names from coordinates.

## Getting started

You need a Mac with Xcode 16 or later and an iPhone on iOS 17 or later.

1. Clone the repository and open `VanLogbook.xcodeproj`.
2. Select the **VanLogbook** target, open **Signing & Capabilities** and choose your team. A free Personal Team works.
3. If Xcode says the bundle identifier is taken, change `com.donaschmi.vanlogbook` to something unique.
4. On the iPhone, turn on **Settings › Privacy & Security › Developer Mode**.
5. Plug in the iPhone, select it as the run destination and press **Run**.
6. The first time, trust your certificate in **Settings › General › VPN & Device Management**.

> [!IMPORTANT]
> With a free Apple ID the app stops opening after 7 days. Press **Run** again to renew it, and your data is kept.
> Deleting the app deletes the logbook, so set up a backup folder first: **Logbook › Settings › Backup & restore**.

## Development

The app uses SwiftUI, SwiftData, MapKit, Swift Charts and Vision, with no third-party dependencies.

```
VanLogbook/
├── App/       Entry point and tabs
├── Models/    Stays, van entries, running-cost stats, NZ regions
├── Services/  GPS, region lookup, receipt scanning, reminders, backup
└── Views/     Logbook, map, van and spend screens
Tests/
└── FuelParserCheck/  Checks for the receipt and odometer parser
```

The Xcode project, bundle identifier and backup file keep the original `VanLogbook` / `van-logbook` names so that existing data and backups keep working.

**Run the parser checks** from the repository root on a Mac:

```sh
swiftc VanLogbook/Services/FuelTextParser.swift Tests/FuelParserCheck/main.swift -o /tmp/fuelcheck && /tmp/fuelcheck
```

**Translations** live in `VanLogbook/Localizable.xcstrings`, with permission prompts in `VanLogbook/InfoPlist.xcstrings`. To try French without changing the phone's language, use **Product › Scheme › Edit Scheme › Run › App Language**.

## Ideas for later

- Export to a Jekyll blog and Polarsteps
- TestFlight, then the App Store

## Contributing

Bug reports and ideas are welcome as issues. Please open one before writing code, so we can agree on the change and on how your contribution is licensed.

## Support

If you like Tiki Tour, you can [buy me a coffee](https://buymeacoffee.com/donaschmi).

## License

Copyright © 2026 Donatien Schmitz.

Tiki Tour is **source-available** under the [PolyForm Noncommercial License 1.0.0](LICENSE.md). You may use, change and share the code for noncommercial purposes, as long as you pass on the license and copyright notice. Commercial use needs separate permission from the author.

This is not an OSI-approved open-source license, because it restricts commercial use.
