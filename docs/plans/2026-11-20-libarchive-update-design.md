# libarchive 自动跟进

每天北京时间 09:23 在默认分支检查上游最新稳定 Release，也支持手动触发。
仅在版本高于内嵌版本时下载官方 tar.xz 发布包；计算 SHA-256，若上游
提供资产 digest 则验证一致性。保留 Apple config.h 和 SPM module map，
通过补丁重新应用 UTF-8 文件名及 ZIP DEBUG 日志修改。

先在临时目录验证版本、补丁及 C 源文件清单。源文件增删时停止，提示人工
检查 Package.swift；不猜测新文件适用的平台。验证成功后替换源码并更新
README 与 LIBARCHIVE.md，使用固定分支创建或更新同一升级 PR。

不自动合并、打标签、发布或编译。PR 中列出需人工进行的兼容性检查。
无更新时不产生改动；下载、补丁、校验失败时工作流失败且不创建 PR。
实现使用 Python 标准库、git apply 和 create-pull-request Action。
