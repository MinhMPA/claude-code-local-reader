# Troubleshooting

## First step after installation

If the install finished but the commands do not seem to work, run:

```bash
./tests/post-install.sh
```

It checks the installed commands, PATH, Python dependency, LM Studio reachability, and core wrapper flows.

## `ask-local` says `set LMSTUDIO_MODEL`

Run:

```bash
curl http://127.0.0.1:1234/v1/models
export LMSTUDIO_MODEL="<your-model-id>"
```

Use the exact id reported by LM Studio.

## LM Studio is not reachable

Check:

```bash
curl http://127.0.0.1:1234/v1/models
```

If that fails, LM Studio is not serving the OpenAI-compatible API yet. Start the server and retry.

## `ModuleNotFoundError: openai`

Install the Python client for the same `python` on your PATH:

```bash
python -m pip install -r requirements.txt
```

## Wrapper commands are not found

Make sure `~/.local/bin` is on your PATH:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

Then restart your shell or source your shell profile.

## `/local:read` is missing in Claude Code

Install the slash command to `~/.claude/commands/local/read.md` and restart Claude Code.

## The local summary is too shallow

- Pass fewer files at once.
- Ask a narrower question.
- Inspect the original files directly after the first summary.

This tool is intentionally a reader, not a final judge.

## Confused about `ANTHROPIC_BASE_URL`

Do not set `ANTHROPIC_BASE_URL` or `ANTHROPIC_AUTH_TOKEN` for this workflow. Those variables are for a different setup where a local model replaces Claude Code's main agent. This repo does not do that.
