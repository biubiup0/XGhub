<div align="center">

<img src="docs/screenshots/xghub-icon.png" width="120" alt="XGhub 图标">

# XGhub

**鸿蒙版 guoapp 二改** · HarmonyOS HAP

[下载最新 Release](https://github.com/biubiup0/XGhub/releases/latest) · [模块单独下载安装](modules/README.md) · [HarmonyOS 构建说明](HARMONYOS.md)

</div>

---

> 这是基于 [Xanerix/guoapp](https://github.com/Xanerix/guoapp) 的 **非官方 HarmonyOS 二改版**，应用显示名改为 **XGhub**。上游项目是 Flutter 多端独立影视应用；本分支主要针对 HarmonyOS 手机继续修改、构建和实机验证。
>
> 当前版本：**2.0.7** · HarmonyOS 包名 **`com.guoapp.app`** · 内部 `appSlug=guoapp` · `compatibleSdkVersion 26.0.0`。没有改包名，所以可直接覆盖此前同包名安装；不同签名的包仍可能需要卸载重装。
>
> 上游及本仓库代码按 **GPL-3.0** 发布，版权归原项目及各模块作者。本项目与 Xanerix、HGhub 等官方项目没有隶属关系。

## 二次修改内容

### 名称与图标

- 应用显示名和内置标题统一为 **XGhub**；内部包名、`appSlug` 保持不变，方便旧数据保留和覆盖升级。
- 新图标采用 **黄底黑字 XG** 草稿：`#FFCC00` 圆角方块 + Chalkboard SE Bold 字体的大号 `XG`；详见 [图标预览](docs/screenshots/xghub-icon.png)。

### 界面与交互

- 视频加载期间展示作品封面；当前视频播放时在后台预热下一个视频及封面，滑动切换后可直接播放，减少等待。
- 视频页体验优化：竖屏视频按屏幕高度、横屏视频按屏幕宽度等比显示；点击视频标题进入剧集详情页；左右滑动视频快进或快退；单集视频不再显示集数与总集数；收藏按钮下方新增「清屏」，清屏后只保留视频画面（同时隐藏系统状态栏和底栏），再点画面恢复按钮。
- 底栏原搜索 Tab 改为「视频」：全屏竖向视频流，上下滑动切换视频，自动续播上次观看的集数与进度，右侧可收藏当前季/剧集；搜索按钮移到发现页右上角，与切换站源并排。
- 底栏按 HGhub 暖金视觉重做：悬浮胶囊、图标 22、文字 11；**选中黄色、未选中纯白**，上滑自动渐隐、下滑恢复。
- 深色主题主文字、次级文字和图标统一纯白；分类滑动栏选中黄色、未选中纯白。
- 分类滑动栏去掉最右侧「全部分类」按钮，且不再绘制右侧渐隐遮罩（避免留下黑块）。
- 主页面顶栏接入 **渐变磨砂** 效果（发现 / 追剧 / 历史 / 我的），内容可在磨砂顶栏下滚动；右上角搜索按钮改为磨砂半透明圆底；底栏在 OHOS 上用标准 `BackdropFilter` 磨砂 + 半透明底。
- 页面切换改为轻量左右平移，Tab 加 `RepaintBoundary`，切页时底栏高亮立即落位；切 Tab / 打开设置页的重帧时间有明显下降（模拟器 profile 数据）。
- 深色系统启动窗口背景设为纯黑（`resources/dark/element/color.json`），启动时不再出现白底闪一下；管理员登录密码框加高并把「密码」提示放进框内，不再压住上边框。
- 启动时默认进入用户列表中的第一位普通用户，不再弹出用户选择/登录页；切换用户从「我的」进入用户页操作。
- 在 HarmonyOS 原生入口设置任务标签为 `XGhub`，并在每次回到前台时重新设置，覆盖旧任务标签；如系统仍缓存旧名称，保留数据卸载重装即可清除。
- 修复播放中跳到微信通知再回来时播放按钮不响应：切换播放/暂停改为以暂停意图为准，加载期间也接受播放请求，并在 `player.open` 完成后按最新意图校正；不会再等十几秒才能继续播放。
- 修复微信消息悬浮窗悬浮在视频上时视频被暂停的问题：鸿蒙上窗口仅被局部遮挡时保持播放；应用真正切到后台再回到前台时也会恢复离开前的播放状态，手动暂停则不会自动恢复。
- 修复播放中跳到微信通知再回来卡住、闪退：系统 appfreeze 显示主线程在 `mpv_set_property_string` 阻塞 6 秒（surface 变化后 OHOS 视频控制器同步设置 `vo`/`wid`）。将 `media_kit` vendored 到 `packages/media_kit`，把 `setProperty` 改为 `mpv_set_property_async` 异步路径，避免主线程被阻塞触发 THREAD_BLOCK_6S。
- 修复长时暂停后点播放不动：media_kit OHOS `play()` 在修改 `state.playing` 后才读取 `wasPlaying`，永远跳过音频输出恢复分支。改为修改状态前捕获 `wasPlaying`，恢复时重新初始化 `ao=opensles`。
- 长时暂停后仍会卡 20 秒再恢复：恢复前现在完整清理音频队列（`ao=null` → 等 null → `ao=opensles` → 等就绪）再取消暂停；已用 70 秒后台真机验证，日志出现 `Audio queue cleared before resuming`，未再出现停滞检测。
- 模块手动上传可用：在 OHOS 上改用系统 DocumentViewPicker 选 .zip（MethodChannel `duanju/file_picker`），复制到 cache 后走原 prepareModule 安装；真机验证选择 koreanbj zip 后正常弹出更新确认。
- 鸿蒙横屏视频播放页（全屏及非全屏）支持滑动调亮度/音量：左半屏上下滑调窗口亮度、右半屏上下滑调系统媒体音量（注册 `duanju/device` 通道，补 `ACCESS_NOTIFICATION_POLICY` 权限）；非全屏同用 `levelsEnabled` 放开亮度/音量手势。真机验证右侧滑动系统音量从 7 调到 4，非全屏左侧亮度从 0.16 升到 0.4+。
- 音量等于 0 时右半屏滑动无反应：平台通道用 `invokeMethod<double>` 接收，系统返回整数 0 时 Dart 类型转换抛错被吞掉；改用 `invokeMethod<num>` 再转 double，音量 0→8 实测通过。
- 返回首页后重新播放会从本集开头：已核对 `_startAt`/`PlaybackSession.play` 传的是 watch position；OHOS 视频控制器在 surface 初始化的 `widListener` 里执行 `seek(Duration.zero)` 把进度清零。本地新增 `packages/media_kit_video_ohos`（OHOS fork）并把该 seek 改为保留 `player.state.position`。真机复现请求 53.875s，播放 6.5s 后到 57.916s 并正常播完。
- 清理全屏顶部网速与隐藏播控后的底部细进度黄线，并从设置移除对应开关；外观副标题改「显示继续观看」、删「底栏显示历史」；底栏历史改为搜索 Tab，移除首页右上角搜索按钮。
- 非全屏视频支持横向滑动快进快退；删除播放设置「横屏视频竖屏看」；用户编辑支持修改/移除头像；模块在线仓库改为手动输入地址并移除「内置」Tab、不默认加载在线资源；已安装模块支持编辑名称/标识/备注，名称同步到发现页左上角与「全部站源」；设置底部新增 GitHub 项目主页跳转；设备注册失败弹窗增加「先进入应用」，坏模块不会锁死设置入口。
- 发现页推荐「继续观看」横幅支持左右滑动切换同站源历史视频，并显示 1/N 页码；模块编辑新增「代码编辑」，可直接修改模块的 main.js 底层代码，保存时校验语法并重新加载模块。
- 发现页右上角切换站源按钮换成双箭头图标；外观设置新增「底栏透明度」0–100 滑杆（0 完全透明、100 不透明）；搜索页左上角搜索图标可点击选择「本站搜索 / 全站搜索」，全站搜索聚合当前用户可切换的所有站源结果并分组显示；「用户」设置项补齐图标。
- 修复外观「底栏透明度」无效：模糊、描边与阴影会随透明度同步减弱，0 时底栏背景完全透明。
- 修改头像选图后进入裁剪页：可拖动图片移动显示区域，并用「头像大小」滑杆缩放，确认后立即保存 512×512 头像，无需再点击页面底部保存按钮。
- 管理员编辑页也提供站源选择：只显示已勾选站源的发现、追剧和搜索内容；旧数据中未设置过站源的管理员默认全选。
- 发现页与搜索页合并同名多季视频：自动识别名称尾部的「第1季 / 2季 / 1 / 2 / -1 / _2」等季数后缀；点开合并条目直接进入详情页，在「选集」区域用带缩略图的列表展示各条原有名称与站源，点击条目直接播放，顶部不再显示「系列多季」栏；播放页的「选集」面板也列出全部合并视频（带缩略图），选集数和标题下总集数按合并条目数显示；搜索结果中已合并的封面右下角显示「合并」角标，完全同名条目也合并；全站搜索也会合并不同站源的同名视频；合并详情页只剩合并列表，不再重复显示单独的一集按钮，横屏播放页的选集也与竖屏一致列出全部合并视频。
- 「隐私」设置新增「智能模糊」开关（默认开启）：开启后非限制级站源不显示发现页右上角封面模糊按钮，仅限制级站源显示该按钮。
- 安全清理：移除匿名使用统计上报（启动时发送随机编号/版本/平台）、Worker `/v1/ping` 接口及 `pings` 表定义；删除已移除的「为其他用户追剧」后端遗留和未使用参数。
- 鸿蒙端切换受密码保护的管理员时，若「隐私 → 指纹解锁」开启且有可用指纹，会直接弹出系统指纹验证；验证失败或无法使用指纹时才进入管理员密码输入。可在设置中关闭指纹解锁。
- 详情页点击「立即播放」或「继续播放」后，即使预加载已经提前完成，加载阶段也显示主题色背景、作品封面与名字，名字下方居中显示加载圈；待视频尺寸确定且首帧已开始播放后，直接进入最终播放器布局，不再出现加载/播放两套样式。
- 从首页「继续播放/立即观看」自动进入播放时，详情页预加载与播放器加载共用同一个「封面+名字+加载圈」界面，并取消中间路由切换动画，避免连续两次加载和闪烁。
- 加载圈背景跟随当前主题：浅色模式为白色，深色模式使用深色主题表面色；主题跟随系统时由系统明暗自动切换。
- 加载时只预热隐藏的视频表面，不再提前构建完整播放器 UI（避免其切换系统栏/屏幕方向导致加载界面跳动）；开始播放后直接显示画面，避免进入播放器后再黑屏数秒。
- 媒体请求遇到 502/503/504 或瞬时网络失败会自动重试一次；源站按地区封禁时（如 U酷 CDN 返回 403）会提示切换网络或代理。
- 「隐私 → 指纹解锁」开关仅管理员可见；普通用户界面不显示。
- 封面补齐会用去掉季数后的基名联网搜索，并在图片 CDN 因站源 Referer 返回 401/403/418 时改用图片源站 Referer 重试，例如 360 资源的《武动乾坤第七季》。
- 封面加载失败会自动退避重试，并按标题在同源及已启用站源联网搜索匹配条目补图；补到后缓存使用，仍失败可手动重试。
- 搜索与发现页：仅标题明确带「季/部」的同名条目合并为「系列多季」组（先选季再选集）；同名但不带季数的重复条目（包括 _1～_10 这类数字后缀）单独成组，不显示系列多季，只显示合并选集。
- 搜索结果按标题与关键词的匹配度排序：完全匹配、前缀匹配、包含关键词、多词/字符匹配依次靠前，匹配度相同时保持原顺序。
- 搜索体验：搜索范围弹层不再显示选项数量（如「2 个」）；全站搜索部分站源失败时不再在结果顶部显示红色报错，失败写入调试日记，全部失败时显示可重试的普通提示。
- 竖屏视频播放页支持左半屏上下滑调亮度、右半屏上下滑调音量、左右滑快进快退；标题没有季数后缀的视频不再显示季选择，直接显示选集；移除追剧按钮旁及电视端的「为其他用户追剧」入口。
- 外观设置精简：固定 HGhub 暖金色强调色，去掉主题色色板、顶栏/底栏设置卡，以及关于 / 数据 / 网络等旧分组；保留主题模式、纯黑、界面与语言、发现页横幅等选项。

### 发现页封面

- 增加当前页封面的后台预加载队列（3 并发），滚动到下方时封面已经缓存。
- 修复鸿蒙上 HEIC 封面一直灰屏的问题：OHOS 上不再调用没有插件实现的 FFmpegKit 转换封面，直接交给 HarmonyOS Flutter 的图片解码器。见 [cover_decoder.dart](lib/cover_decoder.dart) 和 [explore_feed.dart](lib/explore_feed.dart)。
- 自动识别单字节 XOR 的文本封面：笔盒等站源的 `.txt` 封面（前 4096 字节 XOR → `data:image/…;base64,…`）可直接在发现页加载，不依赖模块声明 `coverDecrypt`。

### 站源模块

- 将一台测试机上旧「小果影视」`com.guoapp.all`（2.0.6，共 12 个）的已安装模块迁移到 XGhub `com.guoapp.app`（2.0.7），并迁移站源开关、站源顺序和模块状态（该次迁移只留在设备上，不在 HAP 里）。
- **本仓库 HAP 不内置任何站源模块**。12 个模块按“一模块一 ZIP”上传，独立下载和安装：见 [modules/README.md](modules/README.md)。模块来自第三方站源，版权归各自作者；ZIP 中不包含任何用户登录态、Cookie 或历史数据。

## 下载与安装

### 安装包

到 [Releases](https://github.com/biubiup0/XGhub/releases/latest) 下载：

| 文件 | 说明 |
| --- | --- |
| `XGhub-2.0.7-ohos-release-signed.hap` | 推荐安装，release 包，约 115 MB |
| `XGhub-2.0.7-ohos-debug-signed.hap` | 调试包，约 229 MB |

实机验证环境：HarmonyOS 7.0 手机（arm64）。HAP 使用本机调试证书签名，其他机型是否允许直接安装取决于系统策略；如无法安装，请使用 `hdc` 或自行重签。

```bash
hdc install -r XGhub-2.0.7-ohos-release-signed.hap
hdc shell aa start -a EntryAbility -b com.guoapp.app
```

首次启动后按应用内提示接受条款；建议先备份旧版本数据。

### 模块单独下载与安装

**HAP 里没有内置模块。** 到 [modules/README.md](modules/README.md) 或 Release 附件里，按需下载单个 ZIP（不要把所有 ZIP 合成一个），然后：

1. 复制某个模块 ZIP 的下载地址（[modules/README.md](modules/README.md) 的表格里每一项都有）。
2. 打开 XGhub → **我的 → 模块 → 手动 → 选择本地文件**，选中手机里的模块 ZIP；也可以粘贴下载地址，或下载 ZIP 到电脑用 **局域网传输安装** 上传。
3. 到「已安装」确认模块开关开启。

> 鸿蒙上的“选择本地文件”使用系统 DocumentViewPicker 选择 .zip 并复制到应用缓存后安装。  
> 第三方模块需要可访问相应站点；请在遵守当地法律和站点条款的前提下使用。


### 模块在线仓库地址

XGhub 不再内置在线模块列表，也不会默认加载在线资源。进入「我的 → 模块 → 在线仓库」，粘贴以下地址并点击「读取仓库」：

```
https://raw.githubusercontent.com/guoapp-modules/index/main/index.json
```

备用地址（主地址不可用时依次尝试）：

- `https://cdn.jsdelivr.net/gh/guoapp-modules/index@main/index.json`
- `https://fastly.jsdelivr.net/gh/guoapp-modules/index@main/index.json`
- `https://testingcf.jsdelivr.net/gh/guoapp-modules/index@main/index.json`
- `https://gh-proxy.org/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`
- `https://gh-proxy.com/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`
- `https://edgeone.gh-proxy.org/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`
- `https://ghfast.top/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`

仓库条目来自第三方站源，请自行确认信任后再安装。

## 构建

本分支的 OHOS 构建环境与步骤见 [HARMONYOS.md](HARMONYOS.md)。核心步骤：

```bash
flutter pub get
python3 scripts/build_native.py --platform ohos   # 生成 ohos/entry/libs/arm64-v8a/libduanju_core.so
flutter build hap --release --no-tree-shake-icons
# 或 flutter build hap --debug
```

> `--no-tree-shake-icons` 是当前环境构建 release 所必需的参数；原生库及 `build/` 产物不入库。

## 仓库结构

- `lib/`：Flutter UI 与状态逻辑（主题、发现页、设置、底栏等）
- `ohos/`：HarmonyOS 工程、图标和名称资源
- `native/core/`：Go 核心（模块、播放、封面、目录缓存等）
- `modules/`：12 个可独立安装的站源模块 ZIP 和安装说明
- `docs/screenshots/`：HarmonyOS 实机截图
- `HARMONYOS.md`：OHOS 移植与构建细节

## 已知限制

- 目前只在 HarmonyOS 7.0 手机上做过完整实机验证；其他平台未随本轮二改回归。
- OHOS 上 FFmpegKit 没有插件实现，下载转封装、部分 HEIC 处理等依赖 FFmpeg 的路径仍受限；封面显示已绕过该问题。
- 设置里的备份/目录选择仍依赖 `file_picker`（13.1.0 没有 OHOS 实现）；模块手动本地文件选择已改用原生 DocumentViewPicker。
- 后台服务、音画同步、长时间播放、各种站源可用性需按具体设备和网络自行验证。
- 模块「在线仓库」地址栏的「仓库地址」标题移到输入框上方，地址改为多行换行显示，长链接不会顶出输入框；成功读取过的地址会保留在下方，按 1、2、3 编号，可点击重新读取或点右侧删除。读取成功后自动清空地址栏。
- 只有 1 集的视频不再显示「选集」；从发现、搜索、追剧、历史等封面入口点击后自动直接开始播放，播放结束返回列表。显式点击「详情」时仍保留详情页，只隐藏无意义的选集区。
- 修复同一站源里个别封面一直加载不出来的问题：封面下载对瞬时 EOF 与 502/503/504 自动重试，GIF 封面转为静态 PNG，原生请求失败后再用 Dart HTTP 重试一次，仍失败才跨源补图。实测 360 的《广州风云》使用 static.iyf.tv 的 GIF，失败时源站返回 HTTP 403（响应体写 404），并非列表字段缺失。
- 封面最终补图新增公共资源搜索：本地站源与补图都失败后，按片名（并在能识别时按年份）查询豆瓣公共影视资料，用匹配结果的海报补封面，成功结果本次运行内缓存。
- 源封面图床拒绝当前网络（如 static.iyf.tv 的 HTTP 403）或返回超时时，改用公共图片代理 images.weserv.nl 拉取并输出静态 JPG 作为封面；公共封面候选图下载失败时也走同一代理。
- 优化封面补图耗时：已知拒绝请求的图床直接优先公共图片代理；原生失败后把直连、图片代理、公共封面搜索并发执行，任一成功即可返回，并限制各阶段等待时间；原生封面请求超时由 25 秒降为 8 秒。
- 视频播放期间保持屏幕常亮；加载时按屏幕宽度显示封面图，直到视频真正开始播放，避免黑屏等待。
- 「我的」新增「定时关闭」，可选择 15、30、60、90 分钟后自动暂停当前所有播放。
