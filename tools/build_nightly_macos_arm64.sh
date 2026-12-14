#!/usr/bin/env bash
set -euo pipefail

actions="repos/$GITHUB_REPOSITORY/actions"
queue_timeout=300
active_run=

api() {
  gh api -H 'X-GitHub-Api-Version: 2026-03-10' "$@"
}

cancel_build() {
  api --method POST "$active_run/cancel" ||
    [[ "$(api "$active_run" --jq '.status')" == completed ]]
}

cleanup() {
  if [[ -n "$active_run" ]]; then
    cancel_build || true
  fi
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

for runner in macos-15 soluna-playground-macos-arm64; do
  run_id=$(api --method POST "$actions/workflows/nightly-macos-arm64.yml/dispatches" \
    -f ref=main -f "inputs[source_sha]=$GITHUB_SHA" -f "inputs[runner]=$runner" \
    --jq '.workflow_run_id')
  if ! [[ "$run_id" =~ ^[0-9]+$ ]]; then
    echo "::error::GitHub did not return a run ID for $runner."
    exit 1
  fi
  active_run="$actions/runs/$run_id"
  echo "Dispatched $runner build: $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$run_id"
  deadline=$((SECONDS + queue_timeout))
  started=false
  while true; do
    result=$(api "$active_run" --jq 'if .status == "completed" then .conclusion else "" end')
    if [[ -n "$result" ]]; then
      active_run=
      if [[ "$result" != success ]]; then
        echo "::error::$runner build finished with $result."
        exit 1
      fi
      printf 'run_id=%s\n' "$run_id" >> "$GITHUB_OUTPUT"
      exit 0
    fi
    if [[ "$started" == false && "$SECONDS" -ge "$deadline" ]]; then
      job_status=$(api "$active_run/jobs" --jq '.jobs[0].status // "queued"')
      case "$job_status" in
        in_progress|completed)
          started=true
          ;;
        *)
          echo "::warning::$runner did not start within ${queue_timeout}s. Canceling its build."
          cancel_build
          active_run=
          break
          ;;
      esac
    fi
    sleep 10
  done
done

echo '::error::Neither macOS ARM64 runner started in time.'
exit 1
