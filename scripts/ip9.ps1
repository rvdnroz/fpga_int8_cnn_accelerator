param(
    [Parameter(Mandatory=$true)][string]$Port,
    [switch]$Program,
    [string]$Programmer='C:/Gowin/Gowin_V1.9.11.03_Education_x64/Programmer/bin/programmer_cli.exe'
)
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    if ($Program) {
        $fs = (Resolve-Path build/ip8/impl/pnr/project.fs).Path
        $scan = (& $Programmer --scan) -join "`n"
        if ($LASTEXITCODE -or $scan -notmatch '0x1100481B' -or $scan -notmatch '1 device\(s\) found') {
            throw "Unexpected JTAG chain $scan"
        }
        $log = (& $Programmer --device GW1NR-9C --operation_index 17 --fsFile $fs) -join "`n"
        $code = $LASTEXITCODE
        $log | Set-Content build/ip9-program.log
        if ($code -or $log -match 'Error|Fail' -or $log -notmatch 'Finished') {
            throw 'SRAM programming failed. See build/ip9-program.log'
        }
    }
    & .\.venv\Scripts\python.exe -m python.hardware.verify_v1 $Port
    if ($LASTEXITCODE) { throw 'IP9 failed' }
} finally {
    Pop-Location
}
