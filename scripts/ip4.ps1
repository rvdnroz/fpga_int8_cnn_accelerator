param([string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    & .\.venv\Scripts\python.exe -m python.ip4_vectors
    if ($LASTEXITCODE) { throw 'Vector generation failed' }
    Set-Location build/ip4
    & "$Bin/xvlog.bat" ../../rtl/core/mac_unit.v ../../rtl/core/dense_engine.v ../../rtl/core/conv_engine.v ../../testbench/ip4_tb.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" ip4_tb -s ip4_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" ip4_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'IP4_PASS') { throw 'IP4 failed' }
} finally {
    Pop-Location
}
