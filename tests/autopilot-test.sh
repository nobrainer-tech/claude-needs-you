#!/bin/bash
# Tests for the autopilot: hooks/needs-you.sh and bin/nb-autopilot.
# The Swift window itself: tests/window-test.sh.
# Usage: bash tests/autopilot-test.sh
set -u
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"
# Autopilot answers only while the owner is away; these scenarios start with the
# keyboard and mouse idle for 10 minutes.
eval "$(declare -f setup | sed '1s/^setup/lib_setup/')"
setup() { lib_setup "$@"; export FAKE_IDLE_NS=600000000000; }

# --- Autopilot for all sessions ------------------------------------------------

setup autopilot
check ap-on "$("$AP" on 23:59)" "Autopilot ON until" 1
check ap-status-on "$("$AP" status)" "Autopilot ON until" 1

Q='{"hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[
  {"question":"Which path?","options":[{"label":"Path A"},{"label":"Path B (Recommended)"}]},
  {"question":"Which name?","options":[{"label":"alpha"},{"label":"beta"}]}]}}'
out=$(printf '%s' "$Q" | "$HOOK")
check ap-deny "$out" '"permissionDecision": "deny"' 1
check ap-picks-recommended "$out" "Which path? -> Path B (Recommended)" 1
check ap-else-first-option "$out" "Which name? -> alpha" 1
check ap-names-exceptions "$out" "Never decide these yourself" 1
same ap-no-entry "$(entry .msg)" ""
expect ap-no-window "WINDOW" 0

Q='{"hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[
  {"question":"Która ścieżka?","options":[{"label":"A"},{"label":"B (rekomendowane)"}]}]}}'
check ap-polish-marker "$(printf '%s' "$Q" | "$HOOK")" "Która ścieżka? -> B (rekomendowane)" 1

# "not recommended" inside a label is not the marker.
Q='{"hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[
  {"question":"Rename the old column?","options":[{"label":"Keep it"},{"label":"Rename it now (not recommended)"}]}]}}'
check ap-not-recommended-is-not-picked "$(printf '%s' "$Q" | "$HOOK")" "Rename the old column? -> Keep it" 1

W='{"hook_event_name":"PreToolUse","tool_name":"mcp__ccd_turn__wrap_up","tool_input":{"ask":"Run the slow tests too?","actions":[{"label":"Yes, run them"},{"label":"No"}]}}'
out=$(printf '%s' "$W" | "$HOOK")
check ap-end-of-turn "$out" "Run the slow tests too? -> Yes, run them" 1
check ap-exceptions-cover-merging "$out" "commits and pull requests, merging, pushing, deploying or changing production, publishing" 1

# A question about a step only the owner may take (merge, push, deploy, publish,
# delete, pay, log in, grant) is never answered, even when the session
# recommends it, and whether it is an app action or a plain option: it goes to
# the inbox.
W='{"hook_event_name":"PreToolUse","tool_name":"mcp__ccd_turn__wrap_up","tool_input":{"ask":"Merge the pull request?","actions":[{"action":"merge"}]}}'
out=$(printf '%s' "$W" | "$HOOK")
check ap-app-action-not-answered "$out" "permissionDecision" 0
same ap-app-action-in-inbox "$(entry .msg)" "Merge the pull request?"
Q='{"hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[
  {"question":"Ready to ship?","options":[{"label":"Deploy to production (Recommended)"},{"label":"Wait"}]}]}}'
check ap-owner-only-option-not-answered "$(printf '%s' "$Q" | "$HOOK")" "permissionDecision" 0
same ap-owner-only-option-in-inbox "$(entry .msg)" "Ready to ship?"
Q='{"hook_event_name":"PreToolUse","tool_name":"AskUserQuestion","tool_input":{"questions":[
  {"question":"Proceed with the suggested cleanup?","options":[{"label":"Yes (Recommended)","description":"Delete the production database"},{"label":"No"}]}]}}'
check ap-owner-only-description-not-answered "$(printf '%s' "$Q" | "$HOOK")" "permissionDecision" 0
W='{"hook_event_name":"PreToolUse","tool_name":"mcp__ccd_turn__wrap_up","tool_input":{"ask":"Scalić PR?","actions":[{"label":"Tak, scal"}]}}'
check ap-owner-only-polish-not-answered "$(printf '%s' "$W" | "$HOOK")" "permissionDecision" 0
W='{"hook_event_name":"PreToolUse","tool_name":"mcp__ccd_turn__wrap_up","tool_input":{"ask":"Run the slow tests too?","actions":[{"label":"Yes"}]}}'
check ap-never-list-first "$(printf '%s' "$W" | "$HOOK" | jq -r .hookSpecificOutput.permissionDecisionReason)" "will not answer. Never decide these yourself" 1

