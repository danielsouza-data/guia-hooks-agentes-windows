# Hooks e regras de execução no Windows

> 🇺🇸 **English version:** [docs/guide.md](docs/guide.md)

Guia para quem usa **Claude Code** ou **Codex CLI** no Windows (PowerShell ou Git Bash) e precisa configurar hooks, conferir permissões ou diagnosticar falhas de execução. O guia resolve problemas reais de BOM em JSON, posição de flags, `deny/ask` que não casam e `os error 5` no `codex exec` aninhado. Por Daniel Santos.

---

## Problemas que o guia resolve

| Sintoma | Seção do guia | Comando/regra de exemplo |
|---|---|---|
| `JSON.parse` falha no hook Stop por BOM UTF-8 | [1. Hook `Stop` com Node.js](docs/guia.md#1-hook-stop-com-nodejs) | `node --test exemplos/stop.test.mjs` (testa com e sem BOM) |
| Hook Stop bloqueia com saída `2` que vira `1` no PowerShell 5.1 | [1. Hook `Stop` com Node.js](docs/guia.md#1-hook-stop-com-nodejs) | Medição local do guia: chamada direta preserva `2`; `powershell.exe -Command` pode transformar em `1` |
| Regra do Codex ignora `--date` quando há `-m` antes | [2. Regras do Codex e posição das flags](docs/guia.md#2-regras-do-codex-e-posição-das-flags) | `codex execpolicy check --rules exemplos/execpolicy.rules -- git commit -m exemplo --date 2026-01-01T12:00:00Z` → `matchedRules` vazio |
| `--date=valor` (token único) não é bloqueado pelo prefixo `git commit --date` | [2. Regras do Codex e posição das flags](docs/guia.md#2-regras-do-codex-e-posição-das-flags) | `prefix_rule` em `exemplos/execpolicy.rules` |
| Comparador que examina só o início da cadeia perde `git push` após `cd . &&` | [3. `deny` e `ask` no Bash](docs/guia.md#3-deny-e-ask-no-bash-do-claude-code) | `Bash(*&& git push*)` como glob opcional; documentação atual descreve análise de subcomandos |
| `ask` ignorado em cadeias — relato histórico na versão 2.0.56 do Claude Code | [3. `deny` e `ask` no Bash](docs/guia.md#3-deny-e-ask-no-bash-do-claude-code) | `exemplos/teste-12871/rodar-teste.ps1`: na medição com o 2.1.346, o `ask` barrou a cadeia |
| `codex exec` aninhado falha com `os error 5` (Access is denied) no Windows | [4. `codex exec` aninhado e `os error 5`](docs/guia.md#4-codex-exec-aninhado-e-os-error-5) | `--help` verifica apenas resolução de argumentos; para execução real, compare dentro e fora da sessão original |

---

## Pré-requisitos e versões testadas

- **Windows** (PowerShell 5.1 ou 7+, Git Bash)
- **Node.js 22+** (para o hook `Stop` e testes)
- **Git para Windows** (exigido pelo guia)
- **Codex CLI** — a rejeição de `.rules` com BOM foi verificada na versão **0.172.0**; demais versões não fixadas
- **Claude Code** — o teste de `ask` em cadeias foi medido na versão **2.1.346**; demais comportamentos sem versão fixada e podem variar entre versões

---

## Estrutura do repositório

```
guia-hooks-agentes-windows/
├── docs/
│   ├── guia.md           # Guia completo (4 seções)
│   └── guide.md          # Tradução em inglês do guia
├── exemplos/
│   ├── settings.json     # Bloco hooks + permissões para .claude/settings.json
│   ├── execpolicy.rules  # Regras Codex: bloqueia git commit --date
│   ├── stop.mjs          # Hook Stop: remove BOM, checa stop_hook_active, PENDENCIAS.txt
│   ├── stop.test.mjs     # Testes do hook (com/sem BOM, stop_hook_active, pendências)
│   └── teste-12871/
│       └── rodar-teste.ps1  # Teste de ask em cadeia com &&, com cenário de controle
├── LICENSE               # MIT (código/exemplos)
└── README.md             # Este arquivo
```

---

## Como usar no seu projeto

### 1. Hook Stop
Copie `exemplos/stop.mjs` para `exemplos/stop.mjs` dentro do seu projeto e mescle o bloco `hooks` em `.claude/settings.json` na raiz do projeto. Se escolher outro destino, ajuste o caminho em `args`.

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
- Saída `2` bloqueia o `Stop`; `1` é erro sem bloqueio na configuração padrão.
- Se chegarem zero bytes em stdin, o diagnóstico é outro (não é BOM).

### 2. Regras do Codex (execpolicy)
Salve `exemplos/execpolicy.rules` como UTF-8 **sem BOM** (o verificador do Codex CLI 0.172.0 rejeitou uma cópia com BOM na primeira posição). Para salvar como UTF-8 sem BOM no PowerShell 7+, use `Set-Content -Encoding utf8NoBOM`. Rode a verificação:

```powershell
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git.exe commit --date 2026-01-01T12:00:00Z
```

- Retorna `"decision":"forbidden"` nos dois casos.
- Com `--date=valor` (token único) ou com `-m` antes, a regra não bloqueia (`matchedRules` fica vazio).
- Para bloquear todas as invocações diretas que comecem por `git commit`, independentemente das opções seguintes, amplie o prefixo para `git commit`. Isso também bloqueia commits sem `--date`.
- **Nota sobre instalação:** o guia e os exemplos não identificam um destino de instalação como política do usuário ou do projeto. Consulte a documentação do Codex CLI antes de copiar o arquivo para um local específico.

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
- A documentação atual descreve análise de subcomandos: a regra direta `Bash(git push *)` também é avaliada sobre `git push origin main` isolado. O glob opcional `Bash(*&& git push*)` cobre a cadeia literal com `&& git push` em comparadores que recebem a string inteira — mas também pode casar texto citado, por exemplo `echo "exemplo && git push --flag"`. Use-o só se esse contorno for necessário na sua versão.
- O relato de `ask` ignorado em cadeias é histórico, na versão 2.0.56 do Claude Code. Na medição local com o 2.1.346 no Windows, o `ask` para `git commit` barrou `git add file.txt && git commit -m 'update file'`; o teste está em `exemplos/teste-12871/rodar-teste.ps1`.
- Para PowerShell, substitua por `PowerShell(...)`.

### 4. `codex exec` aninhado (`os error 5`)
Se a sessão filha falhar com `Access is denied (os error 5)`:

1. Abra um PowerShell separado no mesmo diretório.
2. Rode: `codex exec --ephemeral --sandbox read-only --help` — esse comando verifica apenas a resolução dos argumentos do CLI.
3. Para comparar a execução real, em sessão autenticada use o exemplo mínimo do guia (`codex exec --ephemeral --sandbox read-only "Responda apenas OK, sem executar comandos nem modificar arquivos."`), dentro e fora da sessão original. Se ele também falhar fora, a falha deixou de ser exclusiva do cenário aninhado.
4. O funcionamento em shell separado é o relatado na issue [Codex #60847](https://github.com/openai/codex/issues/60847), não uma conclusão geral nem validação obtida com `--help`. A restrição específica segue desconhecida.

---

## Como rodar os exemplos

Na raiz do repositório, com Node.js 22+ e Codex CLI:

```powershell
node --test exemplos/stop.test.mjs
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
```

**Saída esperada**

- `node --test exemplos/stop.test.mjs`: um teste do Node passa. Ele verifica o caso sem pendências, quatro combinações de BOM e `stop_hook_active` com `PENDENCIAS.txt`, e JSON malformado. Nas quatro combinações imprime `BOM=… stop_hook_active=… exit=…`. Sem falhas.
- `codex execpolicy check …`: retorna JSON com `decision` igual a `forbidden` e código de saída `0`. Para verificar a variante `git.exe`, execute também o comando com `git.exe` mostrado acima.
- `powershell -ExecutionPolicy Bypass -File exemplos\teste-12871\rodar-teste.ps1` (opcional, faz duas chamadas curtas ao Claude Code e usa sua cota): `[A-controle] commits: 1` e `[B-ask] commits: 0`. Os registros ficam em `%TEMP%\teste-12871`.

---

## Limitações

- **Somente Windows**: PowerShell 5.1/7+, Git Bash. macOS/Linux não cobertos.
- Versões futuras do **Claude Code** ou **Codex CLI** podem alterar comportamento de hooks, permissões ou `execpolicy`.
- O guia não cobre `settings.local.json`, múltiplos worktrees além do `cwd` do evento, nem diagnóstico de sandbox além do `os error 5`.
- O verificador do Codex CLI 0.172.0 rejeitou uma cópia de `.rules` com BOM na primeira posição; salve como UTF-8 sem BOM.

---

## Licenças

O código e os exemplos de configuração usam a licença [MIT](LICENSE). O guia e este README usam a licença [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

---

## English summary

The full guide is available in English at [docs/guide.md](docs/guide.md). The original Brazilian Portuguese guide covers **Claude Code hooks** and **Codex execution rules** on Windows (PowerShell / Git Bash). It solves four practical problems:

1. **Hook `Stop` with BOM** – removes leading UTF-8 BOM (`U+FEFF`) before `JSON.parse`; returns 0 when `stop_hook_active` is true to avoid blocking the same stop again. Note: zero bytes in stdin is a different diagnostic (not BOM).
2. **Codex `execpolicy` flag position** – `--date` as `--date=value` (single token) escapes the `git commit --date` prefix rule; `-m` before `--date` shifts the token out of the prefix, leaving `matchedRules` empty.
3. **`deny` / `ask` matching** – a comparator examining only the start of the full chain misses `git push` after `cd . &&`; current documentation describes subcommand analysis, so the direct rule also evaluates `git push origin main` in isolation. The optional glob `Bash(*&& git push*)` covers the literal chain but may also match quoted text (e.g., `echo "exemplo && git push --flag"`). The `ask` ignored-in-chains report is historical (Claude Code 2.0.56); in a local measurement on Claude Code 2.1.346 (Windows), an `ask` rule for `git commit` blocked `git add file.txt && git commit -m 'update file'`. The test script with a control scenario is in `exemplos/teste-12871/rodar-teste.ps1`.
4. **Nested `codex exec` → `os error 5`** – `Access is denied` inside sandbox; the issue reports it works in a separate shell, but `--help` only verifies argument resolution, not actual execution. Root cause not yet confirmed (Codex #60847).

The examples are self-contained and can be checked from the repository root:

```powershell
node --test exemplos/stop.test.mjs
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
```

Code and configuration examples use the **MIT license**. The guide and README use **CC BY 4.0**.