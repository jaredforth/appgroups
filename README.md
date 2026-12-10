<p align="center"><img src="logo.svg" alt="AppGroups logo" width="128"></p>

# AppGroups

A tiny macOS menu bar app that opens and closes groups of apps, by hand or on a schedule.

## Features

- **Groups.** Collect any apps into a named group.
- **Manual.** Pick a group in the menu bar, then **Open all** or **Close all**.
- **Scheduled.** Open or close a group at a set time on the days you choose.
- **Menu bar only.** No Dock icon, no windows until you ask for one.

## Build

Needs macOS 13+ and Swift.

```
./build.sh && open AppGroups.app
```

## How it works

All the code is in `Sources/AppGroups/AppGroups.swift`. Groups are saved in `UserDefaults`. A timer checks the schedules every 15 seconds. "Close" asks each app to quit politely (`terminate()`), so apps with unsaved work can still prompt you.

## Not included

Schedules missed while the Mac is asleep or the app is quit are skipped, not replayed. Force quit, login item setup and per-app delays are left out.

## License

[MIT](LICENSE)
