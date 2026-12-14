# Hooks and execution rules on Windows

By Daniel Santos

*English translation of [guia.md](guia.md). File and folder names (`exemplos/`, `PENDENCIAS.txt`) and the hook's error messages are kept in Portuguese so the commands match the repository exactly.*

For the local tests, use Node.js 22 or later, Git for Windows and Codex CLI. The verification commands below run from the root of this repository. The permissions example uses Claude Code's Bash tool.

## 1. `Stop` hook with Node.js

The hook reads JSON from `stdin`. A UTF-8 BOM at the start becomes the character `U+FEFF` after reading and makes `JSON.parse` fail. The [example hook](../exemplos/stop.mjs) removes only that leading character and checks `stop_hook_active` before running its check. When the field is already `true`, the hook exits with `0` so it doesn't block the same stop again.

The example asks for a fix if there is a `PENDENCIAS.txt` file ("pending items") in the folder given by the event's `cwd`. It writes the reason to `stderr` and exits with `2`, which blocks the `Stop`. Exit code `1` with plain text is a non-blocking error in the default configuration. In Windows PowerShell 5.1, calling Node through `powershell.exe -Command` can turn exit code `2` into `1`. In local measurement, a direct call preserved `2`. The intermediate shell also preserved the code when it ended with `exit $LASTEXITCODE`. [Hook contract](https://code.claude.com/docs/en/hooks#exit-code-output), [powershell.exe behavior](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_powershell_exe?view=powershell-5.1#-command).

Keep `exemplos/stop.mjs` where it is and merge the `hooks` block from [settings.json](../exemplos/settings.json) into `.claude/settings.json` at the project root. With `"command": "node"` and the path in `args`, Claude Code resolves `${CLAUDE_PROJECT_DIR}` and passes the path as a single argument. This keeps spaces intact and avoids an intermediate shell. The event's `cwd` field identifies the working directory to check, even when it is another worktree. [command and args fields](https://code.claude.com/docs/en/hooks#command-hook-fields).

```powershell
node --test exemplos/stop.test.mjs
```

The test sends JSON with and without a BOM and checks the exit codes for both values of `stop_hook_active`. If zero bytes arrive, the diagnosis is different. Issue #36156 reports a hook on Windows that received an interactive terminal instead of the pipe. Issue #54360 reports re-entries with `stop_hook_active: false` under specific circumstances, even with the check in place. [Claude Code #36156](https://github.com/anthropics/claude-code/issues/36156), [Claude Code #54360](https://github.com/anthropics/claude-code/issues/54360).

## 2. Codex rules and flag position

The [execpolicy.rules file](../exemplos/execpolicy.rules) blocks the token prefix `git commit --date`, including the `git.exe` variant. A `prefix_rule` starts at the first token and compares each position. An option shifted by `-m exemplo` falls outside that prefix. The form `--date=value` is a single token, different from `--date` followed by `value`.

```powershell
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git.exe commit --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit -m exemplo --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date=2026-01-01T12:00:00Z
```

The first two checks return `"decision":"forbidden"`. In the last two, `matchedRules` is empty and this file leaves the decision open. The checker process returns `0` in all four cases, and the checker evaluates the tokens without running the commands. To block every direct invocation with this prefix, whatever options follow, the policy has to block the broader prefix `git commit`.

Save `.rules` files as UTF-8 without a BOM. In PowerShell 5.1, `Set-Content -Encoding UTF8` writes a BOM. The Codex CLI 0.172.0 checker rejected a copy with a BOM in the first position. [Codex rules](https://learn.chatgpt.com/docs/agent-configuration/rules).

## 3. `deny` and `ask` in Claude Code's Bash tool

A matcher that checks only the start of the full text matches `git push origin main` with `Bash(git push *)` and misses the second command in `cd . && git push origin main`. The current documentation describes subcommand analysis. In that case, the direct rule is also evaluated against `git push origin main`, separately from the `cd`. There is a historical report of `ask` being ignored in chains in Claude Code 2.0.56. In local measurement with Claude Code 2.1.346 on Windows, the model sent `git add file.txt && git commit -m 'update file'` as a single call. With `allow` for `git add` and `git commit`, the commit went through. With the same `allow` plus `ask` for `git commit`, the call was denied with `decision_reason_type: subcommandResults` and no commit was made. The approval message also listed `git add file.txt`, even though `allow` covered it. The [test script](../exemplos/teste-12871/rodar-teste.ps1) reproduces both scenarios. [Rules for compound commands](https://code.claude.com/docs/en/permissions#compound-commands), [Claude Code #12871](https://github.com/anthropics/claude-code/issues/12871).

The `permissions` block in [settings.json](../exemplos/settings.json) shows `deny` for `Bash(git push *)` and `ask` for `Bash(git tag *)`. `deny` blocks and takes precedence over `ask`, which asks for confirmation. The extra glob `Bash(*&& git push*)` covers the literal form with `&& git push` in matchers that receive the whole chain. Use it only if your version needs this workaround; in the 2.1.346 measurement it was not needed. It also matches the string `echo "exemplo && git push --flag"`, where the flag appears only as text. If the active tool is PowerShell, use `PowerShell(...)` rules. [Permission syntax and precedence](https://code.claude.com/docs/en/permissions).

## 4. Nested `codex exec` and `os error 5`

The error can appear before any response when a Codex session on Windows tries to start another one. In report #60847, the child session's app-server failed to start with `Access is denied (os error 5)` inside the sandbox. The same invocation worked in a PowerShell window opened separately in the same directory. The point of failure was identified. The specific restriction that caused the refusal has not been confirmed yet. [Codex #60847](https://github.com/openai/codex/issues/60847).

In a separately opened PowerShell window, first check that the CLI resolves the arguments:

```powershell
codex exec --ephemeral --sandbox read-only --help
```

In an already authenticated session, the minimal example from the report uses `codex exec --ephemeral --sandbox read-only "Responda apenas OK, sem executar comandos nem modificar arquivos."` ("Reply only OK, without running commands or modifying files."). It stays in read-only mode. If it also fails outside the original session, the error is no longer specific to the nested scenario. This guide's local test checked the CLI syntax with `--help`. The comparison inside and outside the sandbox comes from the issue.