# Autopilot grants a permission and approves a plan for the owner, unless the
# request names a step only the owner may take: that one goes to the inbox.
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"npm test"}}' | "$HOOK")
check ap-permission-allowed "$out" '"behavior":"allow"' 1
rm -f "$(INBOX)"
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"rm -rf build"}}' | "$HOOK")
check ap-permission-delete-not-allowed "$out" "behavior" 0
same ap-permission-delete-in-inbox "$(entry .msg)" "Permission needed: Bash"
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"git push origin main"}}' | "$HOOK")
check ap-permission-push-not-allowed "$out" "behavior" 0
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"mcp__mail__send_message","tool_input":{"to":"x"}}' | "$HOOK")
check ap-permission-send-not-allowed "$out" "behavior" 0
out=$(echo '{"hook_event_name":"PreToolUse","tool_name":"ExitPlanMode","tool_input":{"plan":"Refactor the parser and add tests"}}' | "$HOOK")
check ap-plan-approved "$out" '"permissionDecision": "allow"' 1
check ap-plan-echoes-input "$out" '"plan": "Refactor the parser and add tests"' 1
rm -f "$(INBOX)"
out=$(echo '{"hook_event_name":"PreToolUse","tool_name":"ExitPlanMode","tool_input":{"plan":"Fix it, then deploy to production"}}' | "$HOOK")
check ap-plan-with-deploy-not-approved "$out" "permissionDecision" 0
same ap-plan-with-deploy-in-inbox "$(entry .msg)" "A plan is waiting for your approval"
# Without a record there is no approval either.
if readonly_works; then
  chmod 400 "$HOME/.claude/needs-you/decisions.jsonl"
  out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"ls"}}' | "$HOOK")
  chmod 600 "$HOME/.claude/needs-you/decisions.jsonl"
  check ap-unlogged-permission-not-allowed "$out" "behavior" 0
else
  skip ap-unlogged-permission-not-allowed "no read-only files here"
fi

report=$("$AP" report)
check ap-report-question "$report" "Which path? -> Path B (Recommended)" 1
check ap-report-end-of-turn "$report" "Run the slow tests too? -> Yes, run them" 1
check ap-report-no-owner-only "$report" "Merge the pull request?" 0
check ap-report-session "$report" "my-app | checkout bug" 1
check ap-report-permission "$report" "Bash -> allowed (npm test)" 1
check ap-report-plan "$report" "plan -> approved" 1

# Switching on again keeps the start of the report; off keeps the report.
since=$(jq -r .since_epoch "$HOME/.claude/needs-you/autopilot.json")
sleep 1; "$AP" on 23:58 >/dev/null
same ap-on-again-keeps-start "$(jq -r .since_epoch "$HOME/.claude/needs-you/autopilot.json")" "$since"
check ap-off "$("$AP" off)" "Autopilot OFF" 1
check ap-status-off "$("$AP" status)" "Autopilot OFF" 1
check ap-report-after-off "$("$AP" report)" "Which path?" 1
check ap-off-no-deny "$(fire "Question after autopilot")" "permissionDecision" 0
same ap-off-inbox "$(entry .msg)" "Question after autopilot"

"$AP" on 25:00 >/dev/null 2>&1
same ap-rejects-bad-time "exit=$?" "exit=2"
check ap-doctor "$("$AP" doctor)" "ok       jq" 1

# No record, no answer: when the decision log cannot be written, autopilot does
# not answer for the owner and the request goes to the inbox instead.
"$AP" on 23:59 >/dev/null
if readonly_works; then
  chmod 400 "$HOME/.claude/needs-you/decisions.jsonl"
  before=$(wc -l < "$HOME/.claude/needs-you/decisions.jsonl")
  out=$(fire "Question when the log is read-only")
  chmod 600 "$HOME/.claude/needs-you/decisions.jsonl"
  check ap-unlogged-no-deny "$out" "permissionDecision" 0
  same ap-unlogged-inbox "$(entry .msg)" "Question when the log is read-only"
  same ap-unlogged-log-unchanged "$(wc -l < "$HOME/.claude/needs-you/decisions.jsonl")" "$before"
