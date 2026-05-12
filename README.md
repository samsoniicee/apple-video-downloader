# Apple Video Downloader

Download any video from apple.com with one click — no browser extensions, no technical knowledge required.

The app lives in your **menu bar** (top-right of your screen). Click the icon, paste a link, and the video lands in your Downloads folder as an MP4.

---

## What you need

- A Mac running **macOS 12 or later** (works on both Intel and Apple Silicon)
- An internet connection for the one-time setup

---

## Install — 3 steps, takes about 2 minutes

### Step 1 — Install Homebrew (if you don't have it already)

Homebrew is a free tool that installs other software for you. Open the **Terminal** app (press `⌘ Space`, type *Terminal*, press Enter) and paste this line, then press Enter:

```
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

It will ask for your Mac password. Type it and press Enter (you won't see characters — that's normal). Follow any instructions it prints at the end.

> Already have Homebrew? Skip to Step 2.

---

### Step 2 — Install the download tools

In Terminal, paste this and press Enter:

```
brew install yt-dlp ffmpeg
```

This installs the two tools the app uses to download and combine video and audio. It takes a minute or two.

---

### Step 3 — Download and open the app

1. Go to the [**Releases** page](../../releases) and download **AppleVideoDownloader.app**
2. Move it to your **Applications** folder (drag it there, or leave it anywhere you like)
3. **Right-click** the app → click **Open** → click **Open** again in the dialog

> The "Open" step is needed once because the app isn't sold through the Mac App Store. After that, it opens normally.

**The ↓ icon now appears in your menu bar. You're ready.**

---

## How to use it

1. Find a video on any **apple.com** page (product videos, event videos, small business stories, etc.)
2. Copy the page URL from your browser's address bar (`⌘ C`)
3. Click the **↓ icon** in the menu bar
4. Click **Download Apple Video…**
5. Paste the URL (`⌘ V`) and click **Download**

The icon shows you what's happening:

| Icon | Meaning |
|------|---------|
| 🔍 | Looking for the video on the page |
| 🎬 23% | Downloading video |
| 🔊 67% | Downloading audio |
| 🎞️ merging… | Combining video and audio into one file |
| ✅ Done! | Finished — check your Downloads folder |

You'll also get a notification when the download is complete.

---

## Start automatically when you turn on your Mac

Go to **System Settings → General → Login Items** and add **AppleVideoDownloader.app** to the list.

---

## Troubleshooting

**The app won't open ("unidentified developer")**
Right-click the app → Open → Open. You only need to do this once.

**"yt-dlp not found" notification**
Open Terminal and run: `brew install yt-dlp`

**"ffmpeg not found" notification**
Open Terminal and run: `brew install ffmpeg`

**No notification when the download finishes**
Go to **System Settings → Notifications**, find **Apple Video Downloader**, and turn on Allow Notifications.

**The video downloaded but there's no MP4 in Downloads**
Make sure ffmpeg is installed (`brew install ffmpeg`). Without it, yt-dlp cannot merge the video and audio into a single file.

**The URL isn't accepted**
Only URLs starting with `https://www.apple.com` are supported. Make sure you're copying the full address from your browser.

---

## For developers — build from source

Clone the repo and run the build script. You need Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/samosoniicee/apple-video-downloader.git
cd apple-video-downloader
pip3 install Pillow -q   # generates the app icon
bash build_app.sh
```

This produces `AppleVideoDownloader.app` in the project folder. The build script compiles a universal binary (Apple Silicon + Intel) and signs it ad-hoc.

---

## Privacy

The app only contacts apple.com to fetch the page you give it, then calls yt-dlp locally on your Mac. No data is sent anywhere else. No accounts, no tracking.

---

## License

MIT — free to use, share, and modify.
