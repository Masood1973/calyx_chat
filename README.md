# CalyxChat

**Connect Naturally.** Cross-platform privacy-first messaging, HD voice, HD video, and encrypted communities built with Flutter for **Android, iOS, tablets, desktop (macOS, Windows, Linux), and web**.

## Highlights
- **Exact CalyxChat Design System v1.0** with live adaptive **Dark & Light Themes**
- **Adaptive Cross-Platform Layouts**:
  - **Mobile (`< 720px`)**: Onboarding, Chats + Active Contacts ring strip, Calls, Channels, Contact Info, Privacy & Security
  - **Tablets (`720px–1119px`)**: 2-pane split workspace
  - **Desktop & Web (`>= 1120px`)**: 3-pane layout with left navigation & active threads, center chat/channels/settings, and collapsible right HD Video Call, Call Participants, E2E Shield & Shared Media inspector
- **Expressive Voice Notes & Transcripts**: Interactive audio waveform player with inline transcription card and accuracy pill
- **HD Voice, 1:1 Video & 4-Person Group Calls**: Live animated emerald waveform, PiP video preview, and 2×2 group call grid
- **Channels & Live Voice Lounge**: Communities & Spaces with interactive `+ Join Room` voice lounge
- **Platform App Icons Configured**: Android (legacy + adaptive v26 + round), iOS (iPhone & iPad opaque PNG iconset), macOS, Windows (`.ico`), Linux (PNG + `.desktop`), and Web PWA (`favicon.png`, maskable icons, `manifest.json`)

## Running Locally

```bash
cd calyx_chat
flutter pub get

# Run on Android / iOS / Tablet emulator or device
flutter run

# Run on Desktop (macOS / Windows / Linux)
flutter run -d macos
flutter run -d windows
flutter run -d linux

# Run on Web
flutter run -d chrome

# Run widget tests
flutter test
```
