# Hooks e regras de execução no Windows

Guia para quem usa **Claude Code** ou **Codex CLI** no Windows (PowerShell ou Git Bash) e precisa configurar hooks, conferir permissões ou diagnosticar falhas de execução. O guia resolve problemas reais de BOM em JSON, posição de flags, `deny/ask` que não casam e `os error 5` no `codex exec` aninhado. Por Daniel Santos.

---

## Problemas que o guia resolve

| Sintoma | Seção do guia | Comando/regra de exemplo |
|---|---|---|
| `JSON.parse` falha no hook Stop por BOM UTF-8 | [1. Hook `Stop` com Node.js](docs/guia.md#1-hook-stop-com-nodejs) | `node exemplos/stop.mjs` (remove `U+FEFF` inicial) |
| Hook Stop bloqueia com saída `2` que vira `1` no PowerShell 5.1 | [1. Hook `Stop` com Node.js](docs/guia.md#1-hook-stop-com-nodejs) | `node --test exemplos/stop.test.mjs` |
| Regra do Codex ignora `--date` quando há `-m` antes | [2. Regras do Codex e posição das flags](docs/guia.md#2-regras-do-codex-e-posição-das-flags) | `codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date …` |
| `--date=valor` (token único) não é bloqueado pelo prefixo `git commit --date` | [2. Regras do Codex e posição das flags](docs/guia.md#2-regras-do-codex-e-posição-das-flags) | `prefix_rule` em `exemplos/execpolicy.rules` |
| `deny` para `Bash(git push *)` não pega `cd . && git push origin main` | [3. `deny` e `ask` no Bash](docs/guia.md#3-deny-e-ask-no-bash-do-claude-code) | `Bash(*&& git push*)` como glob adicional |
| `ask` ignorado em cadeias históricas do Claude Code | [3. `deny` e `ask` no Bash](docs/guia.md#3-deny-e-ask-no-bash-do-claude-code) | Regra direta também avalia `git push` isolado |
| `codex exec` aninhado falha com `os error 5` (Access is denied) no Windows | [4. `codex exec` aninhado e `os error 5`](docs/guia.md#4-codex-exec-aninhado-e-os-error-5) | Teste fora da sessão: `codex exec --ephemeral --sandbox read-only --help` |

---

## Pré-requisitos e versões testadas

- **Windows** (PowerShell 5.1 ou 7+, Git Bash)
- **Node.js 22+** (para o hook `Stop` e testes)
- **Codex CLI** (testado com 0.172.0; versões futuras não fixadas)
- **Claude Code** (versão não fixada; comportamento de hooks e permissões pode variar entre versões)

---

## Estrutura do repositório

```
guia-hooks-agentes-windows/
├── docs/
│   └── guia.md           # Guia completo (4 seções)
├── exemplos/
│   ├── settings.json     # Bloco hooks + permissões para .claude/settings.json
│   ├── execpolicy.rules  # Regras Codex: bloqueia git commit --date
│   ├── stop.mjs          # Hook Stop: remove BOM, checa stop_hook_active, PENDENCIAS.txt
│   └── stop.test.mjs     # Testes do hook (com/sem BOM, stop_hook_active, pendências)
├── LICENSE               # MIT (código/exemplos)
└── README.md             # Este arquivo
```

---

## Como usar no seu projeto

### 1. Hook Stop
Copie `exemplos/stop.mjs` para a raiz do seu projeto (ou ajuste o caminho em `args`). No `.claude/settings.json` do projeto (ou global), mescle o bloco `hooks`:

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "node",
            "args": ["${CLAUDE_PROJECT_DIR}/exemplos/stop.mjs"]
          }
        ]
      }
    ]
  }
}
```

- `${CLAUDE_PROJECT_DIR}` é resolvido pelo Claude Code automaticamente.
- O hook recebe `cwd` do evento; use-o para localizar `PENDENCIAS.txt`.
- Saída `2` bloqueia o `Stop`; `1` é erro sem bloqueio.

### 2. Regras do Codex (execpolicy)
Salve `exemplos/execpolicy.rules` como UTF-8 **sem BOM** (`Set-Content -Encoding utf8NoBOM` no PowerShell 7+). Rode a verificação:

```powershell
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git.exe commit --date 2026-01-01T12:00:00Z
```

- Retorna `"decision":"forbidden"` nos dois casos.
- Com `--date=valor` (token único) ou com `-m` antes, a regra não bloqueia.
- Para bloquear todo `git commit --date` independentemente de opções, amplie o prefixo para `git commit`.

### 3. Permissões `deny` / `ask` no Bash
No mesmo `.claude/settings.json`, adicione o bloco `permissions`:

```json
{
  "permissions": {
    "deny": [
      "Bash(git push *)",
      "Bash(*&& git push*)"
    ],
    "ask": [
      "Bash(git tag *)"
    ]
  }
}
```

- `deny` bloqueia e tem precedência sobre `ask`.
- `Bash(*&& git push*)` cobre a cadeia literal com `&& git push` (use só se necessário na sua versão).
- Para PowerShell, substitua por `PowerShell(...)`.

### 4. `codex exec` aninhado (`os error 5`)
Se a sessão filha falhar com `Access is denied (os error 5)`:

1. Abra um PowerShell separado no mesmo diretório.
2. Rode: `codex exec --ephemeral --sandbox read-only --help`
3. Se funcionar, o erro é exclusivo do cenário aninhado. A restrição exata ainda não está confirmada (issue [Codex #60847](https://github.com/openai/codex/issues/60847)).

---

## Como rodar os exemplos

Na raiz do repositório, com Node.js 22+ e Codex CLI:

```powershell
node --test exemplos/stop.test.mjs
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
```

**Saída esperada**

- `node --test exemplos/stop.test.mjs` → 4 cenários passam (BOM sim/não × stop_hook_active sim/não) + JSON malformado. Sem falhas.
- `codex execpolicy check …` → duas linhas com `"decision":"forbidden"`, código de saída `0`.

---

## Limitações

- **Windows only**: PowerShell 5.1/7+, Git Bash. macOS/Linux não cobertos.
- Versões futuras do **Claude Code** ou **Codex CLI** podem alterar comportamento de hooks, permissões ou `execpolicy`.
- O guia não cobre `settings.local.json`, múltiplos worktrees além do `cwd` do evento, nem diagnóstico de sandbox além do `os error 5`.
- BOM em arquivos `.rules` faz o Codex rejeitar o arquivo; salve como UTF-8 sem BOM.

---

## Licenças

O código e os exemplos de configuração usam a licença [MIT](LICENSE). O guia e este README usam a licença [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

---

## English summary

This Brazilian Portuguese guide covers **Claude Code hooks** and **Codex execution rules** on Windows (PowerShell / Git Bash). It solves four practical problems:

1. **Hook `Stop` with BOM** – removes leading UTF-8 BOM (`U+FEFF`) before `JSON.parse`; avoids re-entrancy via `stop_hook_active`.
2. **Codex `execpolicy` flag position** – `--date` as `--date=value` (single token) escapes the `git commit --date` prefix rule; `-m` before `--date` shifts the token out of the prefix.
3. **`deny` / `ask` matching** – `Bash(git push *)` misses `cd . && git push origin main`; extra glob `Bash(*&& git push*)` covers the literal chain.
4. **Nested `codex exec` → `os error 5`** – `Access is denied` inside sandbox; works in a separate shell. Root cause not yet confirmed (Codex #60847).

The examples are self-contained and can be checked from the repository root:

```powershell
node --test exemplos/stop.test.mjs
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
```

Code and configuration examples use the **MIT license**. The guide and README use **CC BY 4.0**.