# Local read-only counters. Only thresholded contributor names are printed; no command lines, paths or errors.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Read-LocalMetric {
    param([string]$ClassName, [string[]]$Fields, [string]$Filter, [string]$Namespace = 'root/cimv2')
    $options = @{ClassName=$ClassName; Property=$Fields; OperationTimeoutSec=3; ErrorAction='Stop'; Namespace=$Namespace}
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
$totalMemoryMiB = 0.0
if ($platform.TotalVisibleMemorySize -gt 0) {
    $totalMemoryMiB = [double]$platform.TotalVisibleMemorySize / 1024
    'RAM_MiB={0}' -f [math]::Round($totalMemoryMiB)
}
if ($platform.Version -match '^[0-9]+\.[0-9]+\.[0-9]+$') { 'version=' + $platform.Version }
$computer = Read-LocalMetric 'Win32_ComputerSystem' @('NumberOfLogicalProcessors')
if ($null -ne $computer.NumberOfLogicalProcessors) { 'logical_cpus=' + [int]$computer.NumberOfLogicalProcessors }

$powerRows = @(Read-LocalMetric -Namespace 'root/wmi' -ClassName 'BatteryStatus' -Fields @('PowerOnline'))
$onlineValues = @($powerRows | Where-Object { $null -ne $_.PowerOnline } | ForEach-Object { [bool]$_.PowerOnline })
if ($onlineValues -contains $true) { 'power_source=ac' }
elseif ($onlineValues.Count -gt 0) { 'power_source=battery' }
else { 'power_source=unknown' }

$planRows = @(Read-LocalMetric -Namespace 'root/cimv2/power' -ClassName 'Win32_PowerPlan' -Fields @('InstanceID','IsActive'))
$activePlan = $planRows | Where-Object { $_.IsActive -eq $true } | Select-Object -First 1
$planType = 'unknown'
if ($activePlan -and $activePlan.InstanceID) {
    $planId = ([string]$activePlan.InstanceID).ToLowerInvariant()
    if ($planId -match '381b4222-f694-41f0-9685-ff5bb260df2e') { $planType = 'balanced' }
    elseif ($planId -match 'a1841308-3541-4fab-bc81-f71556f20b4a') { $planType = 'power_saver' }
    elseif ($planId -match '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c') { $planType = 'high_performance' }
    else { $planType = 'custom' }
}
'power_plan=' + $planType

