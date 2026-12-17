# 工作流架构与 Skill 分工

## 设计原则

把"有经验的电源工程师的思考顺序"固化为 AI 工作流，核心是三点：

1. **先规格后画图**：规格文档先落盘，防止画图阶段的幻觉；
2. **Skill 可独立复用**：每个环节是独立 Skill，可单独安装、运行、测试，不绑定具体项目；
3. **闭环复验**：每步校验，需求变更时按依赖链增量改，不推倒重来。

## 主链路

```
用户一句话需求
  → align-first    复述需求 + 待确认项，确认后再动手
  → power-spec     规格拆解 + 拓扑判断 + 参数计算 + 器件选型/旧 BOM 复用 + 落地指导 → SPEC.md + BOM.md/bom.csv
  → eda-build      按 sch-style 绘制规范编排 easyeda-cli：建工程 → 放元件 → 连网络 → 存盘
  → eda-verify     ERC/DRC → 导出 → 对照规格 → 不通过则增量改
  → record_case.sh 全程自动留证
```

## Skill 分工与边界

| Skill | 职责 | 输入 | 输出 | 为什么独立 |
|---|---|---|---|---|
| `align-first` | 前置门禁 | 用户原话 | 对齐结论 | 先复述再动手，防理解偏差返工 |
| `power-spec` | 需求→规格→选型→指导 | 一句话 + 任意旧 BOM | SPEC.md + BOM.md | 拓扑判断是通用电学规则；旧 BOM 复用只是选型输入之一 |
| `sch-style` | 原理图绘制规范 | 规则（被 eda-build 引用） | 规范页 | IEC/GB 图形符号 + 成图风格，可复用 |
| `eda-build` | 工程构建 | SPEC.md + BOM.md | .eprj3 | 只依赖规格，编排官方 CLI |
| `eda-verify` | 校验复验 | .eprj3 + SPEC | VERIFY.md | 通用 ERC/DRC + 对照流程 |

**依赖方向**：单向（spec → reuse → build → verify），无环，任一 Skill 可单独替换升级。

## 与官方 easyeda-cli skill 的关系

`eda-build` 和 `eda-verify` **编排**官方 `easyeda-cli` skill，不重复实现它的能力：

- 官方 skill 提供：CLI 探测、API 查询（doc）、会话（open/invoke）、导出；
- 本作品提供：调用顺序、等待屏障、错误处理、与规格的对齐、留证。

这是"站在官方工具之上做领域工作流"，而非重复造轮子。

## 跨工程复用机制

工作流用 `SPEC.md` 作为唯一交接契约：

- 三案例（1S/5S2P/3S）的 SPEC 结构完全一致，只是参数不同；
- 同一个 `eda-build` 读不同 SPEC 产出不同工程，代码中无项目名硬编码；
- 复用能力由 `tests/README.md` 的三案例对照表证明（Vin 3V→21V、功率 10W→140W、拓扑 3 类）。

## 状态机（eda-verify 闭环）

```
[新建] → [规格就绪] → [工程中] → [校验中]
                                    ├─ PASS → [完成]
                                    └─ FAIL → [增量改] → 回到 [校验中]
```

需求变更时从当前状态进入 [增量改]，锁定未变约束，只走依赖链下游。
