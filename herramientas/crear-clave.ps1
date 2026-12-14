# Crea la clave con la que se firman las actualizaciones de V-OS.
# La clave privada queda en tu carpeta de usuario (fuera de OneDrive y del
# repositorio) y se copia al portapapeles para pegarla en GitHub.
$ErrorActionPreference = 'Stop'
$destino = Join-Path $HOME 'VOS-clave-privada.txt'

if (-not (Test-Path $destino)) {
    $candidatos = @(
        "$env:ProgramFiles\Git\usr\bin\gpg.exe",
        "$env:LOCALAPPDATA\Programs\Git\usr\bin\gpg.exe",
        "$env:ProgramFiles\GnuPG\bin\gpg.exe",
        "${env:ProgramFiles(x86)}\GnuPG\bin\gpg.exe"
    )
    $gpg = $candidatos | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if (-not $gpg) { $gpg = (Get-Command gpg -ErrorAction SilentlyContinue).Source }
    if (-not $gpg) {
        Write-Host 'No encontre gpg. Instala "Git for Windows" (git-scm.com) y volve a abrir esto.'
        exit 1
    }

    $temporal = Join-Path ([IO.Path]::GetTempPath()) ('vos-gpg-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $temporal | Out-Null
    Push-Location $temporal
    try {
        # gpg escribe avisos normales por la salida de errores.
        $ErrorActionPreference = 'Continue'
        & $gpg --homedir . --batch --pinentry-mode loopback --passphrase '""' `
            --quick-generate-key 'V-OS actualizaciones' rsa3072 sign never
        & $gpg --homedir . --batch --pinentry-mode loopback --passphrase '""' `
            --armor --output clave.asc --export-secret-keys
        $ErrorActionPreference = 'Stop'
        if (-not (Test-Path clave.asc)) { throw 'gpg no pudo crear la clave (mira el texto de arriba).' }
        Copy-Item clave.asc $destino
    } finally {
        Pop-Location
        Remove-Item -Recurse -Force $temporal -ErrorAction SilentlyContinue
    }
}

Get-Content -Raw $destino | Set-Clipboard
Write-Host ''
Write-Host 'Clave copiada al portapapeles.'
Write-Host "Copia guardada en: $destino"
Write-Host ''
Write-Host 'Ahora en GitHub: tu repositorio > Settings > Secrets and variables > Actions'
Write-Host '> New repository secret.  Nombre: VOS_CLAVE_GPG  Valor: pegar (Ctrl+V).'
Write-Host ''
Write-Host 'No compartas esa clave con nadie y guarda una copia en un lugar seguro.'
