# Changelog

## Unreleased

- The scan for sessions that already wait is much lighter. Only one runs at a
  time, and it reads only the transcripts that changed since the last one.
  With a thousand sessions it used to start thousands of programs, and several
  scans could run side by side for over half an hour on a busy computer.

## 0.7.0 (2026-11-29)

- A search field at the top of the window and the page filters the list as you
  type: by title, sidebar section, project, question or session id, every
  word in any order, ignoring case and accents.

## 0.6.0 (2026-11-29)

- A session's own autopilot answers also while you are at the computer.
  Autopilot for all sessions still waits until you are away.
- A session's autopilot takes a time limit: no limit (a day at most), 1, 2, 4
  or 8 hours, or until a time, from its switch in the window or with
  `nb-autopilot session on ID --for 2h | --until 14:00`. The switch counts
  down the time left.
- Each row in the window says what autopilot decided for that session, and a
  session autopilot answered for keeps a row for a day.
- `NEEDS_YOU_AUTOPILOT_ALLOW` hands commits, merges, pushes, deploys and
  publishing to autopilot (any of them). Money, secrets, deleting, messages
  and access always wait for you.

## 0.5.1 (2026-11-26)

- The macOS window shows its whole hint again: it was cut after two lines, so
  the list of steps that always wait for you was not visible.
- `nb-autopilot`'s own description matches what autopilot does since 0.4.0.

## 0.5.0 (2026-11-25)

Needs You now works in Claude Code on macOS, Linux and Windows, and with
sessions in the terminal, not only in the Claude desktop app.

- **Terminal sessions.** A session of the Claude Code CLI or an IDE extension
  gets the name you gave it (`/rename`) or its transcript's summary as its
  title, and its row shows `cd <folder> && claude --resume <id>`. A click
  copies it (macOS window, page) or the dialog has a Copy button.
- **Linux and Windows.** A local inbox page in your browser, with the same
  look as the macOS window and no server or network; a native notification
  (`notify-send`, a Windows toast); the desktop app's data in `~/.config/Claude`
  or `%APPDATA%\Claude` (best effort).
- **Autopilot reads the idle time on every system**: `ioreg` (macOS),
  `xprintidle` or GNOME's idle monitor (Linux), `GetLastInputInfo` (Windows),
  or your own `NEEDS_YOU_IDLE_SECONDS_CMD`. **Changed from 0.4.0:** when the
  system cannot tell, autopilot now does not answer (0.4.0 answered). The
  steps only you may take are unchanged.
- **`nb-autopilot doctor`** checks what your system needs, says whether the
  idle time can be read, and prints the install command per system.
- New settings: `NEEDS_YOU_AUTOPILOT_IDLE_MINUTES`, `NEEDS_YOU_IDLE_SECONDS_CMD`,
  `NEEDS_YOU_WEB`, `NEEDS_YOU_REOPEN_MINUTES`, `NEEDS_YOU_APP_DIR`,
  `NEEDS_YOU_OPEN_CMD`, and the texts of the page and the Copy button (Polish
  included).
- Tests run on macOS, Ubuntu and Windows (Git Bash) in CI; a new suite,
  `tests/platform-test.sh`, covers the branches of each system with stand-ins.

## 0.4.0 (2026-11-25)

- Autopilot answers only after `NEEDS_YOU_AUTOPILOT_IDLE_MINUTES` (default 5)
  without keyboard or mouse input, a ticked session stays on for a day at most,
  and the owner-only list covers spending, archiving, renaming, closing,
  cancelling, production, migrations, keys, accounts and access (#7).

## 0.3.0 (2026-11-16)

- Sessions that already wait are listed too, also after the Claude app
  restarts (`needs-you-scan`).

## 0.2.1 (2026-11-16)

- Texts and settings from `~/.claude/needs-you/settings.json`, with a built-in
  Polish translation.

## 0.2.0 (2026-11-16)

- One inbox window for every waiting session, with autopilot per session.

## 0.1.0 (2026-11-09)

- The popup hook and the night autopilot, with their tests.
