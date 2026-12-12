[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Low')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('ClaretCore', 'ClaretHotbuild', 'ClaretUI', 'ClaretCinema', 'ClaretQoL', 'ClaretHardcore')]
    [string]$Mod,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string[]]$Paths,

    [ValidateSet('ClaretCore', 'ClaretHotbuild', 'ClaretUI', 'ClaretCinema', 'ClaretQoL', 'ClaretHardcore')]
    [string[]]$CoveredMods
)

$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$gitRoot = (& git -C $repoRoot rev-parse --show-toplevel 2>$null)
if ($LASTEXITCODE -ne 0 -or (Resolve-Path -LiteralPath $gitRoot).Path -ne $repoRoot) {
    throw 'Скрипт должен находиться в корне Git-репозитория Claret.'
}

$branch = [string](& git -C $repoRoot branch --show-current)
$branchStatus = $LASTEXITCODE
$branchMatch = [regex]::Match($branch, '^component/(core|ui|hotbuild|qol|cinema|hardcore|shared|integration)/[a-z0-9]+(?:-[a-z0-9]+)*$')
if ($branchStatus -ne 0 -or -not $branchMatch.Success) {
    throw "Синхронизация требует ветку component/<id>/<slug>; текущая ветка: '$branch'."
}

$component = $branchMatch.Groups[1].Value
$modComponents = @{
    ClaretCore = 'core'
    ClaretHotbuild = 'hotbuild'
    ClaretUI = 'ui'
    ClaretCinema = 'cinema'
    ClaretQoL = 'qol'
    ClaretHardcore = 'hardcore'
}
if ($component -eq 'integration') {
    $coverage = @($CoveredMods | Sort-Object -Unique)
    if ($coverage.Count -lt 2 -or $Mod -notin $coverage) {
        throw "Для component/integration укажите -CoveredMods с двумя или более разными модами, включая '$Mod'."
    }
} elseif ($component -ne $modComponents[$Mod]) {
    throw "Ветка component/$component не предназначена для синхронизации '$Mod'."
} elseif ($PSBoundParameters.ContainsKey('CoveredMods')) {
    throw '-CoveredMods поддерживается только в ветке component/integration.'
}

$remote = [string](& git -C $repoRoot config --get remote.origin.url)
$allowedRemotes = @(
    'https://github.com/tfckatsu-cpu/Claret.git',
    'https://github.com/tfckatsu-cpu/Claret',
    'git@github.com:tfckatsu-cpu/Claret.git',
    'ssh://git@github.com/tfckatsu-cpu/Claret.git'
)
if ($LASTEXITCODE -ne 0 -or $remote -notin $allowedRemotes) {
    throw 'Неожиданный remote origin. Синхронизация остановлена.'
}

function Assert-NoReparsePoint([string]$Path) {
    $chain = [System.Collections.Generic.Stack[string]]::new()
    for ($cursor = $Path; $cursor; $cursor = Split-Path -Parent $cursor) {
        $chain.Push($cursor)
    }
    foreach ($entry in $chain) {
        try {
            $item = Get-Item -LiteralPath $entry -Force -ErrorAction Stop
        } catch [System.Management.Automation.ItemNotFoundException] {
            return # No descendant exists when this ancestor is missing.
        }
        if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Reparse point в пути не допускается: '$entry'."
        }
    }
}

function Assert-MirrorFilePath([string]$Path) {
    Assert-NoReparsePoint $Path
    if ((Test-Path -LiteralPath $Path) -and -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Зеркальный путь существует и не является файлом: '$Path'."
    }
}

# For linked worktrees, Git metadata identifies the checkout beside the live mods.
$commonDir = [string](& git -C $repoRoot rev-parse --path-format=absolute --git-common-dir)
if ($LASTEXITCODE -ne 0 -or -not $commonDir) {
    throw 'Не найден общий каталог Git.'
}
$commonDir = (Resolve-Path -LiteralPath $commonDir).Path
if ((Split-Path -Leaf $commonDir) -ne '.git' -or -not (Test-Path -LiteralPath $commonDir -PathType Container)) {
    throw 'Требуется основной checkout со стандартным каталогом .git.'
}
Assert-NoReparsePoint $commonDir
$primaryRoot = Split-Path -Parent $commonDir
$primaryInfo = @(& git -C $primaryRoot rev-parse --show-toplevel --absolute-git-dir)
if ($LASTEXITCODE -ne 0 -or $primaryInfo.Count -ne 2 -or
    (Resolve-Path -LiteralPath $primaryInfo[0]).Path -ne $primaryRoot -or
    (Resolve-Path -LiteralPath $primaryInfo[1]).Path -ne $commonDir) {
    throw 'Не удалось подтвердить основной checkout Claret.'
}

$gameRoot = Split-Path -Parent $primaryRoot
$sourceRoot = Join-Path (Join-Path $gameRoot 'mods') $Mod
$mirrorRoot = Join-Path (Join-Path $repoRoot 'mods') $Mod
if (-not (Test-Path -LiteralPath $sourceRoot -PathType Container)) {
    throw "Не найдена оригинальная папка мода: $sourceRoot"
}

