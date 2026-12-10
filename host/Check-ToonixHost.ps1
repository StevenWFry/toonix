<#
.SYNOPSIS
  Read-only check of a Windows host for running a Linux guest in VirtualBox
  while Hyper-V is installed. Optionally applies recommended VM settings.

.DESCRIPTION
  Default mode changes nothing. Run it in a normal PowerShell; a few checks
  report more when run as Administrator.

  -Apply changes the named VM with VBoxManage modifyvm (VM must be powered
  off). It never touches Windows features, BCD, VBS or Defender settings.

.EXAMPLE
  .\Check-ToonixHost.ps1
  .\Check-ToonixHost.ps1 -VMName "Fedora"
  .\Check-ToonixHost.ps1 -VMName "Toonix" -Apply -Enable3D
#>
[CmdletBinding()]
param(
    [string]$VMName,
    [switch]$Apply,
    [switch]$Enable3D,
    [switch]$DisableAudio
)

function Section($t) { Write-Host "`n== $t" -ForegroundColor Cyan }
function Hint($t)    { Write-Host "   -> $t" -ForegroundColor Yellow }

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)

Section "Host"
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
"{0} build {1}" -f $os.Caption, $os.BuildNumber
"CPU: {0} ({1} cores / {2} threads)" -f $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors
"RAM: {0:N1} GB" -f ($cs.TotalPhysicalMemory / 1GB)
"Admin: $isAdmin"

Section "Hypervisor"
"HypervisorPresent: $($cs.HypervisorPresent)"
if ($cs.HypervisorPresent) {
    Hint "Windows hypervisor is running. VirtualBox must use the Windows Hypervisor Platform (NEM, green turtle icon). Expect slower CPU/IO than native VT-x."
}
if ($isAdmin) {
    foreach ($f in 'Microsoft-Hyper-V-All','HypervisorPlatform','VirtualMachinePlatform','Microsoft-Windows-Subsystem-Linux') {
        $s = (Get-WindowsOptionalFeature -Online -FeatureName $f -ErrorAction SilentlyContinue).State
        "{0,-36} {1}" -f $f, $s
    }
    $bcd = (bcdedit /enum '{current}') -match 'hypervisorlaunchtype'
    "BCD: $bcd"
} else {
    "Optional features / BCD: run as Administrator to see these."
}

Section "Virtualization-based security"
try {
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop
    $vbs = @{0='Off';1='Enabled, not running';2='Running'}[[int]$dg.VirtualizationBasedSecurityStatus]
    "VBS: $vbs"
    $svc = @{1='Credential Guard';2='Memory Integrity (HVCI)';3='System Guard';4='SMM protection';5='Kernel-mode HW stack protection';7='Hypervisor-protected paging'}
    $running = @($dg.SecurityServicesRunning | ForEach-Object { if ($svc.ContainsKey([int]$_)) { $svc[[int]$_] } elseif ($_ -ne 0) { "id $_" } })
    "Services running: " + ($(if ($running) { $running -join ', ' } else { 'none' }))
    if ($running -contains 'Memory Integrity (HVCI)') {
        Hint "Memory Integrity adds overhead to every VM exit. At work this is usually enforced by policy; ask before touching it."
    }
} catch { "Device Guard WMI not available: $($_.Exception.Message)" }

Section "Power and AV"
(powercfg /getactivescheme) -replace '^.*: ',''
if ($isAdmin) {
    try {
        $ex = (Get-MpPreference -ErrorAction Stop).ExclusionPath
        "Defender path exclusions: " + ($(if ($ex) { $ex -join '; ' } else { 'none' }))
        Hint "Real-time scanning of the 'VirtualBox VMs' folder hurts disk I/O. An exclusion helps, if IT allows it."
    } catch { "Defender: $($_.Exception.Message)" }
}

