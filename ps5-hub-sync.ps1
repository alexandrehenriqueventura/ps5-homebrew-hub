<#
.SYNOPSIS
  PS5 Homebrew Hub — Sincronizador de Pacotes para Windows
.DESCRIPTION
  Cria a pasta PS5-Homebrew dentro da pasta Downloads do sistema,
  compara as versões e arquivos locais com os repositórios oficiais no GitHub
  e baixa automaticamente apenas o que estiver faltando ou desatualizado.
#>

$ErrorActionPreference = 'Stop'

# Garante TLS 1.2 no Windows PowerShell 5.1 (exigido pelo GitHub)
try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

function Get-DownloadsFolder {
  try {
    $shell = New-Object -ComObject Shell.Application
    $path = $shell.NameSpace('shell:Downloads').Self.Path
    if ($path -and (Test-Path $path)) { return $path }
  } catch {}
  return (Join-Path $HOME 'Downloads')
}

$DownloadsRoot = Get-DownloadsFolder
$BaseDir = Join-Path $DownloadsRoot 'PS5-Homebrew'

if (-not (Test-Path $BaseDir)) {
  New-Item -ItemType Directory -Path $BaseDir -Force | Out-Null
}

$Repos = @(
  @{ Id = 'ProsperoMgr';     Owner = 'notmaj0r';    Repo = 'ProsperoMgr' },
  @{ Id = 'kstuff-ng';       Owner = 'EchoStretch'; Repo = 'kstuff-ng' },
  @{ Id = 'kstuff';          Owner = 'EchoStretch'; Repo = 'kstuff' },
  @{ Id = 'nexHEN';          Owner = 'ItsJokerZz';  Repo = 'nexHEN' },
  @{ Id = 'PayloadManager';  Owner = 'itsPLK';      Repo = 'ps5-payload-manager' },
  @{ Id = 'ShadowMountPlus'; Owner = 'drakmor';     Repo = 'ShadowMountPlus' }
)

$Headers = @{
  'User-Agent' = 'PS5-Homebrew-Hub-Sync/1.0'
  'Accept'     = 'application/vnd.github+json'
}

function Invoke-GitHubApi {
  param([string]$Url)
  try {
    return Invoke-RestMethod -Uri $Url -Headers $Headers -Method Get -TimeoutSec 15
  } catch {
    $statusCode = $null
    if ($_.Exception.Response) {
      $statusCode = [int]$_.Exception.Response.StatusCode
    }
    if ($statusCode -eq 404) { return $null }
    if ($statusCode -eq 403 -or $statusCode -eq 429) {
      throw 'Limite da API do GitHub atingido (60 req/h). Tente novamente mais tarde.'
    }
    throw $_
  }
}

