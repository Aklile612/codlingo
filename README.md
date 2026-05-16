# Codlingo 🔥

> **Duolingo, but instead of learning Spanish, you build the habit of shipping code every day.**

Codlingo is a mobile habit-building app that applies Duolingo's addictive gamification mechanics to real GitHub contributions. Turn your daily coding into a game with streaks, XP, hearts, levels, and leagues.

## ✨ Features

- 🔥 **Daily Streaks** — Track consecutive days of GitHub activity
- ⚡ **XP & Levels** — Earn XP for commits, PRs, reviews, and issues
- ❤️ **Hearts/Lives** — Lose hearts if you miss a day
- 📋 **Daily Quests** — "Make 1 commit", "Open 1 PR", etc.
- 🏆 **Leaderboards** — Compete with devs worldwide
- 📊 **Contribution Heatmap** — GitHub-style activity calendar
- 🎨 **Premium Dark UI** — Duolingo-inspired design

## 🏗️ Architecture

```
lib/
├── core/
│   ├── constants/       # App constants, API keys
│   ├── router/          # GoRouter configuration
│   └── theme/           # Colors, theme, typography
├── data/
│   └── services/        # GitHub API service
├── domain/
│   ├── entities/        # User, Quest, LeagueEntry
│   └── services/        # Gamification logic
├── presentation/
│   ├── screens/         # All app screens
│   └── widgets/         # Reusable UI components
└── providers/           # Riverpod state management
```

**Stack**: Flutter + Riverpod + GoRouter + Dio + Firebase

## 🚀 Getting Started

### Prerequisites

1. **Install Flutter SDK** (3.29+):
   ```bash
   # Download from https://docs.flutter.dev/get-started/install/linux/android
   # Or use snap:
   sudo snap install flutter --classic
   
   # Verify installation
   flutter doctor
   ```

2. **Install Android SDK** (if not using Android Studio):
   ```bash
   # Install Android Studio or standalone SDK
   # Accept licenses:
   flutter doctor --android-licenses
   ```

### Setup

1. **Clone and enter the project:**
   ```bash
   cd /home/aklile/Documents/codlingo
   ```

2. **Create required Flutter scaffolding:**
   ```bash
   flutter create . --org com.codlingo --project-name codlingo
   ```
   > This generates android/, ios/, web/, test/ folders and other platform files.
   > Your existing lib/ and pubspec.yaml will be preserved.

3. **Install dependencies:**
   ```bash
   flutter pub get
   ```

4. **Create asset directories:**
   ```bash
   mkdir -p assets/images assets/animations assets/icons assets/fonts
   ```

5. **Run on your Android phone:**
   ```bash
   # Connect your phone via USB with USB debugging enabled
   # Check it's detected:
   flutter devices
   
   # Run the app:
   flutter run
   ```

### GitHub OAuth Setup (for real GitHub integration)

1. Go to [GitHub Developer Settings](https://github.com/settings/developers)
2. Create a new OAuth App
   - Application name: `Codlingo`
   - Homepage URL: `https://codlingo.dev`
   - Authorization callback URL: `codlingo://callback`
3. Copy Client ID and Client Secret
4. Update `lib/core/constants/app_constants.dart` with your credentials

### Firebase Setup (optional for MVP)

1. Create a Firebase project at [console.firebase.google.com](https://console.firebase.google.com)
2. Add Android app with package name `com.codlingo.codlingo`
3. Download `google-services.json` to `android/app/`
4. Follow [FlutterFire setup](https://firebase.flutter.dev/docs/overview)

## 📱 Demo Mode

The app includes a **demo mode** that works without GitHub OAuth. Just tap "Continue with GitHub" on the login screen to see the full app with sample data.

## 🎨 Design

- **Dark theme** with Duolingo-inspired color palette
- Primary green (#58CC02), XP blue (#1CB0F6), streak orange (#FF9600), heart red (#FF4B4B)
- Glassmorphism effects, gradients, and micro-animations
- Inter font family for premium typography

## 📄 License

MIT License
