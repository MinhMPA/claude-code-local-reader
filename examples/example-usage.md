# Example Usage

## Run the post-install suite

```bash
./tests/post-install.sh
```

## Smoke-test the installed command

```bash
ask-local --question "Reply with exactly: local reader online" --max-tokens 512
qdoc README.md docs/design.md
```

## Smoke-test from the source tree

```bash
scripts/ask-local --question "Reply with exactly: local reader online" --max-tokens 512
qapi scripts/ask-local
```

## Summarize docs before editing

```bash
qdoc README.md docs/design.md docs/security.md
```

## Compress a failing log

```bash
make test 2>&1 | qlog
```

## Review a large diff before direct inspection

```bash
qdiff main
```

## Rank noisy search results

```bash
rg "LMSTUDIO_|ask-local|qdoc|qdiff" . | qgrep
```

## Extract a script API

```bash
qapi scripts/ask-local
```

## Ask a custom read question

```bash
ask-local \
  --mode general \
  --paths README.md docs/design.md install.sh \
  --question "What should Claude Code know before changing installation behavior?"
```

## Intended interpretation

Use these commands to narrow the search space. Then open the important original files directly in Claude Code and do the real coding work there.
