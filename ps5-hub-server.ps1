<#
.SYNOPSIS
  PS5 Homebrew Hub — Servidor Local (http://localhost:8765)
.DESCRIPTION
  Serve o painel HTML localmente e expõe POST /api/sync para verificar atualizações
  no GitHub e baixar arquivos novos direto para Downloads\PS5-Homebrew\.
#>

$ErrorActionPreference = 'Stop'

try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {}

$HtmlPath = Join-Path $PSScriptRoot 'PS5 Homebrew Hub — Central de Serviços.html'
if (-not (Test-Path $HtmlPath)) {
  Write-Host "Erro: arquivo HTML não encontrado em $HtmlPath" -ForegroundColor Red
  exit 1
}

function Get-DownloadsFolder {
  try {
    $shell = New-Object -ComObject Shell.Application
    $path = $shell.NameSpace('shell:Downloads').Self.Path
    if ($path -and (Test-Path $path)) { return $path }
  } catch {}
  return (Join-Path $HOME 'Downloads')
}

$Repos = @(
  @{ Id = 'prosperomgr';     Folder = 'ProsperoMgr';     Owner = 'notmaj0r';    Repo = 'ProsperoMgr' },
  @{ Id = 'kstuff-ng';       Folder = 'kstuff-ng';       Owner = 'EchoStretch'; Repo = 'kstuff-ng' },
  @{ Id = 'kstuff';          Folder = 'kstuff';          Owner = 'EchoStretch'; Repo = 'kstuff' },
  @{ Id = 'nexhen';          Folder = 'nexHEN';          Owner = 'ItsJokerZz';  Repo = 'nexHEN' },
  @{ Id = 'pldmgr';          Folder = 'PayloadManager';  Owner = 'itsPLK';      Repo = 'ps5-payload-manager' },
  @{ Id = 'shadowmountplus'; Folder = 'ShadowMountPlus'; Owner = 'drakmor';     Repo = 'ShadowMountPlus' }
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
      throw 'Limite da API do GitHub atingido (60 req/h).'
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
    if ($list -and $list.Count -gt 0) { $rel = $list[0] }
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
    $pubDate = if ($rel.published_at) { [string]$rel.published_at } else { [string]$rel.created_at }
    return @{
      Kind    = if ($rel.prerelease) { 'Pre-release' } else { 'Release' }
      Version = $ver
      Date    = $pubDate
      Url     = [string]$rel.html_url
      Assets  = $assets
    }
  }

  $commits = Invoke-GitHubApi "$base/commits?per_page=1"
  if ($commits -and $commits.Count -gt 0) {
    $c = $commits[0]
    $cDate = if ($c.commit -and $c.commit.committer -and $c.commit.committer.date) { [string]$c.commit.committer.date } else { $null }
    return @{
      Kind    = 'Commit'
      Version = ([string]$c.sha).Substring(0, [Math]::Min(7, ([string]$c.sha).Length))
      Date    = $cDate
      Url     = [string]$c.html_url
      Assets  = @()
    }
  }

  throw "Nenhuma release ou commit encontrado para $($Item.Owner)/$($Item.Repo)."
}

