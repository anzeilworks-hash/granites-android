# Granites 24/7 / Anzeilworks Mobile App (Android)

Native Flutter Android companion app for the **Anzeilworks CRM, ERP, Godown, Workforce & DPDP Suite**.

## Quick Downloads (Always Latest Release)

| Deliverable | Direct 1-Click Download | Notes |
|---|---|---|
| **Android App (`.apk`)** | [**Download `anzeil-crm-android.apk`**](https://github.com/anzeilworks-hash/granites-android/releases/latest/download/anzeil-crm-android.apk) | Install directly on Android devices |
| **Windows Server (`.exe`)** | [**Download `anzeil-crm-windows-x64.exe`**](https://github.com/anzeilworks-hash/anzeil-crm-standalone/releases/latest/download/anzeil-crm-windows-x64.exe) | Run on PC; phone connects automatically on same Wi-Fi |
| **macOS / Linux Servers** | [**Browse Desktop Downloads**](https://github.com/anzeilworks-hash/anzeil-crm-standalone/releases/latest) | Self-running macOS & Linux executables |
| **APK Releases & Checksums** | [**Browse APK Releases (`SHA256SUMS.txt`)**](https://github.com/anzeilworks-hash/granites-android/releases/latest) | Verify checksums or view changelogs |

---

## How to Connect Phone & Desktop Wirelessly
1. Run `anzeil-crm-windows-x64.exe` (or macOS/Linux executable) on your computer.
2. Connect your Android phone and computer to the **same Wi-Fi network**.
3. Open the Android app and tap **How to Auto-Connect on Wi-Fi** -> **Auto-Find on Wi-Fi** (zero IP typing required — uses UDP port `8019` discovery + `/24` subnet fallback).
4. **Remote / Mobile Data**: Enter your Tailscale VPN IP or HTTPS Tunnel URL + Pairing Device Token (from Desktop Setup Wizard Step 4).

## Included Features
- **Native Setup Wizard & Phone Logo Upload** (**More -> Setup Wizard**)
- **Offline Connection Steps & Beginner Guide** (accessible before login and under **More**)
- **Dynamic Branding & Modules** synced automatically from the server
- **Android KeyStore AES/GCM Encrypted Token Storage**
- **In-App Update Checker** (**More -> Check App Updates**)

## Support
- **Made by Anzeilworks** · https://anzeilworks.in/
- Email: `anzeilworks@gmail.com` · Phone: `+91 9492503693` / `+91 9703245764`
