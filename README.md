<p align="center">
  <a href="https://nobrainer.tech">
    <img src="assets/nobrainer-tech.svg" width="320" alt="NoBrainer Tech">
  </a>
</p>

<h1 align="center">Needs You</h1>

<p align="center">
  <strong>For Claude Code geeks with a sidebar full of sections, sessions and sub-sessions.<br>
  Every one that waits for you, in one window. One click opens it.<br>
  Autopilot clicks for you while you are away.</strong>
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#macos-linux-and-windows">macOS, Linux and Windows</a> ·
  <a href="#what-autopilot-answers">What autopilot answers</a> ·
  <a href="https://github.com/nobrainer-tech/nobrainer-tech-flow">Get NoBrainer Tech Flow</a>
</p>

<p align="center">
  <a href="https://github.com/nobrainer-tech/claude-needs-you/actions/workflows/test.yml"><img alt="Tests" src="https://github.com/nobrainer-tech/claude-needs-you/actions/workflows/test.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-27d8cf.svg"></a>
</p>

<p align="center">
  <img src="assets/window.png" width="540" alt="The Needs You window: three waiting sessions with their time, sidebar section, project and question, a handled one greyed out at the bottom, an Autopilot switch on each session and 'Autopilot on until 08:00' at the top">
</p>

**Who it is for.** You run Claude Code like a team: sidebar sections per area,
a coordinator session in each, sub-sessions it started, a dozen conversations
working at once. In that setup one of them is always waiting for you: a
question, a plan to approve, a permission prompt. You find out when you happen
to scroll past it, sometimes hours later. With one or two sessions you do not
need this; Claude Code's own notifications are enough.

**Needs You** puts all of them in one small window:

- **One list, newest on top.** Each row shows when the session asked, its
  sidebar section, its project, its title and the question. A newer question
  from the same session replaces the older one.
- **One click opens the session** in the Claude desktop app. A session in a
  terminal (the Claude Code CLI or an IDE extension) shows the command that
  returns to it, `cd <folder> && claude --resume <id>`, and one click copies it.
- **Nothing slips through a restart.** Open the Claude app the next morning and
  the window lists every session that was still waiting for you when you
  closed it.
- **Handled ones grey out and drop to the bottom** as soon as you answer, so the
  top of the list is always what still waits. They disappear after a day, or
  when you click "Clear handled".
- **The window stays.** It opens by itself when a request arrives and none is
  open, on top but without taking the focus from what you are typing. After
  that it only updates in place. You close it when you want.
- **Autopilot, per session or for all of them.** Tick "Autopilot" on a session
  and it stops waiting for you: it takes its own recommended answer, its plan
  is approved and its permission prompts are granted. Or press "Autopilot
  until 08:00" before you leave. It answers only while you are away from the
  computer (no keyboard or mouse for 5 minutes), so it never races you. Every
  decision is logged. Merging, pushing, deploying, publishing, sending,
  deleting, archiving, spending money and anything with credentials or account
  access still wait for you. Autopilot answers from the next request on:
  a request that already waits when you tick it stays in the window, marked,
  until you open the session and answer it.

## Install

You need Claude Code (in the terminal, an IDE or the Claude desktop app) and
`jq`. The rest depends on your system:

| System | Required | For the window | Optional |
|---|---|---|---|
| macOS | `jq` (macOS 15 and later include it; otherwise `brew install jq`) | Xcode Command Line Tools (`xcode-select --install`; you have them if `git` works) | `brew install terminal-notifier` |
| Linux | `sudo apt install jq` (`dnf install jq`, `pacman -S jq`) | a browser and `xdg-open` (`xdg-utils`) | `libnotify-bin` (notifications), `xprintidle` (autopilot on X11) |
| Windows | Git for Windows (Claude Code runs hooks in its Git Bash) and `winget install jqlang.jq` | a browser | nothing: notifications and idle time use the built-in PowerShell |

In Claude Code:

```text
/plugin marketplace add nobrainer-tech/claude-needs-you
/plugin install needs-you@claude-needs-you
```

Sessions that were already open pick the plugin up after a restart. The first
request builds the window once (a few seconds); after that it opens at once. To
check the setup, ask any session: `test the needs-you window`.

Without the Swift compiler the plugin falls back to a `terminal-notifier` banner
(`brew install terminal-notifier`) or a dialog per request. `nb-autopilot doctor`
lists what your system has and what is missing, with the install command.