else
  skip ap-unlogged-no-deny "no read-only files here"
fi
"$AP" off >/dev/null

# A failed write is reported, not hidden behind "Autopilot OFF".
if readonly_dir_works; then
  "$AP" on 23:59 >/dev/null
  chmod 500 "$HOME/.claude/needs-you"
  out=$("$AP" off 2>&1; echo "exit=$?")
  chmod 700 "$HOME/.claude/needs-you"
  check ap-off-failure-is-reported "$out" "could not write" 1
  check ap-off-failure-exit-code "$out" "exit=1" 1
  "$AP" off >/dev/null
else
  skip ap-off-failure-is-reported "no read-only folders here"
fi

# --- Autopilot for one session ------------------------------------------------

setup per-session
check ap-session-on "$("$AP" session on local_test "my-app | checkout bug")" "Autopilot ON for my-app | checkout bug" 1
check ap-session-status "$("$AP" status)" "on for my-app | checkout bug (local_test)" 1
out=$(fire "Ticked session question")
check ap-session-deny "$out" '"permissionDecision": "deny"' 1
check ap-session-reason "$out" "Autopilot is on (this session)" 1
same ap-session-no-entry "$(entry .msg)" ""
out=$(CLAUDE_CODE_HOST_SESSION_ID=local_other bash -c "$(declare -f ask); ask 'Unticked session question' | \"\$0\"" "$HOOK")
check ap-other-session-not-answered "$out" "permissionDecision" 0
same ap-other-session-inbox "$(entry .msg local_other)" "Unticked session question"
out=$(echo '{"hook_event_name":"PreToolUse","tool_name":"ExitPlanMode","tool_input":{"plan":"Rename a helper"}}' | "$HOOK")
check ap-session-plan-approved "$out" '"permissionDecision": "allow"' 1
check ap-session-report "$("$AP" report)" "Ticked session question -> your recommendation" 1
"$AP" on 23:59 >/dev/null; "$AP" off >/dev/null
check ap-global-off-keeps-session "$("$AP" status)" "on for my-app" 1
check ap-session-off "$("$AP" session off local_test)" "Autopilot OFF for local_test" 1
check ap-session-off-asks-again "$(fire "Unticked again")" "permissionDecision" 0
check ap-session-off-status "$("$AP" status)" "on for my-app" 0
check ap-report-after-untick "$("$AP" report)" "Ticked session question -> your recommendation" 1
# Ticking it again opens a new period; decisions of the first one stay in the report.
"$AP" session on local_test >/dev/null
check ap-retick-on "$(fire "Ticked again question")" '"permissionDecision": "deny"' 1
check ap-report-keeps-first-period "$("$AP" report)" "Ticked session question -> your recommendation" 1
check ap-report-has-second-period "$("$AP" report)" "Ticked again question -> your recommendation" 1
# Switching an already ticked session on again keeps its open period.
"$AP" session on local_test >/dev/null
check ap-on-again-keeps-period "$("$AP" report)" "Ticked again question -> your recommendation" 1
same ap-on-again-one-open-period "$(jq '.sessions.local_test.periods | map(select(.[1] == null)) | length' "$HOME/.claude/needs-you/autopilot.json")" "1"
"$AP" session off local_test >/dev/null

# Writers that race keep every change, round after round (a lock that two
# writers can take at once loses one now and then, not every time).
lost=""
for round in 1 2 3 4 5; do
  for i in 1 2 3 4 5 6; do "$AP" session on "local_r${round}_$i" >/dev/null & done; wait
  n=$(jq --arg p "local_r${round}_" '[.sessions | keys[] | select(startswith($p))] | length' "$HOME/.claude/needs-you/autopilot.json")
  [ "$n" = 6 ] || lost="$lost round $round: $n of 6;"
done
same ap-parallel-writes-kept "$lost" ""

# Global off takes the same lock: a session switch racing it cannot undo it.
"$AP" on 23:59 >/dev/null
for i in 1 2 3 4 5 6; do "$AP" session on "local_s$i" >/dev/null & done
"$AP" off >/dev/null; wait
check ap-off-not-undone "$("$AP" status)" "Autopilot OFF" 1

