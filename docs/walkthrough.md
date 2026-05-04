# Walkthrough

This is the normal v1 workflow.

## 1. Start the local reader

In LM Studio:

1. Load a chat-capable model.
2. Start the OpenAI-compatible server.
3. Confirm the model id with:

```bash
curl http://127.0.0.1:1234/v1/models
```

4. Export the environment:

```bash
export LMSTUDIO_BASE_URL="http://127.0.0.1:1234/v1"
export LMSTUDIO_MODEL="<your-model-id>"
```

## 2. Install the commands

```bash
python -m pip install -r requirements.txt
./install.sh
```

The installer places the wrappers in `~/.local/bin` and can append the Claude Code instruction block plus install `/local:read`.

Run the post-install verification suite:

```bash
./tests/post-install.sh
```

Smoke-test the installed command:

```bash
ask-local --question "Reply with exactly: local reader online" --max-tokens 512
qdoc README.md docs/design.md
```

For source-tree developer testing before installation:

```bash
scripts/ask-local --question "Reply with exactly: local reader online" --max-tokens 512
qapi scripts/ask-local
```

## 3. Use the reader for large context

Examples:

```bash
qdoc README.md docs/design.md
tail -n 300 build.log | qlog
qdiff main
rg "timeout|retry|backoff" . | qgrep
qapi scripts/ask-local
```

## 4. Let Claude Code do the real work

The local output is only a compressed first pass. After it points to the relevant files, Claude Code should inspect those original files directly and then handle planning, editing, debugging, and review.

## 5. Use `/local:read` when convenient

Once installed, `/local:read` gives Claude Code a standard path for kicking off local reading before it spends main-context budget on large inputs.
