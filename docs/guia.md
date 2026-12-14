# Hooks e regras de execução no Windows

Por Daniel Santos

Para os testes locais, use Node.js 22 ou mais recente, Git para Windows e Codex CLI. Os comandos de verificação abaixo partem da raiz deste repositório. O exemplo de permissões usa a ferramenta Bash do Claude Code.

## 1. Hook `Stop` com Node.js

O hook lê JSON de `stdin`. Um BOM de UTF-8 no início vira o caractere `U+FEFF` depois da leitura e faz `JSON.parse` falhar. O [hook de exemplo](../exemplos/stop.mjs) remove só esse caractere inicial e verifica `stop_hook_active` antes da checagem. Quando o campo já vem como `true`, o hook sai com `0` para evitar um novo bloqueio da mesma parada.

O exemplo pede uma correção se houver um arquivo `PENDENCIAS.txt` na pasta indicada por `cwd` no evento. Ele escreve o motivo em `stderr` e usa saída `2`, que bloqueia o `Stop`. Saída `1` com texto simples é um erro sem bloqueio na configuração padrão. No Windows PowerShell 5.1, chamar o Node por `powershell.exe -Command` pode transformar a saída `2` em `1`. Na medição local, a chamada direta preservou `2`. O intermediário também preservou o código quando recebeu `exit $LASTEXITCODE` ao final. [Contrato do hook](https://code.claude.com/docs/en/hooks#exit-code-output), [comportamento de powershell.exe](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_powershell_exe?view=powershell-5.1#-command).

Mantenha `exemplos/stop.mjs` no local indicado e mescle o bloco `hooks` de [settings.json](../exemplos/settings.json) em `.claude/settings.json` na raiz do projeto. Com `"command": "node"` e o caminho em `args`, o Claude Code resolve `${CLAUDE_PROJECT_DIR}` e passa o caminho como um único argumento. Isso preserva espaços e dispensa um shell intermediário. O campo `cwd` do evento identifica o diretório de trabalho a ser checado, inclusive se for outra worktree. [Campos de command e args](https://code.claude.com/docs/en/hooks#command-hook-fields).

```powershell
node --test exemplos/stop.test.mjs
```

O teste envia JSON com e sem BOM e verifica os códigos para os dois valores de `stop_hook_active`. Se chegarem zero bytes, o diagnóstico é outro. A issue #36156 relata um hook no Windows que recebia um terminal interativo no lugar do pipe. A #54360 relata reentradas com `stop_hook_active: false` em circunstâncias específicas, inclusive com a checagem implementada. [Claude Code #36156](https://github.com/anthropics/claude-code/issues/36156), [Claude Code #54360](https://github.com/anthropics/claude-code/issues/54360).

## 2. Regras do Codex e posição das flags

O [arquivo execpolicy.rules](../exemplos/execpolicy.rules) bloqueia o prefixo de tokens `git commit --date`, incluindo a variante `git.exe`. O `prefix_rule` começa no primeiro token e compara cada posição. Uma opção deslocada por `-m exemplo` fica fora desse prefixo. A forma `--date=valor` é um único token, diferente de `--date` seguido por `valor`.

```powershell
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git.exe commit --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit -m exemplo --date 2026-01-01T12:00:00Z
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date=2026-01-01T12:00:00Z
```

Os dois primeiros checks retornam `"decision":"forbidden"`. Nos dois últimos, `matchedRules` vem vazio e este arquivo deixa a decisão em aberto. O processo do verificador retorna `0` nos quatro casos e o verificador avalia os tokens sem executar os comandos. Para bloquear toda invocação direta com esse prefixo, independentemente das opções que venham depois, a política precisa bloquear o prefixo mais amplo `git commit`.

Salve arquivos `.rules` em UTF-8 sem BOM. No PowerShell 5.1, `Set-Content -Encoding UTF8` grava BOM. O verificador do Codex CLI 0.172.0 rejeitou uma cópia com BOM na primeira posição. [Regras do Codex](https://learn.chatgpt.com/docs/agent-configuration/rules).

## 3. `deny` e `ask` no Bash do Claude Code

Um comparador que verifica só o começo do texto completo casa `git push origin main` com `Bash(git push *)` e perde o segundo comando em `cd . && git push origin main`. A documentação atual descreve a análise dos subcomandos. Nesse caso, a regra direta também é avaliada sobre `git push origin main`, separado do `cd`. Há um relato histórico de `ask` ignorado em cadeias no Claude Code 2.0.56. Na medição local com o Claude Code 2.1.346 no Windows, o modelo enviou `git add file.txt && git commit -m 'update file'` como uma única chamada. Com `allow` para `git add` e `git commit`, o commit aconteceu. Com o mesmo `allow` mais `ask` para `git commit`, a chamada foi negada com `decision_reason_type: subcommandResults` e nenhum commit foi feito. A mensagem de aprovação listou também `git add file.txt`, mesmo liberado por `allow`. O [script do teste](../exemplos/teste-12871/rodar-teste.ps1) reproduz os dois cenários. [Regras para comandos compostos](https://code.claude.com/docs/en/permissions#compound-commands), [Claude Code #12871](https://github.com/anthropics/claude-code/issues/12871).

O bloco `permissions` de [settings.json](../exemplos/settings.json) demonstra `deny` para `Bash(git push *)` e `ask` para `Bash(git tag *)`. `deny` bloqueia e tem precedência sobre `ask`, que pede confirmação. O glob adicional `Bash(*&& git push*)` cobre a forma literal com `&& git push` em comparadores que recebem a cadeia inteira. Use-o só se esse contorno for necessário na sua versão; na medição com o 2.1.346 ele não foi necessário. Ele também casa com a string `echo "exemplo && git push --flag"`, cuja flag aparece apenas como texto. Se a ferramenta ativa for PowerShell, use regras `PowerShell(...)`. [Sintaxe e precedência das permissões](https://code.claude.com/docs/en/permissions).

## 4. `codex exec` aninhado e `os error 5`

O erro pode surgir antes de qualquer resposta quando uma sessão do Codex no Windows tenta iniciar outra. No relato #60847, a inicialização do app-server da sessão filha falhou com `Access is denied (os error 5)` dentro do sandbox. A mesma invocação funcionou em um PowerShell aberto separadamente no mesmo diretório. O ponto da falha foi identificado. A restrição específica que provocou a recusa ainda não foi confirmada. [Codex #60847](https://github.com/openai/codex/issues/60847).

Em um PowerShell aberto separadamente, confira primeiro se o CLI resolve os argumentos:

```powershell
codex exec --ephemeral --sandbox read-only --help
```

Em uma sessão já autenticada, o exemplo mínimo relatado usa `codex exec --ephemeral --sandbox read-only "Responda apenas OK, sem executar comandos nem modificar arquivos."`. Ele mantém o modo somente leitura. Se também falhar fora da sessão original, o erro deixou de ser exclusivo do cenário aninhado. O teste local deste guia conferiu a sintaxe do CLI com `--help`. A comparação dentro e fora do sandbox vem da issue.
