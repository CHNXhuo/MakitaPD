---
name: eda-build
description: >-
  嘉立创EDA工程构建 Skill。编排官方 easyeda-cli，把 SPEC.md 变成可编辑、可打样的
  .eprj3 工程：doctor 探测 → open 建会话 → doc api 查接口 → invoke 放元件/连网络
  → 存盘。不重复造轮子，专注编排与顺序正确性。
  Trigger on: "画原理图", "建工程", "eda build", "放元件", "连网络",
  "生成eprj3", "自动画图".
---

# EDA Build — 规格到工程

把 `SPEC.md` 变成嘉立创EDA原生工程。本 Skill 是**编排者**——底层调用官方 `easyeda-cli` skill 的 CLI，负责正确的调用顺序、等待屏障、失败重试。

## 独立性声明

本 Skill 只认 `SPEC.md`，不认具体项目名。任何符合 power-spec 输出的规格都能驱动它建工程。

## 依赖

- 官方 `easyeda-cli` skill（已安装在 `~/.workbuddy/skills/easyeda-cli`）
- 嘉立创EDA专业版桌面客户端 v4.1.70+，GUI 已开、已登录
- 本仓库 `scripts/record_case.sh`（清环境变量 + 自动留证）

## 工具调用顺序（可审计，每步留证）

```
1. doctor           → 确认 connected:true, versionMatch:true
2. doc api --search → 查所需 API 的真实签名（不凭记忆）
3. open --path      → 建会话，拿 sessionId（.eprj3 文件夹工程双向同步）
4. invoke           → 在会话内执行 JS：createProject / 放元件 / 连网络
5. 等待屏障         → waitForPersistReady（磁盘）/ waitForAllDocsConsistent（read model）
6. 校验落盘         → 确认 .eprj3 目录与元件数
```

## 关键规范（来自官方 skill，本项目遵守）

- **先发现后行动**：每个 API 签名用 `doc api --class-name <Class> --method-name <method>` 现查，不抄记忆。
- **用 Source API**（v4.1.83+）：`sch_SourcePrimitiveComponent.add` / `sch_SourcePrimitiveWire.add`，比画布 API 快且不依赖当前页。
- **完整身份三元组**：projectId + schematicName + pageName，从 DMT API 读，不猜。
- **等待屏障**：写操作后 `waitForPersistReady`（磁盘）和 `waitForAllDocsConsistent`（网表/DRC 前）独立等待，不可省。
- **连线字面化**：线端点必须精确匹配，水平/垂直，跨越不自动连接。
- **只用正斜杠路径**，写文件只在 `SYS_FileSystem.getProjectsPaths()` 允许的根目录内。
- **会话用后即关**：`session close --session <id> --destroy`，不碰 origin:user 的窗口。

## Windows 环境（本机坑，必须遵守）

所有 CLI 调用经 `scripts/record_case.sh`，它内置：
```bash
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS lceda-pro <cmd>
```
两个变量都必须清，否则 CLI 走偏（详见 docs/ENV_SETUP.md）。

## 失败重试

| 现象 | 处理 |
|---|---|
| `doctor` connected:false | 提示用户开 GUI，不盲目重试 |
| versionMatch:false | 提示重启编辑器 |
| invoke REQUEST_TIMEOUT | 提高 --timeout，拆分批次，不重复执行有副作用的步骤 |
| 写盘后读到的还是旧值 | 补等待屏障，不判定为写失败 |

## 量化自检

- [ ] 每步调用都有留证记录（时间戳+命令+输出）
- [ ] 元件数与 SPEC 器件清单偏差 0
- [ ] .eprj3 目录存在且可被编辑器打开
- [ ] 会话已正确关闭（无残留 CLI 窗口）
