# 内嵌 libarchive

- 版本：**3.8.12**（稳定版，tag `v3.8.12`）。
- 官方源码包：https://github.com/libarchive/libarchive/releases/download/v3.8.12/libarchive-3.8.12.tar.xz
- 下载包 SHA-256：`eee4c0cd98fd69ca77fa1d8aaca8fc5ecbb93551f3f577ab4fa81cee86faa950`。
- 源码目录：`Sources/libarchive_src`；Swift Package 直接编译此目录内选定的 C 源文件，不下载或跟随上游分支。

## 与官方发布包的差异

1. `libarchive/config.h`：保留本项目用于 Apple 平台的静态构建配置，版本宏同步为 3.8.12。无需运行 configure 或 CMake。
2. `libarchive/archive_string.c`：参照 [Apple 的实现](https://github.com/apple-oss-distributions/libarchive/blob/main/libarchive/libarchive/archive_string.c#L401-L415)，在 `default_iconv_charset` 中保留显式字符集优先级，Apple 平台未指定字符集时默认返回 UTF-8。避免 GUI 应用处于 C/ASCII locale 时无法读取中文文件名，不修改进程或线程 locale。
3. `libarchive/archive_read_support_format_zip.c`：保留原有补丁，移除 DEBUG 模式下逐条输出 ZIP extra header 的日志。
4. `libarchive/module.modulemap`：保留 SPM 使用的模块声明。

## 后续升级

仅从明确的稳定版 tag / 官方发布包更新源码，同时更新本文的版本和校验值。保留上述本地差异，核对 `config.h` 的版本及平台能力配置，并根据上游源文件清单同步 `Package.swift`。不要只修改版本字符串。

运行验证时，应覆盖默认 C locale 下的中文、英文文件名解压，以及密码压缩包、路径安全校验和压缩回归。本次更新未执行编译或运行测试。

## 自动检查与升级 PR

[Update libarchive](.github/workflows/update-libarchive.yml) 每天北京时间 09:23
检查上游最新稳定 Release，也可在 GitHub 的 Actions 页面手动运行。
工作流必须进入默认分支才会定时执行；调度可能延迟，公开仓库连续 60 天
没有活动时 GitHub 会停用定时任务，需要重新启用。

首次启用时，在仓库 **Settings → Actions → General → Workflow permissions**
勾选 **Allow GitHub Actions to create and approve pull requests**。工作流通过
内置 `GITHUB_TOKEN` 请求 `contents: write` 和 `pull-requests: write`，不需要配置
个人访问令牌；组织策略也需要允许这些权限。

发现新版本后，脚本下载官方发布包，计算 SHA-256；若 Release 资产提供 digest，
同时校验该值。没有上游 digest 时记录计算值，不将其视为独立的真实性验证。
随后保留平台配置及 module map，应用 [本地补丁](scripts/libarchive-patches)，
同步版本说明，并在固定分支 `automation/update-libarchive` 创建或更新 PR。
该分支由机器人维护，请勿在其中加入人工修改。

补丁冲突、版本校验失败、C 源文件增删或 SPM 引用文件缺失时，工作流直接失败，
不会创建升级 PR。应查看失败日志，人工适配补丁、`Package.swift` 或平台配置后重跑。
本流程不自动推断新的平台能力配置，也不会自动合并、发布或执行编译测试。
审核 PR 时仍需检查上游 `config.h.in`、`CMakeLists.txt` 的变化及兼容性。

更新脚本只依赖 Python 3.12+ 和 Git，供 Actions 的临时 checkout 使用。
若需本地运行 `python3 scripts/update_libarchive.py`，请使用一次性 checkout；
成功升级会替换整个内嵌源码目录。脚本本身不会提交或推送，创建 PR 由工作流负责。
