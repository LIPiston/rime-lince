# 更新日志

记录影响使用和升级的项目变更。

[文档中心](README.md)

## 2026-12-16

- **破坏性变更**：全拼方案、主词典和 Plum 配方 ID 统一为 `lince`，主文件改为 `lince.schema.yaml`、`lince.dict.yaml`，相关方案引用、配置助手和 CyIME 打包同步更新。
- 旧 `rime-lince`、`rime_lince` 和 `rime_ice` 用户词库需合并到 `lince.userdb`，并迁移各设备同步目录中的旧快照，避免重复导出。操作步骤见[旧 ID 迁移说明](Installation.md#从旧-id-迁移)。
- 补充小狼毫 Windows、微信输入法及 macOS 风格配色的 [LufsX/rime 来源与作者说明](Credits.md#皮肤与配色)。
