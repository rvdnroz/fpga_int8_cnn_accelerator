param([switch]$Build, [string]$Gowin='C:/Gowin/Gowin_V1.9.11.03_Education_x64/IDE/bin/gw_sh.exe', [string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    & .\.venv\Scripts\python.exe -m python.ip8_vectors
    if ($LASTEXITCODE) { throw 'Vector generation failed' }
    Set-Location build/ip8
    & "$Bin/xvlog.bat" ../../rtl/core/mac_unit.v ../../rtl/core/dense_engine.v ../../rtl/core/conv_engine.v ../../rtl/core/argmax.v ../../rtl/memory/activation_mem.v ../../rtl/memory/weight_rom.v ../../rtl/core/requantize.v ../../rtl/core/maxpool_engine.v ../../rtl/control/inference_ctrl.v ../../rtl/interfaces/uart.v ../../boards/tang_nano_9k/tang_top.v ../../testbench/ip8_tb.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" ip8_tb -s ip8_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" ip8_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'IP8_PASS') { throw 'IP8 failed' }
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
