# Codlingo

Codlingo turns your real GitHub work into a daily game. Commits, pull requests, reviews and fixed issues fill in quests, quests pay XP, and XP ranks you in a weekly league. Contribute every day to keep your streak going.

It also hands you something to work on: open issues in open source projects that use your languages, fit your experience, and merge pull requests from outside contributors. You start one, open a PR whose description says `Fixes owner/repo#123`, and the "Fix an issue" quest fills in once GitHub links the PR.

From then on the app follows that PR on GitHub. The issue card shows whether the PR is a draft, waiting for review, has changes requested, is approved or merged. It also says when someone else closes the issue or gets assigned to it. When a maintainer merges your fix, the weekly "Get a fix merged" quest pays 200 XP. The app reads the issue's timeline (cross-references and linked PRs) with your token; the rules are in `lib/domain/entities/issue_track.dart`.

## How projects and issues are picked

Your level comes from the pull requests you've had merged in projects you don't own. With none you are new and see projects with 20 to 3,000 stars. One to nine merged PRs makes you growing (up to 12,000 stars), and ten or more makes you experienced (50 to 30,000). Compilers, language runtimes, kernels and frameworks with a formal design process, such as golang/go and microsoft/TypeScript, are left out at every level, and so are projects whose review happens off GitHub (Go, LLVM, Chromium, Linux).

The backend searches for repos in your top three languages that were pushed in the last four months and have open "help wanted" issues. Repos you starred or contributed to are added to that list. A repo stays only if it has an OSI-approved license and issues turned on, and isn't archived, a fork, a mirror, a template or an awesome list. Then the backend reads its recent pull requests: maintainers must have merged work from outside contributors in the last four months. A repo that closed three or more outside PRs in that time without merging any is dropped.

From each repo it takes up to three open issues, mixing bugs, features, docs and tests. An issue is skipped if it's assigned, if an open PR already mentions it, if its labels say it's waiting on triage, a question or a decision, or if nobody has touched it for a year. "good first issue" and "help wanted" labels raise an issue's score. The rules and the lists of excluded projects are in `backend/app/services/recommendation_service.py`.

## How progress is measured

Nothing is self-reported. The backend reads GitHub for each user:

| Quest | Where the count comes from |
| --- | --- |
| Push a commit | Push events, plus commit search for public repos |
| Open a pull request | Search for PRs you authored (`type:pr author:<you>`) |
| Review a pull request | `PullRequestReviewEvent` in your events feed |
| Fix an issue | PRs with a linked issue (`linked:issue`), plus issues you closed |
| Get a fix merged | Merged PRs with a linked issue in repos you don't own (`is:merged linked:issue -user:<you>`) |
| Ship on 5 days | Your contribution calendar |

Days and weeks follow the phone's time zone (the app sends its UTC offset). XP is paid when you tap Collect. Each quest can be claimed once per day or week; the database enforces that with a unique constraint, so a double tap or a retry can't pay twice. The quest list, XP and targets live in `backend/app/services/quest_catalog.py`.

Streaks and levels are worked out from the contribution calendar, so they always agree with your GitHub profile. A level is 100 XP. The league ranks everyone by XP collected since Monday and starts over each week.

## Reminders

Reminders are scheduled on the phone itself, so they need no Firebase project and keep working when the backend is down. After the first sign-in the app asks for notification permission (Android 13 and later). By default a reminder goes off at 8:00 PM local time on days you haven't contributed yet. Settings has the on/off switch, the time, and a button that sends a test reminder straight away.

The app plans 14 days ahead and rebuilds the plan whenever it learns something new: when it opens, after a sync, when you start an issue. Once it sees a contribution for today, tonight's reminder is cancelled. If you have started an issue and have no PR for it yet, you also get a reminder at noon the next day with the `Fixes` line. After the PR is open, that reminder only comes back while the PR is a draft or a reviewer has asked for changes. Scheduled reminders survive a reboot.

On Android 12 and later the system can deliver a reminder up to an hour late unless the app may use exact alarms. That's allowed by default before Android 14; on 14 and later, Settings shows an "Arrive on time" row that opens Android's "Alarms & reminders" page. The rules are in `lib/domain/services/reminder_planner.dart`, with unit tests.

