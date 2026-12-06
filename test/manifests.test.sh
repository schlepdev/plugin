#!/usr/bin/env bash
# The marketplace, plugin and MCP manifests agree with each other and with release-please.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "FAIL: $*"; exit 1; }
p=.claude-plugin/plugin.json; m=.claude-plugin/marketplace.json
[ "$(jq -r .name "$p")" = schlep ] || fail "plugin name"
jq -e --arg n "$(jq -r .name "$p")" '.plugins | map(select(.name == $n and .source == "./")) | length == 1' "$m" >/dev/null || fail "marketplace does not list the plugin at ./"
[ "$(jq -r .version "$p")" = "$(jq -r '."."' .release-please-manifest.json)" ] || fail "plugin.json version differs from .release-please-manifest.json"
jq -e '.mcpServers.schlep.type == "http"' .mcp.json >/dev/null || fail "MCP server must be remote http"
url="$(jq -r .mcpServers.schlep.url .mcp.json)"
# shellcheck disable=SC2016 # literal: Claude Code expands it
[ "$url" = '${SCHLEP_API:-https://app.schlep.dev}/mcp' ] || fail "MCP url changed: $url"
# No local runtime: hooks are bash only, and no MCP server is started locally.
jq -e '[.mcpServers[] | select(has("command"))] | length == 0' .mcp.json >/dev/null || fail "local MCP command found"
jq -r '.. | .command? // empty' hooks/hooks.json | while read -r c; do [[ "$c" == bash\ * ]] || fail "non-bash hook: $c"; done
# Every skill has a name matching its folder and a description.
for f in skills/*/SKILL.md; do
  d="$(basename "$(dirname "$f")")"
  [ "$(sed -n '1p' "$f")" = "---" ] || fail "$f has no front matter"
  grep -qx "name: $d" "$f" || fail "$f name should be $d"
  grep -qE '^description: .{20,}' "$f" || fail "$f needs a description"
done
# Compliance: no Claude or Anthropic in names.
for n in "$(jq -r .name "$p")" "$(jq -r .name "$m")" $(ls skills); do
  [[ "$n" =~ [Cc]laude|[Aa]nthropic ]] && fail "name uses a trademark: $n"
done
echo "manifests: all checks passed"
