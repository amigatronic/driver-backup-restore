<#
.SYNOPSIS
    Back up and restore third-party device drivers on Windows 10.
.DESCRIPTION
    Uses the built-in DISM and PnPUtil tools. Without parameters an interactive menu is shown.
    Inspired by the batch script by Matthew Wai (TenForums).
.PARAMETER Action
    Backup, Restore or DeviceManager.
.PARAMETER Path
    Backup destination (parent folder) or backup folder to restore from.
.PARAMETER NoPause
    Unattended mode: no prompts and no pause on exit. Requires -Action.
.EXAMPLE
    .\DriverBackupRestore.ps1 -Action Backup -Path "D:\DriverBackups" -NoPause
.NOTES
    Exit codes: 0 success, 1 error, 2 cancelled, 3010 success with reboot required.
#>
[CmdletBinding()]
param(
    [ValidateSet('Backup', 'Restore', 'DeviceManager')]
    [string]$Action,
    [string]$Path,
    [switch]$NoPause
)

$ErrorActionPreference = 'Stop'
$ScriptVersion = '1.0.0'

$ExitSuccess = 0
$ExitError = 1
$ExitCancelled = 2
$ExitRebootRequired = 3010

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function ConvertTo-QuotedArgument {
    param([string]$Value)
    # A trailing backslash would escape the closing quote, so it is doubled.
    if ($Value.EndsWith('\')) { $Value += '\' }
    return '"' + $Value + '"'
}

function Start-ElevatedInstance {
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (ConvertTo-QuotedArgument $PSCommandPath))
    if ($Action) { $arguments += @('-Action', $Action) }
    if ($Path) {
        # Relative paths are resolved now: the elevated process starts in another folder.
        $fullPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
        $arguments += @('-Path', (ConvertTo-QuotedArgument $fullPath))
    }
    if ($NoPause) { $arguments += '-NoPause' }

    try {
        $process = Start-Process -FilePath 'powershell.exe' -ArgumentList ($arguments -join ' ') -Verb RunAs -PassThru -Wait
        return $process.ExitCode
    }
    catch {
        Write-Host 'Administrator privileges are required. Elevation was cancelled.' -ForegroundColor Red
        return $ExitCancelled
    }
}

function Confirm-Step {
    param([string]$Message)
    if ($NoPause) { return $true }
    return ((Read-Host "$Message [y/N]") -match '^(y|yes)$')
}

function Select-Folder {
    param([string]$Description, [bool]$AllowNewFolder)

    Add-Type -AssemblyName System.Windows.Forms
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.Description = $Description
    $dialog.ShowNewFolderButton = $AllowNewFolder
    try {
        if ($dialog.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) {
            return $dialog.SelectedPath
        }
        return $null
    }
    finally {
        $dialog.Dispose()
        $owner.Dispose()
    }
}

function Start-Log {
    param([string]$LogFile)
    try {
        Start-Transcript -Path $LogFile -Append | Out-Null
        return $true
    }
    catch {
        Write-Warning "Logging is not available: $($_.Exception.Message)"
        return $false
    }
}

function Invoke-DriverBackup {
    param([string]$Destination)

    if (-not $Destination) {
        if ($NoPause) { throw '-Path is required in unattended mode.' }
        $Destination = Select-Folder -Description 'Select where to save the driver backup (an external drive is recommended).' -AllowNewFolder $true
        if (-not $Destination) { return $ExitCancelled }
    }

    $folderName = 'Drivers_{0}_{1}' -f $env:COMPUTERNAME, (Get-Date -Format 'yyyyMMdd_HHmmss')
    $backupFolder = Join-Path $Destination $folderName
    New-Item -ItemType Directory -Path $backupFolder -Force | Out-Null

    if ($backupFolder.StartsWith($env:SystemDrive, [StringComparison]::OrdinalIgnoreCase)) {
        Write-Warning 'The backup is on the system drive. Copy it elsewhere before reinstalling Windows.'
    }

    $logging = Start-Log (Join-Path $backupFolder 'backup.log')
    try {
        Write-Host "Exporting third-party drivers to: $backupFolder"
        & "$env:SystemRoot\System32\dism.exe" /online /export-driver "/destination:$backupFolder" | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "DISM failed with exit code $LASTEXITCODE." }

        $infCount = @(Get-ChildItem -Path $backupFolder -Filter '*.inf' -Recurse -File).Count
        if ($infCount -eq 0) { throw 'No driver packages were exported.' }

        # The inventory is informative only, so a failure here does not invalidate the backup.
        try {
            Get-WindowsDriver -Online |
                Select-Object ProviderName, ClassName, Version, Date, Driver, OriginalFileName |
                Sort-Object ClassName, ProviderName |
                Export-Csv -Path (Join-Path $backupFolder 'drivers.csv') -NoTypeInformation -Encoding UTF8
        }
        catch {
            Write-Warning "Driver inventory could not be created: $($_.Exception.Message)"
        }

        [ordered]@{
            ComputerName   = $env:COMPUTERNAME
            OSVersion      = [Environment]::OSVersion.Version.ToString()
            Architecture   = $env:PROCESSOR_ARCHITECTURE
            Created        = (Get-Date -Format 's')
            DriverPackages = $infCount
            ScriptVersion  = $ScriptVersion
        } | ConvertTo-Json | Set-Content -Path (Join-Path $backupFolder 'backup-info.json') -Encoding UTF8

        Write-Host "Backup completed: $infCount driver package(s)." -ForegroundColor Green
        return $ExitSuccess
    }
    finally {
        if ($logging) { Stop-Transcript | Out-Null }
    }
}