## Layout

```
lib/                      Flutter app (Android)
  core/                   theme, router, constants
  data/services/          GitHub and backend clients, local notifications
  domain/                 entities and game rules (pure Dart, unit tested)
  presentation/           screens and widgets
  providers/              Riverpod state
backend/                  FastAPI + PostgreSQL + Redis + Celery
  app/services/           GitHub client, activity measurement, quests, recommendations
  alembic/                database migrations
  tests/                  pytest suite
```

## Running the backend

1. Create a GitHub OAuth app at https://github.com/settings/developers with the callback URL `codlingo://callback`.
2. Copy `backend/.env.example` to `backend/.env` and fill it in. `GITHUB_CLIENT_ID` and `GITHUB_CLIENT_SECRET` come from step 1. Generate `ENCRYPTION_KEY` with the command in the example file.
3. Start everything and apply the migrations:

   ```bash
   cd backend
   docker compose up -d
   docker compose exec api alembic upgrade head
   ```

The API listens on port 8000.

On a public server, set `APP_ENV=production`, `DEBUG=false`, `DATABASE_URL`, a random `SECRET_KEY` of at least 32 characters and a real `ENCRYPTION_KEY`. In production the backend won't start without them, and the error names each missing setting without printing any values. `python -c "import secrets; print(secrets.token_urlsafe(48))"` prints a usable `SECRET_KEY`.

The Docker image applies migrations and then serves on `$PORT` (8000 if unset), so a host that builds `backend/Dockerfile`, such as EthioDeploy, needs no start command. `DATABASE_URL` can be in the `postgres://` form hosts hand out; the backend rewrites it for its async driver.

The client secret only lives on the server. The app sends the OAuth code to `POST /api/v1/auth/github/exchange` and the backend swaps it for a token.

## Running the app

Flutter 3.29 or newer is required. The Android build files target Gradle 8.14 and the Android Gradle plugin 8.11.1, which Flutter 3.50 and later no longer accept; release builds use Flutter 3.41.9.

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<your-computer's-LAN-IP>:8000/api/v1
```

If you use your own OAuth app, also pass `--dart-define=GITHUB_CLIENT_ID=<its client ID>`. Your phone and the computer running the backend must be on the same network.

To look around without an account, tap "Try it with sample data" on the sign-in screen. Sample mode uses generated data and sends nothing to GitHub or the backend.

## Releasing an APK

Pushing a tag that starts with `v` builds a release APK on GitHub Actions and publishes it on the Releases page (`.github/workflows/release.yml`). The tag has to match `version:` in `pubspec.yaml`, so bump that first:

```bash
# pubspec.yaml: version: 1.0.1+2
git tag v1.0.1
git push origin v1.0.1
```

Two repository settings control the build. Both live under Settings > Secrets and variables > Actions.

- The `API_BASE_URL` variable is the backend the APK talks to. Without it the APK uses the default address in `lib/core/constants/app_constants.dart`, which is a local network IP.
- The signing secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` hold your release key. Without them each APK is signed with a new debug key, and Android won't install a release over one signed with a different key. Create the key once with `keytool -genkey -v -keystore codlingo-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias codlingo`, encode it with `base64 -i codlingo-release.jks`, and keep a backup: losing it means people have to uninstall to update.

## Tests

```bash
cd backend && pytest -q    # quest claims, streaks, time zones, recommendations, leaderboard SQL
flutter test               # streaks, reminder planning and parsing in lib/domain
```

The backend tests run against in-memory SQLite, so they need no database or network.

## Security note

Earlier versions kept the GitHub client secret in `lib/core/constants/app_constants.dart`, and it is still in the git history. Generate a new secret for the OAuth app on GitHub, put it in `backend/.env`, and delete the old one.

## License

MIT. The commit, pull request, review and issue icons are GitHub's [Octicons](https://github.com/primer/octicons), also MIT licensed. The app bundles the Figtree and JetBrains Mono fonts under the SIL Open Font License; the license texts are in `assets/fonts/`.
