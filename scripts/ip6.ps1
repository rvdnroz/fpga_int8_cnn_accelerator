param([string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    & .\.venv\Scripts\python.exe -m python.ip6_vectors
    if ($LASTEXITCODE) { throw 'Vector generation failed' }
    Set-Location build/ip6
    & "$Bin/xvlog.bat" ../../rtl/core/mac_unit.v ../../rtl/core/dense_engine.v ../../rtl/core/conv_engine.v ../../rtl/core/argmax.v ../../rtl/memory/activation_mem.v ../../rtl/memory/weight_rom.v ../../testbench/ip6_tb.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" ip6_tb -s ip6_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" ip6_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'IP6_PASS') { throw 'IP6 failed' }
} finally {
    Pop-Location
}
