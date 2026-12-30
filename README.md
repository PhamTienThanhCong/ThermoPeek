<img src="docs/images/icon.png" width="96" alt="">

# ThermoPeek

**English** · [Tiếng Việt](README.vi.md)

Your Mac's CPU temperature in the menu bar, readable at a glance. Free and open source.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark-en.png">
  <img src="docs/images/panel-light-en.png" width="320" alt="The ThermoPeek panel: CPU temperature, a chart of the last 10 minutes and other readings">
</picture>

<img src="docs/images/menubar-en.png" alt="CPU temperature in the menu bar">

## Features

- CPU temperature always in the menu bar, in colour when it gets hot.
- Click it for a plain word (Cool, Warm, Hot or Very hot), a chart of the last 10 minutes, and GPU, SSD, battery, fan, CPU load and memory. Anything your Mac does not report stays hidden.
- A notification when the CPU gets very hot, from 95°C (off by default, turn it on in Settings).
- Celsius or Fahrenheit, light and dark.
- 10 languages. It starts in English, and you can switch in Settings to Vietnamese, German, Spanish, French, Italian,
  Portuguese (Brazil), Simplified Chinese, Japanese or Korean, or let it follow your Mac.

## Install

You need macOS 14 or later, on Apple silicon or Intel. Pick one of the two ways.

### 1. One line, the quickest

Open **Terminal**, paste this and press Return:

```bash
curl -fsSL https://raw.githubusercontent.com/PhamTienThanhCong/ThermoPeek/main/install.sh | bash
```

ThermoPeek opens a few seconds later. To update, run the same line again.

### 2. Download and drag

1. **[Download ThermoPeek.dmg](https://github.com/PhamTienThanhCong/ThermoPeek/releases/latest/download/ThermoPeek.dmg)**, open it and drag ThermoPeek to Applications.
2. Open ThermoPeek. macOS warns you because the app is not notarised by Apple: click **Done**, not **Move to Trash**.
3. Go to **System Settings > Privacy & Security**, scroll down to **Security**, click **Open Anyway** and confirm. You do this once for each copy you download.

## Pin to the menu bar

CPU temperature is pinned from the start. To pin more, click the temperature (🌡 52°) in the menu bar, then click the pin next to a reading. You can pin up to 3; click again to unpin.

Hold ⌘ and drag to move ThermoPeek along the menu bar. To have it there every time you start your Mac, turn on **Open at login** in Settings.

## FAQ

**I can't see ThermoPeek in the menu bar.**
Open ThermoPeek again from Applications and its panel appears. The menu bar may be full, or the notch may be covering it, so close a few other menu bar apps. On macOS 26, also check in **System Settings > Menu Bar** that ThermoPeek is allowed to appear.

**What counts as hot?**
For the CPU: below 60°C is Cool, 60 to 80°C is Warm, from 80°C is Hot, from 95°C is Very hot. The battery and SSD have lower limits: Hot starts at 40°C for the battery and 65°C for the SSD. A chip getting hot under heavy work is normal, and macOS slows it down to protect it.

**Why does another app show a different number?**
ThermoPeek shows the average of the CPU cores. Other apps may show the hottest core or use other sensors.

**Will it work on my Mac?**
It has only been tested on a MacBook Air M4. Other chips are best effort: readings may be missing or wrong.

**How do I remove it?**
Click the temperature (🌡 52°) in the menu bar, choose **Quit**, then drag the app to the Trash.

## Privacy

ThermoPeek makes no network connections, collects no data, needs no admin rights and installs no background helper.

## Report a bug or an unsupported chip

Run this in Terminal and paste everything it prints into [a new issue](https://github.com/PhamTienThanhCong/ThermoPeek/issues/new/choose), with your Mac model and macOS version. It contains no serial number or personal names.

```bash
PATH=/Applications/ThermoPeek.app/Contents/MacOS:~/Applications/ThermoPeek.app/Contents/MacOS ThermoPeek --sensors
```

**Does something read oddly in your language?** Most translations have not been checked by a native speaker yet. Open an issue with a better wording.

## Build from source

```bash
./install.sh --from-source           # build it and install it
bash scripts/build-app.sh            # dist/ThermoPeek.app, .zip and .dmg for Apple silicon and Intel
bash scripts/build-app.sh --native   # this Mac only, faster
bash scripts/test.sh                 # run the tests
```

You do not need Xcode, only the Command Line Tools. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

[MIT](LICENSE)