function Invoke-SyncPackages {
  $baseDir = Join-Path (Get-DownloadsFolder) 'PS5-Homebrew'
  if (-not (Test-Path $baseDir)) {
    New-Item -ItemType Directory -Path $baseDir -Force | Out-Null
  }

  $updated = 0
  $upToDate = 0
  $errors = 0
  $results = @()

  foreach ($item in $Repos) {
    $pkgDir = Join-Path $baseDir $item.Folder
    if (-not (Test-Path $pkgDir)) {
      New-Item -ItemType Directory -Path $pkgDir -Force | Out-Null
    }

    $metaPath = Join-Path $pkgDir '.version.json'
    $localMeta = $null
    if (Test-Path $metaPath) {
      try { $localMeta = Get-Content $metaPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $localMeta = $null }
    }

    try {
      $remote = Get-LatestPackageInfo -Item $item
      $localVersion = if ($localMeta -and $localMeta.version) { [string]$localMeta.version } else { '' }

      $allFilesMatch = $true
      if ($localVersion -ne $remote.Version) {
        $allFilesMatch = $false
      } elseif ($remote.Assets.Count -gt 0) {
        foreach ($asset in $remote.Assets) {
          $destFile = Join-Path $pkgDir $asset.name
          if (-not (Test-Path $destFile)) { $allFilesMatch = $false; break }
          $localSize = (Get-Item $destFile).Length
          if ($asset.size -gt 0 -and $localSize -ne $asset.size) { $allFilesMatch = $false; break }
        }
      }

      if ($allFilesMatch) {
        Write-Host "[EM DIA]    $($item.Folder) ($($remote.Version))" -ForegroundColor Green
        $upToDate++
        $results += @{
          id      = $item.Id
          status  = 'up_to_date'
          kind    = $remote.Kind
          version = $remote.Version
          date    = $remote.Date
          url     = $remote.Url
          assets  = $remote.Assets
        }
        continue
      }

      Write-Host "[ATUALIZAR] $($item.Folder): $($remote.Version)" -ForegroundColor Yellow
      foreach ($asset in $remote.Assets) {
        $destFile = Join-Path $pkgDir $asset.name
        Write-Host "            Baixando $($asset.name)..." -ForegroundColor Cyan
        Invoke-WebRequest -Uri $asset.url -OutFile $destFile -Headers @{ 'User-Agent' = 'PS5-Homebrew-Hub-Sync/1.0' } -UseBasicParsing
      }

      $newMeta = @{
        id        = $item.Folder
        repo      = "$($item.Owner)/$($item.Repo)"
        version   = $remote.Version
        kind      = $remote.Kind
        url       = $remote.Url
        updatedAt = (Get-Date).ToString('o')
        assets    = $remote.Assets
      }
      $newMeta | ConvertTo-Json -Depth 4 | Set-Content -Path $metaPath -Encoding UTF8

      $updated++
      $results += @{
        id      = $item.Id
        status  = 'updated'
        kind    = $remote.Kind
        version = $remote.Version
        date    = $remote.Date
        url     = $remote.Url
        assets  = $remote.Assets
      }
    } catch {
      Write-Host "[ERRO]      $($item.Folder): $($_.Exception.Message)" -ForegroundColor Red
      $errors++
      $results += @{
        id      = $item.Id
        status  = 'error'
        message = $_.Exception.Message
      }
    }
  }

  return @{
    ok      = $true
    baseDir = $baseDir
    summary = @{
      updated  = $updated
      upToDate = $upToDate
      errors   = $errors
    }
    results = $results
  }
}

$listener = $null
$listenUrl = $null
foreach ($port in 8765..8775) {
  $candidate = "http://localhost:$port/"
  $tryListener = New-Object System.Net.HttpListener
  $tryListener.Prefixes.Add($candidate)
  try {
    $tryListener.Start()
    $listener = $tryListener
    $listenUrl = $candidate
    break
  } catch {
    $tryListener.Close()
  }
}

if (-not $listener) {
  Write-Host 'Erro: não foi possível abrir nenhuma porta local (8765-8775).' -ForegroundColor Red
  exit 1
}

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "  PS5 Homebrew Hub rodando em: $listenUrl" -ForegroundColor Cyan
Write-Host '  Mantenha esta janela aberta para usar "Sincronizar Pastas".' -ForegroundColor Gray
Write-Host '  Pressione Ctrl+C para encerrar.' -ForegroundColor DarkGray
Write-Host '============================================================' -ForegroundColor Cyan

Start-Process $listenUrl

try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $req = $ctx.Request
    $res = $ctx.Response

    try {
      $path = $req.Url.AbsolutePath

      if ($req.HttpMethod -eq 'GET' -and ($path -eq '/' -or $path -eq '/index.html')) {
        $bytes = [System.IO.File]::ReadAllBytes($HtmlPath)
        $res.ContentType = 'text/html; charset=utf-8'
        $res.StatusCode = 200
        $res.ContentLength64 = $bytes.Length
        $res.OutputStream.Write($bytes, 0, $bytes.Length)
      } elseif ($req.HttpMethod -eq 'GET' -and $path -eq '/api/health') {
        $json = '{"ok":true}'
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.StatusCode = 200
        $res.ContentLength64 = $bytes.Length
        $res.OutputStream.Write($bytes, 0, $bytes.Length)
      } elseif ($req.HttpMethod -eq 'POST' -and $path -eq '/api/sync') {
        Write-Host "`n[SYNC] Iniciando sincronização solicitada pelo navegador..." -ForegroundColor Cyan
        $payload = Invoke-SyncPackages
        $json = $payload | ConvertTo-Json -Depth 6
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
        $res.ContentType = 'application/json; charset=utf-8'
        $res.StatusCode = 200
        $res.ContentLength64 = $bytes.Length
        $res.OutputStream.Write($bytes, 0, $bytes.Length)
      } else {
        $res.StatusCode = 404
      }
    } catch {
      $errJson = (@{ ok = $false; message = $_.Exception.Message } | ConvertTo-Json)
      $bytes = [System.Text.Encoding]::UTF8.GetBytes($errJson)
      $res.ContentType = 'application/json; charset=utf-8'
      $res.StatusCode = 500
      $res.ContentLength64 = $bytes.Length
      $res.OutputStream.Write($bytes, 0, $bytes.Length)
    } finally {
      $res.OutputStream.Close()
    }
  }
} finally {
  if ($listener) { $listener.Stop(); $listener.Close() }
}
