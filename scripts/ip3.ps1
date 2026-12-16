param([string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    & .\.venv\Scripts\python.exe -m python.ip3_vectors
    if ($LASTEXITCODE) { throw 'Vector generation failed' }
    Set-Location build/ip3
    & "$Bin/xvlog.bat" ../../rtl/core/mac_unit.v ../../rtl/core/requantize.v ../../testbench/ip3_tb.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" ip3_tb -s ip3_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" ip3_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'IP3_PASS') { throw 'IP3 failed' }
} finally {
    Pop-Location
}
