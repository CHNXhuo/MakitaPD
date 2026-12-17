# MakitaPD — 用 AI 把牧田电池做成 140W PD 充电宝

> **嘉立创EDA AI 硬件工具生态热身赛 · AI Agent 赛道参赛作品**
> 话题：`#嘉立创EDA AI生态热身赛`

一句话定位：**给 AI 一句产品需求，自动跑完「规格拆解 → 拓扑判断 → 选型与旧料复用 → 嘉立创 EDA 建工程/连线/DRC → 导出网表 BOM」全流程，产出可编辑、可核验、可打样的成品板工程。** 载体是一块真实成品板——牧田 21V 5S2P 电池取电、100W PD 输入充电、140W PD 全档位输出的双向充电宝。

## 场景与痛点

面向"闲置电动工具电池再利用"这一真实需求，痛点有三：

1. **电池闲置**：大量用户手里有牧田 21V 锂电池包（5S2P、6Ah），除了装回电钻，找不到别的用途；
2. **没有成品**：外出想给 140W 笔记本快充、给设备应急供电，市面上买不到合适的牧田取电充电宝成品；
3. **自做门槛高**：即便想自己做，也要跨过拓扑选型、功率器件计算、EDA 画图打样多道门槛，往往半途而废。

本项目就做这块成品板：一个底座插上牧田电池，一个 Type-C 口既能 100W 快充给电池回血，又能输出 140W PD 给笔记本/手机供电；由 AI Agent 承担从需求到可打样工程的全过程。

## 核心功能

1. **需求到规格**：把一句产品构想自动拆解为电压/电流/功率/接口等结构化规格，并依据电压关系判定升压/降压/升降压拓扑；
2. **器件选型与存量复用**：按功率电流核选主控、MOS、电感、采样电阻，并解析用户已有 BOM，给出可复用的器件与立创编号；
3. **EDA 自动实现**：调用嘉立创 EDA CLI 完成工程创建、元件放置、网络连接、ERC/DRC 检查与网表/BOM 导出；
4. **闭环复验**：对照规格逐项核验，改需求后在原工程上做增量改版并复验。

**差异点**：不是只生成参考图，而是产出可编辑、可核验、可打样的原生 `.eprj3` 工程，且把"先规格后画图""复用旧料"固化为可复现工作流。

## 安装

