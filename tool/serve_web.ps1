[CmdletBinding()]
param(
  [ValidateSet("Build", "Run", "BuildAndRun")]
  [string]$Mode = "BuildAndRun",
  [string]$Root = "build\web",
  [ValidateRange(1, 65535)]
  [int]$Port = 3002,
  [switch]$NoBrowser
)

$ErrorActionPreference = "Stop"
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
if ($Mode -in @("Build", "BuildAndRun")) {
  if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw "Flutter was not found on PATH. Add Flutter to PATH or run this script from a Flutter-enabled terminal."
  }

  Push-Location $projectRoot
  try {
    Write-Host "Building Flutter Web release in $projectRoot..."
    & flutter build web --release
    if ($LASTEXITCODE -ne 0) {
      throw "Flutter Web build failed with exit code $LASTEXITCODE."
    }
  } finally {
    Pop-Location
  }
}

if ($Mode -eq "Build") {
  Write-Host "Web build complete: $(Join-Path $projectRoot $Root)"
  return
}

$requestedRoot = if ([System.IO.Path]::IsPathRooted($Root)) {
  $Root
} else {
  Join-Path $projectRoot $Root
}
$rootPath = (Resolve-Path -LiteralPath $requestedRoot).Path
if (-not [System.IO.Directory]::Exists($rootPath)) {
  throw "Web root is not a directory: $rootPath"
}
$rootPath = [System.IO.Path]::GetFullPath($rootPath).TrimEnd(
  [System.IO.Path]::DirectorySeparatorChar
)
$rootPrefix = $rootPath + [System.IO.Path]::DirectorySeparatorChar

$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
$listener.Start()
$url = "http://127.0.0.1:$Port/"
Write-Host "Serving $rootPath at $url"
Write-Host "Press Ctrl+C to stop."
if (-not $NoBrowser) {
  Start-Process $url
}

try {
  while ($listener.IsListening) {
    $context = $listener.GetContext()
    $response = $context.Response
    $response.AddHeader("Cross-Origin-Opener-Policy", "same-origin")
    $response.AddHeader("Cross-Origin-Embedder-Policy", "require-corp")
    $response.AddHeader("Cache-Control", "no-store")

    try {
      if ($context.Request.HttpMethod -notin @("GET", "HEAD")) {
        $response.StatusCode = 405
        $response.Close()
        continue
      }

      $relativePath = [Uri]::UnescapeDataString(
        $context.Request.Url.AbsolutePath.TrimStart("/")
      ).Replace("/", [System.IO.Path]::DirectorySeparatorChar)
      if ([string]::IsNullOrWhiteSpace($relativePath)) {
        $relativePath = "index.html"
      }

      $filePath = [System.IO.Path]::GetFullPath(
        [System.IO.Path]::Combine($rootPath, $relativePath)
      )
      if (-not $filePath.StartsWith(
          $rootPrefix,
          [System.StringComparison]::OrdinalIgnoreCase
        ) -and $filePath -ne [System.IO.Path]::Combine($rootPath, "index.html")) {
        $response.StatusCode = 403
        $response.Close()
        continue
      }
      if ([System.IO.Directory]::Exists($filePath)) {
        $filePath = [System.IO.Path]::Combine($filePath, "index.html")
      }
      if (-not [System.IO.File]::Exists($filePath)) {
        $response.StatusCode = 404
        $response.Close()
        continue
      }

      $response.ContentType = switch (
        [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
      ) {
        ".html" { "text/html; charset=utf-8" }
        ".js" { "text/javascript; charset=utf-8" }
        ".mjs" { "text/javascript; charset=utf-8" }
        ".wasm" { "application/wasm" }
        ".json" { "application/json; charset=utf-8" }
        ".svg" { "image/svg+xml" }
        ".png" { "image/png" }
        ".woff2" { "font/woff2" }
        ".ttf" { "font/ttf" }
        default { "application/octet-stream" }
      }

      $bytes = [System.IO.File]::ReadAllBytes($filePath)
      $response.ContentLength64 = $bytes.Length
      if ($context.Request.HttpMethod -eq "GET") {
        $response.OutputStream.Write($bytes, 0, $bytes.Length)
      }
      $response.Close()
    } catch {
      Write-Warning "Request failed: $($_.Exception.Message)"
      $response.Abort()
    }
  }
} finally {
  $listener.Stop()
  $listener.Close()
}
