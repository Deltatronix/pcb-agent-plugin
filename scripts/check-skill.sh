#!/bin/sh
# The skill's plan step must not name `expectedRevision`: pcb_plan_propose's schema
# refuses it (additionalProperties: false), so a client that sends it fails its first call.
# It must also say that approval adds expertise skills (Deltatronix-pcb#4587): an approved
# pcb_plan_get returns them, so "skills do not change during the plan" is wrong.
# Since Deltatronix-pcb#4610 pcb_plan_propose refuses `requirements` keys other than
# brief and finalReview, so the skill must not offer placement facts or inputArtifacts.
# Given tool sources, every tool they serve must be named in the skill
# (Deltatronix-pcb#4889), so a new or renamed tool cannot ship without its skill
# text. Sources: the PCB MCP manifest (Deltatronix-pcb
# src/lib/agent/pcb-mcp-manifest.json) and the backend controller that adds the
# server's own tools (Deltatronix-backend src/mcp/pcb-mcp.controller.ts); a
# tool name is a quoted `pcb_*` or `*_toolbox(es)` string.
# Usage: scripts/check-skill.sh [SKILL.md] [tool source...]
skill=${1:-"$(dirname "$0")/../skills/pcb-agent/SKILL.md"}
[ $# -gt 0 ] && shift
step=$(awk '/^2\. Propose one plan with `pcb_plan_propose`/{on=1} on&&/^3\. /{exit} on' "$skill")
[ -n "$step" ] || { echo "check-skill: plan step not found in $skill" >&2; exit 1; }
if printf '%s\n' "$step" | grep -n expectedRevision; then
  echo "check-skill: the pcb_plan_propose step names expectedRevision" >&2
  exit 1
fi
if ! printf '%s\n' "$step" | grep -q 'the approval adds the expertise'; then
  echo "check-skill: the plan step does not say that approval adds expertise skills" >&2
  exit 1
fi
if printf '%s\n' "$step" | grep -n 'do not change during the plan'; then
  echo "check-skill: the plan step says pinned skills do not change during the plan" >&2
  exit 1
fi
if grep -n 'requirements\.placement\|inputArtifacts' "$skill"; then
  echo "check-skill: the skill offers requirements the plan schema refuses" >&2
  exit 1
fi
# The review pass runs at two moments; a client that misses either builds as before.
moments='Review the design at two moments: after the schematic passes ERC and before parts are synced to the board, call `pcb_review_get` with `gate: "schematic"`; after placement and before routing, call it with `gate: "placement"`.'
if ! tr '\n' ' ' < "$skill" | tr -s ' ' | grep -qF "$moments"; then
  echo "check-skill: the skill does not name the two review moments" >&2
  exit 1
fi
# routable null is unknown, never a failure: the probe note must not call it infeasible.
if awk '/^- `pcb_board_probe_route`/{on=1; print; next} on&&/^(- |#)/{exit} on' "$skill" | grep -in infeasible; then
  echo "check-skill: the probe note calls a route infeasible" >&2
  exit 1
fi
for source in "$@"; do
  [ -f "$source" ] || { echo "check-skill: tool source not found: $source" >&2; exit 1; }
  tools=$(grep -o "['\"]\(pcb_[a-z_]*\|[a-z]*_toolboxe*s*\)['\"]" "$source" | tr -d "'\"" | sort -u)
  [ -n "$tools" ] || { echo "check-skill: no tools in $source" >&2; exit 1; }
  missing=$(for tool in $tools; do grep -qw "$tool" "$skill" || echo "$tool"; done)
  if [ -n "$missing" ]; then
    echo "check-skill: the skill never names these tools from $source:" $missing >&2
    exit 1
  fi
done
echo "check-skill: ok"