1. 安装 [WorkBuddy](https://www.workbuddy.cn/)（支持 skill / MCP 的版本）。
2. 安装 easyeda-cli skill（来自官方 `easyeda/easyeda-cli-skill`）。
3. 安装**嘉立创EDA专业版桌面客户端 v4.1.70+**（国内版 lceda.cn / 国际版 easyeda.com），手动打开并登录，保持 GUI 窗口运行。
4. 本机能环境变量/版本排障见 [`docs/ENV_SETUP.md`](docs/ENV_SETUP.md)——记录了本次踩过的 CLI 裁剪、`ELECTRON_RUN_AS_NODE`/`NODE_OPTIONS` 注入、MCP stdio 失败等真实问题的解法。

验证安装：

```bash
export PATH="/e/apps/lceda-pro:$PATH"
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS lceda-pro doctor
# 期望: {"ok":true,"value":{"connected":true,"versionMatch":true,...}}
```

## 运行

驱动 CLI 的统一入口是 `scripts/record_case.sh`——它在执行命令的同时自动把「时间戳 + 模型身份 + 命令 + 原始输出 + PASS/FAIL」写入证据文件：

```bash
# 用法: record_case.sh <厂商> <模型> <版本> <用例> <名称> <期望关键词> -- <CLI命令>
bash scripts/record_case.sh 腾讯 混元 Hy T1 "doctor 桥连接" '"connected":true' -- lceda-pro doctor
```

> Windows 环境必须清掉 `ELECTRON_RUN_AS_NODE` 和 `NODE_OPTIONS` 两个注入变量，脚本已内置处理，无需手写。

## 测试案例

赛事要求 ≥3 个可运行案例，每个保留 `prompt.md`（真实输入）/ `expected.md`（预期）/ `run.log`（真实输出）/ `output/`（工程产物）：

| 案例 | 需求输入 | 验证点 | 状态 |
|---|---|---|---|
| **Case 1 冒烟** | 锂电池供电 555 呼吸灯板 + Type-C 充电 | 工具链通不通、ERC/DRC、网表 BOM | 待建 |
| **Case 2 核心** | 牧田 21V 5S2P → 100W 入/140W 出 PD 充电宝，复用旧 BOM | 升降压拓扑判断、IP2366 选型、旧料复用、功率计算 | 规格/BOM 已完成，工程待建 |
| **Case 3 变体** | 单节 18650 + PD 诱骗 + JW5033ST 升 6V；改 5V/2A→6V/1.2A | 增量改版 + 需求变更复验 | 待建 |

核心案例的技术依据见 [`MakitaPD140_V1.0_工程说明.md`](MakitaPD140_V1.0_工程说明.md)（参数表、三模块 BOM、原理图框架、旧 BOM 复用清单）。

## 目标验收表

| 编号 | 验收项 | 判定标准 | 案例 |
|---|---|---|---|
| A1 | 需求→规格 | SPEC 含输入/输出/电池/功率/接口 5 类参数，拓扑判断有电压依据 | C2/C3 |
| A2 | 存量复用 | 旧 BOM 给出可复用/条件复用/不复用分类，带立创编号 | C2/C3 |
| A3 | 工程生成 | `.eprj3` 可被编辑器打开，元件数与 SPEC 一致 | C1/C2/C3 |
| A4 | 电气校验 | ERC/DRC 0 error（或逐条说明残留 warning） | C1/C2/C3 |
| A5 | 交付物 | 导出网表 + BOM + 制造文件 | C1/C2 |
| A6 | 增量改版 | 需求变更后保留已锁定约束，只改相关部分并复验 | C3 |
| A7 | 复现 | 按 README 命令可重跑，日志完整 | 全部 |

> A1/A2 的规格与复用分析已在工程说明文档中完成；A3–A7 随工程构建逐项补齐。完整规划见 [`参赛作品规划.md`](参赛作品规划.md)。

## 模型兼容性验证

赛事设多厂商兼容性加分，只统计提交时能拿出**实测记录**的厂商。本项目用 `scripts/record_case.sh` 在每次真实执行时自动留证，记录按厂商/模型归档在 [`evidence/`](evidence/)：

| 厂商 | 模型 | 已记录用例 | 状态 |
|---|---|---|---|
| 腾讯 | 混元 Hy | T1–T4（工具链冒烟，全 PASS） | ✅ 见 `evidence/腾讯/混元-Hy.md` |
| 深度求索 | DeepSeek | 待用 DeepSeek 跑同一组用例 | ⏳ 待补 |

两组用**同一作品版本、同一组测试样例**，保证可比。详见 [`evidence/README.md`](evidence/README.md)。

## 仓库结构

```
.
├── README.md                     # 本文件
├── MakitaPD140_V1.0_工程说明.md   # 成品板规格/BOM/原理图框架
├── 参赛作品规划.md                # 作品定位、架构、验收、Commit 节奏、视频脚本
├── 赛事立项填写文案.md            # 立项表单文案
├── docs/ENV_SETUP.md             # 环境安装与排障
├── ip2366_datasheet.pdf          # 主控官方数据手册
├── scripts/record_case.sh        # CLI 执行 + 自动留证
├── evidence/                     # 模型兼容性实测记录
│   ├── README.md
│   └── 腾讯/混元-Hy.md
└── .workbuddy/                   # 工作记忆（已 gitignore，不入库）
```

## 开发记录

本仓库保持赛事期内真实、连续的 Commit（可在 `git log` 查看），每次提交对应一件实际完成的工作。当前进度：

- ✅ 立项（规格/BOM 复用/工程说明）、GitHub 建库、CLI 打通、自动留证机制、门面文档
- ⏳ EDA 工程构建（A3–A7）、三个测试案例、演示视频

## 许可证

Apache-2.0（与官方 easyeda-cli skill 一致）。

---

`#嘉立创EDA AI生态热身赛`
