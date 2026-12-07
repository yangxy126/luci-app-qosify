# luci-app-qosify APK 构建

此仓库是 [choppyc79/luci-app-qosify](https://github.com/choppyc79/luci-app-qosify) 的 fork。源码见本仓库的 [`main`](../../tree/main) 分支；默认分支 `automation` 只保存流水线和公钥。

- GitHub Actions 每天北京时间 09:17 将 `main` 快进到上游 `main`。不要直接向镜像分支提交；分支发生分叉时同步会报错，不会强推覆盖。
- 每周一北京时间 09:17 或在 Actions 手动运行时，用固定校验和的 ImmortalWrt 25.12.2 x86/64 SDK 为镜像提交编译 `noarch` 的 LuCI APK。签名在没有执行上游构建脚本的独立任务中完成，并用本仓库公钥验签。私钥存于 Actions Secret `OPENWRT_APK_SIGNING_KEY`。
- 上游 Makefile 的暂存目录变量若仍需修正，构建时只在 SDK 副本应用[打包补丁](patches/stage-under-build-root.patch)，不改镜像源码。
- 同一上游提交、同一包版本只发布一次；没有上游变更时仍会重编并验签。新版 Release 上传一个 `.apk`、共用公钥及 `SHA256SUMS`，不构建 IPK、固件或 `qosify` 核心。GitHub 自动生成的源码归档不属于发布附件。
- GitHub 公共仓库长期无活动（60 天）时可能自动停用定时任务；可在 Actions 手动重新启用并运行。

## 安装

仅适用于使用 APK 包管理器的系统。确认软件源中有与系统匹配的 `qosify` 和 `luci-base`；本包不提供这两个依赖。测试基线为 ImmortalWrt 25.12.2 SDK，不保证所有发行版组合。

从新版 Release 下载 APK、[共用签名公钥](keys/openwrt-apps.pem)和 `SHA256SUMS`，校验文件后，将 `openwrt-apps.pem` 一次性导入 `/etc/apk/keys/`（和 MaoFan、`luci-app-dae` 共用），再运行 `apk verify /tmp/luci-app-qosify-版本.apk` 和 `apk add /tmp/luci-app-qosify-版本.apk`（将文件名替换为实际版本）。不需要使用 `--allow-untrusted` 安装。旧 Release 不改签；若需要重装旧 APK，使用当时的[旧公钥](keys/luci-app-qosify.pem)。已安装的同版本不用为换钥重装。
