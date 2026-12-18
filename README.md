# PowerDesign Agent — 可复用的电源设计 AI 工作流

> **嘉立创EDA AI 硬件工具生态热身赛 · AI Agent 赛道参赛作品**
> 话题：`#嘉立创EDA AI生态热身赛`

**参赛成果（本体）**：一套**可独立运行、可复用、跨工程通用**的电源设计 AI 工作流——5 个 Skill + CLI 编排脚本 + 测试框架。输入一句自然语言电源需求，自动跑完「规格拆解 → 拓扑判断 → 选型与存量复用 → 参数计算 → 调用嘉立创 EDA 建工程/连线/DRC → 导出网表 BOM → 逐项复验」，产出可编辑、可核验、可打样的原生 `.eprj3` 工程。

**MakitaPD（验证案例之一）**：牧田 21V 5S2P 电池取电、100W PD 输入 / 140W PD 输出的双向充电宝——它只是用来**证明本工作流能力**的 3 个跨规格验证案例之一，**不是参赛作品本体**。

> 若你想看的是那块成品板的技术细节，见 [`MakitaPD140_V1.0_工程说明.md`](MakitaPD140_V1.0_工程说明.md)——它是案例 C3 的规格书，由本工作流产出。

## 为什么这是 AI Agent 作品，而不是硬件设计作品

| 维度 | 单一硬件设计（不符合赛道） | 本作品（符合赛道） |
|---|---|---|
| 交付物 | 一块板子的原理图/PCB | **可复用的 Skill/Workflow** + 用它跑出的多个案例 |
| 通用性 | 只对一块板有效 | **换电池串数/功率/接口**，同一套 Skill 重新跑出新工程 |
| 独立性 | 依赖具体项目 | Skill 独立安装即可运行，不绑定 MakitaPD |
| 可验证 | 只有一个样例 | 3 个跨规格案例 + 量化验收表 + 自动留证 |

工作流不产出"某块板"，而是产出"**把任意电源需求变成工程**"的能力。板子只是能力的证明。

## 核心：5 个可独立运行的 Skill

| Skill | 职责 | 输入 → 输出 | 通用性 |
|---|---|---|---|
| [`power-spec`](skills/power-spec/SKILL.md) | 需求对齐 → 规格/拓扑/计算 + **器件选型与旧 BOM 复用** + 项目落地指导 | 一句话需求 + 旧 BOM → `SPEC.md` + `BOM.md/bom.csv` | 任意电池/功率；用户任意旧 BOM 可复用 |
| [`align-first`](skills/align-first/SKILL.md) | 前置门禁：复述需求 + 待确认项，确认后再动手 | 用户原话 → 对齐结论 | 所有实现类任务通用 |
| [`sch-style`](skills/sch-style/SKILL.md) | 原理图绘制规范：电源/地符号、网络标签、网格分区、文字防重叠 | 规则（被 `eda-build` 引用） | IEC/GB 图形符号 + 项目成图风格 |
| [`eda-build`](skills/eda-build/SKILL.md) | 编排 easyeda-cli 建工程/放元件/连网络 | `SPEC.md` → `.eprj3` | 封装 CLI 调用，适用任意工程 |
| [`eda-verify`](skills/eda-verify/SKILL.md) | ERC/DRC/网表/BOM 一致性复验 + 增量改版 | `.eprj3` → 验证报告 | 通用校验流程 |

每个 Skill 有独立 `SKILL.md`（触发条件、输入、步骤、输出、量化判定），可单独安装、单独运行、单独测试。`eda-build` 编排官方 `easyeda-cli` skill，不重复造轮子。

领域参考库（芯片专属知识，以 `references/` 挂载、不污染通用规则）：`power-spec/references/ip2366-design.md`（IP2366 型号版本/配置电阻表/官方 BOM/EVM 实测避坑）、`eda-verify/references/ip2366-i2c.md`（IP2366_I2C 通信铁律与关键寄存器）。均从官方 datasheet + 立创开源 EVM 项目（CC BY-NC-SA，已署名）提炼方法论，非复制工程。

## 三个跨规格验证案例（证明通用性）

| 案例 | 电池规格 | 功率需求 | 拓扑 | 验证点 |
|---|---|---|---|---|
| **C1 冒烟** | 1S 锂电 | 5V/2A | 升压 | 工具链通不通、ERC/DRC、网表 BOM |
| **C2 变体** | 3S 11.1V | 65W 出 | 升降压 | 换规格重跑 + 需求变更增量改版 |
| **C3 核心（压轴）** | 5S2P 21V | 100W 入 / 140W 出 | 双向升降压 | 拓扑判断、选型、旧料复用、功率计算 |

**同一套 Skill 跑三种不同电池规格/功率**，每个案例保留 `prompt.md` / `expected.md` / `run.log` / `output/`，逐项对照量化验收表。C3 的完整规格书见工程说明文档。

## 工具调用流程

AI 驱动 EDA 的每一步都走可审计的 CLI 调用，流程与异常处理见 [`docs/TOOL_FLOW.md`](docs/TOOL_FLOW.md)。核心链路：

