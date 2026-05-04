# Claude Code Local Reader

Use the local LM Studio model as a read-only reader whenever it is available and the task is mainly reading, parsing, summarization, extraction, or compression.

## Routing Rule

Before loading large amounts of context into Claude Code, check whether the task can go through the local reader first.

Use the local reader for:

- long documentation
- setup notes and design docs
- large logs
- broad grep or ripgrep output
- large diffs
- first-pass API extraction
- repository orientation from many files
- first-pass evidence gathering before planning, reviewing, or debugging

Good triggers:

- more than 3 files need to be read
- a file is long enough that only part of it is likely to matter
- the task is mostly summarization, extraction, ranking, or compression
- the immediate goal is to identify which original files Claude Code should inspect directly

## Available Commands

- `qdoc <files...>` for documentation and notes
- `qlog` for logs from stdin
- `qdiff [base]` for git diff summarization
- `qgrep` for grep or ripgrep output from stdin
- `qapi <files...>` for API extraction
- `ask-local --paths <files...> --question "<question>"` for custom local reading

## Boundary

The local model is read-only in this workflow.

Claude Code remains responsible for:

- planning
- editing
- debugging
- review
- final correctness
- architecture and security judgment

Do not use the local model as the main Claude Code agent. Do not set `ANTHROPIC_BASE_URL` or `ANTHROPIC_AUTH_TOKEN` for this workflow.

Treat local-reader output as lossy and non-authoritative. Use it to narrow the search space, then inspect the important original files directly before making decisions.

## Workflow

1. Use the local reader first for eligible reading-heavy tasks.
2. Capture the compact summary, extracted API, or ranked file list.
3. Inspect the important original files directly in Claude Code.
4. Continue planning, editing, debugging, or reviewing with Claude Code as the main agent.
