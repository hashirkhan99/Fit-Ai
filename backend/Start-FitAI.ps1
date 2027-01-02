$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$folder = Join-Path $env:LOCALAPPDATA 'FitAI'
New-Item -ItemType Directory -Force -Path $folder | Out-Null
$file = Join-Path $folder 'gemini.secret'
if (!(Test-Path -LiteralPath $file) -or $args -contains '-Replace') {
  $value = Read-Host 'Paste a fresh Gemini key (hidden)' -AsSecureString
  if ($value.Length -lt 20) { throw 'Missing key' }
  $value | ConvertFrom-SecureString | Set-Content -LiteralPath $file
}
$secret = Get-Content -LiteralPath $file | ConvertTo-SecureString
try {
  $env:GEMINI_API_KEY = [Net.NetworkCredential]::new('', $secret).Password
  node server.js
} finally {
  Remove-Item Env:GEMINI_API_KEY -ErrorAction SilentlyContinue
  $secret.Dispose()
}