# A lock held by a live writer is never taken: the call fails and leaves it.
mkdir "$HOME/.claude/needs-you/autopilot.json.lock"
out=$("$AP" session on local_locked 2>&1; echo "exit=$?")
check ap-busy-lock-fails "$out" "exit=1" 1
if [ -d "$HOME/.claude/needs-you/autopilot.json.lock" ]; then echo "PASS ap-busy-lock-kept"; else echo "FAIL ap-busy-lock-kept"; FAIL=1; fi
rmdir "$HOME/.claude/needs-you/autopilot.json.lock"
"$AP" session on 'bad id;rm' >/dev/null 2>&1
same ap-session-rejects-bad-id "exit=$?" "exit=2"

# An end time more than a day away is not a real setting: autopilot is off.
setup far-future
mkdir -p "$HOME/.claude/needs-you"
echo '{"until_epoch":99999999999,"since_epoch":0,"until":"never"}' > "$HOME/.claude/needs-you/autopilot.json"
check far-future-no-deny "$(fire "Question with a forged end time")" "permissionDecision" 0
check far-future-status-off "$("$AP" status)" "Autopilot OFF" 1

# A long question is cut by characters, not bytes: a letter outside ASCII at the
# cut stays whole even when the hook runs in the C locale, as it does in the app.
setup non-ascii
long=$(printf 'x%.0s' $(seq 1 179))
ask "${long}ąęść and the rest of a long question" | LC_ALL=C "$HOOK"
same non-ascii-cut-on-a-character "$(entry .msg)" "${long}ą"

# An expired autopilot is off.
setup expired
mkdir -p "$HOME/.claude/needs-you"
echo '{"until_epoch":1,"since_epoch":0,"until":"past"}' > "$HOME/.claude/needs-you/autopilot.json"
check expired-no-deny "$(fire "Question after the end time")" "permissionDecision" 0
check expired-report-empty "$("$AP" report)" "No autopilot decisions." 1

# --- While the owner is at the computer, or nobody can tell --------------------

setup present
"$AP" on 23:59 >/dev/null
export FAKE_IDLE_NS=30000000000     # input 30 s ago
check present-no-deny "$(fire "Which path while I am here?")" "permissionDecision" 0
same present-goes-to-window "$(entry .msg)" "Which path while I am here?"
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"ls"}}' | "$HOOK")
check present-permission-not-granted "$out" "allow" 0
# A session switched on by itself answers also while you are at the computer.
"$AP" session on local_test >/dev/null
check present-session-answers "$(fire "Which path in my ticked session?")" '"permissionDecision": "deny"' 1
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"ls"}}' | "$HOOK")
check present-session-permission-granted "$out" '"behavior":"allow"' 1
"$AP" session off local_test >/dev/null
NEEDS_YOU_AUTOPILOT_IDLE_MINUTES=0 sh -c 'echo "{\"hook_event_name\":\"PreToolUse\",\"tool_name\":\"AskUserQuestion\",\"tool_input\":{\"questions\":[{\"question\":\"Now?\"}]}}" | "$0"' "$HOOK" > "$WORK/now.out"
check idle-zero-answers-at-once "$(cat "$WORK/now.out")" '"permissionDecision": "deny"' 1
# The idle time cannot be read: the owner counts as present.
export FAKE_NO_IDLE=1 FAKE_IDLE_NS=600000000000
check unknown-idle-no-deny "$(fire "Which path when nobody knows?")" "permissionDecision" 0
same unknown-idle-goes-to-window "$(entry .msg)" "Which path when nobody knows?"
check unknown-idle-doctor "$("$AP" doctor)" "autopilot will NOT answer" 1
unset FAKE_NO_IDLE
check known-idle-doctor "$("$AP" doctor)" "idle time: 600 s" 1
# A setting from the file reaches the hook and the doctor.
echo '{"NEEDS_YOU_AUTOPILOT_IDLE_MINUTES":"20"}' > "$HOME/.claude/needs-you/settings.json"
check idle-minutes-from-file "$(fire "Ten minutes idle, twenty needed?")" "permissionDecision" 0
rm -f "$HOME/.claude/needs-you/settings.json"
export FAKE_IDLE_NS=600000000000

# --- A ticked session goes off after a day -----------------------------------------

