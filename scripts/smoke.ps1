param([string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
$work = New-Item -ItemType Directory -Force "$PSScriptRoot/../build/smoke"
Push-Location $work.FullName
try {
    & "$Bin/xvlog.bat" ../../testbench/smoke.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" smoke -s smoke_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" smoke_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'SMOKE_PASS') { throw 'Simulation failed' }
} finally {
    Pop-Location
}
