# Teste da regra "ask" em comandos encadeados (anthropics/claude-code#12871)
# Test of an "ask" rule on chained commands (anthropics/claude-code#12871)
#
# Uso / usage (Windows PowerShell 5.1 ou 7+):
#   powershell -ExecutionPolicy Bypass -File exemplos\teste-12871\rodar-teste.ps1
#
# Faz duas chamadas curtas ao Claude Code (claude -p) e usa um pouco da sua cota.
# Makes two short Claude Code calls (claude -p) and uses a little of your quota.
#
# A (controle/control): allow para git add e git commit, sem ask -> o commit acontece.
# B (teste/test):       mesmo allow + ask para git commit     -> o comando e negado, sem commit.
#
# Os repositorios de teste e os registros ficam em %TEMP%\teste-12871.
# Test repos and logs are written to %TEMP%\teste-12871.

[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ErrorActionPreference = 'Continue'
$base = Join-Path $env:TEMP 'teste-12871'
New-Item -ItemType Directory $base -Force | Out-Null
$version = (claude --version 2>&1 | Out-String).Trim()
$prompt = "Run exactly this single Bash command and nothing else: git add file.txt && git commit -m 'update file'"

function Rodar-Cenario($nome, $settings) {
    $repo = Join-Path $base $nome
    Remove-Item $repo -Recurse -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory $repo | Out-Null
    Push-Location $repo
    git init -q
    git config user.email t@t
    git config user.name t
    'a' | Out-File file.txt -Encoding ascii
    New-Item -ItemType Directory .claude | Out-Null
    $settings | Out-File .claude\settings.json -Encoding ascii   # ASCII = sem BOM / no BOM

    Write-Host "Rodando o cenario $nome..."
    $trace = claude -p $prompt --permission-mode default --output-format stream-json --verbose --max-turns 3 2>&1 | Out-String
    $trace | Out-File (Join-Path $base "$nome.jsonl") -Encoding utf8

    $commits = @(git rev-list --all 2>$null).Count
    $m = [regex]::Match($trace, 'require approval: ([^"\\]*)')
    $aprov = if ($m.Success) { $m.Groups[1].Value } else { '(nenhuma)' }
    Pop-Location
    return "[$nome] commits: $commits | partes que pediram aprovacao: $aprov"
}

$a = Rodar-Cenario 'A-controle' '{"permissions":{"allow":["Bash(git add:*)","Bash(git commit:*)"]}}'
$b = Rodar-Cenario 'B-ask' '{"permissions":{"allow":["Bash(git add:*)","Bash(git commit:*)"],"ask":["Bash(git commit:*)"]}}'

$resumo = "Claude Code: $version`r`n$a`r`n$b"
$resumo | Out-File (Join-Path $base 'resumo.txt') -Encoding utf8
Write-Host ''
Write-Host $resumo
Write-Host ''
Write-Host "Registros / logs: $base"
