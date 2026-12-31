---
name: godot-gdscript
description: 在 Godot 4.7.2 中使用 GDScript、场景、资源、信号和节点开发与验证游戏功能。
---

# Godot GDScript 开发

- 使用 Godot 4.7.2 语法与 GDScript 风格。
- 优先使用场景组合、资源和信号解耦系统。
- 不使用硬编码节点绝对路径；优先用导出变量、唯一节点或 `$NodeName`。
- 修改前读取项目的 `CLAUDE.md` 和涉及的设计文档。
- 新脚本应包含类型提示，避免不必要的全局状态。
- `_ready()` 和 `_process()` 只放必要逻辑。
- 实现后检查场景引用、脚本解析和启动日志。
- 不修改或提交 `.godot/`、`.import/` 和导出目录。

## 验证命令

在找到 Godot 可执行文件后运行：

```powershell
godot --path . --headless --editor --quit
godot --path . --headless --quit
```
