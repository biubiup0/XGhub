# HarmonyOS 适配说明

> 现状（2026-12-21）：已在真机 **VOL-AL00 / HarmonyOS 7.0.0.115 / API 26** 上验证安装、启动、在线安装站源模块、目录/详情加载和视频播放。  
> 播放由 `media_kit`（OHOS 适配版 + libmpv）和 Go 核心的本机代理完成；播放链路用一个指向公开 HLS 测试流的本地模块验证通过。  
> 这是一个 **调试签名 HAP**（`flutter build hap --debug`），不是上架包。正式分发仍需发布证书和 Profile。

## 关键限制

1. **所有构建路径必须是纯英文且不能经过符号链接**。hvigor 会校验工程、Flutter SDK、pub cache、插件目录等节点路径，并拒绝中文目录（包括工作区目录名）、`/tmp` 这类符号链接路径。建议统一放到一个英文根目录，例如 `/Users/biubiup0/ohos`。本次验证使用的环境是 `/Users/biubiup0/ohos/env` 和 `/Users/biubiup0/ohos/guoapp`。
2. 必须使用 Flutter 鸿蒙社区版，不能使用官方 Flutter：当前为 `3.47.9-ohos-1.0.0`，Dart 3.13.4。
3. 工具链要求 **DevEco Studio / Command Line Tools 26.0.0**，**HarmonyOS 7（API 26）**；更低的设备版本需要改用旧版 Flutter 并下调本项目依赖，未验证。
4. 真机安装需要**已签名 HAP**。调试签名需要已实名认证的华为开发者账号，并要把连接的设备信息写进 Profile。DevEco Studio 的自动签名和 DevEco CLI 的 `signature generate` 都依赖该账号。
5. Go 核心需要能交叉编译 `openharmony/arm64` 的 Go 工具链。官方 Go 不支持该目标；当前使用基于 Go 1.26.5 的社区 fork（项目 `go.mod` 的 `go` 指令也已改为 1.26.5）。换用更高 Go 版本前需要验证该 fork 的补丁是否已合并。

## 已验证的环境

- macOS arm64；Xcode 不是必须的。
- HarmonyOS Command Line Tools `26.0.0.821`（含 SDK API 26、ohpm 26.0.0.630、hvigor 6.26.4、hdc、Node 24）。
- JDK 17（Temurin）。
- Flutter `3.47.9-ohos-1.0.0`（`https://atomgit.com/oh-flutter/flutter_flutter`，tag `3.47.9-ohos-1.0.0`）。
- Go OHOS 工具链：`https://gitcode.com/Ember5843/go-ohos-1.26`（Go 1.26.5）。本机构建时打了两处 host 兼容补丁，见下。
- DevEco CLI `@deveco/deveco-cli@1.3.2`（`npm install --prefix "$HS/env/npm-global" @deveco/deveco-cli@1.3.2`），二进制在 `$HS/env/npm-global/node_modules/.bin/devecocli`，配合 `DEVECO_CLI_CLT_PATH` 使用。
- `git-lfs`：`flutter pub get` 需要拉取 `media_kit_libs_ohos_video` 里的 `libmpv.so.2`（约 93 MB），当前放在 `$HS/env/bin/git-lfs`。
- 真机：VOL-AL00，HarmonyOS 7.0.0.115，API 26。

## 构建

环境变量（当前本机已经放在 `/Users/biubiup0/ohos/env.sh`，可直接 `source`）：

```bash
export HS=/Users/biubiup0/ohos
export CLT="$HS/env/clt"
export HOS_SDK_HOME="$CLT/sdk"
export DEVECO_SDK_HOME="$CLT/sdk"
export OHOS_NDK_HOME="$CLT/sdk/default/openharmony"
export OHOS_CC="$CLT/sdk/default/openharmony/native/llvm/bin/aarch64-unknown-linux-ohos-clang"
export JAVA_HOME="$(ls -d "$HS"/env/jdk/*/Contents/Home | head -1)"
export PUB_CACHE="$HS/env/pub-cache"
export HOME="$HS/home"
export XDG_CONFIG_HOME="$HS/env/xdg-config"
export GIT_CONFIG_GLOBAL="/Users/biubiup0/.gitconfig"
export HVIGOR_USER_HOME="$HS/hvigor-home"
export npm_config_cache="$HS/npm-cache"
export DEVECO_CLI_CLT_PATH="$CLT"
export PATH="$HS/env/bin:$HS/env/flutter/bin:$HS/env/npm-global/node_modules/.bin:$JAVA_HOME/bin:$CLT/bin:$CLT/ohpm/bin:$CLT/hvigor/bin:$CLT/tool/node/bin:$CLT/sdk/default/openharmony/toolchains:$PATH"
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
export GOROOT="$HS/tools/go-ohos-1.26"
export GOPATH="$HS/tools/gopath"
export GOMODCACHE="$HS/tools/gomodcache"
export GOCACHE="$HS/tools/gocache"
export TMPDIR="$HS/env/tmp"
export PATH="$GOROOT/bin:$PATH"
mkdir -p "$TMPDIR"
```

