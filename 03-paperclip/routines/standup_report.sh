#!/usr/bin/env bash
set -euo pipefail

# Get company ID
cid=$(paperclipai company list --json | jq -r '.[0].id')
now=$(date +%s)

# DONE (24h): tasks completed in last 24h
DONE=$(paperclipai issue list --company-id "$cid" --status "done" --json   | jq -r --argjson now "$now" '.[] | select(.completedAt != null and ((now - ((.completedAt | sub("\\.\\d+Z$"; "Z")) | fromdateiso8601)) <= 86400)) | .identifier + "\t" + (.assigneeAgentId // .assigneeUserId // "-")'   | head -n 5)

# IN PROGRESS: tasks in progress
IN_PROGRESS=$(paperclipai issue list --company-id "$cid" --status in_progress --json   | jq -r '.[] | .identifier + "\t" + (.assigneeAgentId // .assigneeUserId // "-")'   | head -n 5)

# BLOCKED: tasks with blocker attention
BLOCKED=''

# STALE (>3d): tasks not done and last activity >3d ago
STALE=$(paperclipai issue list --company-id "$cid" --json   | jq -r --argjson now "$now" '.[] | select(.status != "done" and .lastActivityAt != null and ((now - ((.lastActivityAt | sub("\\.\\d+Z$"; "Z")) | fromdateiso8601)) > 259200)) | .identifier + "\t" + .status'   | head -n 5)

# GATEWAY: coder model status
GATEWAY=$(curl -s http://127.0.0.1:8080/running |
  jq -r '.running[]? | .model + " " + .state')

# PRS AWAITING THE BOARD: open PRs with reviewer-approved label
PRS=$(gh search prs --owner spidersnet-devco --state open --label reviewer-approved --json title,url |
  jq -r '.[] | .title + " " + .url')

# MIRROR: last mirror line
MIRROR=$(devco status | grep -A1 "Mirror" | tail -n1 | sed -e 's/^[[:space:]]*//')

# ONE THING THE BOARD SHOULD DECIDE TODAY: manual entry
ONE_THING="nothing"

# Helper to replace tabs with separator
format_list() {
  local var="$1"
  if [ -z "$var" ]; then
    echo "none"
  else
    echo "$var" | sed 's/\t/ – /g'
  fi
}

# Output formatted standup
printf "DONE (24h): %s\n" "$(format_list "$DONE")"
printf "IN PROGRESS: %s\n" "$(format_list "$IN_PROGRESS")"
printf "BLOCKED: %s\n" "${BLOCKED:-none}"
printf "STALE (>3d): %s\n" "$(format_list "$STALE")"
printf "GATEWAY: %s\n" "${GATEWAY:-none}"
printf "PRS AWAITING THE BOARD: %s\n" "${PRS:-none}"
printf "MIRROR: %s\n" "${MIRROR:-not configured}"
printf "ONE THING THE BOARD SHOULD DECIDE TODAY: %s\n" "${ONE_THING}"