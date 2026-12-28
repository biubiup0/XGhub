# XGhub 独立模块包


## 在线仓库地址

XGhub 的「模块 → 在线仓库」需要手动输入索引地址；应用不再内置或默认加载在线资源。请在「在线仓库」页粘贴：

```
https://raw.githubusercontent.com/guoapp-modules/index/main/index.json
```

主地址不可用时，可依次尝试：

- `https://cdn.jsdelivr.net/gh/guoapp-modules/index@main/index.json`
- `https://fastly.jsdelivr.net/gh/guoapp-modules/index@main/index.json`
- `https://testingcf.jsdelivr.net/gh/guoapp-modules/index@main/index.json`
- `https://gh-proxy.org/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`
- `https://gh-proxy.com/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`
- `https://edgeone.gh-proxy.org/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`
- `https://ghfast.top/https://raw.githubusercontent.com/guoapp-modules/index/main/index.json`


这里的每个 ZIP 都是一个**单独的站源模块**，由 `manifest.json` 和 `main.js` 组成，可单独下载安装。不要把多个 ZIP 合并成一个 ZIP，也不要直接安装全部压缩包。

安装方法（XGhub 2.0.7 鸿蒙版）：

1. 在下方表格点“下载地址”复制该模块 ZIP 的链接。
2. 打开 XGhub → 我的 → 模块 → 手动 → 输入下载地址，粘贴链接并安装。
3. 安装完成后在“已安装”列表确认模块已启用。

> 鸿蒙上的“选择本地文件”依赖的 file_picker 没有 OHOS 实现，请使用“输入下载地址”或“局域网传输安装”。
> 模块代码来自第三方站源，版权属于各原作者；这里只做迁移打包，不提供账号、Cookie 或任何个人数据。模块需要对应站点可访问并遵守当地法律。

| 模块 | ID | 版本 | 文件 | 大小 | SHA-256 |
| --- | --- | --- | --- | ---: | --- |
| 5x5x影院 | `5x5x` | 1.0.1 | [XGhub-module-5x5x-1.0.1.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-5x5x-1.0.1.zip) | 20953 B | `88be76a08e31870f67d871401501a9b4fb1d8f7607b726b6ca25387c7962d0ad` |
| 笔盒 | `beabox` | 1.0.1 | [XGhub-module-beabox-1.0.1.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-beabox-1.0.1.zip) | 7176 B | `70f0867a9b34bf074b513614d96755cf97c48ce8570339046c41d3780cac2ddc` |
| 潮流AV | `chaoliu` | 1.0.9 | [XGhub-module-chaoliu-1.0.9.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-chaoliu-1.0.9.zip) | 8029 B | `9c5e051d8228f87159b5bab32c147c5140bd8980bdf2d8f4ce98289581f66eaf` |
| 韩小圈 | `hanxiaoquan` | 1.0.1 | [XGhub-module-hanxiaoquan-1.0.1.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-hanxiaoquan-1.0.1.zip) | 4601 B | `3beb81f2213d0dc97e4ffda5afaccc975b0ad46a60d0a74980f78c239b98cfdd` |
| 「推荐」红果 | `hongguo` | 1.0.1 | [XGhub-module-hongguo-1.0.1.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-hongguo-1.0.1.zip) | 71331 B | `0be58512c386e651bfc2bcf9e59bcaeb0ac185ad73f4e634e49cec4ff768952b` |
| 剧果 | `huangju` | 1.0.1 | [XGhub-module-huangju-1.0.1.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-huangju-1.0.1.zip) | 6756 B | `c52ee7312c316608beb81d28a2e8278fbeaf02f2474ed4b7cec180bc51c26121` |
| 爱看机器人 | `ikanbot` | 1.0.5 | [XGhub-module-ikanbot-1.0.5.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-ikanbot-1.0.5.zip) | 6977 B | `e3df64fba8d1ce17094b7d26f4d51b57e9f1c3ea969d741d3d5ccb0ad0b75ec3` |
| 麻豆社 | `madou` | 1.0.155 | [XGhub-module-madou-1.0.155.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-madou-1.0.155.zip) | 6226 B | `63ffd69fa8ec2571f151c67583c24e25c0a1853d8f1ea8a85bed8cdc6b32d4af` |
| MissAV | `missav` | 1.0.2 | [XGhub-module-missav-1.0.2.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-missav-1.0.2.zip) | 6560 B | `3fb54e5d37d166e9c7807555ad59ae598c3c09b08de7a6f7b0acc11a8807a495` |
| 青空 | `sorani` | 1.0.2 | [XGhub-module-sorani-1.0.2.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-sorani-1.0.2.zip) | 7421 B | `8b1a2ad767ed7ad6175c47fd54b25d95ff951de44888d192b7b2767d3dcb2391` |
| U酷资源 | `uku` | 1.0.2 | [XGhub-module-uku-1.0.2.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-uku-1.0.2.zip) | 8073 B | `50cecb70237e0be05a46373ed89ab2eea86045adb4f95c21325d5c9cee7981f1` |
| 360资源 | `zy360` | 1.0.2 | [XGhub-module-zy360-1.0.2.zip](https://github.com/biubiup0/XGhub/releases/download/v2.0.7-ohos/XGhub-module-zy360-1.0.2.zip) | 8063 B | `d2d56e4dea127efc12f4fedf3c867665cced6e15adb0506bb8d52dd425279ca7` |

12 个模块的 ZIP 同时存放在仓库的 `modules/` 目录；上面的下载地址指向 GitHub Release 附件。
