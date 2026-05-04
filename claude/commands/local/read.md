---
description: Read large docs, logs, diffs, search output, or source files with the local LM Studio reader before Claude Code loads the full context.
allowed-tools: Bash(ask-local *), Bash(qdoc *), Bash(qlog *), Bash(qdiff *), Bash(qgrep *), Bash(qapi *), Bash(curl *), Bash(rg *), Bash(find *)
argument-hint: [files, directories, logs, diff target, symbols, or reading goal]
---

# /local:read

Use the local LM Studio model as a read-only reader and compressor.

User request:
$ARGUMENTS

Rules:

- Use the local reader first when the task is mostly reading, parsing, summarizing, extracting, or compressing.
- Do not edit files.
- Do not make final correctness claims from local-reader output alone.
- Treat local-reader output as lossy and non-authoritative.
- After the local summary, identify the original files Claude Code should inspect directly.

Suggested command choices:

- Docs and notes: `qdoc <files...>`
- API extraction: `qapi <files...>`
- Grep or ripgrep output: `rg "<pattern>" <paths...> | qgrep`
- Diffs: `qdiff main`
- Logs: `<command> 2>&1 | qlog`
- Custom reading: `ask-local --mode general --paths <files...> --question "<question>"`

Workflow:

1. Check local-reader availability:
   `curl -s "${LMSTUDIO_BASE_URL:-http://127.0.0.1:1234/v1}/models" >/dev/null && echo LOCAL_LLM_AVAILABLE || echo LOCAL_LLM_UNAVAILABLE`
2. If unavailable, fall back to normal Claude Code reading.
3. If available, choose the smallest command that fits the reading task.
4. Return:
   - local-reader status
   - compact summary
   - relevant files, symbols, commands, or APIs
   - caveats or missing context
   - original files Claude Code should inspect directly