**Why `jq`.** Every request is a JSON document, and the hook reads and writes
JSON on every call. Parsing it in plain shell would break on the first quote or
newline in a question. `jq` is one small binary with no dependencies on all
three systems: built into macOS 15 and later, in every Linux distribution's
packages, and on Windows through `winget`, Scoop or Chocolatey. Without it the
hook does nothing and never breaks a session.

## macOS, Linux and Windows

The inbox, the autopilot and their rules are the same everywhere. What differs:

| | macOS | Linux | Windows (Git Bash) |
|---|---|---|---|
| The window | a native window (Swift) | a local page in your browser | a local page in your browser |
| When a request arrives | the window comes up (or a banner, or a dialog) | a notification (`notify-send`), and the page opens if it has not been opened in the last 2 hours | a toast notification (Windows PowerShell; a tray balloon on PowerShell 7), and the page as on Linux |
| Desktop-app session | opens on a click | opens on a click (best effort, see Limits) | opens on a click (best effort) |
| Terminal session | a click copies `cd <folder> && claude --resume <id>` | the page has a Copy button | the page has a Copy button |
| Autopilot switches | in the window | the page copies the command (`nb-autopilot …`) for you to run, or tell any session `autopilot until 8` | as on Linux |
| Away from the computer (autopilot, `NEEDS_YOU_IDLE_CMD`) | `ioreg` | `xprintidle` on X11, GNOME's idle monitor (`gdbus`) on Wayland; other desktops: unknown | PowerShell `GetLastInputInfo` |
| Desktop app's data (titles, sidebar sections) | `~/Library/Application Support/Claude` | `~/.config/Claude` (best effort) | `%APPDATA%\Claude` (best effort) |

**The page** is `~/.claude/needs-you/web/index.html`: no server, no network
and no file from outside that folder. It loads `data.js` next to it every two
seconds, and the hook rewrites `data.js` whenever an entry changes. It uses the
same NoBrainer Sans type and colours as the macOS window, in the light theme.
Open it by hand with `needs-you-window`. A browser page cannot run commands,
so its Autopilot buttons copy the command instead of running it.

**When the idle time cannot be read** (a Linux desktop other than X11 or
GNOME, a machine reached over SSH, Windows without a desktop session),
autopilot does not answer: it treats you as present and every request waits for
you. `nb-autopilot doctor` says so. Set `NEEDS_YOU_IDLE_SECONDS_CMD` to a
command that prints the idle seconds, or `NEEDS_YOU_AUTOPILOT_IDLE_MINUTES` to
`0` to let autopilot answer at once.

## Use it

By day there is nothing to do: the window comes when a session waits.

- Click a session to open it. Type in the search field at the top to filter
  the list by title, sidebar section, project or question (any order, no
  need for case or Polish letters).
- Press **Autopilot** on a session you trust to carry on alone, and pick how
  long: no limit (a day at most), 1, 2, 4 or 8 hours, or until the time in the
  top bar. The switch counts down the time left. A session's own autopilot
  answers also while you are at the computer.
- Before you leave, press **Autopilot until** (08:00 by default), or tell any
  session `autopilot until 8`.

Each row says what autopilot decided for that session in the last day
(`↳ Autopilot decided 3× · 14:02 …`), and a session it answered for keeps a
row even when nothing waits there any more. For the whole night ask any
session `what did autopilot decide?`. An example report:

```text
2026-11-09 23:41  checkout-api | flaky payment test  Add a nullable column or keep the retry? -> Keep the retry (Recommended)
2026-11-10 02:17  docs-site | search page  Regenerate the search index too? -> Yes, regenerate
2026-11-10 03:05  checkout-api | flaky payment test  Commit the fix? -> left for the owner (commit)
```

The command behind it is [`bin/nb-autopilot`](bin/nb-autopilot): `on [HH:MM]`,
`off`, `session on ID [--for 2h|90m | --until HH:MM]`, `session off ID`,
`status`, `report` and `doctor`. Sessions have it on
their PATH. `needs-you-window` opens the window by hand.

## What autopilot answers

| A session | With autopilot on |
|---|---|
| asks a question with options (`AskUserQuestion`) | is told to take the option whose label ends with `(Recommended)`, or the first one, and continue |
| ends a turn with a question (Claude desktop app) | is told to act on its first suggested answer and finish the turn |
| ends a turn asking for a go-ahead to commit or open a pull request | is told not to take that step; the question is left for you (with `commit` in `NEEDS_YOU_AUTOPILOT_ALLOW`: is told to take it) |
| asks about committing, merging, pushing, deploying or publishing | waits for you, unless you named that step in `NEEDS_YOU_AUTOPILOT_ALLOW`: then it is answered like any other question |
| asks about deleting, paying, logging in, sending messages to people or granting a permission | is not answered, even when it recommends that step: the question waits for you, in the window |
| has a plan waiting for approval | the plan is approved |
| needs a permission | the permission is granted |
| had a command blocked | waits for you, in the window |
| any of the above naming a step only you may take | waits for you, in the window |

