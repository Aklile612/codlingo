# Codlingo

Codlingo turns your real GitHub work into a daily game. Commits, pull requests, reviews and fixed issues fill in quests, quests pay XP, and XP ranks you in a weekly league. Contribute every day to keep your streak going.

It also hands you something to work on. Every day it picks open, unassigned issues from projects in the languages you write. You start one, open a PR whose description says `Fixes owner/repo#123`, and the "Fix an issue" quest fills in once GitHub links the PR.

## How progress is measured

Nothing is self-reported. The backend reads GitHub for each user:

| Quest | Where the count comes from |
| --- | --- |
| Push a commit | Push events, plus commit search for public repos |
| Open a pull request | Search for PRs you authored (`type:pr author:<you>`) |
| Review a pull request | `PullRequestReviewEvent` in your events feed |
| Fix an issue | PRs with a linked issue (`linked:issue`), plus issues you closed |
| Ship on 5 days | Your contribution calendar |

Days and weeks follow the phone's time zone (the app sends its UTC offset). XP is paid when you tap Collect. Each quest can be claimed once per day or week; the database enforces that with a unique constraint, so a double tap or a retry can't pay twice. The quest list, XP and targets live in `backend/app/services/quest_catalog.py`.

Streaks and levels are worked out from the contribution calendar, so they always agree with your GitHub profile. A level is 100 XP. The league ranks everyone by XP collected since Monday and starts over each week.

## Reminders

Reminders are scheduled on the phone itself, so they need no Firebase project and keep working when the backend is down. After the first sign-in the app asks for notification permission (Android 13 and later). By default a reminder goes off at 8:00 PM local time on days you haven't contributed yet. Settings has the on/off switch, the time, and a button that sends a test reminder straight away.

The app plans 14 days ahead and rebuilds the plan whenever it learns something new: when it opens, after a sync, when you start an issue. Once it sees a contribution for today, tonight's reminder is cancelled. If you have started an issue, you also get a reminder at noon the next day with the `Fixes` line for your pull request. Scheduled reminders survive a reboot. The rules are in `lib/domain/services/reminder_planner.dart`, with unit tests.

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

The client secret only lives on the server. The app sends the OAuth code to `POST /api/v1/auth/github/exchange` and the backend swaps it for a token.

## Running the app

Flutter 3.29 or newer is required.

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://<your-computer's-LAN-IP>:8000/api/v1
```

If you use your own OAuth app, also pass `--dart-define=GITHUB_CLIENT_ID=<its client ID>`. Your phone and the computer running the backend must be on the same network.

To look around without an account, tap "Try it with sample data" on the sign-in screen. Sample mode uses generated data and sends nothing to GitHub or the backend.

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