function Get-GitBlobHash([string]$RepoPath, [string]$FilePath) {
    $hash = & git -C $repoRoot hash-object "--path=$RepoPath" -- $FilePath
    if ($LASTEXITCODE -ne 0) { throw "Не удалось проверить Git-файл: $RepoPath" }
    return $hash.Trim()
}

$plans = [System.Collections.Generic.List[object]]::new()
$seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

foreach ($inputPath in $Paths) {
    if ([System.IO.Path]::IsPathRooted($inputPath) -or $inputPath.Contains(':')) {
        throw "Нужен относительный путь внутри $Mod/: '$inputPath'"
    }

    $relativePath = $inputPath.Replace('/', '\')
    $segments = $relativePath.Split('\')
    if ($segments.Count -eq 0 -or $segments -contains '..' -or $segments -contains '.') {
        throw "Недопустимый путь: '$inputPath'"
    }
    if (-not $seen.Add($relativePath)) { continue }

    $sourcePath = [System.IO.Path]::GetFullPath((Join-Path $sourceRoot $relativePath))
    $mirrorPath = [System.IO.Path]::GetFullPath((Join-Path $mirrorRoot $relativePath))
    $sourcePrefix = $sourceRoot.TrimEnd('\') + '\'
    $mirrorPrefix = $mirrorRoot.TrimEnd('\') + '\'
    if (-not $sourcePath.StartsWith($sourcePrefix, [System.StringComparison]::OrdinalIgnoreCase) -or
        -not $mirrorPath.StartsWith($mirrorPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Путь выходит за пределы папки мода: '$inputPath'"
    }
    Assert-NoReparsePoint $sourcePath
    Assert-MirrorFilePath $mirrorPath
    if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
        throw "Оригинальный файл не найден. Удаления скрипт не синхронизирует: '$inputPath'"
    }

    $repoPath = "mods/$Mod/$($relativePath.Replace('\', '/'))"
    & git -C $repoRoot diff --cached --quiet HEAD -- $repoPath
    $stagedDiff = $LASTEXITCODE
    if ($stagedDiff -eq 1) {
        throw "Файл '$repoPath' уже staged. Сначала разберите его изменения отдельно."
    }
    if ($stagedDiff -ne 0) {
        throw "Не удалось проверить staged-состояние: $repoPath"
    }

    $sourceHash = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
    $mirrorExists = Test-Path -LiteralPath $mirrorPath -PathType Leaf
    $mirrorHash = $null
    if ($mirrorExists) {
        $mirrorHash = (Get-FileHash -LiteralPath $mirrorPath -Algorithm SHA256).Hash
        if ($mirrorHash -eq $sourceHash) {
            $plans.Add([pscustomobject]@{ Path = $inputPath; RepoPath = $repoPath; Source = $sourcePath; Mirror = $mirrorPath; Copy = $false })
            continue
        }
    }

    # A missing revision makes git write to stderr; under 'Stop' that aborts the
    # script, which used to break the first sync of every new file.
    $baseHash = $null
    try {
        $baseHash = & git -C $repoRoot rev-parse --verify "HEAD:$repoPath" 2>$null
    } catch {
        $baseHash = $null
    }
    $trackedAtHead = $LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($baseHash)
    if ($mirrorExists) {
        if (-not $trackedAtHead) {
            throw "В репозитории уже есть несохранённое зеркало '$repoPath'; проверьте конфликт вручную."
        }
        $currentGitHash = Get-GitBlobHash $repoPath $mirrorPath
        if ($currentGitHash -ne $baseHash.Trim()) {
            throw "Зеркало '$repoPath' изменено отдельно от оригинала. Конфликт не перезаписан."
        }
    } elseif ($trackedAtHead) {
        throw "Зеркало '$repoPath' отсутствует в рабочей папке. Конфликт не перезаписан."
    }

    $plans.Add([pscustomobject]@{ Path = $inputPath; RepoPath = $repoPath; Source = $sourcePath; Mirror = $mirrorPath; Copy = $true })
}

foreach ($plan in $plans) {
    if (-not $plan.Copy) {
        Write-Output "Уже синхронизирован: $($plan.RepoPath)"
        continue
    }
    if ($PSCmdlet.ShouldProcess($plan.RepoPath, 'Скопировать оригинал в репозиторное зеркало')) {
        Assert-MirrorFilePath $plan.Mirror
        $parent = Split-Path -Parent $plan.Mirror
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
        Assert-NoReparsePoint $plan.Source
        Assert-MirrorFilePath $plan.Mirror
        # File.Copy treats the destination as an exact file path, never a container.
        [System.IO.File]::Copy($plan.Source, $plan.Mirror, $true)
        $sourceHash = (Get-FileHash -LiteralPath $plan.Source -Algorithm SHA256).Hash
        $mirrorHash = (Get-FileHash -LiteralPath $plan.Mirror -Algorithm SHA256).Hash
        if ($sourceHash -ne $mirrorHash) {
            throw "Проверка SHA-256 после копирования не прошла: $($plan.RepoPath)"
        }
        Write-Output "Синхронизирован: $($plan.RepoPath)"
    }
}