The instruction also names what a session must never decide alone: logins and
passwords, payments, sending messages to other people, deleting data,
migrations and granting permissions, plus commits, merging, pushing, deploying
and publishing unless you allowed them. The session skips that step, finishes
the rest and leaves the question in its final message.

### Let autopilot merge, push, deploy and publish

By default those wait for you. To hand them over, name them in
`~/.claude/needs-you/settings.json`:

```json
{ "NEEDS_YOU_AUTOPILOT_ALLOW": "commit,merge,push,deploy,publish" }
```

Any subset works (`"merge,deploy"`). Then a question, a plan, a permission or
an app button (commit, open or merge a pull request) for those steps is
decided like any other: the session takes its own recommendation. Paying or
spending, logins and secrets, sending messages or e-mails, deleting, force
pushing or deleting branches (`git push -f`, `-d`, `--delete`, `--mirror`,
`:branch`, `+branch`), migrations, live mode and access always wait for you;
they cannot be allowed. Merging alone (`merge`) covers merging an existing pull
request; opening one is `commit`. `nb-autopilot status` says what is allowed. Claude Code's own
permission rules and auto mode still apply: a command they block waits for you.

Before you trust it with a night:

- Autopilot approves plans and grants permissions through the hook's own
  decision, the same as your click. It checks the request's text (the
  question, the plan, the command or tool and its input) for steps only you may
  take: merge, push, deploy, publish, release, commit, pull request (these
  five groups can be allowed, see above), send, email, delete,
  `rm`, force, pay, refund, any spending (budgets, prices, amounts in USD, EUR,
  PLN), archive, rename a repo, close a PR or issue, cancel, production,
  migrations, imports, limits, keys and live mode, accounts, access and
  sharing, privacy and tracking, login, password, credential, secret, token,
  sudo, ssh, and a `curl` that sends data, in English and
  Polish. Those wait for you. It is a word list, so it errs on the side of
  waiting.
- The report shows the answer each session was told to take. What the session
  did next is in that session.
- It picks what the session itself recommended. It does not judge whether the
  recommendation is right.
- No record, no answer: if a decision cannot be written to the log, autopilot
  does not answer and the request goes to the window instead.
- Autopilot for all sessions answers only while you are away: no keyboard or
  mouse input for `NEEDS_YOU_AUTOPILOT_IDLE_MINUTES` (default 5). While you are
  at the computer, or when the system cannot tell, those requests wait for you
  in the window. A session you switched on yourself answers also while you are
  there.
- Autopilot for all sessions ends at the time you set, at most 24 hours ahead.
  A session's own autopilot ends at its time limit, or after a day without
  one, then goes off by itself.
- A question that was already on screen before autopilot was switched on still
  waits for your click; autopilot answers from the next one.

## Settings

Put them in `~/.claude/needs-you/settings.json`. It is read on every request,
so a change reaches every open session at once:

```json
{
  "NEEDS_YOU_LANG": "pl",
  "NEEDS_YOU_IDLE_CMD": "say \"$1\""
}
```

The `env` block of `~/.claude/settings.json` works too and wins over the file,
but a session only sees it if it started after the change.