setup session-day
mkdir -p "$HOME/.claude/needs-you"
jq -nc --argjson t "$(( $(date +%s) - 90000 ))" '{sessions:{local_test:{title:"old",periods:[[$t,null]]}}}' > "$HOME/.claude/needs-you/autopilot.json"
check day-old-session-off "$(fire "Question a day later")" "permissionDecision" 0
check day-old-not-in-status "$("$AP" status)" "on for old" 0
jq -nc --argjson t "$(( $(date +%s) - 3600 ))" '{sessions:{local_test:{title:"fresh",periods:[[$t,null]]}}}' > "$HOME/.claude/needs-you/autopilot.json"
check hour-old-session-on "$(fire "Question an hour later")" '"permissionDecision": "deny"' 1
# Ticking a day-old session again opens a new period: autopilot is on again.
jq -nc --argjson t "$(( $(date +%s) - 90000 ))" '{sessions:{local_test:{title:"old",periods:[[$t,null]]}}}' > "$HOME/.claude/needs-you/autopilot.json"
"$AP" session on local_test old >/dev/null
same day-old-period-closed "$(jq '.sessions.local_test.periods[0][1] - .sessions.local_test.periods[0][0]' "$HOME/.claude/needs-you/autopilot.json")" "86400"
check retick-after-a-day-on "$(fire "Question after ticking again")" '"permissionDecision": "deny"' 1
check retick-in-status "$("$AP" status)" "on for old" 1

# --- Steps only the owner may take: money, archiving, renaming, closing ------------

setup owner-only-more
"$AP" on 23:59 >/dev/null
for q in "Start the Meta test up to 150 USD?" "Zgadzasz się na test Meta do 150 USD?" "Archive the 13 old sessions?" \
         "Zarchiwizować 13 rozmów?" "Rename the repos and archive the old ones?" "Zamknąć PR #52 jako duplikat?" \
         "Close PR #52 as a duplicate?" "Cancel the stuck run?" "Anulować zablokowany przebieg?" "Run the migration on production?" \
         "Podpiąć GA4 z Twojego konta?" "Raise the ad budget to \$200?"; do
  check "owner-only: $q" "$(fire "$q")" "permissionDecision" 0
done
check plain-question-still-answered "$(fire "Which colour for the button?")" '"permissionDecision": "deny"' 1
check code-rename-still-answered "$(fire "Rename the helper to parseRow?")" '"permissionDecision": "deny"' 1
check close-modal-still-answered "$(fire "Close the modal on Escape too?")" '"permissionDecision": "deny"' 1

# --- A session's time limit -----------------------------------------------------

setup time-limit
check limit-for-on "$("$AP" session on local_test "night job" --for 2h)" "Autopilot ON for night job until" 1
check limit-status "$("$AP" status)" "on for night job (local_test), 120 min left" 1
same limit-ends-saved "$(jq '.sessions.local_test.ends - .sessions.local_test.periods[-1][0]' "$HOME/.claude/needs-you/autopilot.json")" "7200"
check limit-answers "$(fire "Inside the time window?")" '"permissionDecision": "deny"' 1
check limit-minutes "$("$AP" session on local_test --for 90m)" "until" 1
same limit-minutes-saved "$(jq '.sessions.local_test.periods | length' "$HOME/.claude/needs-you/autopilot.json")" "1"
check limit-until "$("$AP" session on local_test --until 23:59)" "until $(date +%Y-%m-%d) 23:59" 1
check limit-none-again "$("$AP" session on local_test)" "Autopilot ON for night job" 1
same limit-none-saved "$(jq '.sessions.local_test.ends' "$HOME/.claude/needs-you/autopilot.json")" "null"
check limit-bad "$("$AP" session on local_test --for soon 2>&1; echo "exit=$?")" "exit=2" 1
# Past its limit the session is off: the request waits, and status says so.
jq --argjson t "$(( $(date +%s) - 60 ))" '.sessions.local_test.ends = $t' "$HOME/.claude/needs-you/autopilot.json" > "$WORK/ap.json" \
  && mv "$WORK/ap.json" "$HOME/.claude/needs-you/autopilot.json"
check limit-passed-asks "$(fire "After the limit?")" "permissionDecision" 0
check limit-passed-status "$("$AP" status)" "on for night job" 0
# Switching it on again after the limit closes the old period at the limit.
"$AP" session on local_test >/dev/null
same limit-reopen-new-period "$(jq '.sessions.local_test.periods | length' "$HOME/.claude/needs-you/autopilot.json")" "2"
check limit-reopen-answers "$(fire "Back on?")" '"permissionDecision": "deny"' 1

# --- Steps the owner hands to autopilot (NEEDS_YOU_AUTOPILOT_ALLOW) ------------