`GIT_CONFIG_GLOBAL` 是为了在 `HOME` 指向英文目录后仍能使用本机 git/LFS 配置，可按需修改。

1. 可选：如果 hvigor 报 `.npmrc` 错误，在 `HOME` 下创建 `~/.npmrc`：

```ini
registry=https://repo.huaweicloud.com/repository/npm/
@ohos:registry=https://repo.harmonyos.com/npm/
```

2. 获取依赖：`flutter pub get`。
3. 编译 Go 核心（先于 HAP）：

```bash
python3 scripts/build_native.py --platform ohos
```

输出 `ohos/entry/libs/arm64-v8a/libduanju_core.so`，并自动删除同目录的 `.h`。

> 构建 HAP 时 Flutter OHOS 会把 `ohos/entry/src/main/resources/base/profile/buildinfo.json5` 移动到生成的 `ohos/entry/src/main/resources/rawfile/` 下。这是构建行为，不是源码丢失；`rawfile/` 已加入忽略规则。构建后如需保持工作树干净，可执行 `git checkout -- ohos/entry/src/main/resources/base/profile/buildinfo.json5`。

4. 首次签名（设备需连接，账号需已登录）：

```bash
devecocli auth login
cd ohos && devecocli signature generate --product default && cd ..
```

`signature generate` 会在 `ohos/build-profile.json5` 中写入本机签名材料路径和口令，材料文件位于 `$HOME/.ohos/config/`。**不要提交 `build-profile.json5` 中的 `signingConfigs` 或任何 `.p12/.cer/.p7b`**。

5. 出包：

```bash
flutter build hap --debug          # 已配置签名时生成 entry-default-signed.hap
flutter build hap --debug --no-codesign  # 只验证构建
```

6. 安装与启动：

```bash
hdc list targets
hdc install -r build/ohos/hap/entry-default-signed.hap
hdc shell aa start -a EntryAbility -b com.guoapp.app
```

> 设备锁屏时 `aa start` 会失败（错误 10106102），需要先解锁并保持亮屏。

## 本分支的改动

- 新增 `ohos/` 平台工程；`bundleName=com.guoapp.app`，应用名“XGhub”，版本 2.0.7。
- `lib/core_bridge.dart`：在 HarmonyOS（`Platform.operatingSystem == 'ohos'`）上加载 `libduanju_core.so`。使用字符串判断而不是 `Platform.isOhos`，便于官方 Flutter 仍能编译同一份源码。
- `scripts/build_native.py`：新增 `--platform ohos`，使用 HarmonyOS NDK 的 `aarch64-unknown-linux-ohos-clang` 交叉编译，默认读取 `HOS_SDK_HOME` / `DEVECO_SDK_HOME`。
- `native/go.mod`：`go` 指令从 1.26.10 降为 1.26.5，以匹配当前 OHOS Go fork。
- 依赖覆盖（`pubspec.yaml`）：
  - `path_provider`、`shared_preferences`、`url_launcher`：使用 `CPF-Flutter/flutter_packages` 的 `oh-3.47.7-dev` 分支。
  - `package_info_plus`：使用 `CPF-Flutter/flutter_plus_plugins` 的 `br_3.41_dev` 分支。
  - `media_kit`、`media_kit_video`、`media_kit_libs_video`：使用 `CPF-Flutter/fluttertpc_flutter_media_kit` 的 `1.2.6-ohos-1.0.0`。
  - `dynamic_color`：使用 `CPF-Flutter/fluttertpc_dynamic_color` 的 `dynamic_color-1.8.1-ohos-1.0.0`（避免 2.1.0 引入尚未适配 OHOS 的 `material_ui`/`cupertino_ui`）。