| Variable | What it does | Default |
|---|---|---|
| `NEEDS_YOU_LANG` | A built-in translation of every text: `pl` (Polish). [Add yours](texts/). | English |
| `NEEDS_YOU_IDLE_CMD` | A shell command to run when a request comes while you are away from the computer, for example a message to your phone. It gets `NEEDS_YOU_MESSAGE`, `NEEDS_YOU_SESSION_TITLE`, `NEEDS_YOU_SESSION_ID`, and one line of text as `$1`. It does not run when the idle time is unknown. | none |
| `NEEDS_YOU_IDLE_MINUTES` | Minutes without keyboard or mouse input that count as away, for `NEEDS_YOU_IDLE_CMD` | `10` |
| `NEEDS_YOU_AUTOPILOT_IDLE_MINUTES` | Autopilot for all sessions answers only after this many minutes without keyboard or mouse input; `0` answers at once, also when the idle time is unknown. A session's own autopilot does not wait. | `5` |
| `NEEDS_YOU_AUTOPILOT_ALLOW` | Steps autopilot may decide although only you could before: any of `commit`, `merge`, `push`, `deploy`, `publish`, comma-separated. Money, secrets, deleting, messages and access always wait. | none |
| `NEEDS_YOU_IDLE_SECONDS_CMD` | A command that prints the seconds since your last input, for a system the plugin cannot read (for example KDE: `qdbus org.freedesktop.ScreenSaver /ScreenSaver GetSessionIdleTime`) | none |
| `NEEDS_YOU_WINDOW` | `0` turns the window off: a banner, a notification or a dialog per request instead | `1` |
| `NEEDS_YOU_WEB` | `1` uses the browser page on macOS too | `0` |
| `NEEDS_YOU_REOPEN_MINUTES` | Linux and Windows: a request opens the page again only after this many minutes; an open page updates by itself | `120` |
| `NEEDS_YOU_APP_DIR` | Where the Claude desktop app keeps its data, when it is not in the default place | per system |
| `NEEDS_YOU_OPEN_CMD` | The program that opens the page and `claude://` links | `open`, `xdg-open`, `explorer.exe` |

Any single text can also be set on its own (it wins over the translation):
`NEEDS_YOU_TITLE` (`Claude needs you`), `NEEDS_YOU_WAITING_COUNT` (`waiting`),
`NEEDS_YOU_HANDLED` (`handled`), `NEEDS_YOU_EMPTY`, `NEEDS_YOU_HINT`,
`NEEDS_YOU_CLEAR` (`Clear handled`), `NEEDS_YOU_ROW_AUTOPILOT` (`Autopilot`),
`NEEDS_YOU_ROW_ON_AUTOPILOT`, `NEEDS_YOU_ROW_AP_PENDING`,
`NEEDS_YOU_AP_START` (`Autopilot until`), `NEEDS_YOU_AP_STOP`,
`NEEDS_YOU_AP_ON`, `NEEDS_YOU_AP_OFF`, `NEEDS_YOU_PLAN`,
`NEEDS_YOU_PERMISSION`, `NEEDS_YOU_BLOCKED`, `NEEDS_YOU_WAITING`,
`NEEDS_YOU_RESUME_HINT`, `NEEDS_YOU_COPY`, `NEEDS_YOU_COPIED`, for a
session's autopilot menu and its decisions `NEEDS_YOU_AP_NO_LIMIT`,
`NEEDS_YOU_AP_FOR` (`For`), `NEEDS_YOU_AP_UNTIL` (`Until`),
`NEEDS_YOU_AP_TURN_OFF`, `NEEDS_YOU_AP_DECIDED` and `NEEDS_YOU_ROW_DECIDED`,
`NEEDS_YOU_SEARCH` (`Search sessions`), `NEEDS_YOU_NO_MATCH`, for the page
`NEEDS_YOU_WEB_HINT`, `NEEDS_YOU_OPEN_APP` and `NEEDS_YOU_SHOW_HANDLED`, and for
the fallback dialog `NEEDS_YOU_OPEN` and `NEEDS_YOU_LATER`.

## How it works