```
一句话需求
  → power-spec（规格/拓扑/计算/选型与旧 BOM 复用）
  → eda-build：doctor → open → doc api/invoke → 存盘
  → eda-verify：DRC/网表/BOM → 对照规格 → 不通过则增量改
  → record_case.sh 自动留证（时间戳+模型+命令+输出+PASS/FAIL）
```

## 环境与异常处理

- 安装与排障：[`docs/ENV_SETUP.md`](docs/ENV_SETUP.md)（含 CLI 裁剪、`ELECTRON_RUN_AS_NODE`/`NODE_OPTIONS` 注入、MCP 失败等真实坑的解法）
- 异常分类与恢复策略：[`docs/TOOL_FLOW.md`](docs/TOOL_FLOW.md) §异常处理的 6 类场景（连接失败/版本不符/DRC 报错/写盘延迟/超时/需求变更）

## 量化验收指标

完整 12 项量化验收见 [`docs/ACCEPTANCE.md`](docs/ACCEPTANCE.md)。摘要：

| 编号 | 指标 | 量化判定 |
|---|---|---|
| A1 | 规格完整度 | 5 类参数齐全率 100%，拓扑判断有电压依据 |
| A2 | 复用准确度 | 复用分类 4 类齐全，立创编号覆盖率 100% |
| A3 | 工程可用 | `.eprj3` 可打开，元件数与 SPEC 偏差 0 |
| A4 | 电气正确 | ERC/DRC error = 0 |
| A5 | 交付完整 | 网表+BOM+制造文件齐全 |
| A6 | 跨规格通用 | ≥3 个不同电池规格/功率案例均通过 A1–A5 |
| A7 | 增量复现 | 需求变更后保留锁定约束，按 README 可重跑 |

## 模型兼容性验证

赛事按实测记录计兼容性加分。用 `scripts/record_case.sh` 在**每次真实执行时自动留证**，按厂商归档在 [`evidence/`](evidence/)：

| 厂商 | 模型 | 状态 |
|---|---|---|
| 腾讯 | 混元 Hy | ✅ T1–T4 工具链冒烟全 PASS |

赛事以提交时的实测记录计兼容性：当前只申报已跑通并留证的腾讯混元，避免虚报。**后续计划**：作品定稿后，再用其他模型驱动同一定稿版本、同一组用例补跑留证；若通过再补充申报，保证版本/用例可比。

## 快速开始

```bash
# 1. 装 WorkBuddy + easyeda-cli skill + 嘉立创EDA专业版 v4.1.70+，开 GUI 登录
#    详见 docs/ENV_SETUP.md
# 2. 验证环境（本脚本内置清 ELECTRON_RUN_AS_NODE / NODE_OPTIONS）
CLI="/e/apps/lceda-pro/lceda-pro.exe"
bash scripts/record_case.sh 腾讯 混元 Hy T1 "doctor 桥连接" '"connected":true' -- "$CLI" doctor
# 3. 按 skills/ 下的 SKILL.md 运行：align-first → power-spec → eda-build(引用 sch-style) → eda-verify
```

## 仓库结构

```
.
├── README.md                        # 本文件（作品定位）
├── docs/
│   ├── ARCHITECTURE.md              # 工作流架构与 Skill 分工
│   ├── TOOL_FLOW.md                 # 工具调用流程 + 异常处理
│   ├── ACCEPTANCE.md                # 量化验收表
│   ├── ENV_SETUP.md                 # 环境安装与排障
│   └── VIDEO_SCRIPT.md              # 演示视频脚本
├── skills/                          # 5 个可独立运行的 Skill（作品本体）
│   ├── power-spec/SKILL.md          # 规格/拓扑/计算 + 选型/旧BOM复用/落地指导
│   │   └── references/makitaPD140-brief.md  # 起点讨论记录样例（5S2P→100W入/140W出）
│   ├── align-first/SKILL.md         # 先复述对齐，确认后再动手
│   ├── sch-style/SKILL.md           # 原理图绘制规范（电源/地符号/网络标签/防重叠）
│   ├── eda-build/SKILL.md           # 编排 easyeda-cli（引用 sch-style）
│   └── eda-verify/SKILL.md
├── tests/                           # 跨规格验证案例
│   ├── case1_1s_5v2a/
│   ├── case2_3s_65w_pd/
│   └── case3_5s_140w_pd/            # 即 MakitaPD（压轴），附工程说明文档
├── scripts/record_case.sh           # CLI 执行 + 自动留证
├── evidence/                        # 模型兼容性实测记录
├── MakitaPD140_V1.0_工程说明.md      # C3 案例规格书（非作品本体）
├── 参赛作品规划.md                   # 规划与 Commit 节奏
└── 赛事立项填写文案.md               # 立项表单文案
```

## 开发记录

赛事期内真实、连续的 Commit（`git log` 可查），每条对应一件实际完成的工作。

## 许可证

Apache-2.0。

---

`#嘉立创EDA AI生态热身赛`