- `lib/ui/player/player_video.dart`：从 `media_kit_video/src/utils/wakelock.dart` 直接引入 `Wakelock`，因为当前 OHOS 适配版没有导出它。
- `native/module_example/testplay`：本地测试模块，返回公开 HLS 测试流，仅用于验证播放。默认不打包；验证时可加 `--bundle native/module_example/testplay`。
- 注意：`media_kit_video` 为了让 OHOS 能使用，覆盖为 OHOS fork，原来本地 `packages/media_kit_video` 里的 Windows 视频输出释放修复不再生效；如果还要出 Windows 包，需要把该修复合并进 OHOS fork 或按平台切换依赖。
- 注意：`dynamic_color` 从 2.1.0 降到 OHOS fork 的 1.8.1，是为了避开尚未适配 OHOS 的 `material_ui`/`cupertino_ui`；Android 动态取色行为可能略有差异。

### Go 工具链（host 兼容补丁）

当前 `go-ohos-1.26` 在 macOS arm64 上构建需要两处补丁：

1. 为所有 `src/internal/goos/zgoos_*.go` 补上 `const IsOpenharmony = 0`（只有 linux/openharmony 版本有该常量）。
2. 在 `src/runtime/tls_arm64.h` 的 `TLS_darwin` 分支补 `#define MRS_TPIDR_R0 WORD $0xd53bd060`。

然后用 Go 1.27.x 引导构建：

```bash
cd go-ohos-1.26/src
GOROOT_BOOTSTRAP=/path/to/go1.27.x bash make.bash
```

构建成功后可执行 `go version`（应为 go1.26.5）并确认 `go tool dist list | grep openharmony`。

## 取源与内置模块

仓库本身不含任何站源代码，官方安装包内置的“红果”模块来自私有仓库，不在本仓库中。当前调试包使用“我的 › 模块”的**在线仓库**安装模块（已验证可安装、可浏览）。

`native/module_example/testplay` 只是为了验证播放链路，不应作为正式内置模块发布。

## 尚未适配/未验证

- 下载转封装：`ffmpeg_kit_flutter_new_min_gpl` 没有 OHOS 实现；需要换成 OHOS 版 FFmpeg 或系统 AVTranscoder/AVMuxer。
- 前台服务/后台下载：`BackgroundDownloads` 目前只在 Android 启动前台任务，OHOS 需要长时任务/前台服务实现。
- 后台播放、锁屏媒体控制（AVSession）、画中画：目前仍以 Android/iOS 为主，OHOS 上没有对应实现。
- 手动导入模块：`file_picker` 13.1.0 没有 OHOS 实现，需要适配或换用系统文件选择器。
- 翻译：`google_mlkit_translation` 依赖 GMS，鸿蒙不可用，需要替换或隐藏该功能。
- 投屏、桌面窗口特性、鸿蒙 PC / 电视：未做。
- media_kit 的 OHOS 适配目前不支持硬件解码，libmpv 走 CPU 解码，需要评估发热和续航。
- 画质/性能、后台下载、长时间播放等需要更多真机回归。

## 当前本机环境

- 工具链与缓存：`/Users/biubiup0/ohos/env`（CLT、Flutter、JDK、pub cache、git-lfs、DevEco CLI）和 `/Users/biubiup0/ohos/tools`（Go OHOS 工具链与 Go 缓存）。
- 工程：`/Users/biubiup0/ohos/guoapp`（ASCII 路径；`source /Users/biubiup0/ohos/env.sh` 后可直接构建）。
- 签名材料与登录态：`/Users/biubiup0/ohos/home/.ohos/config`、`/Users/biubiup0/ohos/home/.config/deveco-cli`。
- 当前工作区的 `guoapp` 是源码备份/同步用副本；构建请使用 ASCII 路径下的工程。

## 目录约定

- HAP 产物：`build/ohos/hap/entry-default-signed.hap`（debug 签名）。
- Go 核心产物：`ohos/entry/libs/arm64-v8a/libduanju_core.so`（已忽略，不入库）。
- 签名材料：`$HOME/.ohos/config/`（不入库）。
- 构建环境：英文路径；不要把工程放在中文目录或 `/tmp` 符号链接下直接构建。
