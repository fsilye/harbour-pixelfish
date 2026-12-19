# PixelFish <img width="50" title="PixelFish" src="icons/86x86/harbour-pixelfish.png">

PixelFish is a native [Sailfish OS](https://sailfishos.org) client for
[Pixelfed](https://pixelfed.org), the free and decentralized network for
sharing photos. It looks and works like a classic Sailfish OS app.

PixelFish is a fork of [Tooter](https://github.com/poetaster/harbour-tooter),
the Mastodon client for Sailfish OS, by Duško Angirević, molan, poetaster and
many others. Their history is kept in the git log and in
[CHANGES-Tooter](CHANGES-Tooter).

PixelFish is not made by or affiliated with the Pixelfed project.

## Requirements

Sailfish OS 5.2.0.22 or newer.

## Roadmap

| Version | Content |
|---|---|
| 0.1   | New name, icon and cover. Login against Pixelfed only. Mastodon-only parts (lists, trends, hashtag statistics) removed |
| 0.3.5 | Log out; deactivate or delete the account on the server, and manage the app's access there |
| 0.4   | New post: several photos, order, alt text per photo, EXIF and GPS stripped before upload |
| 0.4.1 | Profile: the posts as a grid of photos or as a list; follow and mention at the top, mute and block in the pulley menu |
| 0.5   | Home feed with photo cards, post page with a swipeable carousel |
| 0.6   | Notifications |
| 0.7   | Discover |
| 0.8   | Hashtags, bookmarks and collections |
| 0.9   | Stories (maybe) |
| 0.10  | Starter Kits: lists of people to follow, from the pulley menu of Discover (servers with Pixelfed 0.16 or newer) |
| 0.11  | Camera: take a photo inside the app and upload it |
| 0.12  | Cover with several views |
| 1.0   | Release on Chum and/or Harbour |

## Building

Build with the Sailfish SDK (`sfdk` / `mb2`).

GitHub Actions builds the RPMs (aarch64, armv7hl, i486) on every push to
master; they are in the run's artifacts on the Actions page. Pushing a tag
with the version, e.g. `0.2.0`, also publishes them as a release. The tag
must match `Version` in `rpm/harbour-pixelfish.spec`.

## License

GPL-3.0-or-later, as Tooter. See [LICENSE](LICENSE). Twemoji graphics (only
when turned on in Settings) are CC-BY 4.0; the emoji data is under the Unicode
License v3.
