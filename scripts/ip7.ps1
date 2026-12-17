param([string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    & .\.venv\Scripts\python.exe -m python.ip7_vectors
    if ($LASTEXITCODE) { throw 'Vector generation failed' }
    Set-Location build/ip7
    & "$Bin/xvlog.bat" ../../rtl/core/mac_unit.v ../../rtl/core/dense_engine.v ../../rtl/core/conv_engine.v ../../rtl/core/argmax.v ../../rtl/memory/activation_mem.v ../../rtl/memory/weight_rom.v ../../rtl/core/requantize.v ../../rtl/core/maxpool_engine.v ../../rtl/control/inference_ctrl.v ../../testbench/ip7_tb.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" ip7_tb -s ip7_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" ip7_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'IP7_PASS') { throw 'IP7 failed' }
} finally {
    Pop-Location
}
