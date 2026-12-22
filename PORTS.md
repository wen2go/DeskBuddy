# 工位搭子 1.6.2 · Windows 和鸿蒙电脑

两个版本都可以离线使用。默认每 45 分钟轮换一次工位运动，每 50 分钟提醒喝水，每 60 分钟提醒站立。设置、位置和打卡次数保存在本机，各平台独立计时。

## Windows x64

适用于装有 [.NET Framework 4.8](https://dotnet.microsoft.com/download/dotnet-framework/net48) 或更高版本的 Windows 10 / 11 x64。

1. 选择一种方式安装。升级或从 ZIP 切换到 MSI 前，请先右键托盘图标，选「退出工位搭子」。
   - **MSI 安装版** 先核对同名 `.msi.sha256` 文件，再双击 MSI。仅安装到当前用户的 `%LOCALAPPDATA%\Programs\DeskBuddy`，不设置开机启动。安装后，从桌面或开始菜单打开「工位搭子」。可在「设置 → 应用」中搜索 DeskBuddy 卸载。卸载时保留个人设置和记录。
   - **ZIP 免安装版** 将 `DeskBuddy-1.6.2-Windows-x64.zip` 整包解压到一个目录，保留同目录的 `DeskBuddy.exe.config`，双击 `DeskBuddy.exe`。
2. 关闭主面板后，程序留在系统托盘。拖动奶龙换位置，单击奶龙或托盘图标打开面板。右键托盘图标可以找回奶龙或完全退出。
3. 在「提醒计划」可将待机奶龙缩至 25%，也可关闭「显示」，只在提醒时出现。设置保存在 `%LOCALAPPDATA%\DeskBuddy\settings.json`。

当前 MSI 和 EXE 没有 Windows 代码签名。可在 PowerShell 中运行 `Get-FileHash .\DeskBuddy-1.6.2-Windows-x64.msi -Algorithm SHA256` 并逐位核对。若安全软件报告具体威胁，请停止运行，保留告警详情，不要关闭防护或添加排除项。

## 鸿蒙电脑

目标为 HarmonyOS 5.1（API 18）及以上的 [PC/2in1 设备](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/module-configuration-file/)。应用使用 ArkUI 自由窗口，仅申请窗口置顶权限。

**文件名中含 unsigned 的 HAP 未签名，不能直接安装到真机。** 要在自己的电脑调试，请下载[三端完整源码包](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Source.zip)，参照[华为调试签名说明](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/ide-hmos-signing/)操作。

1. 解压源码，用 DevEco Studio 打开其中的 `HarmonyOS` 目录，安装对应 SDK，等待项目同步。
2. 连接并选择调试设备，在项目签名设置中登录自己的开发者账号，配置调试签名。若包名已被占用，在 `AppScope/app.json5` 中改用自己账号下可用的包名。请勿提交签名配置、证书和密钥。
3. 选择 `entry` 并运行。个人调试签名仅供授权设备使用，公开分发需要另行配置发布签名。

点「收起为桌宠」可换成可拖动的奶龙，单击回到面板。跟练开始时窗口自动展开，结束后恢复待机尺寸。请保持面板或桌宠可见，系统最小化、关闭窗口或冻结后台应用时无法保证准时提醒。暂停期间仍可点击小奶龙恢复提醒。窗口最小尺寸和置顶效果受系统窗口管理限制，可参考[华为自由窗口说明](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-multi-device-deployment-8/)。

## 第一次试用

- 进入「动作库」选坐姿或站姿。点播放键或「试练」立即预览，点「加入计划」按动作单独设定间隔。移出最后一个运动后可恢复轮换。喝水和站立独立控制。
- 「自建动作」可套用已有示范并指定名称、提示和 5–300 秒时长。删除自建动作会同时移除其计划。
- 选择「坐姿练习」中的「提肛训练」，倒数 3 秒后开始。方块触线时轻提，完全消失时放松。90 秒内依次示范 15 次慢收、25 次快提、10 次保持。可随时跳过，只有点「完成」才计入今天的次数。
- 可把两个提醒调成 1 分钟来检查错峰显示。选择「5 分钟后」会重试同一个动作。完成测试后调回常用间隔。

## 开发与验证

两端共用 `HarmonyOS/entry/src/main/resources/rawfile` 下的动作表和动画帧。Windows 在构建时将它们嵌入 EXE，鸿蒙将它们打进 HAP。源码包已包含资源。仅在修改 Mac 的动作或绘制代码后，才需要在安装了 Swift 和 Python 3 的 Mac 上运行 `./Tools/export-desktop.sh` 重新导出。

在源码根目录用 .NET 8 SDK 编译 Windows 版，输出文件位于 `Windows/bin/Release/net48/`。第二条命令检查提醒规则、动作帧、EXE 架构及资源。

```sh
dotnet build Windows/DeskBuddy.csproj -c Release
dotnet run --project Tests/Windows -c Release
```

### 构建 Windows 安装包

在 Ubuntu 或 WSL 中，请使用 [main 分支源码](https://github.com/wen2go/DeskBuddy/tree/main) 运行上面的编译和测试，再在同一目录执行以下命令。原 v1.6.2 源码压缩包中尚无 MSI 打包脚本。

```sh
sudo apt-get install python3 wixl msitools
python3 Tools/package-windows.py
(cd dist && sha256sum -c DeskBuddy-*-Windows-x64.msi.sha256)
```

脚本从 Windows 工程读取版本，生成独立的 x64 MSI 和 SHA-256 文件。它会回读中文名称和快捷方式，解包核对 EXE、配置与许可证。发布更新时递增 `Windows/DeskBuddy.csproj` 中的版本号，保持安装器的 UpgradeCode 不变。

也可以从 GitHub Actions 手动运行 [Windows MSI 工作流](.github/workflows/windows-msi.yml)。运行成功后，下载 `DeskBuddy-Windows-x64` 产物并解压，里面是未签名的 MSI 和配套校验文件。工作流不会自动发布 Release。

### 构建鸿蒙版

在已配置华为 Command Line Tools、SDK 和 JDK 17 的环境下构建鸿蒙版。第一条命令用 Node.js 24 或更新版本独立检查跟练计时和提醒计划。

```sh
node Tests/HarmonyChecks.mjs
cd HarmonyOS
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=release assembleHap --no-daemon
```

HAP 输出到 `entry/build/default/outputs/default/`。未配置签名时只生成未签名包。

本次试用版完成了构建和逻辑测试，尚未在目标设备实测桌宠窗口、系统缩放和 CPU 占用。源码采用 MIT 许可，奶龙形象、图标及动画素材的权利归原权利人所有。