setup allow
"$AP" on 23:59 >/dev/null
echo '{"NEEDS_YOU_AUTOPILOT_ALLOW":"commit, merge,push,deploy,publish,pay"}' > "$HOME/.claude/needs-you/settings.json"
check allow-status "$("$AP" status)" "May also: commit,merge,push,deploy,publish" 1
for q in "Merge the pull request?" "Scalić PR?" "Push the branch?" "Deploy to production?" "Wdrożyć na produkcję?" \
         "Publish the release notes?" "Commit and open a pull request?"; do
  check "allowed: $q" "$(fire "$q")" '"permissionDecision": "deny"' 1
done
out=$(fire "Merge the pull request?" | jq -r .hookSpecificOutput.permissionDecisionReason)
check allow-reason-names-steps "$out" "The owner allowed autopilot to take these steps, so do them when they are your recommendation: commits and pull requests, merging, pushing, deploying or changing production, publishing." 1
check allow-reason-never-list-without-merging "$out" "merging, pushing" 1
check allow-reason-floor-stays "$out" "logins or passwords, payments" 1
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"gh pr merge 9 --squash"}}' | "$HOOK")
check allow-merge-permission "$out" '"behavior":"allow"' 1
W='{"hook_event_name":"PreToolUse","tool_name":"mcp__ccd_turn__wrap_up","tool_input":{"ask":"Merge the pull request?","actions":[{"action":"merge"}]}}'
check allow-app-action-merge "$(printf '%s' "$W" | "$HOOK")" "do it yourself now (merge)" 1
W='{"hook_event_name":"PreToolUse","tool_name":"mcp__ccd_turn__wrap_up","tool_input":{"ask":"Open a PR?","actions":[{"action":"create_pr"}]}}'
check allow-app-action-pr "$(printf '%s' "$W" | "$HOOK")" "do it yourself now (create_pr)" 1
W='{"hook_event_name":"PreToolUse","tool_name":"mcp__ccd_turn__wrap_up","tool_input":{"ask":"Archive it?","actions":[{"action":"archive"}]}}'
check allow-other-app-action-waits "$(printf '%s' "$W" | "$HOOK")" "permissionDecision" 0
# Money, secrets, deleting, force-pushing and access never go to autopilot.
for q in "Pay the invoice?" "Log in with your password?" "Delete the old branch?" "Push with --force?" \
         "Grant access to the repo?" "Send the e-mail to the client?" "Raise the ad budget to \$200?"; do
  check "floor: $q" "$(fire "$q")" "permissionDecision" 0
done
for c in "git push --force" "git push -f origin main" "git push -d origin old" "git push origin --delete old" \
         "git push origin :old" "git push origin +main" "git push --mirror" "git push -uf origin main"; do
  out=$(jq -nc --arg c "$c" '{hook_event_name:"PermissionRequest",tool_name:"Bash",tool_input:{command:$c}}' | "$HOOK")
  check "floor permission: $c" "$out" "allow" 0
done
out=$(echo '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"git push -u origin feat/add-docs"}}' | "$HOOK")
check allow-plain-push-permission "$out" '"behavior":"allow"' 1
# Only the named steps: merging allowed, deploying still waits.
echo '{"NEEDS_YOU_AUTOPILOT_ALLOW":"merge"}' > "$HOME/.claude/needs-you/settings.json"
check allow-only-merge "$(fire "Merge it?")" '"permissionDecision": "deny"' 1
check allow-only-merge-full-question "$(fire "Merge the pull request?")" '"permissionDecision": "deny"' 1
check allow-only-merge-pr-number "$(fire "Merge PR #12 now?")" '"permissionDecision": "deny"' 1
check allow-only-merge-open-pr-waits "$(fire "Open a pull request for it?")" "permissionDecision" 0
check allow-only-merge-deploy-waits "$(fire "Deploy it?")" "permissionDecision" 0
check allow-only-merge-reason "$(fire "Merge it now?" | jq -r .hookSpecificOutput.permissionDecisionReason)" "deploying or changing production" 1
rm -f "$HOME/.claude/needs-you/settings.json"
check allow-default-merge-waits "$(fire "Merge it again?")" "permissionDecision" 0
check default-pr-mention-waits "$(fire "Review the pull request?")" "permissionDecision" 0

if [ "$FAIL" = 0 ]; then echo "ALL PASS"; else echo "SOME FAILED"; exit 1; fi
