# Windows PowerShell 5.1+. Forward arguments and exit codes to the single Python runner.
# An explicit interpreter is authoritative; never silently switch environments.
$runner = Join-Path $PSScriptRoot 'faf_run.py'
function Get-PythonCandidates {
    if ($env:FAF_PYTHON) {
        Get-Item -LiteralPath $env:FAF_PYTHON -ErrorAction SilentlyContinue |
            Where-Object { !$_.PSIsContainer -and $_.Extension -eq '.exe' }
        return
    }
    foreach ($path in "$env:VIRTUAL_ENV\Scripts\python.exe", "$env:CONDA_PREFIX\python.exe") {
        if ($path -match '^[A-Za-z]:\\') {
            Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
        }
    }
    foreach ($name in 'py.exe', 'python.exe', 'python3.exe') {
        Get-Command $name -CommandType Application -All -ErrorAction SilentlyContinue |
            ForEach-Object { Get-Item -LiteralPath $_.Path -ErrorAction SilentlyContinue }
    }
    # Only the packaged Codex runtime already on PATH. Never scan app or user trees.
    Get-Command node.exe -CommandType Application -All -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -like "$env:ProgramFiles\WindowsApps\OpenAI.CodexPrimaryRuntime.*\dependencies\node\bin\node.exe" } |
        ForEach-Object {
            Get-Item -LiteralPath (Join-Path (Split-Path $_.Path) '..\..\python\python.exe') -ErrorAction SilentlyContinue
        }
}

$reason = 'python_not_found'
$skippedAlias = $false
foreach ($candidate in Get-PythonCandidates) {
    $exe = $candidate.FullName
    if (!$env:FAF_PYTHON -and $exe -match '\\Microsoft\\WindowsApps\\') {
        $skippedAlias = $true
        continue
    }
    $prefix = @('-I', '-B')
    if ($candidate.Name -eq 'py.exe') { $prefix = @('-3') + $prefix }
    try {
        $info = & $exe @prefix $runner doctor 2>$null
        if ($LASTEXITCODE -ne 0 -or !$info) {
            if ($info) { $reason = $info } else { $reason = 'python_start_failed' }
            continue
        }
    } catch { $reason = 'python_start_failed'; continue }
    if (!$args.Count -or ($args.Count -eq 1 -and $args[0] -eq 'doctor')) {
        $info
        exit 0
    }
    & $exe @prefix $runner @args
    exit $LASTEXITCODE
}
if ($skippedAlias) { [Console]::Error.WriteLine('windowsapps_alias_skipped (Store shortcut, not a verified interpreter)') }
[Console]::Error.WriteLine("$reason - Set FAF_PYTHON to an approved Python 3.9+ executable. See first-check.md.")
exit 2
