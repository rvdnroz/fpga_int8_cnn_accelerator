param([ValidateSet(4,8)][int]$Lanes=4, [switch]$Build, [string]$Gowin='C:/Gowin/Gowin_V1.9.11.03_Education_x64/IDE/bin/gw_sh.exe', [string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    & .\.venv\Scripts\python.exe -m python.ip10_vectors $Lanes
    if ($LASTEXITCODE) { throw 'Vector generation failed' }
    Set-Location build/mac$Lanes
    & "$Bin/xvlog.bat" ../../rtl/core/mac_unit.v ../../rtl/core/dense_engine.v ../../rtl/core/conv_engine.v ../../rtl/core/argmax.v ../../rtl/memory/activation_mem.v ../../rtl/memory/weight_rom.v ../../rtl/core/requantize.v ../../rtl/core/maxpool_engine.v ../../rtl/control/inference_ctrl.v ../../rtl/interfaces/uart.v ../../boards/tang_nano_9k/tang_top.v ../../rtl/core/parallel_engine.v ../../testbench/ip7_tb.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" ip7_tb -s ip10_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" ip10_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'IP7_PASS') { throw 'IP7 failed' }
    if ($Build) {
        & $Gowin ../../scripts/ip8.tcl
        if ($LASTEXITCODE) { throw 'Gowin failed' }
        $report = (Get-Content impl/pnr/project_tr_content.html -Raw) -replace '<[^>]*>', ' ' -replace '\s+', ' '
        foreach ($kind in 'Setup','Hold') {
            if ($report -notmatch "Numbers of $kind Violated Endpoints 0\b") { throw "$kind timing failed" }
        }
        if ($report -notmatch 'clk 27\.000\(MHz\) ([\d.]+)\(MHz\)') { throw 'Missing 27 MHz constraint' }
        Write-Output "Fmax=$($Matches[1]) MHz"
    }
} finally {
    Pop-Location
}
