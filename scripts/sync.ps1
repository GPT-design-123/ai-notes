[CmdletBinding()]
param(
    [string]$CommitMessage = ""
)

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$git = "C:\Program Files\Git\cmd\git.exe"
$logPath = Join-Path $repoRoot ".git\auto-sync.log"

function Write-SyncLog {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $Message
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}

try {
    if (-not (Test-Path -LiteralPath $git)) {
        $gitCommand = Get-Command git -ErrorAction SilentlyContinue
        if ($null -eq $gitCommand) {
            throw "Git for Windows was not found."
        }
        $git = $gitCommand.Source
    }

    Set-Location -LiteralPath $repoRoot

    if (-not (Test-Path -LiteralPath (Join-Path $repoRoot ".git"))) {
        throw "The current directory is not a Git repository: $repoRoot"
    }

    & $git add --all
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to stage files."
    }

    $changes = & $git status --porcelain
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to inspect repository status."
    }
    if (-not $changes) {
        Write-SyncLog "No content changes; sync skipped."
        exit 0
    }

    & $git fetch origin main
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to fetch remote changes."
    }

    & $git pull --rebase --autostash origin main
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to reconcile remote changes. Check the repository state."
    }

    & $git add --all
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to stage files after updating from remote."
    }

    if (-not $CommitMessage) {
        $CommitMessage = "content: auto-sync " + (Get-Date -Format "yyyy-MM-dd HH:mm")
    }

    & $git commit -m $CommitMessage
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to create a commit."
    }

    & $git push origin main
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to push to GitHub."
    }

    Write-SyncLog "Sync succeeded: $CommitMessage"
    exit 0
}
catch {
    Write-SyncLog "Sync failed: $($_.Exception.Message)"
    Write-Error $_
    exit 1
}
