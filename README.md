# ☕️ cafe

> **Keep your Mac awake in style.**  
> Crafted by [mainlab.es](https://mainlab.es) · [App Store de mainlab.es](https://mainlab.es)

A native, lightweight macOS utility designed for MacBooks that prevents sleep with an elegant fluid cup visualization right in your menu bar. Open it from Spotlight, choose your duration, and click **Keep Awake**.

Powered by native `caffeinate -dims` — keeps your display, idle state, and disk awake while compiling, rendering, or watching presentations.

Requires macOS 26 or later.

---

## 🚀 Features

- **Liquid Glass Interface:** A double-walled glass of coffee on a dark roast backdrop, with glass controls that follow the pointer: every button lifts on hover, gives when pressed and springs back.
- **One-tap Presets:** 15m, 30m, 1h, 2h, 4h or ∞, in a glass segmented control whose selection slides between them.
- **Precise Sliders:** Click anywhere on a track to jump, drag the thumb (it turns into a drop of clear glass, with a trackpad tick on every step), or step with − and +.
- **Menu Bar Cup:** A coffee cup on its saucer appears in the menu bar while active and gradually empties as time elapses. By default it takes the menu bar's own colour, like every other icon; Settings (or the cup's menu) switches it to coffee browns.
- **Steaming Glass:** In the window, the coffee steams while it is fresh (>75% remaining or infinite session) and rocks when you change the duration or tap the glass.
- **Flexible Timer:** Dial in hours and minutes, or leave at 0:00 for an unlimited keep-awake session. A running session shows the time left and when it ends.
- **Zero Background Overhead:** Leaves no permanent background daemons or login items; cleanly dismisses when idle or finished.
- **Universal Binary:** Optimized for both Apple Silicon (M1/M2/M3/M4) and Intel MacBooks.
- **Light on the battery:** the menu-bar cup is a still picture that is drawn again only when the coffee goes down a step; the window stops drawing while it is hidden.

---

## 📥 Install

### Option A: Download
Cafe is sold at [mainlab.es/cafe](https://mainlab.es/cafe/) (one payment, with every update), and comes with every AnyAction license.
1. Open **Cafe.dmg** (signed and notarized by Apple).
2. Drag **cafe** to your Applications folder.
3. Open it from Spotlight.

### Option B: Build from source

```bash
git clone https://github.com/YOUR_USER/Cafe.git
cd Cafe
chmod +x Scripts/install.sh
./Scripts/install.sh
```

---

## 📦 Release

`Scripts/release-dmg.sh` builds the signed, notarized **Cafe.dmg** (`--dry-run` to try the layout without notarizing).

`Web/deploy.sh` then publishes it to mainlab.es, where it is sold: the sales page, the Stripe checkout behind it and the download are in [`Web/`](Web/README.md).

---

## 💡 How to Use

1. Launch **cafe** via Spotlight or from Applications.
2. Pick a preset, or adjust **Hours** and **Minutes** with the glass sliders (leave both at 0 for unlimited).
3. Click **Keep Awake** (or press Return).
4. The window flies up into the menu bar.
5. Click the cup icon in your menu bar at any time to check remaining time or press **Stop**.

---

## 🌐 Credits & Links

- **Created by:** [mainlab.es](https://mainlab.es)
- **Author:** Jaume Sampol Alcover
- **Website:** [https://mainlab.es](https://mainlab.es)

---

## 📄 License

MIT © 2026 Jaume Sampol Alcover · mainlab.es

