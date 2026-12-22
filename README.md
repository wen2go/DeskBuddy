# 工位搭子 · DeskBuddy

坐久了，奶龙会带你做工位运动，提醒你喝水、起来站一会儿。从 20 个动作里挑几个加入计划，分别设定间隔。平时把奶龙缩小放在桌面角落，开会时可以暂停一小时。

## 下载

| 平台 | v1.6.2 下载 | 安装前请看 |
| --- | --- | --- |
| macOS 13 及以上 · Apple 芯片 / Intel | [Mac 通用版 ZIP](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-macOS-universal.zip) | [安装](#macos) · [首次打开被拦截](#首次打开被拦截怎么办) |
| Windows 10 / 11 x64 | [MSI 安装版](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Windows-x64.msi) · [ZIP 免安装版](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Windows-x64.zip) | [安装与卸载](#windows-x64) · 两种版本均未签名 |
| 鸿蒙电脑 HarmonyOS 5.1+ · API 18 | [完整源码 ZIP](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Source.zip) · [未签名 HAP](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-HarmonyOS-PC-unsigned.hap) | **HAP 无法直接安装**，请[配置调试签名](#鸿蒙电脑) |

Windows 和鸿蒙电脑版供试用，已通过构建与提醒逻辑测试，尚未在目标设备实测窗口表现和 CPU 占用。下方动图展示 macOS 版，其他平台的窗口和控件有所不同。

[下载校验](#下载校验) · [版本记录](https://github.com/wen2go/DeskBuddy/releases) · [查看全部动作](动作一览.png) · [从源码构建](#本地构建)

![奶龙偷瞄、打哈欠、伸展、喝水、踏步和打卡的动画预览](动作预览.gif)

### 方块跟练

在「动作库」→「坐姿练习」里找到「提肛训练」，点播放键或「试练」。看右侧的方块就能预判下一拍。**方块触线时轻提，完全消失时放松。** 方块越长，保持时间越久。

![奶龙方块跟练，绿色慢收、紫色快提、橙色保持。方块落到底线后逐渐消失](方块跟练.gif)

动图是 16 秒原速节选，依次展示慢收、快提和保持。完整跟练共 90 秒，[查看每段的次数和时长](#跟练提示)。

### 六种表情

待机时奶龙会歪头偷瞄。自动运动和站立提醒前 3 秒，它会先捂嘴打个哈欠。伸懒腰时眯眼笑，喝水时鼓起脸颊，起身时握拳加油。点「完成」或「喝好啦」后，它会眨眼送你一颗爱心。

![六种表情的近景动图](表情预览.gif)

## 安装

### macOS

1. 下载并解压 `DeskBuddy-macOS-universal.zip`，把「工位搭子.app」拖进「应用程序」。更新时先从菜单栏的爪印菜单退出旧版，再替换应用。原有偏好和当日完成次数会保留。
2. 双击打开，点「提醒计划」中的播放按钮试一次。关掉面板后仍会提醒，点菜单栏的爪印可以重新打开。

#### 首次打开被拦截怎么办

工位搭子使用本机临时签名，尚未经过 Apple 公证。如果 macOS 提示**无法验证开发者**或**无法检查是否包含恶意软件**，请先确认安装包来自[本仓库的 Releases](https://github.com/wen2go/DeskBuddy/releases)，并核对下载文件。只有在信任来源且确认文件未被修改时，才按以下步骤操作。

1. 在「应用程序」里双击「工位搭子」，看到上述提示后关闭弹窗，保留 App。
2. 在 **1 小时内**打开苹果菜单 →「系统设置」→「隐私与安全性」，向下滚动到「安全性」。
3. 找到「工位搭子」对应的提示，点「仍要打开」。再次确认应用名称，按提示验证身份并点「打开」。以后通常可以直接双击启动。

**找不到按钮？** 再双击一次 App，随即回到「隐私与安全性」查看。公司管理的 Mac 可能限制此操作，请联系管理员。

**如果提示「已损坏」「将损坏你的电脑」或检测到恶意软件，请停止打开。** 不要关闭系统安全保护。若下载文件损坏，请从 Releases 重新下载并核对校验值。详见 [Apple 官方说明](https://support.apple.com/zh-cn/102445)。

### Windows x64

适用于 Windows 10 / 11 x64，需要 [.NET Framework 4.8 或更高版本](https://dotnet.microsoft.com/zh-cn/download/dotnet-framework/net48)。更新或切换安装方式前，右键托盘图标选「退出工位搭子」。

- **[MSI 安装版](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Windows-x64.msi)**　下载并核对[MSI 校验文件](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Windows-x64.msi.sha256)，双击 `DeskBuddy-1.6.2-Windows-x64.msi`。程序仅安装到当前用户的 `%LOCALAPPDATA%\Programs\DeskBuddy`。从桌面或开始菜单打开「工位搭子」，在「设置 → 应用」中搜索 DeskBuddy 即可卸载。
- **[ZIP 免安装版](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Windows-x64.zip)**　右键 ZIP 选「全部解压」。保留同一目录下的 `DeskBuddy.exe` 和 `DeskBuddy.exe.config`，双击 EXE 启动。

两种方式共用 `%LOCALAPPDATA%\DeskBuddy\settings.json`，切换、升级和卸载 MSI 均保留提醒计划和打卡记录。关闭面板后仍会提醒，单击托盘图标可重新打开。找不到奶龙时，右键托盘图标选「找回奶龙」。

**MSI 和 EXE 均未签名**，Windows 可能提示「未知发布者」或显示 SmartScreen 警告。请先确认来源并[校验文件](#下载校验)。如果安全软件报告具体威胁、公司策略禁止运行或无法确认来源，请停止运行，不要关闭防护或添加排除项。参阅[微软应用保护说明](https://support.microsoft.com/zh-cn/windows/security/windows-security/app-browser-control-in-the-windows-security-app)。

### 鸿蒙电脑

仅面向 [PC/2in1](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/module-configuration-file/)，不适用于手机。**本次提供的是开发者试用版，未签名的 HAP 不能直接安装到真机。**

1. 下载并解压 [DeskBuddy-1.6.2-Source.zip](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Source.zip)。GitHub 自动生成的 `Source code (zip)` 和 `Source code (tar.gz)` 对应原 macOS 标签，缺少两个新增工程。
2. 用 DevEco Studio 打开解压后的 `DeskBuddy/HarmonyOS` 目录，安装 HarmonyOS 5.1（API 18）SDK 并同步工程。
3. 连接并选择调试设备，登录自己的华为开发者账号，按[华为调试签名指南](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/ide-hmos-signing/)配置工程签名，选择 `entry` 运行。调试签名仅适用于授权设备。请勿公开证书、私钥或签名配置。
4. 在自由窗口中点「收起为桌宠」，拖动奶龙换位置，单击返回面板。应用只申请窗口置顶权限。**请保持面板或桌宠可见**，最小化、关闭或后台冻结会影响提醒。实际最小尺寸和置顶效果取决于[系统窗口管理](https://developer.huawei.com/consumer/cn/doc/harmonyos-faqs/faqs-multi-device-deployment-8/)。

## 下载校验

在下载目录运行对应命令，核对 SHA-256。Windows MSI 请查看独立的[MSI 校验文件](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/DeskBuddy-1.6.2-Windows-x64.msi.sha256)，ZIP 和 HAP 请查看 [SHA256SUMS.txt](https://github.com/wen2go/DeskBuddy/releases/download/v1.6.2/SHA256SUMS.txt) 中的同名文件。若不一致，请勿打开。校验通过只表示文件与发布包一致。

**Windows PowerShell** 可使用 [Get-FileHash](https://learn.microsoft.com/zh-cn/powershell/module/microsoft.powershell.utility/get-filehash)。

```powershell
# 安装版
Get-FileHash .\DeskBuddy-1.6.2-Windows-x64.msi -Algorithm SHA256
# 免安装版
Get-FileHash .\DeskBuddy-1.6.2-Windows-x64.zip -Algorithm SHA256
```

**macOS 终端** 可用以下命令。校验源码或 HAP 时换成对应文件名。

```sh
shasum -a 256 DeskBuddy-macOS-universal.zip
```

## 提醒计划

| 类别 | 默认间隔 | 每次示范 |
| --- | --- | --- |
| 工位运动 | 45 分钟 | 默认轮换 20 个动作，可改为指定动作分别提醒 |
| 喝水 | 50 分钟 | 20 秒 |
| 站立 | 60 分钟 | 60 秒 |

三类提醒可以单独开关、调整间隔，同时到期会错开。也可以设为仅周一至周五 09:00–18:00 提醒，或临时暂停 1 小时。重新启动、暂停结束或进入工作时段后重新计时。

- 在「动作库」里选坐姿或站姿练习，跟着奶龙和卡片上的倒计时做。做椅子坐立时用稳固的无轮椅，感到疼痛或眩晕就停下。
- 点「完成」或「喝好啦」才会计入今天的次数。忙的时候可以选「5 分钟后」，也可以点「跳过」或提醒卡片上的关闭按钮。
- 拖动桌宠换位置，单击打开面板。macOS 和 Windows 还支持右键快捷菜单。

### 从动作库加入提醒计划

1. 在「提醒计划」点「从动作库添加」，选坐姿或站姿，点具体动作旁的「加入计划」。第一次加入后，工位运动将只提醒你选中的动作。
2. 回到「提醒计划」，每个动作各占一行。可以把耸肩放松设为每 20 分钟一次、坐姿抬膝设为每 45 分钟一次，也可以单独关闭、试播或查看今日完成次数。
3. 在计划里点减号或「移出」，也可在动作库点「已加入」。移出计划的动作仍留在库中。移出最后一个动作会暂停运动提醒，点「恢复轮换」可重新启用原有轮换。喝水和站立始终独立。

点「自建动作」可以沿用一段奶龙示范，填写新名称、提示和时长（5–300 秒）。自建动作可参与轮换或单独加入计划。删除自建动作会将它从计划中一并移除。macOS 旧版移除的内置动作可在「恢复」菜单中加回。

### 跟练提示

运动开始前有 3 秒准备时间。卡片会突出当前步骤、换侧或放松的提示，并显示示范轮次、剩余时间和进度。计数跟随示范节奏，应用不会检测身体动作。

「坐姿练习」里的**提肛训练**替代了「夹臀放松」和「工位提肛」。倒数 3 秒后进入 90 秒跟练。先用 1 秒坐稳，换段时各休息 2 秒。

跟练时会显示[下落的方块](#方块跟练)。开启 macOS「减弱动态效果」时，方块位置随提示分步更新。

| 阶段 | 示范次数 | 每次上提并保持 | 每次放松 |
| --- | ---: | ---: | ---: |
| 慢收 | 15 | 1 秒 | 1 秒 |
| 快提 | 25 | 0.5 秒 | 0.7 秒 |
| 保持 | 10 | 1.5 秒 | 1 秒 |

50 次是示范次数，可以跳拍或提前停止。保持自然呼吸，臀腿放松，每次之间充分放松。可参考 [NHS 盆底肌练习说明](https://www.leedsth.nhs.uk/patients/resources/pelvic-floor-muscle-exercises-and-bladder-advice/)。跟练结束后卡片会停留 4 秒，点「完成」记一次打卡。

macOS 旧计划中两个动作都会迁移到「提肛训练」。如已同时添加两项，会沿用「工位提肛」的提醒间隔和开关，合并当天的打卡次数。

### 待机奶龙

在「提醒计划」拖动「待机奶龙」滑杆，按 5% 一档调到原大的 25%–100%。提醒时奶龙自动恢复原大，结束后缩回去。macOS 和 Windows 可关闭待机显示，暂停和非工作时段也会隐藏待机奶龙。鸿蒙电脑保留桌宠入口，暂停时可单击回到面板。

## 轻量与隐私

macOS 版使用 SwiftUI 和 AppKit。面板和桌宠共用当前动作的画面，由 macOS 循环播放。关掉面板后，待机时仅在提醒到期、暂停结束、工作模式整点或跨天时更新。启用系统的「减弱动态效果」后会显示静态姿势。

Windows 使用 WPF，鸿蒙电脑使用 ArkUI。三个版本安装后都可离线运行，无需登录应用。偏好、桌宠位置和当日完成次数保存在本机，平台之间不自动同步。

## 本地构建

打包 Windows MSI 请使用 [main 分支的打包脚本](PORTS.md#构建-windows-安装包)。Windows 和鸿蒙电脑请查看[构建与测试命令](PORTS.md#开发与验证)。两个工程共用的动画资源已包含在仓库和三端完整源码包中。

在 Mac 上安装 Xcode 或带 macOS SDK 的 Command Line Tools，然后运行

```sh
git clone https://github.com/wen2go/DeskBuddy.git
cd DeskBuddy
./build.sh
```

脚本先运行提醒逻辑测试，再生成图标、编译并签名，在项目根目录生成「工位搭子.app」。提醒计划见 [Reminders.swift](Sources/Reminders.swift)，跟练节奏见 [Practice.swift](Sources/Practice.swift)，角色绘制见 [Dragon.swift](Sources/Dragon.swift)。

## 许可

源码和构建脚本采用 [MIT 许可](LICENSE)。本项目为非官方作品，奶龙角色、图片素材、图标和预览图不包含在 MIT 许可中，相关权利归原权利人所有。
