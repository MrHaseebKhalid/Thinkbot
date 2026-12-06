# ThinkBOT

> **Cross-platform AI chatbot built with Flutter, Gemini API, Provider, and Hive local persistence.**

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=flat-square&logo=dart&logoColor=white)
![Gemini](https://img.shields.io/badge/Gemini_API-4285F4?style=flat-square&logo=google&logoColor=white)
![Hive](https://img.shields.io/badge/Hive-Local_Storage-F59E0B?style=flat-square)
![Provider](https://img.shields.io/badge/State-Provider-4F46E5?style=flat-square)

---

## Overview

**ThinkBOT** is a Flutter-based AI chat assistant designed to deliver clear, structured, Markdown-formatted responses powered by Google's Gemini models, combined with offline-capable multi-user chat history stored locally via Hive.

---

## Features

- **AI Conversational Assistant**
  - Powered by Google Gemini (`gemini-2.5-flash`) with automatic fallback (`gemini-2.5-flash-lite`, `gemini-2.0-flash-lite`) on rate limits or service errors
  - Rich Markdown rendering (`gpt_markdown`) with headings, lists, tables, and code formatting
  - System-prompted assistant persona for structured, clear responses and typing/loading animations (`animated_text_kit`)
- **Multi-Session Chat & History Drawer**
  - Start new conversations, switch between saved chat threads, and manage chat titles inside a glassmorphic blur drawer (`MyDrawer`)
  - Copy responses to clipboard and preserve scroll/input state seamlessly
- **Local Persistence & Multi-User Accounts**
  - Persists user profiles, login state, and per-user chat histories locally using `hive` and `hive_flutter` (`UserModel` TypeAdapter)
  - Automatic Hive syncing across app lifecycle transitions (`inactive`, `paused`, `detached`)
- **Authentication & Profile Management**
  - Sign-up, sign-in, OTP/PIN verification (`pinput`), and password recovery screens
  - Profile view, logout confirmation, and account deletion under Advanced Settings
- **Themed & Responsive UI**
  - Light and dark theme support (`ThemeMode.dark` default) with custom responsive pixel scaling (`FetchPixels`)
  - Configured launcher icons (`flutter_launcher_icons`) and native splash screens (`flutter_native_splash`) for Android, iOS, and Web

---

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Framework & Language** | Flutter (Dart SDK `^3.9.0`) |
| **State Management** | `provider` (`^6.1.5+1`) |
| **AI Backend** | Google Gemini REST API (`gemini-2.5-flash` with fallback models) via `http` |
| **Local Storage** | `hive` (`^2.2.3`), `hive_flutter` (`^1.1.0`), `hive_generator` |
| **UI & Rendering** | `gpt_markdown` (`^1.1.4`), `velocity_x` (`^4.3.1`), `pinput` (`^5.0.2`), `animated_text_kit` (`^4.3.0`) |
| **Assets & Branding** | `flutter_launcher_icons`, `flutter_native_splash` |

---

## AI Model Pipeline

`ChatAPI` (`lib/Services/ai_api.dart`) sends conversation history and system instructions to the Gemini `generateContent` endpoint with automatic model fallback on HTTP `429` (quota/rate limit), `404`, or `503`:

1. `gemini-2.5-flash` *(primary)*
2. `gemini-2.5-flash-lite` *(fallback 1)*
3. `gemini-2.0-flash-lite` *(fallback 2)*

---

## Project Structure

```text
lib/
├── main.dart                     # App entry point, Hive initialization, and DataProvider setup
├── Base/
│   ├── device_util.dart          # Device utility helpers
│   └── Resizer/                  # Responsive pixel scaling and widget utilities
├── Models/
│   ├── user_model.dart           # Hive-annotated user & chat history model
│   └── user_model.g.dart         # Generated Hive TypeAdapter
├── Provider/
│   └── data_provider.dart        # App state, chat management, system prompt, and Hive sync
├── Resources/                    # Colors, decorations, images, strings, text styles, themes
├── Screens/
│   ├── Auth/                     # Sign In, Sign Up, Verification, and Password Reset views
│   ├── Chat/                     # Main chat screen and message/input widgets
│   ├── Opener/                   # Welcome/onboarding opener screen
│   ├── Profile/                  # Profile and advanced settings screens
│   └── Splash/                   # Animated/timed splash screens
├── Services/
│   └── ai_api.dart               # Gemini API client with model fallback handling
└── Widgets/                      # Reusable buttons and glassmorphic chat drawer
```
