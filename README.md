# luci-app-qosify APK 构建

此仓库是 [choppyc79/luci-app-qosify](https://github.com/choppyc79/luci-app-qosify) 的 fork。源码见本仓库的 [`main`](../../tree/main) 分支；默认分支 `automation` 保存流水线、公钥和简体中文打包覆盖。

- GitHub Actions 每天北京时间 09:17 读取上游 `main` 的提交，并尝试快进本仓库的 `main`。若 GitHub 因上游改动了工作流文件而拒绝快进，翻译检查和构建直接使用同一份上游提交，镜像分支可由维护者在 GitHub 选择「Sync fork」补齐。遇到分叉或其他同步错误时流程会停止。
- 每周一北京时间 09:17、在 Actions 手动运行，或词库审核合并到 `automation` 后，用固定校验和的 ImmortalWrt 25.12.2 x86/64 SDK 为镜像提交编译 `noarch` 的 LuCI APK。签名在没有执行上游构建脚本的独立任务中完成，并用本仓库公钥验签。私钥存于 Actions Secret `OPENWRT_APK_SIGNING_KEY_20261207`。
- 上游 Makefile 的暂存目录变量若仍需修正，构建时只在 SDK 副本应用[打包补丁](patches/stage-under-build-root.patch)，不改镜像源码。
- 主 APK 内置[简体中文词库](po/zh_Hans/qosify.po)。构建使用 LuCI 的 `po2lmo` 编译词库，解包确认其随 APK 交付，并比对页面与菜单/ACL 的翻译键。已打包的词库与界面必须完全对齐，才会签名发布。翻译 PR 会增加 `po/zh_Hans/release-offset`，使新词库有独立 APK 修订号。
- 同一上游提交、同一包版本和签名密钥只发布一次；没有上游变更时仍会重编并验签。Release 记录上游源码和打包配方的完整提交。镜像快进被阻止时，发布标签指向本仓库的配方提交，仍以 Release 记录的上游提交构建。若同标签有撤回的草稿，确认后提高 `release-offset` 再发布新修订。新版 Release 上传一个 `.apk`、共用公钥及 `SHA256SUMS`。
- GitHub 公共仓库长期无活动（60 天）时可能自动停用定时任务；可在 Actions 手动重新启用并运行。

## 简体中文自动维护

- 每日同步后静态提取主界面、状态页、菜单和 ACL 的文案。只处理新增、修正和删除的词条；纯代码或布局改动不调用 AI。先使用 OpenWrt 官方词库中的完全匹配，仍缺的才交给 Copilot；不覆盖已校对且仍适用的译文。
- 周一例行构建或手动构建发现缺译时，会先发起翻译提案并暂停 APK 构建。译文经占位符、复数、标记和完整性校验后提交草稿 PR；人工校对后合并到 `automation` 即自动补打包，不用等下周或手动重跑。补打包会重新同步上游并检查已合并词库；若上游又新增了文案，会继续提出翻译并暂停，绝不发布缺译 APK。
- Copilot 使用 `auto` 模型、禁止工具，只接收待译文案。翻译任务不使用签名私钥或发布权限。无 Copilot 凭据、额度不足或返回内容不合格时，不会生成不完整的翻译 PR 或发布缺译 APK；只删除词条或已能在官方词库匹配时不需要 Copilot 凭据。
- 尚未配置 Copilot，或一次待译超过 60 条或单条超过 1500 字符时，从 Actions 下载 `qosify-translation-review` 制品。里面列出 OpenWrt 已匹配的译文、待译词条和应删除的词条。将校对后的词库更新和递增的 `release-offset` 放入同一个 PR，合并后按原流程自动打包。

### Actions 创建 PR 的权限

组织若禁止 Actions 用 `GITHUB_TOKEN` 创建 PR，译文仍会保存在 `codex/qosify-zh-*` 分支，Actions 摘要会给出对比链接，不会每天重复消耗 AI 额度。可以由组织管理员允许 Actions 创建 PR，或添加仅限 `luci-app-qosify` 单仓库且只有 **Pull requests: Read and write** 权限的 fine-grained PAT，保存为 Actions Secret `QOSIFY_TRANSLATION_PR_TOKEN`。该凭据只用于建 PR，不用于 Copilot 推理、推送或签名。

### 启用 Copilot（仅套餐内额度）

1. 在用于翻译的个人 GitHub 账号确认 Copilot 可用，并在 **Billing and licensing → Budgets and alerts** 确认额外 AI credits 支出为 **$0**（不要启用额外付费）。此限制由账号账单强制执行，仓库变量本身不是付费上限。
2. 创建个人 [fine-grained PAT](https://github.com/settings/personal-access-tokens/new)，只给账号权限 **Copilot Requests: Read-only**，不授予仓库读写权限。把它保存为本仓库的 Actions Secret `QOSIFY_COPILOT_TOKEN`；不要用默认的 `GITHUB_TOKEN` 或现有仓库管理凭据代替。
3. 确认上面两项后，将 Actions Variable `QOSIFY_COPILOT_INCLUDED_ONLY` 设为 `true`。在 **Actions → Sync upstream and build signed APK → Run workflow** 选择 `copilot-smoke`，仅用一条模拟文案验证鉴权和翻译，不同步、不发布，也不修改词库。`translations` 模式只同步并检查词库，不构建 APK。

## 安装

安装主 APK 后在 LuCI 的「系统 → 系统 → 语言和界面」选择简体中文（已经选过的无需更改）。若已安装独立的 `luci-i18n-qosify-zh-cn`，请先卸载它，避免两包争用同一个词库文件。内置词库只覆盖 QoSify，不翻译 LuCI 其它页面。

仅适用于使用 APK 包管理器的系统。确认软件源中有与系统匹配的 `qosify` 和 `luci-base`；本包不提供这两个依赖。测试基线为 ImmortalWrt 25.12.2 SDK，不保证所有发行版组合。

新版 APK 已更换签名密钥，和 MaoFan 主题、DAE 共用[新公钥](keys/openwrt-apk-20261207.pub.pem)。下载 APK、公钥和 `SHA256SUMS`，校验文件后，将 `openwrt-apk-20261207.pub.pem` 导入 `/etc/apk/keys/`，再运行 `apk verify /tmp/luci-app-qosify-版本.apk` 和 `apk add /tmp/luci-app-qosify-版本.apk`（将文件名替换为实际版本）。旧公钥不能验证新版；无需使用 `--allow-untrusted` 安装。