function Test-BackupOrigin {
    param([string]$Source)

    $infoFile = Join-Path $Source 'backup-info.json'
    if (-not (Test-Path -LiteralPath $infoFile)) {
        Write-Warning 'backup-info.json not found: the origin of this backup cannot be checked.'
        return
    }
    $info = Get-Content -LiteralPath $infoFile -Raw | ConvertFrom-Json
    Write-Host "Backup of $($info.ComputerName), Windows $($info.OSVersion), $($info.Architecture), created $($info.Created)."
    if ($info.Architecture -ne $env:PROCESSOR_ARCHITECTURE) {
        throw "Architecture mismatch: backup is $($info.Architecture), this system is $env:PROCESSOR_ARCHITECTURE."
    }
    if ($info.ComputerName -ne $env:COMPUTERNAME) {
        Write-Warning 'This backup was created on a computer with a different name.'
    }
}

function New-DriverRestorePoint {
    try {
        Checkpoint-Computer -Description 'Before driver restore' -RestorePointType DEVICE_DRIVER_INSTALL
        Write-Host 'Restore point request completed.'
    }
    catch {
        Write-Warning "Restore point was not created: $($_.Exception.Message)"
    }
}

function Invoke-DriverRestore {
    param([string]$Source)

    if (-not $Source) {
        if ($NoPause) { throw '-Path is required in unattended mode.' }
        $Source = Select-Folder -Description 'Select the folder containing the exported drivers.' -AllowNewFolder $false
        if (-not $Source) { return $ExitCancelled }
    }
    if (-not (Test-Path -LiteralPath $Source -PathType Container)) { throw "Folder not found: $Source" }
    $Source = (Resolve-Path -LiteralPath $Source).ProviderPath

    $infCount = @(Get-ChildItem -LiteralPath $Source -Filter '*.inf' -Recurse -File).Count
    if ($infCount -eq 0) { throw "No .inf files found in: $Source" }

    Test-BackupOrigin -Source $Source
    Write-Host "Found $infCount driver package(s)."
    Write-Host 'Save your work: some devices (display, network) may reset during installation.'
    if (-not (Confirm-Step 'Install these drivers now?')) { return $ExitCancelled }

    $logFolder = Join-Path $env:ProgramData 'DriverBackupRestore\Logs'
    New-Item -ItemType Directory -Path $logFolder -Force | Out-Null
    $logFile = Join-Path $logFolder ('restore_{0}.log' -f (Get-Date -Format 'yyyyMMdd_HHmmss'))

    $logging = Start-Log $logFile
    try {
        New-DriverRestorePoint
        & "$env:SystemRoot\System32\pnputil.exe" /add-driver (Join-Path $Source '*.inf') /subdirs /install | Out-Host
        $code = $LASTEXITCODE

        # 259: nothing more to install. 1641 and 3010: reboot initiated or required.
        if ($code -eq 0 -or $code -eq 259) {
            Write-Host 'Restore completed. A reboot is recommended.' -ForegroundColor Green
            $result = $ExitSuccess
        }
        elseif ($code -eq 3010 -or $code -eq 1641) {
            Write-Host 'Restore completed. A reboot is required.' -ForegroundColor Yellow
            $result = $ExitRebootRequired
        }
        else {
            throw "PnPUtil failed with exit code $code. Check the log for details."
        }
        Write-Host "Log file: $logFile"
    }
    finally {
        if ($logging) { Stop-Transcript | Out-Null }
    }

    if (-not $NoPause -and (Confirm-Step 'Restart the computer now?')) { Restart-Computer -Force }
    return $result
}

function Show-Menu {
    Clear-Host
    Write-Host "Driver Backup and Restore $ScriptVersion"
    Write-Host ''
    Write-Host '  [1] Back up all third-party drivers'
    Write-Host '  [2] Restore drivers from a backup folder'
    Write-Host '  [3] Open Device Manager (manual restore)'
    Write-Host '  [Q] Quit'
    Write-Host ''
    switch (Read-Host 'Your choice') {
        '1' { return 'Backup' }
        '2' { return 'Restore' }
        '3' { return 'DeviceManager' }
        'q' { return 'Quit' }
        default { return $null }
    }
}

# Main
if ($NoPause -and -not $Action) {
    Write-Host '-NoPause requires -Action.' -ForegroundColor Red
    exit $ExitError
}

if (-not (Test-IsAdministrator)) {
    exit (Start-ElevatedInstance)
}

$exitCode = $ExitSuccess
try {
    $selected = $Action
    while (-not $selected) { $selected = Show-Menu }

    switch ($selected) {
        'Backup' { $exitCode = Invoke-DriverBackup -Destination $Path }
        'Restore' { $exitCode = Invoke-DriverRestore -Source $Path }
        'DeviceManager' { Start-Process 'devmgmt.msc' }
        'Quit' { exit $ExitSuccess }
    }
    if ($exitCode -eq $ExitCancelled) { Write-Host 'Operation cancelled.' }
}
catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = $ExitError
}

if (-not $NoPause) { Read-Host 'Press Enter to exit' | Out-Null }
exit $exitCode
