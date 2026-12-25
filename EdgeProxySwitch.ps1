#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Toggle', 'Direct', 'System')]
    [string]$Mode = 'Toggle'
)

$ErrorActionPreference = 'Stop'

function Test-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
    $arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', ('"' + $PSCommandPath + '"'))
    if ($Mode -ne 'Toggle') {
        $arguments += @('-Mode', $Mode)
    }
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $arguments | Out-Null
    } catch {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.MessageBox]::Show("需要管理员权限才能切换 Edge 代理。`n`n$($_.Exception.Message)", 'Edge 代理开关', 'OK', 'Warning') | Out-Null
    }
    exit
}

$policyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge'
$valueName = 'ProxySettings'

$raw = $null
if (Test-Path -LiteralPath $policyKey) {
    $props = Get-ItemProperty -LiteralPath $policyKey -ErrorAction SilentlyContinue
    if ($props -and ($props.PSObject.Properties.Name -contains $valueName)) {
        $raw = [string]$props.$valueName
    }
}

$currentlyDirect = $false
if (-not [string]::IsNullOrWhiteSpace($raw)) {
    try {
        $parsed = $raw | ConvertFrom-Json
        if ($parsed.ProxyMode -eq 'direct') { $currentlyDirect = $true }
    } catch {
        # 不是合法的 JSON，就当作“不是直连”，切换时会覆盖为直连策略
    }
}

$action = $Mode
if ($Mode -eq 'Toggle') {
    if ($currentlyDirect) { $action = 'System' } else { $action = 'Direct' }
}

if ($action -eq 'Direct') {
    if (-not (Test-Path -LiteralPath $policyKey)) {
        New-Item -Path $policyKey -Force | Out-Null
    }
    New-ItemProperty -LiteralPath $policyKey -Name $valueName -Value '{"ProxyMode":"direct"}' -PropertyType String -Force | Out-Null
    $state = '直连（不走代理）'
    $detail = 'Edge 现在强制直连；Chrome 和 Hubstudio 指纹浏览器保持原样。'
} else {
    if (Test-Path -LiteralPath $policyKey) {
        $props = Get-ItemProperty -LiteralPath $policyKey -ErrorAction SilentlyContinue
        if ($props -and ($props.PSObject.Properties.Name -contains $valueName)) {
            Remove-ItemProperty -LiteralPath $policyKey -Name $valueName -ErrorAction SilentlyContinue
        }
    }
    $state = '跟随系统代理'
    $detail = 'Edge 现在跟随系统代理：Clash Plus 开着时会走代理，关掉时就是直连。Chrome 和 Hubstudio 不受影响。'
}

try {
    $log = Join-Path $PSScriptRoot 'EdgeProxySwitch.log'
    ('{0}  mode={1}  result={2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Mode, $action) | Add-Content -LiteralPath $log -Encoding UTF8
} catch { }

$message = "Edge 代理已切换为：$state`n`n$detail`n`n如果 Edge 已经打开且没有立即生效，请完全退出 Edge（所有窗口）后重新打开。"
try {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show($message, 'Edge 代理开关', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
} catch {
    Write-Host $message
}
