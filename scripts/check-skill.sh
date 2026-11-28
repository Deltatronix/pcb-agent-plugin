#!/bin/sh
# The skill's plan step must not name `expectedRevision`: pcb_plan_propose's schema
# refuses it (additionalProperties: false), so a client that sends it fails its first call.
# It must also say that approval adds expertise skills (Deltatronix-pcb#4587): an approved
# pcb_plan_get returns them, so "skills do not change during the plan" is wrong.
# Since Deltatronix-pcb#4610 pcb_plan_propose refuses `requirements` keys other than
# brief and finalReview, so the skill must not offer placement facts or inputArtifacts.
# Given the PCB MCP manifest (Deltatronix-pcb src/lib/agent/pcb-mcp-manifest.json),
# every tool it serves must be named in the skill (Deltatronix-pcb#4889), so a new
# or renamed tool cannot ship without its skill text.
# Usage: scripts/check-skill.sh [SKILL.md] [pcb-mcp-manifest.json]
skill=${1:-"$(dirname "$0")/../skills/pcb-agent/SKILL.md"}
manifest=${2:-}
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
if [ -n "$manifest" ]; then
  [ -f "$manifest" ] || { echo "check-skill: manifest not found: $manifest" >&2; exit 1; }
  tools=$(grep -o '"name": *"pcb_[a-z_]*"' "$manifest" | grep -o 'pcb_[a-z_]*' | sort -u)
  [ -n "$tools" ] || { echo "check-skill: no tools in $manifest" >&2; exit 1; }
  missing=$(for tool in $tools; do grep -qw "$tool" "$skill" || echo "$tool"; done)
  if [ -n "$missing" ]; then
    echo "check-skill: the skill never names these manifest tools:" $missing >&2
    exit 1
  fi
fi
echo "check-skill: ok"
