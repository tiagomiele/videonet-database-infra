<#
.SYNOPSIS
  Para a infraestrutura local. Com -Limpar, apaga também os volumes (dados, filas e arquivos).
.EXAMPLE
  .\scripts\derrubar.ps1
  .\scripts\derrubar.ps1 -Limpar
#>
[CmdletBinding()]
param(
    [switch] $Limpar
)
. (Join-Path $PSScriptRoot '_comum.ps1')

Assert-Docker
Initialize-ArquivoEnv

if ($Limpar) {
    Invoke-Compose down --volumes --remove-orphans
    Write-Host 'Infraestrutura removida, incluindo os volumes.' -ForegroundColor Yellow
} else {
    Invoke-Compose down --remove-orphans
    Write-Host 'Infraestrutura parada. Os dados continuam nos volumes.' -ForegroundColor Green
}
