# 内嵌 libarchive

- 版本：**3.8.11**（稳定版，tag `v3.8.11`）。
- 官方源码包：https://github.com/libarchive/libarchive/releases/download/v3.8.11/libarchive-3.8.11.tar.xz
- 下载包 SHA-256：`a3dc0872b1b39da34dc18ef1b944f0f11ffd37425d70ae04be679279f1cf43d2`。
- 源码目录：`Sources/libarchive_src`；Swift Package 直接编译此目录内选定的 C 源文件，不下载或跟随上游分支。

## 与官方发布包的差异

1. `libarchive/config.h`：保留本项目用于 Apple 平台的静态构建配置，版本宏同步为 3.8.11。无需运行 configure 或 CMake。
2. `libarchive/archive_string.c`：参照 [Apple 的实现](https://github.com/apple-oss-distributions/libarchive/blob/main/libarchive/libarchive/archive_string.c#L401-L415)，在 `default_iconv_charset` 中保留显式字符集优先级，Apple 平台未指定字符集时默认返回 UTF-8。避免 GUI 应用处于 C/ASCII locale 时无法读取中文文件名，不修改进程或线程 locale。
3. `libarchive/archive_read_support_format_zip.c`：保留原有补丁，移除 DEBUG 模式下逐条输出 ZIP extra header 的日志。

## 后续升级

仅从明确的稳定版 tag / 官方发布包更新源码，同时更新本文的版本和校验值。保留上述本地差异，核对 `config.h` 的版本及平台能力配置，并根据上游源文件清单同步 `Package.swift`。不要只修改版本字符串。

运行验证时，应覆盖默认 C locale 下的中文、英文文件名解压，以及密码压缩包、路径安全校验和压缩回归。本次更新未执行编译或运行测试。
