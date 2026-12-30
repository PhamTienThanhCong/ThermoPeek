# Contributing

Thanks for helping. ThermoPeek aims to stay the simplest way to see a Mac's temperature, so small fixes and
support for more chips are the most welcome changes. Please open an issue before adding a feature.

## Build and test

You need macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`). Xcode is optional.

```bash
bash scripts/test.sh                 # tests
bash scripts/build-app.sh --native   # dist/ThermoPeek.app for this Mac
bash scripts/build-app.sh            # Apple silicon and Intel, plus dist/ThermoPeek.zip and .dmg
swift scripts/make-icon.swift        # redraw the icon after changing that script
```

Pull requests must pass the tests and build without compiler warnings. The version number lives in `VERSION` only.

## Layout

| Folder | What is in it |
| --- | --- |
| `Sources/CSensors` | C code that reads the sensors |
| `Sources/ThermoPeekCore` | Sampling, data models and logic, without any interface code |
| `Sources/ThermoPeek` | The menu bar app |
| `Tests` | Tests for the core and the app |
| `Resources` | `Info.plist` and the icon |
| `scripts` | Build, test and icon scripts |

## Languages

Every language is one file in `Sources/ThermoPeek/Languages`. No native speaker has checked most of them yet, so a pull
request or an issue that says "nobody would say it like that" is very welcome.

To add a language, copy `English.swift`, translate it, then add it to `LanguageChoice` in `Strings.swift` and to
`CFBundleLocalizations` in `Resources/Info.plist`. The tests tell you what is missing or too long for the panel, and
`swift run ThermoPeek --snapshot pictures` draws every screen in every language. New text needs all the languages: a
rough translation is fine if you say so in the pull request.

No network access, no dependencies and no admin rights: please keep it that way.

## Adding a chip's sensor keys

Every chip names its sensors differently, and Apple documents none of it.

1. On that Mac, save `ThermoPeek --sensors` twice: once idle, once after two minutes of heavy work. The first lines say
   which table is in use, or that a fallback is.
2. Look for keys that climb together under load. `Tp` and `Te` keys are usually CPU cores, `Tg` keys the GPU. The
   comment at the top of `Sources/ThermoPeekCore/ChipTables.swift` explains how to pick the right key of each group.
3. Add the keys to `cpuTables` or `gpuTables` in that file, with a short note on where they come from.
4. Add a case to `Tests/ThermoPeekCoreTests/ChipTests.swift`, run the tests, and paste both outputs in the pull request.

Not comfortable with code? Open an issue with the two outputs. That is the hard part.

## Releasing

Install the build and click Settings, the list of languages and a pin with a real mouse first: simulated clicks have
missed a panel that closed when clicked. Then change `VERSION`, push, build and publish. `install.sh` and the README
download from the latest release, so keep both file names.

```bash
bash scripts/build-app.sh
gh release create "v$(cat VERSION)" dist/ThermoPeek.dmg dist/ThermoPeek.zip --generate-notes
```