if ($env:SystemDrive -match '^[A-Za-z]:$') {
    $volume = Read-LocalMetric 'Win32_LogicalDisk' @('Size','FreeSpace') "DeviceID='$env:SystemDrive'"
    if ($volume.Size -gt 0 -and $null -ne $volume.FreeSpace) {
        'free_GiB={0} total_GiB={1} free_pct={2}' -f [math]::Round($volume.FreeSpace / 1GB,1), [math]::Round($volume.Size / 1GB,1), [math]::Round(100.0 * $volume.FreeSpace / $volume.Size,1)
    }
}
$started = Get-Date
$cpuValues = @()
$availableValues = @()
$pagesReadValues = @()
$diskBusyValues = @()
$diskQueueValues = @()
foreach ($sample in 1..3) {
    if ($sample -gt 1) { Start-Sleep -Seconds 3 }
    "sample=$sample"
    $cpu = Read-LocalMetric 'Win32_PerfFormattedData_PerfOS_Processor' @('PercentProcessorTime') "Name='_Total'"
    $mem = Read-LocalMetric 'Win32_PerfFormattedData_PerfOS_Memory' @('AvailableMBytes','PagesInputPersec')
    $io = Read-LocalMetric 'Win32_PerfFormattedData_PerfDisk_PhysicalDisk' @('PercentIdleTime','AvgDiskQueueLength') "Name='_Total'"
    if ($null -ne $cpu.PercentProcessorTime) {
        $cpuValue = [long]$cpu.PercentProcessorTime
        'cpu_busy_pct=' + $cpuValue
        $cpuValues += $cpuValue
    }
    if ($null -ne $mem.AvailableMBytes) {
        $availableMiB = [long]$mem.AvailableMBytes
        'available_MiB=' + $availableMiB
        if ($totalMemoryMiB -gt 0) { 'available_pct={0}' -f [math]::Round(100.0 * $availableMiB / $totalMemoryMiB,1) }
        $availableValues += $availableMiB
    }
    if ($null -ne $mem.PagesInputPersec) {
        $pagesRead = [long]$mem.PagesInputPersec
        'pages_read_per_sec=' + $pagesRead
        $pagesReadValues += $pagesRead
    }
    if ($null -ne $io.PercentIdleTime -and $io.PercentIdleTime -le 100) {
        $diskBusy = 100 - [int]$io.PercentIdleTime
        'disk_busy_pct=' + $diskBusy
        $diskBusyValues += $diskBusy
    }
    if ($null -ne $io.AvgDiskQueueLength) {
        $diskQueue = [long]$io.AvgDiskQueueLength
        'disk_queue=' + $diskQueue
        $diskQueueValues += $diskQueue
    }
    $rows = Read-LocalMetric 'Win32_PerfFormattedData_PerfProc_Process' @('Name','PercentProcessorTime','WorkingSetPrivate')
    $totals = @{}
    $processes = @{}
    foreach ($row in $rows) {
        $name = (([string]$row.Name -replace '#[0-9]+$','') -replace '[\t\r\n"]',' ').Trim()
        if (!$name -or $name -eq '_Total' -or $name -eq 'Idle') { continue }
        if ($null -eq $row.PercentProcessorTime -or $null -eq $row.WorkingSetPrivate) { continue }
        $cpuValue = [double]$row.PercentProcessorTime
        $bytesValue = [double]$row.WorkingSetPrivate
        if (!$processes.ContainsKey($name)) { $processes[$name] = @{Cpu=0.0; Bytes=0.0} }
        $processes[$name].Cpu += $cpuValue
        $processes[$name].Bytes += $bytesValue
        $group = Get-CheckupGroup $name
        if (!$group) { continue }
        if (!$totals.ContainsKey($group)) { $totals[$group] = @{Cpu=0.0; Bytes=0.0} }
        $totals[$group].Cpu += $cpuValue
        $totals[$group].Bytes += $bytesValue
    }
    foreach ($group in $totals.Keys) {
        $item = $totals[$group]
        if ($item.Cpu -ge 10 -or $item.Bytes -ge 768MB) {
            '{0} cpu_one_core_pct={1} private_MiB={2}' -f $group,[math]::Round($item.Cpu,1),[math]::Round($item.Bytes / 1MB)
        }
    }
    $shown = @{}
    $topCpu = @($processes.GetEnumerator() | Where-Object { $_.Value.Cpu -ge 10 } | Sort-Object { $_.Value.Cpu } -Descending | Select-Object -First 5)
    foreach ($entry in $topCpu) {
        $shown[$entry.Key] = $true
        'process name="{0}" cpu_one_core_pct={1} private_MiB={2}' -f $entry.Key,[math]::Round($entry.Value.Cpu,1),[math]::Round($entry.Value.Bytes / 1MB)
    }
    $topMem = @($processes.GetEnumerator() | Where-Object { -not $shown.ContainsKey($_.Key) -and $_.Value.Bytes -ge 768MB } | Sort-Object { $_.Value.Bytes } -Descending | Select-Object -First 5)
    foreach ($entry in $topMem) {
        'process name="{0}" cpu_one_core_pct={1} private_MiB={2}' -f $entry.Key,[math]::Round($entry.Value.Cpu,1),[math]::Round($entry.Value.Bytes / 1MB)
    }
}
'samples=3'
'sample_seconds_total={0}' -f [math]::Round(((Get-Date) - $started).TotalSeconds)
'cpu_valid_samples={0}' -f $cpuValues.Count
if ($cpuValues.Count -gt 0) {
    'cpu_busy_min_pct={0} cpu_busy_max_pct={1}' -f (($cpuValues | Measure-Object -Minimum).Minimum), (($cpuValues | Measure-Object -Maximum).Maximum)
}
if ($availableValues.Count -gt 0) {
    'available_MiB_min={0} available_MiB_max={1}' -f (($availableValues | Measure-Object -Minimum).Minimum), (($availableValues | Measure-Object -Maximum).Maximum)
}
if ($pagesReadValues.Count -gt 0) { 'pages_read_max_per_sec={0}' -f (($pagesReadValues | Measure-Object -Maximum).Maximum) }
if ($diskBusyValues.Count -gt 0) { 'disk_busy_max_pct={0}' -f (($diskBusyValues | Measure-Object -Maximum).Maximum) }
if ($diskQueueValues.Count -gt 0) { 'disk_queue_max={0}' -f (($diskQueueValues | Measure-Object -Maximum).Maximum) }
