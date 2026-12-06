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
