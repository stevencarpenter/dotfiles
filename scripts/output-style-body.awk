# Print the body of a Claude Code output-style file without its YAML front
# matter. mcp_sync.codex_developer.output_style_body implements the same rules,
# and mcp_sync/tests/test_codex_developer.py checks that both give the same body:
# remove a BOM and CR line ends; drop a front matter block only when it has a
# closing fence; drop leading and trailing blank lines; keep indentation.
{
  sub(/\r$/, "")
  if (NR == 1) sub(/^\xef\xbb\xbf/, "")
  line[NR] = $0
}
function fence(s) { return s ~ /^[ \t]*---[ \t]*$/ }
END {
  start = 1
  if (NR > 0 && fence(line[1])) {
    for (i = 2; i <= NR; i++) if (fence(line[i])) { start = i + 1; break }
  }
  first = start; last = NR
  while (first <= last && line[first] ~ /^[ \t]*$/) first++
  while (last >= first && line[last] ~ /^[ \t]*$/) last--
  for (i = first; i <= last; i++) print line[i]
}
