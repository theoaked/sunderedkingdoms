<# :
@echo off
rem Baixa a versao mais nova do jogo no GitHub, se houver, e abre.
rem A parte em PowerShell comeca depois do fim deste bloco.
setlocal
title Sundered Kingdoms
set "SK_FILE=%~f0"
set "SK_DIR=%~dp0"
set SK_ARGS=%*
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create([IO.File]::ReadAllText($env:SK_FILE)))"
if errorlevel 1 pause & exit /b 1
exit /b 0
#>
# Sem internet, abre a versão que já está instalada. Tudo fica em
# sundered_kingdoms\, ao lado deste arquivo; os saves ficam em outra pasta e
# nunca são tocados.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$api = 'https://api.github.com/repos/theoaked/sunderedkingdoms/releases/latest'
$dir = Join-Path $env:SK_DIR 'sundered_kingdoms'
$record = Join-Path $dir 'version.txt'

function Get-Installed {
	if (-not (Test-Path -LiteralPath $record)) { return $null }
	$name, $sha = [IO.File]::ReadAllText($record).Trim() -split ' '
	$path = Join-Path $dir $name
	if (Test-Path -LiteralPath $path -PathType Leaf) { return @{ Path = $path; Sha = $sha } }
}

function Get-Size($path) {
	if (Test-Path -LiteralPath $path) { (Get-Item -LiteralPath $path).Length } else { 0 }
}

function Get-Sha($path) {
	$file = [IO.File]::OpenRead($path)
	$hasher = [Security.Cryptography.SHA256]::Create()
	try { [BitConverter]::ToString($hasher.ComputeHash($file)).Replace('-', '').ToLower() }
	finally { $file.Dispose(); $hasher.Dispose() }
}

function Update-Game($installed) {
	[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
	$release = Invoke-RestMethod -Uri $api -UserAgent 'sundered-kingdoms-launcher' -TimeoutSec 15
	$asset = $release.assets | Where-Object {
		$_.name -match '^[\w.-]+\.exe$' -and $_.name -notlike '*.console.exe' -and $_.digest -like 'sha256:*'
	} | Select-Object -First 1
	if (-not $asset) { throw 'A última versão não tem um executável de Windows.' }
	$sha = $asset.digest.Substring(7)
	if ($installed -and $installed.Sha -eq $sha) { return }

	Write-Host "Nova versão: $($release.name)"
	$part = Join-Path $dir "$sha.part"
	Get-ChildItem -LiteralPath $dir -Filter '*.part' | Where-Object { $_.FullName -ne $part } | Remove-Item -Force
	if ((Get-Size $part) -ne $asset.size) {
		# Continua de onde parou, se a última vez foi interrompida.
		& curl.exe '-#' -fL --connect-timeout 10 --retry 3 -C - -o $part $asset.browser_download_url
	}
	if ((Get-Size $part) -lt $asset.size) { throw 'O download parou no meio. Na próxima vez ele continua daqui.' }
	if ((Get-Sha $part) -ne $sha) {
		Remove-Item -LiteralPath $part -Force
		throw 'O arquivo baixado veio com defeito.'
	}
	$game = Join-Path $dir $asset.name
	Move-Item -LiteralPath $part -Destination $game -Force
	[IO.File]::WriteAllText($record, "$($asset.name) $sha")
	# A versão antiga pode estar aberta: nesse caso sai na próxima atualização.
	Get-ChildItem -LiteralPath $dir -Filter '*.exe' | Where-Object { $_.FullName -ne $game } |
		Remove-Item -Force -ErrorAction SilentlyContinue
}

[void][IO.Directory]::CreateDirectory($dir)
try { Update-Game (Get-Installed) }
catch { Write-Host "Não consegui atualizar: $($_.Exception.Message)" -ForegroundColor Yellow }

$game = Get-Installed
if (-not $game) {
	Write-Host 'Não foi possível baixar o jogo. Verifique a internet e tente de novo.' -ForegroundColor Red
	exit 1
}
$start = @{ FilePath = $game.Path; WorkingDirectory = $dir }
if ($env:SK_ARGS) { $start.ArgumentList = $env:SK_ARGS }
Start-Process @start
exit 0
