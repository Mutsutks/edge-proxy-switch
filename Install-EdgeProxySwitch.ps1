#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

function Test-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $PSCommandPath + '"'))
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $arguments | Out-Null
    } catch {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.MessageBox]::Show("需要管理员权限才能安装 Edge 代理开关。`n`n$($_.Exception.Message)", 'Edge 代理开关 - 安装', 'OK', 'Warning') | Out-Null
    }
    exit
}

$sourceDir = $PSScriptRoot
$sourceScript = Join-Path $sourceDir 'EdgeProxySwitch.ps1'
if (-not (Test-Path -LiteralPath $sourceScript)) {
    throw "找不到 $sourceScript"
}

$targetDir = Join-Path $env:LOCALAPPDATA 'EdgeProxySwitch'
New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
$targetScript = Join-Path $targetDir 'EdgeProxySwitch.ps1'
Copy-Item -LiteralPath $sourceScript -Destination $targetScript -Force

$ws = New-Object -ComObject WScript.Shell
$powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$edgeIcon = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe,0'

function New-SwitchShortcut([string]$ShortcutPath) {
    $parent = Split-Path -Parent $ShortcutPath
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $sc = $ws.CreateShortcut($ShortcutPath)
    $sc.TargetPath = $powershell
    $sc.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $targetScript + '"'
    $sc.WorkingDirectory = $targetDir
    $sc.IconLocation = $edgeIcon
    $sc.Description = '切换 Edge：直连 / 跟随系统代理'
    $sc.Save()
}

$desktop = [Environment]::GetFolderPath('Desktop')
$startMenu = [Environment]::GetFolderPath('Programs')
$desktopShortcut = Join-Path $desktop 'Edge 代理开关.lnk'
$startMenuShortcut = Join-Path $startMenu 'Edge 代理开关.lnk'
New-SwitchShortcut $desktopShortcut
New-SwitchShortcut $startMenuShortcut

$policyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
if (-not (Test-Path -LiteralPath $policyKey)) {
    New-Item -Path $policyKey -Force | Out-Null
}
New-ItemProperty -LiteralPath $policyKey -Name 'ProxySettings' -Value '{"ProxyMode":"direct"}' -PropertyType String -Force | Out-Null

try {
    $log = Join-Path $sourceDir 'install.log'
    @(
        'time=' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        'targetScript=' + $targetScript
        'desktopShortcut=' + $desktopShortcut
        'startMenuShortcut=' + $startMenuShortcut
    ) | Set-Content -LiteralPath $log -Encoding UTF8
} catch { }

Add-Type -AssemblyName System.Windows.Forms
$message = "开关已装好：桌面和开始菜单都有「Edge 代理开关」。`n`n当前状态：Edge 直连（不走代理）。Chrome 和 Hubstudio 不受影响。`n`n如果 Edge 已经打开，请完全退出后重新打开生效。"
[System.Windows.Forms.MessageBox]::Show($message, 'Edge 代理开关 - 安装', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
