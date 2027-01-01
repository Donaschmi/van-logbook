<div align="center">

<img src="docs/social.png" width="720" alt="Tiki Tour: a campervan parked in front of mountains and a lake at sunset">

# Tiki Tour

**Remember where you slept, what it cost, and what the van needs next.**

An offline iPhone logbook for van life in New Zealand, in English and French.

**[Download on the App Store](https://apps.apple.com/app/id6853418348)**

[Website](https://donaschmi.github.io/van-logbook/) · [Is it safe?](#is-it-safe) · [Help](https://donaschmi.github.io/van-logbook/support/) · [Privacy policy](https://donaschmi.github.io/van-logbook/privacy/)

</div>

Tiki Tour is free, for iPhones with iOS 17 or later. On the App Store it's called **Tiki Tour: Van Life Logbook**. It isn't available in EU countries yet.

## What it does

- **Logbook:** save each night with its location, cost, facilities, rating, photo and notes.
- **Map:** see your nights and van stops, joined by your route.
- **Van:** photograph a fuel receipt to fill in the numbers. Track fuel use, services, repairs, road user charges, WOF and rego, with reminders.
- **Spend:** see where the money goes by day, region and type of cost.
- **Backup:** save everything to a file, or let the app keep a backup up to date in a folder you choose.

*Tiki tour* is Kiwi slang for taking the scenic, roundabout way.

## Is it safe?

The full source code is here so you can check for yourself.

- **No account, ads or tracking.** There is no Tiki Tour server.
- **Your logbook stays on your iPhone.** The app copies it elsewhere only when you export it or choose a backup folder. Your iPhone's own backups may include it too.
- **No third-party code.** The app uses only Apple's own frameworks.
- **Apple's services do the online part.** When you have signal, they load the map and turn coordinates into place names.

The app asks for these permissions, and only when you use the feature:

| Permission | Why |
|---|---|
| Location | Save where you slept or filled up |
| Camera | Photograph a spot, receipt or odometer |
| Notifications | Send evening, WOF, rego and service reminders |

## Does it work without signal?

Yes. Logging, photos, receipt scanning and spending all work offline. GPS does too, though it can take longer to find you.

Without signal, the map may have no background, place names aren't suggested, and the region is a best guess that you can correct.

## Build it yourself

You don't need this to use the app, but you can build it from the source if you prefer. You need a Mac with Xcode 16 or later, an iPhone with iOS 17 or later, and a free Apple ID.

1. Clone this repository and open `VanLogbook.xcodeproj`.
2. Under **Signing & Capabilities**, choose your own team and change the bundle identifier to something unique.
3. Plug in your iPhone and turn on **Settings › Privacy & Security › Developer Mode**.
4. Select your iPhone in Xcode and press **Run**.
5. If iOS asks, trust your certificate in **Settings › General › VPN & Device Management**.

> [!IMPORTANT]
> With a free Apple ID, the app stops opening after 7 days. Press **Run** again to renew it and keep your data. Don't delete the app without a backup, because that deletes your logbook.

<details>
<summary><b>Notes for developers</b></summary>

The app is built with SwiftUI, SwiftData, MapKit, Swift Charts and Vision.

| Folder | Contents |
|---|---|
| `VanLogbook/Models` | Nights, van entries, running-cost stats, NZ regions |
| `VanLogbook/Services` | GPS, region lookup, receipt scanning, reminders, backup |
| `VanLogbook/Views` | The screens |
| `Tests/FuelParserCheck` | Checks for the receipt and odometer reader |
| `docs` | The website |

The project and backup files keep the app's original name, `VanLogbook`, so existing backups still work.

To run the receipt reader checks on a Mac:

```sh
swiftc VanLogbook/Services/FuelTextParser.swift Tests/FuelParserCheck/main.swift -o /tmp/fuelcheck && /tmp/fuelcheck
```

Translations are in `VanLogbook/Localizable.xcstrings` and `VanLogbook/InfoPlist.xcstrings`.

</details>

## Contributing

Found a bug or have an idea? [Open an issue](https://github.com/Donaschmi/van-logbook/issues). Issues are public, so leave out your locations, private photos and backup files. Please open an issue before writing code too, so we can agree on the change and how your contribution is licensed.

## Support

If you like Tiki Tour, you can [buy me a coffee](https://buymeacoffee.com/donaschmi).

## License

Copyright © 2026 Donatien Schmitz. You may use, change and share this code for noncommercial purposes under the [PolyForm Noncommercial License 1.0.0](LICENSE.md). Commercial use needs my permission.

That makes the project source-available rather than open source in the strict sense. The website's font, Overpass, has its own [license](docs/fonts/LICENSE.txt).
