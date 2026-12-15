# Local read-only counters. Never print raw process names, command lines or errors.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Read-LocalMetric {
    param([string]$ClassName, [string[]]$Fields, [string]$Filter)
    $options = @{ClassName=$ClassName; Property=$Fields; OperationTimeoutSec=3; ErrorAction='Stop'}
    if ($Filter) { $options.Filter = $Filter }
    try { Get-CimInstance @options } catch { return }
}
function Get-CheckupGroup {
    param([string]$Image)
    switch -Regex ($Image -replace '#[0-9]+$','') {
        '^(chrome|msedge|firefox|brave|opera|comet)$' { return 'browser' }
        '^(SearchIndexer|SearchProtocolHost|SearchFilterHost)$' { return 'indexing' }
        '^(OneDrive|Dropbox|GoogleDriveFS)$' { return 'sync' }
        '^(Teams|ms-teams|Zoom|Webex|ZoomCefHelper)$' { return 'meetings' }
        '^(ChatGPT|Claude|Codex|TritonAI Harness)$' { return 'AI_apps' }
        '^(TiWorker|TrustedInstaller|MoUsoCoreWorker)$' { return 'updates' }
        '^dwm$' { return 'display' }
    }
}
'Windows'
$platform = Read-LocalMetric 'Win32_OperatingSystem' @('TotalVisibleMemorySize','Version')
if ($platform.TotalVisibleMemorySize -gt 0) {
    'RAM_MiB={0}' -f [math]::Round($platform.TotalVisibleMemorySize / 1024)
}
if ($platform.Version -match '^[0-9]+\.[0-9]+\.[0-9]+$') { 'version=' + $platform.Version }
if ($env:SystemDrive -match '^[A-Za-z]:$') {
    $volume = Read-LocalMetric 'Win32_LogicalDisk' @('Size','FreeSpace') "DeviceID='$env:SystemDrive'"
    if ($volume.Size -gt 0 -and $null -ne $volume.FreeSpace) {
        'free_GiB={0} free_pct={1}' -f [math]::Round($volume.FreeSpace / 1GB,1), [math]::Round(100.0 * $volume.FreeSpace / $volume.Size,1)
    }
}
foreach ($sample in 1..3) {
    if ($sample -gt 1) { Start-Sleep -Seconds 3 }
    "sample=$sample"
    $cpu = Read-LocalMetric 'Win32_PerfFormattedData_PerfOS_Processor' @('PercentProcessorTime') "Name='_Total'"
    $mem = Read-LocalMetric 'Win32_PerfFormattedData_PerfOS_Memory' @('AvailableMBytes','PagesInputPersec')
    $io = Read-LocalMetric 'Win32_PerfFormattedData_PerfDisk_PhysicalDisk' @('PercentIdleTime','AvgDiskQueueLength') "Name='_Total'"
    if ($null -ne $cpu.PercentProcessorTime) { 'cpu_busy_pct=' + [long]$cpu.PercentProcessorTime }
    if ($null -ne $mem.AvailableMBytes) { 'available_MiB=' + [long]$mem.AvailableMBytes }
    if ($null -ne $mem.PagesInputPersec) { 'pages_read_per_sec=' + [long]$mem.PagesInputPersec }
    if ($null -ne $io.PercentIdleTime -and $io.PercentIdleTime -le 100) { 'disk_busy_pct=' + (100 - [int]$io.PercentIdleTime) }
    if ($null -ne $io.AvgDiskQueueLength) { 'disk_queue=' + [long]$io.AvgDiskQueueLength }
    $rows = Read-LocalMetric 'Win32_PerfFormattedData_PerfProc_Process' @('Name','PercentProcessorTime','WorkingSetPrivate')
    $totals = @{}
    foreach ($row in $rows) {
        $group = Get-CheckupGroup $row.Name
        if (!$group -or $null -eq $row.PercentProcessorTime -or $null -eq $row.WorkingSetPrivate) { continue }
        if (!$totals.ContainsKey($group)) { $totals[$group] = @{Cpu=0.0; Bytes=0.0} }
        $totals[$group].Cpu += $row.PercentProcessorTime
        $totals[$group].Bytes += $row.WorkingSetPrivate
    }
    foreach ($group in $totals.Keys) {
        $item = $totals[$group]
        if ($item.Cpu -ge 10 -or $item.Bytes -ge 768MB) {
            '{0} cpu_one_core_pct={1} private_MiB={2}' -f $group,$item.Cpu,[math]::Round($item.Bytes / 1MB)
        }
    }
}
