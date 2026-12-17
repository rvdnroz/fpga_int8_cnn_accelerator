param([switch]$Synthesis,
      [string]$Gowin = 'C:/Gowin/Gowin_V1.9.11.03_Education_x64/IDE/bin/gw_sh.exe',
      [string]$Bin = 'C:\Xilinx\2025.1\Vivado\bin')
$ErrorActionPreference = 'Stop'
Push-Location "$PSScriptRoot/.."
try {
    & .\.venv\Scripts\python.exe -m python.ip5_vectors
    if ($LASTEXITCODE) { throw 'Vector generation failed' }
    Set-Location build/ip5
    & "$Bin/xvlog.bat" ../../rtl/core/requantize.v ../../rtl/core/maxpool_engine.v ../../rtl/memory/activation_mem.v ../../rtl/memory/weight_rom.v ../../testbench/ip5_tb.v
    if ($LASTEXITCODE) { throw 'xvlog failed' }
    & "$Bin/xelab.bat" ip5_tb -s ip5_sim
    if ($LASTEXITCODE) { throw 'xelab failed' }
    $output = & "$Bin/xsim.bat" ip5_sim -runall
    $output
    if ($LASTEXITCODE -or $output -notcontains 'IP5_PASS') { throw 'IP5 failed' }
    if ($Synthesis) {
        & $Gowin ../../scripts/ip5_syn.tcl
        if ($LASTEXITCODE) { throw 'Gowin synthesis failed' }
        $dir = 'impl/gwsynthesis'
        if (Select-String "$dir/project.log" -Pattern 'WARN|ERROR') {
            throw 'Review Gowin synthesis log'
        }
        [xml]$report = Get-Content "$dir/project_syn_rsc.xml" -Raw
        foreach ($name in 'ram','rom') {
            $block = $report.Module.SubModule | Where-Object { $_.name -eq $name }
            if ([int]$block.Bsram -lt 1) { throw "No BSRAM for $name" }
            Write-Output "$name BSRAM=$($block.Bsram)"
        }
    }
} finally {
    Pop-Location
}
