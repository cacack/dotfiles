#!/usr/bin/env bash
# Compare two vulnerability scans of the pinned tools and fail only on findings
# the head scan adds: what the base branch already has is the floor, tracked by
# the full scans (weekly and `make security`), not by every pull request.
#
#   new-findings.sh trivy|osv BASE.json HEAD.json
#
# A finding is (tool, package, vulnerability ID). The tool is named without its
# version, so bumping a tool carries its existing findings over while any new
# finding in the new version still fails.
set -euo pipefail

usage() { echo "usage: $0 trivy|osv BASE.json HEAD.json" >&2; exit 2; }
[[ $# -eq 3 ]] || usage
scanner=$1 base=$2 head=$3

# shellcheck disable=SC2016 # $ names jq variables, not shell ones
case $scanner in
  # Trivy paths are relative to the installs dir: <tool>/<version>/...
  trivy) filter='.Results[]? | .Target as $t | .Vulnerabilities[]?
    | "\((.PkgPath // $t) | split("/")[0])\t\(.PkgName)\t\(.VulnerabilityID)\tinstalled \(.InstalledVersion), fixed \(.FixedVersion // "-")"' ;;
  # osv-scanner paths are absolute: .../locks/<profile>/<tool>/<version>/<lock>
  osv) filter='.results[]? | (.source.path | capture("locks/(?<t>[^/]+/[^/]+)/").t) as $t | .packages[]?
    | . as $p | .groups[]?
    | "\($t)\t\($p.package.name)\t\(.ids[0])\tinstalled \($p.package.version)"' ;;
  *) usage ;;
esac

findings() { jq -r "$filter" "$1" | sort -u; }
keys() { cut -f1-3 | sort -u; }

base_keys=$(findings "$base" | keys)
new=$(findings "$head" | awk -F'\t' 'NR==FNR { seen[$0]; next } !(($1 FS $2 FS $3) in seen)' <(printf '%s\n' "$base_keys") -)
floor=$(findings "$head" | keys | wc -l | tr -d ' ')

if [[ -z $new ]]; then
  echo "No new $scanner findings ($floor already on the base branch; see the weekly scan)."
  exit 0
fi
echo "New $scanner findings (fix with a bump, or accept in the ignore file with a reason and an expiry):"
printf '%s\n' "$new" | sed $'s/\t/  /g; s/^/  /'
exit 1