Section "VirtualBox"
$vbm = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
if (-not (Test-Path $vbm)) {
    if ($env:VBOX_MSI_INSTALL_PATH) { $vbm = Join-Path $env:VBOX_MSI_INSTALL_PATH 'VBoxManage.exe' }
}
if (-not (Test-Path $vbm)) { Write-Warning "VBoxManage.exe not found"; return }
$ver = & $vbm --version
"VirtualBox $ver"
if ($ver -notmatch '^7\.(2|[3-9])|^[8-9]\.') { Hint "Upgrade to the latest 7.2.x or newer: NEM support and AVX2 pass-through improved a lot in 7.2." }

if (-not $VMName) {
    "VMs:"; & $vbm list vms
    Hint "Re-run with -VMName <name> for a per-VM report."
    return
}

Section "VM '$VMName'"
$info = & $vbm showvminfo $VMName --machinereadable
if ($LASTEXITCODE -ne 0) { Write-Warning "VM not found"; return }
$kv = @{}
foreach ($l in $info) { if ($l -match '^"?([^"=]+)"?="?(.*?)"?$') { $kv[$Matches[1]] = $Matches[2] } }
$info | Select-String -Pattern '^(ostype|cpus|memory|vram|graphicscontroller|accelerate3d|paravirtprovider|effparavirtprovider|nictype\d|audio\w*|chipset|firmware|nested-hw-virt|hwvirtex|usb\w*|storagecontrollername\d|storagecontrollertype\d|clipboard|draganddrop|VMState)=' |
    ForEach-Object { "   $($_.Line)" }

if ([int]$kv['cpus'] -gt $cpu.NumberOfCores) { Hint "More vCPUs than physical cores. Under NEM, fewer vCPUs is often faster; try 4." }
if ($kv['graphicscontroller'] -ne 'vmsvga') { Hint "Use VMSVGA for Linux guests." }
if ($kv['nictype1'] -and $kv['nictype1'] -ne 'virtio') { Hint "Use the 'Paravirtualized Network (virtio-net)' adapter." }

$cfg = $kv['CfgFile']
if ($cfg) {
    $log = Join-Path (Split-Path $cfg) 'Logs\VBox.log'
    if (Test-Path $log) {
        Section "VBox.log execution engine ($log)"
        Select-String -Path $log -Pattern 'NEM:.*(Hypervisor|enabled|fall)|HM: HMR3Init|fall back to NEM|Paravirt|VMSVGA.*3D|GIM:' |
            Select-Object -First 15 | ForEach-Object { "   " + $_.Line.Trim() }
        if (Select-String -Path $log -Pattern 'NEM' -Quiet) { Hint "This VM runs on NEM (Hyper-V underneath). That is the main reason it feels slow." }
    }
}

if ($Apply) {
    Section "Applying recommended settings"
    if ($kv['VMState'] -notin @('poweroff','aborted')) { Write-Warning "Power the VM off first (state: $($kv['VMState']))."; return }
    $three = if ($Enable3D) { 'on' } else { 'off' }
    $vbArgs = @('modifyvm', $VMName,
        '--graphicscontroller', 'vmsvga', '--vram', '128', '--accelerate-3d', $three,
        '--paravirt-provider', 'default', '--nic-type1', 'virtio',
        '--mouse', 'usbtablet', '--nested-hw-virt', 'off', '--ioapic', 'on',
        '--clipboard-mode', 'bidirectional', '--drag-and-drop', 'bidirectional')
    if ($DisableAudio) { $vbArgs += @('--audio-enabled', 'off') }
    "VBoxManage $($vbArgs -join ' ')"
    & $vbm @args
    $i = 0
    while ($kv.ContainsKey("storagecontrollername$i")) {
        $n = $kv["storagecontrollername$i"]
        "VBoxManage storagectl $VMName --name `"$n`" --hostiocache on"
        & $vbm storagectl $VMName --name $n --hostiocache on
        $i++
    }
    Hint "Also tick 'Solid-state Drive' on the disk (Settings > Storage) so the guest uses the 'none' I/O scheduler."
}