function Get-LatestPackageInfo {
  param($Item)
  $base = "https://api.github.com/repos/$($Item.Owner)/$($Item.Repo)"

  $rel = Invoke-GitHubApi "$base/releases/latest"
  if (-not $rel) {
    $list = Invoke-GitHubApi "$base/releases?per_page=1"
    if ($list -and $list.Count -gt 0) {
      $rel = $list[0]
    }
  }

  if ($rel) {
    $assets = @()
    if ($rel.assets) {
      foreach ($a in $rel.assets) {
        if ($a.browser_download_url -match '^https://github\.com/') {
          $assets += @{
            name = [string]$a.name
            url  = [string]$a.browser_download_url
            size = [long]$a.size
          }
        }
      }
    }
    $ver = if ($rel.tag_name) { [string]$rel.tag_name } else { [string]$rel.name }
    return @{
      Kind    = if ($rel.prerelease) { 'Pre-release' } else { 'Release' }
      Version = $ver
      Url     = [string]$rel.html_url
      Assets  = $assets
    }
  }

  $commits = Invoke-GitHubApi "$base/commits?per_page=1"
  if ($commits -and $commits.Count -gt 0) {
    $c = $commits[0]
    return @{
      Kind    = 'Commit'
      Version = ([string]$c.sha).Substring(0, [Math]::Min(7, ([string]$c.sha).Length))
      Url     = [string]$c.html_url
      Assets  = @()
    }
  }

  throw "Nenhuma release ou commit encontrado para $($Item.Owner)/$($Item.Repo)."
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  PS5 Homebrew Hub - Sincronizador de Pacotes (GitHub)' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "Pasta de destino: $BaseDir`n" -ForegroundColor Gray

$UpdatedCount = 0
$UpToDateCount = 0
$ErrorCount = 0

foreach ($item in $Repos) {
  $pkgDir = Join-Path $BaseDir $item.Id
  if (-not (Test-Path $pkgDir)) {
    New-Item -ItemType Directory -Path $pkgDir -Force | Out-Null
  }

  $metaPath = Join-Path $pkgDir '.version.json'
  $localMeta = $null
  if (Test-Path $metaPath) {
    try {
      $localMeta = Get-Content $metaPath -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
      $localMeta = $null
    }
  }

  try {
    $remote = Get-LatestPackageInfo -Item $item
    $localVersion = if ($localMeta -and $localMeta.version) { [string]$localMeta.version } else { 'nenhuma' }

    # Verifica se versão bate e se todos os arquivos existem com o mesmo tamanho
    $allFilesMatch = $true
    if ($localVersion -ne $remote.Version) {
      $allFilesMatch = $false
    } elseif ($remote.Assets.Count -gt 0) {
      foreach ($asset in $remote.Assets) {
        $destFile = Join-Path $pkgDir $asset.name
        if (-not (Test-Path $destFile)) {
          $allFilesMatch = $false
          break
        }
        $localSize = (Get-Item $destFile).Length
        if ($asset.size -gt 0 -and $localSize -ne $asset.size) {
          $allFilesMatch = $false
          break
        }
      }
    }

    if ($allFilesMatch) {
      Write-Host "[EM DIA]      $($item.Id) ($($remote.Version))" -ForegroundColor Green
      $UpToDateCount++
      continue
    }

    Write-Host "[ATUALIZAR]   $($item.Id): local=$localVersion -> remoto=$($remote.Version) ($($remote.Kind))" -ForegroundColor Yellow

    if ($remote.Assets.Count -eq 0) {
      Write-Host "              Sem anexos binarios na release. Acesse: $($remote.Url)" -ForegroundColor DarkYellow
    } else {
      foreach ($asset in $remote.Assets) {
        $destFile = Join-Path $pkgDir $asset.name
        Write-Host "              Baixando $($asset.name)..." -ForegroundColor Cyan
        Invoke-WebRequest -Uri $asset.url -OutFile $destFile -Headers @{ 'User-Agent' = 'PS5-Homebrew-Hub-Sync/1.0' } -UseBasicParsing
      }
    }

    $newMeta = @{
      id        = $item.Id
      repo      = "$($item.Owner)/$($item.Repo)"
      version   = $remote.Version
      kind      = $remote.Kind
      url       = $remote.Url
      updatedAt = (Get-Date).ToString('o')
      assets    = $remote.Assets
    }
    $newMeta | ConvertTo-Json -Depth 4 | Set-Content -Path $metaPath -Encoding UTF8

    Write-Host "              Concluido em: $pkgDir" -ForegroundColor Green
    $UpdatedCount++
  } catch {
    Write-Host "[ERRO]        $($item.Id): $($_.Exception.Message)" -ForegroundColor Red
    $ErrorCount++
  }
}

Write-Host "`n------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "Resumo: $UpToDateCount em dia | $UpdatedCount atualizado(s) | $ErrorCount erro(s)" -ForegroundColor White
Write-Host "Pasta:  $BaseDir" -ForegroundColor Gray
Write-Host '------------------------------------------------------------' -ForegroundColor DarkGray
Read-Host 'Pressione Enter para fechar'
