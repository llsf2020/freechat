# FreeChat

**English** | [简体中文](README.zh-CN.md)

A self-hosted, Telegram-like messenger with chat, voice and video (including group calls), plus **auto-delete and burn after reading**. It is built on the Matrix protocol, and every component is open source.

> ⚠️ The project is still in testing. The iOS app builds and passes its unit tests in CI, but has not been tried on a real device yet.

## Features

- **Auto-delete**: room admins pick a lifetime (1 hour to 1 month). When it runs out, the message is removed from the server database for good, with no redaction left behind, and every device deletes its local copy.
- **Burn after reading**: anyone can make their own messages disappear a set time after everyone has read them.
- **Server-wide retention cap**: no message stays on the server longer than this (set at install time, 7 days by default).
- **Channels**: rooms where only moderators and admins post; everyone else reads and reacts.
- **Private rooms**: joining takes a password or a request an admin approves.
- **Invite-only sign-up**: nobody can register without a code; server admins create, copy and revoke codes in the web client (Settings → Account).
- **Minimal metadata**: the server records no IP addresses or device names and keeps no logs by default. Pushes carry only an event ID, never content or sender. Android push runs through your own server (its ntfy, with or without the ntfy app), never Google.
- **Emergency PIN**: unlocking the app with it instead of the PIN signs out and erases the device at once, for when someone forces you to unlock it (Android, iOS).
- **Strict mode**: the login session and keys live in memory only, and the device signs itself out when the app or page is closed.
- **Screenshot blocking**: Android can block screenshots and screen recording; iOS hides protected rooms while the screen is recorded.
- **Screenshot alerts**: in rooms with auto-delete, and on iOS also in rooms that block screenshots, a screenshot posts "* Alice took a screenshot" for everyone (Android 14 and later, iOS).
- **One-script install**: a 1-core, 1 GB VPS is enough. HTTPS certificates are set up automatically, and the database can optionally live on an encrypted volume.

## What the server can and cannot see

Messages are end-to-end encrypted on the devices, so whoever runs the server, or gets hold of it, **cannot read**:
- what messages, files, images and voice messages say
- what is said in calls

The server still **has to know** some things to deliver messages. This is how the Matrix protocol works, and FreeChat only shortens how long it is kept:
- the accounts, their display names and avatars
- which rooms exist, their names, topics and avatars, and who is in each one
- who sent a message to which room and when, which message a reply or reaction points to, read receipts and "typing…" notices
- the connection's IP address while someone is connected (never written down)

FreeChat keeps none of this longer than needed: messages, and with them who sent what when, are gone from the database after the retention time (7 days by default); no IP addresses, device names or logs are stored. Messengers such as Signal or SimpleX hide even who talks to whom; Matrix cannot. So run the server yourself, or use one run by someone you trust: whoever controls the server could change its software to record more from then on.

## Components

| Layer | Component | Modified |
|---|---|---|
| Server | Tuwunel (a Matrix homeserver written in Rust) | ✅ auto-delete, burn after reading, private rooms, invites, metadata minimization, retention cap |
| Calls | LiveKit + lk-jwt-service + Element Call | used as released |
| Web | Element Web | ✅ UI for the above; messages kept in memory only; strict mode |
| Android | Element X Android | ✅ UI for the above; screenshot blocking; messages not kept across processes; strict mode |
| iOS | Element X iOS | ✅ the above, hidden while recording, app switcher cover, strict mode (not yet tried on a real device) |
| App core | matrix-rust-sdk (shared by Android and iOS) | ✅ room list previews kept in memory only; deleted messages erased from the device's cache |

Only **web, Android and iOS** are supported for now. Desktop apps (Windows, macOS, Linux) are not planned yet.

## Quick start

You need a Linux server and a domain name pointing at it. As root, run:

```bash
curl -fsSL https://raw.githubusercontent.com/llsf2020/freechat/main/deploy/install.sh | sudo sh
```

Server requirements, firewall ports, options and day-to-day commands are in the [deployment guide](deploy/README.md). Never set up a server before? The [step-by-step guide](deploy/BEGINNERS.md) explains everything from renting a server to inviting people.

## Repository layout

```
upstream.conf      upstream versions (baseline tag and its commit hash, verified at build time)
scripts/upstream.sh  check for new releases / sync upstream / export patches
forks/<name>/      a fork per component (separate git repos, not tracked here)
patches/<name>/    FreeChat's changes as patches (tracked here)
docker/            image builds: fetch the upstream baseline, apply patches, build-time checks
deploy/            the installer (it generates every config file on the server)
branding/          app name, package IDs and icon (edit here; builds pick it up)
dev/               local test environment
.github/workflows/ CI: server and web images, tests, Android and iOS builds, Android release APKs (run by hand), web lockfile updates
```

FreeChat's changes live as patches in `patches/`. A build downloads the upstream source listed in `upstream.conf`, checks the commit hash, then applies the patches.

The Android and iOS apps are built with a Rust SDK compiled from `patches/matrix-rust-sdk` rather than the published one (`dev/build-rust-sdk.sh`). CI does this and caches the result until the SDK patches change. Android release APKs come from the `android-release` workflow, which builds the SDK for all four Android ABIs; they are signed with the key in the repository secrets `FREECHAT_KEYSTORE` (base64), `FREECHAT_KEYSTORE_PASSWORD`, `FREECHAT_KEY_ALIAS` and `FREECHAT_KEY_PASSWORD`, or else with the public debug key, for testing only.

## Documentation

- [Step-by-step setup for beginners](deploy/BEGINNERS.md)
- [Deployment guide](deploy/README.md)
- [Branding: name, package IDs, icon](branding/README.md)

## License

[AGPL-3.0](LICENSE). Each upstream component keeps its own license. As the AGPL requires, if you offer a modified version to others as a service, you must also offer them the corresponding source code.
