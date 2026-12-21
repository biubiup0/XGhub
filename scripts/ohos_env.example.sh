# 复制到英文路径后按实际目录修改，并 source 它。
# 示例根目录：/Users/<you>/ohos
export HS=/Users/<you>/ohos
export CLT="$HS/env/clt"
export HOS_SDK_HOME="$CLT/sdk"
export DEVECO_SDK_HOME="$CLT/sdk"
export OHOS_NDK_HOME="$CLT/sdk/default/openharmony"
export OHOS_CC="$CLT/sdk/default/openharmony/native/llvm/bin/aarch64-unknown-linux-ohos-clang"
export JAVA_HOME="$(ls -d "$HS"/env/jdk/*/Contents/Home | head -1)"
export PUB_CACHE="$HS/env/pub-cache"
export HOME="$HS/home"
export XDG_CONFIG_HOME="$HS/env/xdg-config"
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
