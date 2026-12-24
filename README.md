# K70 Pulse

**[下载 macOS 安装包（DMG）](https://github.com/BlackTeaChan/corsair-audio-visualizer/releases/latest/download/K70-Pulse-macOS-Universal.dmg)** · [全部版本与校验值](https://github.com/BlackTeaChan/corsair-audio-visualizer/releases) · macOS 14.2+ · Intel / Apple Silicon

让海盗船 K70 RGB 键盘显示 Mac 正在播放的声音。低音在左，高音在右，静音时整把键盘熄灯。应用常驻菜单栏，关掉配置窗口也能继续运行。

K70 Pulse is a macOS menu bar app that maps system audio to a CORSAIR K70 RGB keyboard. It uses a [Core Audio tap](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps) and the [iCUE SDK](https://corsairofficial.github.io/cue-sdk/). Audio is processed locally.

| 灯效 | 键盘上的表现 |
| --- | --- |
| 音乐频谱 | 20 个频段从左向右排列，顶部 Logo 跟随低频 |
| 低音脉冲 | 整把键盘跟随低频明暗变化 |
| 音量扩散 | 亮区随音量从键盘中间向两侧展开 |

支持四套配色，可调整亮度、灵敏度和蓝牙延迟。音频只在本机实时分析，无需虚拟声卡。

## 兼容性

- 构建目标为 macOS 14.2 或更高版本。实测环境为 Intel Mac、macOS 15.6、iCUE 5.54.46 和 K70 RGB MK.2。其他系统版本、Apple Silicon 和其他键盘型号尚未实测。
- 运行时需要安装并启动 CORSAIR iCUE，开启软件 SDK。应用控制第一把名称包含 K70 的键盘，不写入板载配置。
- 本项目是独立开发的第三方工具。发布版需要在首次运行时安装 CORSAIR 运行库。

## 下载安装

1. 打开下载的 DMG，把 **K70 Pulse** 拖入 **Applications（应用程序）**，从应用程序目录启动。
2. 应用使用本地自签证书，未经过 Apple 公证。如果系统提示无法验证开发者，请先核对来源和发布页的 SHA-256。只有确认可信且文件完整后，才按 [Apple 官方说明](https://support.apple.com/zh-cn/102445) 在「系统设置 → 隐私与安全性」中选择「仍要打开」。请勿关闭系统安全保护。
3. 首次启动时阅读 [CORSAIR 许可协议](https://corsairofficial.github.io/cue-sdk/#end-user-license-agreement)。同意后，可从海盗船的 GitHub 官方发布页自动下载安装运行库，也可手动选择[官方 iCUESDK_4.0.84.dmg](https://github.com/CorsairOfficial/cue-sdk/releases/tag/v4.0.84)。不需要自行编译。
4. 确认 iCUE 正在运行，并按照下方[使用说明](#使用)授权「仅系统录音」。应用驻留在菜单栏。

安装包不包含 SDK。应用会校验镜像和运行库的 SHA-256 以及厂商签名，将框架保存在 `~/Library/Application Support/K70 Pulse/4.0.84/`。每次启动会验证本地运行库，正常情况下无需再次下载。删除该文件夹后，下次启动会重新提示安装。

## 从源码构建

准备 Xcode 16 或同等版本的 Swift、Clang 和 macOS SDK，以及 Python 3。Python 只在构建时使用。

```sh
git clone https://github.com/BlackTeaChan/corsair-audio-visualizer.git
cd corsair-audio-visualizer
mkdir -p SDK
```

从 [CORSAIR 官方发布页](https://github.com/CorsairOfficial/cue-sdk/releases/tag/v4.0.84) 下载 macOS 版 `iCUESDK_4.0.84.dmg`。打开磁盘映像，将完整的 `iCUESDK.framework` 拷贝到项目的 `SDK/` 目录。请保留框架的目录结构和符号链接，确认能找到 `SDK/iCUESDK.framework/Headers/iCUESDK.h`。

首次试用可明确指定临时签名，构建当前 CPU 架构的应用。

```sh
K70_SIGN_ID=- ./build.sh
open "build/K70 Pulse.app"
```

临时签名版重新编译后可能需要重新授权。准备长期使用时，建议先阅读下方的[本地签名与更新](#本地签名与更新)。

## 使用

1. 保持 iCUE 运行，插好键盘，确认 iCUE 能识别 K70，并启用软件 SDK。
2. 双击 K70 Pulse.app，在 macOS 提示时允许录制系统音频。若未出现提示，请在「系统设置 → 隐私与安全性 → 录屏与系统录音 → 仅系统录音」下用加号添加本应用，然后完全退出并重新启动。无需开启录屏、麦克风或辅助功能权限。
3. 完成初始化后在菜单栏显示波形图标，自动开始律动。点击波形图标，选择「打开配置…」查看电平、切换灯效或试听四秒节拍。再次双击正在运行的应用也能打开配置。
4. 红色关闭按钮或 ⌘W 只关闭配置窗口，采集和灯效在后台继续。最小化也不会暂停。无需保留配置窗口。
5. 菜单栏可「暂停律动」或「继续律动」，暂停时图标变为暂停符号。配置窗口中也可以按空格。暂停会停止音频采集并交还 iCUE 控制，关闭及重开配置保留暂停状态。
6. 从菜单栏选择「退出 K70 Pulse」，或在配置窗口按 ⌘Q，才会完全退出。应用不会自动设置开机启动。若切换输出设备后没有声音数据，先暂停再继续。

## 静音熄灯

应用运行中，采集到的音量不高于 −84 dBFS 或未收到音频数据时，三种灯效都向键盘发送全黑，顶部 Logo 同步熄灭。静音不保留底光，不回退到 iCUE 灯效，声音恢复后自动继续。启用蓝牙延迟时，亮灯和熄灯都随播放时间一起延后。音乐频谱只显示各频段当前的能量，低音不会给其他频段加上背景光。

夜间请让 K70 Pulse 保持运行。手动暂停或退出会把灯光交回 iCUE。提示音等实际播放声音仍可能触发短暂亮灯。锁定状态指示灯等不受 iCUE RGB 控制的灯不在控制范围内。

## 调整

- 灯太弱时加大灵敏度，长时间满格时降低灵敏度。亮度只影响灯光。若蓝牙耳机听到的节拍比灯光晚，可从 100 ms 开始调高蓝牙延迟。刷新间隔约 33 ms，延迟按帧取整。
- 系统提示音、网页、语音通话等可采集的播放声也会触发灯光。受保护音频可能返回静音。应用不改变默认输出，不接入麦克风，不把声音写入文件或发送到网络。应用工作时 macOS 可能显示录音指示。
- 如果软件预览在跳而键盘不变，检查 iCUE 中的软件 SDK 授权、设备亮度和其他灯光程序。预览尺寸按 MK.2 美式键盘近似绘制。

## 本地签名与更新

如已有代码签名证书和对应私钥，可从钥匙串中查找签名身份。将选定证书的 40 位 SHA-1 指纹单独写入项目根目录的 `.k70-sign-id`，或通过环境变量 `K70_SIGN_ID` 指定。环境变量优先，本地指纹文件由 Git 忽略。不要把私钥或证书包放进仓库。

```sh
security find-identity -p codesigning
# 配置好 .k70-sign-id 后构建
./build.sh
```

脚本不会自动退回临时签名。更新时尽量沿用原证书、应用标识和安装路径。若原输出使用了固定证书，脚本会检查新旧签名兼容性。可指定另一输出位置进行测试，例如 `./build.sh "build/测试版.app"`。

本机自签版本未经 Apple 公证。首次切换签名、更换电脑或重置隐私设置后，macOS 可能要求重新授权。更新前退出旧版并保留备份，避免同时运行两份应用。

## 构建发布版

准备好 SDK 头文件和签名身份后执行 `./release.sh`，在 `build/` 生成通用 DMG。与直接嵌入框架的本机构建 `./build.sh` 不同，发布构建只使用 SDK 头文件，运行时从独立目录加载经校验的官方框架。生成新镜像前请先移走同名旧镜像。

## 开发与测试

频谱和静音测试不需要键盘、iCUE SDK 或录音权限。

```sh
mkdir -p work
swiftc -import-objc-header Bridge.h Spectrum.swift Tests/main.swift -o work/pulse-tests
./work/pulse-tests
```

- `./Tests/sdk.sh /路径/iCUESDK_4.0.84.dmg` 在临时目录测试安装、缓存读取、损坏拦截和修复，省略路径时从官方源下载测试。需先准备 SDK 头文件并同意海盗船许可协议。
- `./Tests/icon.sh` 检查默认构建产物中的 10 种图标尺寸与倍率。
- `./Tests/menu.sh` 在 Mac 图形会话中使用模拟引擎验证菜单、配置窗口、暂停、恢复和退出，不采集声音或连接键盘。
- `./Tests/check-update.sh "旧版.app" "新版.app"` 检查两个不同构建的签名要求是否相互兼容，不检查系统授权状态。

可在应用运行且播放音乐时执行独立只读观察，统计每半秒的 LED 回读变化。该工具不申请音频权限。

```sh
mkdir -p work
clang++ -O2 -std=c++17 -I. -FSDK -framework iCUESDK -Wl,-rpath,"$PWD/SDK" Keyboard.cpp Tests/observe.cpp -o work/pulse-observe
work/pulse-observe
```

普通启动时不输出调试日志。开发时可用命令行参数 `--verify` 加一个已有目录，让应用在启动后约十分钟内记录最新的电平与汇总计数。写入和立即回读之间可能相差一个刷新周期，请使用独立观察工具核对持续变化。
