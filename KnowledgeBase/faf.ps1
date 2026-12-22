# Windows PowerShell 5.1+. Forward arguments and exit codes to the single Python runner.
# An explicit interpreter is authoritative; never silently switch environments.
$runner = Join-Path $PSScriptRoot 'faf_run.py'
function Get-PythonCandidates {
    if ($env:FAF_PYTHON) {
        Get-Item -LiteralPath $env:FAF_PYTHON -ErrorAction SilentlyContinue |
            Where-Object { !$_.PSIsContainer -and $_.Extension -eq '.exe' }
        return
    }
    foreach ($name in 'py.exe', 'python.exe', 'python3.exe') {
        Get-Command $name -CommandType Application -All -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -notmatch '\\WindowsApps\\' } |
            ForEach-Object { Get-Item -LiteralPath $_.Path }
    }
}

$probe = @'
import json, sys
if sys.version_info < (3, 9):
    sys.exit(2)
import ctypes, multiprocessing, zipfile
print(json.dumps(dict(python=sys.executable, version=sys.version.split()[0])))
'@
foreach ($candidate in Get-PythonCandidates) {
    $exe = $candidate.FullName
    $prefix = @('-I', '-B')
    if ($candidate.Name -eq 'py.exe') { $prefix = @('-3') + $prefix }
    try {
        $info = & $exe @prefix -c $probe 2>$null
        if ($LASTEXITCODE -ne 0 -or !$info) { continue }
    } catch { continue }
    if (!$args.Count -or ($args.Count -eq 1 -and $args[0] -eq 'doctor')) {
        & $exe @prefix $runner --help >$null
        if ($LASTEXITCODE -ne 0) { exit 2 }
        $info
        exit 0
    }
    & $exe @prefix $runner @args
    exit $LASTEXITCODE
}
[Console]::Error.WriteLine('No usable Python 3.9+. Set $env:FAF_PYTHON to an approved python.exe path. Automatic lookup skips WindowsApps aliases. See first-check.md.')
exit 2
