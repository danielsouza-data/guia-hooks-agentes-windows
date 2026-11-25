# Hooks e regras de execução no Windows

Guia para quem usa Claude Code ou Codex no Windows e precisa configurar hooks, conferir permissões ou diagnosticar falhas de execução. Por Daniel Santos.

## Índice

1. [Hook Stop com Node.js](docs/guia.md#1-hook-stop-com-nodejs)
2. [Regras do Codex e posição das flags](docs/guia.md#2-regras-do-codex-e-posição-das-flags)
3. [Permissões deny e ask no Bash](docs/guia.md#3-deny-e-ask-no-bash-do-claude-code)
4. [Codex exec aninhado e os error 5](docs/guia.md#4-codex-exec-aninhado-e-os-error-5)

## Como rodar os exemplos

Na raiz do repositório, com Node.js 22 ou mais recente e o Codex CLI, rode os comandos abaixo.

```powershell
node --test exemplos/stop.test.mjs
codex execpolicy check --rules exemplos/execpolicy.rules -- git commit --date 2026-01-01T12:00:00Z
```

O primeiro comando testa o hook com e sem BOM. O segundo confere a regra e retorna `forbidden` sem executar o comando Git.

## Licenças

O código e os exemplos de configuração usam a licença [MIT](LICENSE). O guia e este README usam a licença [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## English summary

This Brazilian Portuguese guide covers Claude Code hooks and Codex execution rules on Windows.

The examples are self-contained and can be checked from the repository root.

Code and configuration examples use the MIT license. The guide and README use CC BY 4.0.
