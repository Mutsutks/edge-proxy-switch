# Edge 代理开关

让 Microsoft Edge 独立于 Windows 系统代理：代理客户端（例如 Clash Plus）开启系统代理时，Chrome、指纹浏览器等程序照常走代理，Edge 可以保持直连。

## 工作原理

通过 Edge 的 `ProxySettings` 企业策略控制 Edge 的代理行为：

- **直连（不走代理）**：`HKLM\SOFTWARE\Policies\Microsoft\Edge\ProxySettings = {"ProxyMode":"direct"}`
- **跟随系统代理**：删除 `ProxySettings` 这条值，Edge 回到默认行为

不修改 Windows 系统代理本身，也不影响其他程序。写入机器级策略需要管理员权限，因此切换时会弹一次 UAC。

## 安装

1. 下载或克隆本仓库。
2. 确保 `Install.cmd`、`Install-EdgeProxySwitch.ps1`、`EdgeProxySwitch.ps1` 在同一目录。
3. 双击 `Install.cmd`，在 UAC 提示中确认。

安装脚本会：

- 把 `EdgeProxySwitch.ps1` 复制到 `%LOCALAPPDATA%\EdgeProxySwitch`
- 在桌面和开始菜单创建「Edge 代理开关」快捷方式
- 把 Edge 当前设为直连

## 使用

双击桌面或开始菜单里的「Edge 代理开关」：

- **直连（不走代理）**：强制 Edge 忽略系统代理
- **跟随系统代理**：Edge 使用系统代理；系统代理开着时就走代理，关掉时就是直连

每次点击切换一次状态，并弹出提示框显示当前状态。如果 Edge 已经打开，切换后请完全退出所有 Edge 窗口再重新打开（必要时在任务管理器里结束残留的 `msedge.exe`）。

也可以用命令行指定状态：

```powershell
powershell -ExecutionPolicy Bypass -File EdgeProxySwitch.ps1 -Mode Direct
powershell -ExecutionPolicy Bypass -File EdgeProxySwitch.ps1 -Mode System
powershell -ExecutionPolicy Bypass -File EdgeProxySwitch.ps1 -Mode Toggle
```

## 注意事项

- 只在 **Windows 系统代理** 模式下有效。若代理软件使用 TUN / 虚拟网卡模式（例如 Clash Verge 的 TUN），Edge 策略无法阻止流量被 TUN 接管；这时需要在代理软件规则里把 `msedge.exe` 设为直连（mihomo 规则示例：`PROCESS-NAME,msedge.exe,DIRECT`）。
- 启用策略后，Edge 可能显示「由你的组织管理」。
- 需要 Windows 10/11、系统自带的 PowerShell 5.1 或更高版本。

## 卸载

1. 先双击开关，把状态切回「跟随系统代理」。
2. 删除桌面和开始菜单的「Edge 代理开关」快捷方式，以及 `%LOCALAPPDATA%\EdgeProxySwitch` 目录。
3. 以管理员身份打开 PowerShell 或终端，删除策略值：

   ```powershell
   Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name ProxySettings -ErrorAction SilentlyContinue
   ```
