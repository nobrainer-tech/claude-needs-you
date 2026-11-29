# shellcheck shell=bash
# AP_STEP_* and AP_NAME_* are read by name (${!name}).
# shellcheck disable=SC2034
# Autopilot part of hooks/needs-you.sh (sourced; uses its variables: INPUT,
# EVENT, TOOL, MSG, SID, TITLE, DATA and field(), and hooks/platform.sh).
#
# While autopilot is on for this session (its switch in the window) or for all
# sessions (until a set time), the owner is away. Then:
#   a question         is refused with an instruction to take the session's own
#                      recommended answer (AskUserQuestion, end-of-turn question);
#   a plan             is approved (ExitPlanMode);
#   a permission       is granted (PermissionRequest).
# A request that names a step only the owner may take is never decided: it goes
# to the inbox. The owner may hand commits, merges, pushes, deploys and
# publishing to autopilot (NEEDS_YOU_AUTOPILOT_ALLOW); money, secrets,
# deleting and access always wait. Every decision is logged first; no record, no decision.
# An end time more than a day away is not a real setting (nb-autopilot never
# writes one), so it counts as off.

# A ticked session stays on autopilot for a day at most, like autopilot for all.
NOW=$(date +%s)
# A session's own autopilot may also end at its time limit (ends).
AP=$(jq -r --arg id "$SID" --argjson now "$NOW" '
  if ((.sessions // {})[$id] // {}) | ((.periods // []) | length > 0 and .[-1][1] == null
       and ($now - (.[-1][0] // 0)) < 86400) and ((.ends // null) == null or .ends > $now)
  then "this session"
  elif (.until_epoch // 0) > $now and (.until_epoch - $now) <= 86400 then "until \(.until)"
  else empty end' "$DATA/autopilot.json" 2>/dev/null)

# Autopilot for all sessions answers only while the owner is away: no keyboard
# or mouse input for NEEDS_YOU_AUTOPILOT_IDLE_MINUTES (default 5; 0 answers at
# once). While you are at the computer, or when this system cannot tell
# (hooks/platform.sh), a request waits for you in the window. A session you
# switched on yourself answers also while you are at the computer.
autopilot_owner_away() {
  local minutes
  minutes=$(ny_int "${NEEDS_YOU_AUTOPILOT_IDLE_MINUTES:-5}" 5)
  [ "$minutes" = 0 ] && return 0
  ny_owner_away "$minutes" 5
}

# Steps only the owner may take, in English and Polish: deleting or force
# pushing (git push -d, -f, --delete, --mirror, --prune, :ref, +ref), paying or spending,
# logins and secrets, sending messages, deleting, archiving, closing,
# cancelling, migrations, live mode, permissions and access. Autopilot never
# decides these. Checked in the question, its options (labels and
# descriptions) and suggested answers, the plan, and a permission's tool and
# whole input.
AP_FLOOR='push[^|;&]*( -[a-zA-Z]*[dfD]\b| --delete| --mirror| --prune| :| \+)|archiv|rename[a-z ]*repo|close (the )?(pr|pull|issue)|\bcancel|budget|spend|\b(usd|eur|pln)\b|[$€£][0-9]|[0-9] ?(zł|usd|eur|pln)\b|invoice|billing|migrat|account|archiwiz|nazw[ęy] repo|anul[ouj]|klucz|\bkeys?\b|tryb live|live mode|\bprice|\bcen[aęyo]\b|dostęp|access|udostępn|\bshare|\bimport|\blimit|polityk|privacy|\bga4\b|tracking|usuw|budżet|wydat|koszt|faktur|konto|konta|delet|drop|remove|\brm\b|truncate|reset --hard|--force|purchas|(\b|_)pay|refund|login|log in|password|credential|permission|secret|token|sudo|(\b|_)send(\b|_)|e-?mail\b|curl[^|;]*(-X|--data|-d |-F )|\bssh\b|\bscp\b|wyślij|usu[nń]|kasow|zapła|płatno|hasł|zalog|uprawnie|zgod'
# Steps the owner may hand to autopilot with NEEDS_YOU_AUTOPILOT_ALLOW
# (hooks/settings.sh). Until then they wait like the ones above.
AP_STEP_commit='commit|gh pr create|(open|create|otw[oó]rz|utw[oó]rz|za[lł][oó]ż)[a-ząćęłńóśźż ]*(pull request|\bpr\b)'
AP_STEP_merge='merg|scal'
AP_STEP_push='push|wypchn'
AP_STEP_deploy='deploy|wdro|wgra|vercel|production|produkcj|release'
AP_STEP_publish='publish|opublik|publikac|(\b|_)post(\b|_)|tweet'
AP_NAME_commit='commits and pull requests'
AP_NAME_merge='merging'
AP_NAME_push='pushing'
AP_NAME_deploy='deploying or changing production'
AP_NAME_publish='publishing'
AP_ALLOWED=$(needs_you_autopilot_allow)
OWNER_ONLY=$AP_FLOOR
AP_NEVER=""   # the allowed steps' names, for the instruction
AP_MAY=""
for ap_step in commit merge push deploy publish; do
  ap_re="AP_STEP_$ap_step"; ap_name="AP_NAME_$ap_step"
  case ",$AP_ALLOWED," in
    *",$ap_step,"*) AP_MAY="$AP_MAY${AP_MAY:+, }${!ap_name}" ;;
    *) OWNER_ONLY="$OWNER_ONLY|${!ap_re}"; AP_NEVER="$AP_NEVER${!ap_name}, " ;;
  esac
done
unset ap_step ap_re ap_name
# Any mention of a pull request waits unless the owner allowed either opening
# (commit) or merging them; the groups above tell the two apart.
case ",$AP_ALLOWED," in
  *,commit,*|*,merge,*) ;;
  *) OWNER_ONLY="$OWNER_ONLY|pull request|gh pr|\bpr ?#" ;;
esac

autopilot_owner_only() {
  printf '%s' "$INPUT" | jq -e --arg re "$OWNER_ONLY" --arg ev "$EVENT" '
    [.tool_input.questions[]? | .question, .header, (.options[]? | .label, .description)]
    + [.tool_input.ask, .tool_input.plan]
    + [.tool_input.actions[]? | .label, .action]
    + (if $ev == "PermissionRequest" then [.tool_name, (.tool_input | tostring)] else [] end)
    | map(strings) | join(" ") | test($re; "i")' >/dev/null 2>&1
}

# Log first, then print the hook's answer; when the log cannot be written,
# return 1 and the request goes to the inbox as usual.
autopilot_decide() {  # decision text, hook output JSON
  mkdir -p "$DATA" 2>/dev/null
  jq -nc --argjson ts "$NOW" --arg time "$(date '+%Y-%m-%d %H:%M')" --arg session "$SID" \
     --arg title "$TITLE" --arg tool "$TOOL" --arg decision "$1" \
     '{ts:$ts,time:$time,session:$session,title:$title,tool:$tool,decision:$decision}' \
     2>/dev/null >> "$DATA/decisions.jsonl" || return 1
  printf '%s\n' "$2"
}

autopilot() {
  [ -n "$AP" ] || return 1
  [ "$AP" = "this session" ] || autopilot_owner_away || return 1
  autopilot_owner_only && return 1
  local decision how reason pick act step who
  case "$EVENT:$TOOL" in
    PermissionRequest:*)
      decision="$TOOL -> allowed ($(printf '%s' "$INPUT" | jq -r '.tool_input | (.command // .file_path // .url // tostring) | tostring | gsub("[\r\n\t]+"; " ") | .[0:120]' 2>/dev/null))"
      autopilot_decide "$decision" '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
      return ;;
    PreToolUse:ExitPlanMode)
      # Plan approval needs "allow" together with the tool's input (updatedInput),
      # or the app still asks. A plan that names an owner-only step never gets here.
      autopilot_decide "plan -> approved" "$(printf '%s' "$INPUT" | jq '{hookSpecificOutput:{
        hookEventName:"PreToolUse", permissionDecision:"allow", updatedInput:(.tool_input // {})}}')"
      return ;;
    PreToolUse:AskUserQuestion)
      # Per question: the option whose label ends with "(Recommended)", else the
      # first option. "not recommended" inside a label does not count.
      decision=$(printf '%s' "$INPUT" | jq -r '
        [.tool_input.questions[]?
         | .question + " -> "
           + (([.options[]?.label | strings | select(test("\\((recommended|rekomend[a-z]*|zalecane)\\)\\s*$"; "i"))][0])
              // ([.options[]?.label | strings][0]) // "your recommendation")]
        | join(" | ")' 2>/dev/null)
      how="Do not ask. Take your recommended answer and continue the work: $decision." ;;
    PreToolUse:mcp__ccd_turn__wrap_up)
      act=$(field '.tool_input.actions[0].action')
      case "$act" in commit|create_pr) step=commit ;; merge) step=merge ;; *) step="" ;; esac
      if [ -n "$step" ] && case ",$AP_ALLOWED," in *",$step,"*) true ;; *) false ;; esac; then
        # The owner handed this step to autopilot (NEEDS_YOU_AUTOPILOT_ALLOW).
        decision="$MSG -> do it ($act, allowed)"
        how="Do not end the turn with a question. The owner allowed autopilot to take this step: do it yourself now ($act), then finish the turn without a question."
      elif [ -n "$act" ]; then
        # Any other app action is a go-ahead that belongs to the owner.
        decision="$MSG -> left for the owner ($act)"
        how="Do not end the turn with a question, and do not take that step: it needs the owner's go-ahead. Finish the turn without a question and leave it in your final message."
      else
        pick=$(field '.tool_input.actions[0].label')
        decision="$MSG -> ${pick:-your recommendation}"
        how="Do not end the turn with a question. Act on your recommended answer now ($decision), then finish the turn without a question."
      fi ;;
    *) return 1 ;;
  esac
  if [ "$AP" = "this session" ]; then who="the owner switched it on for this session and will not answer"
  else who="the owner is away and will not answer"; fi
  reason="Autopilot is on ($AP): $who. Never decide these yourself, even when they are your recommendation: logins or passwords, payments, purchases or any spending (ad budgets included), ${AP_NEVER}sending messages or e-mails to people, deleting, archiving, renaming or closing anything, cancelling runs, migrations, granting permissions or account access. For such a step: skip it, finish the rest and leave the question in your final message.${AP_MAY:+ The owner allowed autopilot to take these steps, so do them when they are your recommendation: $AP_MAY.} For everything else: $how This decision is logged for the owner's morning report."
  autopilot_decide "$decision" "$(jq -n --arg r "$reason" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}')"
}