- One Bash script, [`hooks/needs-you.sh`](hooks/needs-you.sh), is wired in
  [`hooks/hooks.json`](hooks/hooks.json) to `PreToolUse` (`AskUserQuestion`,
  `ExitPlanMode` and the desktop app's end-of-turn question), `Notification`,
  `PermissionRequest` and `PermissionDenied`. It writes one JSON file per
  session to `~/.claude/needs-you/inbox/`. The same request from one session
  counts once per two minutes.
- Sessions that already wait are found too: a question you left open before
  closing the Claude desktop app, or one in a session that has not run since.
  [`bin/needs-you-scan`](bin/needs-you-scan) reads the end of each recent
  session's transcript and the app's own "was waiting when you quit" mark, and
  lists the ones still open with the time they asked. It runs on `SessionStart`,
  when the window opens and every 5 minutes while it is open, one scan at a time.
- `UserPromptSubmit`, `PostToolUse` and `SessionEnd` mark a session's entry
  handled: you wrote to it, its own tool call finished, or it ended. The end-of-turn tool and subagents do
  not count.
- A terminal session has no desktop-app record. Its title is the name you gave
  it (`/rename`) or the summary in its transcript, else its project folder, and
  its entry keeps the command that returns to it.
- What differs per system is in one file,
  [`hooks/platform.sh`](hooks/platform.sh): idle time, the desktop app's
  folder, notifications, opening files and links, and the GNU or BSD flavour
  of `date` and `stat`. A missing tool means "unknown", never a broken session.
- On macOS the window is about 550 lines of Swift and AppKit in [`app/`](app),
  built once with `swiftc` into `~/Library/Caches/needs-you/bin/`. It reads the
  inbox every second, and a lock file keeps it to one window per user. On Linux
  and Windows it is one page, [`app/web/index.html`](app/web/index.html). No
  Electron, no daemon, no server, no network calls. Both use the NoBrainer Sans
  typeface (SIL Open Font License, [`app/fonts/OFL.txt`](app/fonts/OFL.txt)).
- Autopilot is a `PreToolUse` "deny" whose reason is the instruction above.
  State is `~/.claude/needs-you/autopilot.json` and the log `decisions.jsonl`.
  The log only grows: delete it when you no longer need it.

Two skills come with the plugin: [`autopilot`](skills/autopilot/SKILL.md) tells
a session how to switch it and how to act when its question is refused;
[`needs-you`](skills/needs-you/SKILL.md) covers setup, testing and
troubleshooting.

## Limits

- Tested in CI on macOS, Ubuntu and Windows (Git Bash) with stand-ins for the
  notifier, the browser and the idle tools. Notifications, the page in a real
  browser and idle detection on a real Linux desktop or Windows machine have
  not been tried by hand yet.
- The Claude desktop app's folder on Windows (`%APPDATA%\Claude`) and Linux
  (`~/.config/Claude`) follows the app's usual place but has not been checked
  against the app there; set `NEEDS_YOU_APP_DIR` if titles and sidebar
  sections are missing. Whether `claude://` links open the desktop app on
  those systems depends on the app.
- On Windows the hook relies on Claude Code running it in Git Bash. Without Git
  Bash, Claude Code runs hooks in PowerShell and this plugin does nothing.
- The page cannot tell whether it is still open in your browser, so a request
  opens it again after `NEEDS_YOU_REOPEN_MINUTES` (default 2 hours), and its
  Autopilot buttons copy a command instead of running it. The time limit menu,
  the countdown and the decisions per row are in the macOS window only; on the
  page use `nb-autopilot session on ID --for 2h` and `nb-autopilot report`.
- Sessions that already waited before they ran again are found for the Claude
  desktop app only; a terminal session shows up with its next request.
- It runs while your computer is awake and Claude Code is open.
- Any session that can run shell commands can switch autopilot on. The skill
  tells sessions to do it only when you ask.
- Built and tested with Claude Code 2.1.321.

## Work that finishes: NoBrainer Tech Flow

Needs You decides who answers a question. It does not decide whether the work
is right. For that, use **[NoBrainer Tech Flow](https://github.com/nobrainer-tech/nobrainer-tech-flow)**,
a free, open-source workflow for AI coding agents:

- It sets the outcome and the evidence before the work starts.
- Its autopilot carries an approved plan through to the whole goal.
- At the end the agent hands over what was delivered, what was checked and what
  was not.

Together they cover a night run: Flow keeps the work on the plan, and Needs You
keeps it from stopping on a question you would have answered with "yes, the
recommended one".

## Install without the plugin system

Clone the repository and add the hook to `~/.claude/settings.json` with the
absolute path of your clone, for each event in [`hooks/hooks.json`](hooks/hooks.json):

```json
{ "type": "command", "command": "/path/to/claude-needs-you/hooks/needs-you.sh", "timeout": 5 }
```

Merge it with the hooks you already have. Then run
`/path/to/claude-needs-you/bin/nb-autopilot doctor`.

## Tests

```bash
bash tests/test.sh            # the inbox: 68 checks
bash tests/autopilot-test.sh  # autopilot: 162 checks
bash tests/scan-test.sh       # sessions that already wait: 36 checks
bash tests/platform-test.sh   # Linux, Windows and macOS branches: 90 checks
bash tests/window-test.sh     # macOS: builds the window and renders it to a PNG
```

They run the hook against stand-ins for the window, the notifier, the dialog,
`open`, the idle tools and `uname`, in a temporary home folder. Nothing shows
on screen. All but the window test run on macOS, Linux and Windows (Git Bash);
CI runs them on all three.

---

Built by **[NoBrainer Tech](https://nobrainer.tech)**. From task to done.

**[Use the full NoBrainer Tech Flow workflow →](https://github.com/nobrainer-tech/nobrainer-tech-flow)**
