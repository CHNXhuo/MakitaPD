# 环境安装与排障（ENV_SETUP）

本项目用 AI 驱动嘉立创EDA专业版（CLI）自动完成原理图/PCB 工程。本文记录完整安装步骤与本机踩过的环境坑——**这些坑的排查与解决过程本身也是工程能力的证据**，故完整留存。

## 1. 需要的组件

| 组件 | 版本要求 | 本机实测 |
|---|---|---|
| WorkBuddy | 支持 skill / MCP 的版本 | 5.13.1 |
| easyeda-cli skill | 官方仓库 `easyeda/easyeda-cli-skill` | 已装到 `E:\Documents\.workbuddy\skills\easyeda-cli` |
| 嘉立创EDA专业版桌面客户端 | **v4.1.70+**（CLI 最低版本） | `E:\apps\lceda-pro`，v4.1.128 ✅ |
| Git Bash | 随 WorkBuddy / PortableGit | 用于捕获 CLI stdout |

> 注意：必须是**桌面客户端**；网页/在线版没有 CLI。客户端需先手动打开并登录，保持 GUI 窗口运行——CLI 的 `open`/`invoke`/DRC 都要连它。

## 2. 安装步骤

1. 安装嘉立创EDA专业版桌面客户端（国内版 `lceda.cn` / 国际版 `easyeda.com`），装到任意目录（本机 `E:\apps\lceda-pro`）。安装程序会把目录加入系统 PATH。
2. 安装 easyeda-cli skill：
   ```bash
   # 从 https://github.com/easyeda/easyeda-cli-skill 下载解压到 skills 目录
   cp -r easyeda-cli ~/.workbuddy/skills/easyeda-cli
   ```
3. 用官方检测脚本确认（**必须先把安装目录加入 PATH**，否则脚本按标准路径找不到 E 盘的安装）：
   ```bash
   export PATH="/e/apps/lceda-pro:$PATH"
   bash ~/.workbuddy/skills/easyeda-cli/scripts/detect-easyeda-cli.sh --text
   ```
   看到 `CLI usable : true` 才算就绪。
4. 手动打开 GUI 并登录，保持窗口运行。

## 3. 关键坑（本节是重点）

### 坑 1：旧版客户端 CLI 能力被裁剪

- 现象：给 `lceda-pro.exe` 传任何参数（`--help`/`doctor`/`session`）都只打印一张版本表，然后 `exit by single instance lock`，没有任何 JSON 响应。
- 定位：`resources/app/app.js` 主入口只有 `console.table(版本表)` + `requestSingleInstanceLock()`，**没有 CLI 子命令分发器**（无 `--help`/`doctor`/`invoke`/`session` 的处理）。反编译确认后判定该构建被裁剪，不是配置问题。
- 版本对比：
  | 构建 | app 版本 | CLI |
  |---|---|---|
  | `v41.2.1-jlc-sa-win-x64.2` | 3.2.149 | ❌ 被裁剪 |
  | `v41.2.1-jlc-sa-win-x64.6` | 4.1.128 | ✅ 完整 |
- 解法：**升级客户端**到新版（`.6` / app 4.1.128 以上），`app.js` 补回 CLI 分发后一切正常。

### 坑 2：`ELECTRON_RUN_AS_NODE=1` 注入

- 现象：清不掉时，Electron 的 exe 被当成纯 Node 运行，`doctor` 被当脚本路径，报 `MODULE_NOT_FOUND`。
- 原因：WorkBuddy 运行环境注入了该变量；CLI 子进程会继承。
- **无效做法**：设为空字符串 `ELECTRON_RUN_AS_NODE=""`——Electron 只要检测到变量存在（哪怕是空串）就进 Node 模式。

### 坑 3：`NODE_OPTIONS` 里的 shim 干扰

- 现象：即使清了 `ELECTRON_RUN_AS_NODE`，CLI 仍被 WorkBuddy 注入的 `NODE_OPTIONS=--require=.../node-language-shim.cjs` 干扰，报 `Most NODE_OPTIONs are not supported in packaged apps` 并走偏。
- 原因：WorkBuddy 给所有 node 子进程注入语言 shim。

### ✅ 正确调用方式（一次清两个变量）

每次调用 CLI 都要同时清掉两个变量：

```bash
CLI="/e/apps/lceda-pro/lceda-pro.exe"
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS "$CLI" doctor
```

本项目已把这个动作固化进 `scripts/record_case.sh`，直接调用即可，不用手写。

### 坑 4：MCP 模式 stdio 连接失败 + 反复自动拉起

- 现象：配 `lceda-pro --mcp stdio` 后连接器报 `-32000 Connection closed`，且进程反复自动重启。
- 原因：①客户端启动时把版本表/日志打到 stdout，污染 stdio 的 JSON-RPC 流；②MCP 实例占单实例锁，导致后续 CLI 命令被转发到一个卡死的实例。
- 解法：**放弃 MCP 路线**，改用官方推荐的 skill + CLI 直调。已把 `mcp.json` 里的 `lceda-pro` 项撤销。

### 坑 5：PowerShell 捕获不到 stdout

- 现象：PowerShell 里 `$x = & lceda-pro --help` 为空。
- 解法：一律用 **Git Bash**；或在 PowerShell 用 `| Out-String` / `Start-Process -RedirectStandardOutput`。

## 4. 验证清单（装好后逐条跑）

```bash
CLI="/e/apps/lceda-pro/lceda-pro.exe"
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS "$CLI" --help          # 出完整命令表
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS "$CLI" doctor           # connected:true, versionMatch:true
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS "$CLI" session list     # 列出已开的 GUI 窗口
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS "$CLI" mode query       # ONLINE/OFFLINE/HALF_OFFLINE
```

或用本仓库脚本一键留证（T1–T4 见 `evidence/`）：

```bash
bash scripts/record_case.sh 腾讯 混元 Hy T1 "doctor 桥连接" '"connected":true' -- "$CLI" doctor
```
