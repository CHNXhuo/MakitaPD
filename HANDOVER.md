# 交接说明（给下一个 Agent）

> 更新时间：2026-12-19 · 交接人：上一轮 WorkBuddy · 最新提交：`c4a472e`（已推送）

## 1. 一句话背景

你在做 **嘉立创 EDA AI 硬件工具生态热身赛 · Agent 赛道** 的参赛作品 **MakitaPD**：
一套可复用的「自然语言电源需求 → 可打样 `.eprj3` 工程」Skill 工作流（5 个 Skill），MakitaPD 140W 充放电模块是验证案例 C3。
工作目录：`E:\QQ\Download\MakitaPD`（下称"仓库"）。
`E:\QQ\Download\mppt` 是用户自己的自行车 MPPT 项目资料，只作参考（全桥 MOS 画法参考来源），**不是本次任务目录**。

## 2. 当前状态（已定稿并通过校验）

| 产物 | 路径 | 状态 |
|---|---|---|
| C3 工程 | `tests/case3_5s_140w_pd/output/MakitaPD_C3_5S2P_140W.eprj3/` | **V1.0.11**：45 器件 / 157 脚，网表对 V1.0.6 黄金网表 **逐脚 diff 0**，DRC **0 error / 0 warning** |
| C3 交付四件套 | `tests/case3_5s_140w_pd/output/` | `MakitaPD_C3_5S2P_140W.eprj3/`、`case3_bom.csv`、`case3_netlist.enet`、`case3_schematic.png`（1679×1195） |
| C1 工程 | `tests/case1_1s_5v2a/output/MakitaPD_C1_1S_5V2A.eprj3/` | 已统一 0805（R1-3→`0805W8F1001T5E`，D1-3→`KT-0805R`），与同目录三件套一致 |
| C2 | `tests/case2_3s_65w_pd/` | 本轮未动，接手前先跑一次校验确认 |
| Skill | `skills/` | `align-first` 43 行、`power-spec` 110、`sch-style` 196、`eda-build` 174、`eda-verify` 138；参考 `sch-style/references/evm-open-source-style.md`、`power-spec/references/ip2366-design.md`、`power-spec/references/makitaPD140-brief.md`、`eda-verify/references/ip2366-i2c.md` |
| 文档 | `MakitaPD140_V1.0_工程说明.md`（§版本表到 V1.0.11）、`README.md`、`docs/`、`tests/case3_5s_140w_pd/run.log` | 与工程同步 |
| 临时脚本 | `.worktmp/`（未入库，可清理） | V1.0.11 的 `gen_v111.py` / `plan_v111.json` / 若干 cjs |

## 3. 工具链：easyeda-cli（`lceda-pro`）

```bash
# 必须清掉这两个环境变量
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS lceda-pro open --path "<abs>.eprj3" --headless true   # 返回 session id
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS lceda-pro invoke --session <sid> --code-file x.cjs --timeout 120000
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS lceda-pro session list
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS lceda-pro session close --session <sid> --destroy true
```

- 会话内常用：`sch_Document.getElementsInRegion` / `save` / `waitForAllDocsConsistent`；`sch_SourcePrimitiveComponent.get/add/remove/update/addNetFlag`；`sch_SourcePrimitiveWire.add/remove`；`sch_SourcePrimitiveAttribute.addNetLabel/updateNetLabel`；`sch_SourcePrimitiveRectangle.add/remove`；`sch_SourcePrimitiveText.add/remove`；`sch_Drc.check(true,false,true)`；`sch_Netlist.getNetlist("JLCEDA")`；`sch_ManufactureData.getPngFile("唯一名字")`。
- C3 的 `projectId` 是 `ecdd179ec84dbe04765e38fd0f18d023a31f61d1f1884bf27d3e98b8ba82a8ae`，`schematicName:"Schematic1"`, `pageName:"P1"`，文档 id `752ae5b20d176920`（先用 `dmt_EditorControl.openDocument` + `waitForDocumentReady` 预热再 save/getPngFile）。
- **写完必须关掉 headless 会话**，再复制到新路径开会话导 PNG；`getPngFile` 对同一路径有缓存，且导出的 PNG 可能带大面积页外空白，需要按红色图框包围盒 + 12px 裁切后才是交付图。
- 校验用 `cjs` 文件内 `return {...}`，结果在输出 JSON 的 `.value`；注意 Windows CRLF 别混进 id；Linux 风格路径不可用。

## 4. 必须遵守的规则（用户明确要求，已写进 Skill）

1. **每次改原理图后必须导出 PNG 并主动给用户看**（`present_files`），不让用户开嘉立创。
2. **直连规则看引脚数**：≤10 脚 DC-DC/Boost/充电管理芯片直连外围；40 脚 IP2366 按 MCU 画法——**每脚短 stub + 网络标签**，不拉长导线连功率器件。
3. **功率级 4 颗 MOS 必须画成全桥**，不能用网络标签代替导线（参考 `mppt/原理图设计指导.md` 的搭法）：Q1/Q2 左臂、Q3/Q4 右臂（mirror）；上管 D 引母线 stub（VIN_SW/BAT_SW），上下管之间经 LX 中点，**源极 3 个并联脚用梳形汇流**（各 10 长竖线 → 横杠 → 中点单根竖线到 LX），下管 S 横杠后接地符号；栅极串 R7/R6、R8/R9 后再引 HG/LG 标签；C16/C17 竖立在 LX 线上，L1 水平跨两中点。
4. **无源件方向统一竖放**（电阻/电容/二极管：pin1 上、pin2 下；GND 用 Ground 符号向下）；USB、电池采样、LED 三块一致；U1、J1、BAT1 本体竖放。
5. **不要删减器件、不要删器件自带文字**；长型号/位号重叠时改"隐藏 Name + 加独立 Text 值注"放在原生值槽位；用户要"看起来像放下去那样"。
6. **分区矩形框**：6 个框带标题，框 = 内容包围盒 + 四边 ≥40 单位留白，左列 x48–798 / 右列 x838–1588，三行 y860–1170 / 500–830 / 195–470（U1 框窄 48–400，BAT 框宽 440–1588）。
7. **隐藏内部网名小字**：导线的 `NET` 文本默认可见，需 `updateNetLabel` 移出页外或在 `esch2` 中把 `valueVisible` 改 false（改完需重新导出前检查，新增导线会重新显示）；引脚名 `Pin Name` 也已隐藏。
8. 工作方式：**多轮审核、迭代排障**；先看现状再动手，改完自报 DRC 数、网表 diff 数、PNG 截图，等用户看图反馈。用户偏好先讨论方案再定稿。

## 5. 踩过的坑（照做可省大量时间）

| 坑 | 后果 | 对策 |
|---|---|---|
| 改的是 `output/` 副本，用户 GUI 开的是别的工程 | 用户看不到改动 | 确认用户当前打开的工程路径，或改交付工程后重新导 PNG 给用户看 |
| `sch_SourcePrimitiveRectangle` 没有 update/move/resize | 想拉伸框做不到 | 只能逐条 `remove` 旧框 + `add` 新框；**批量 add/remove 矩形会让 invoke 挂起，必须一条一个 cjs** |
| `Component.update` 设 `mirror:false` | J1/USB 整块翻边断网 | 原样保留 `mirror`（J1 是 true） |
| 删一条导线 | 会连带吞掉相连端点的主干线 | 删后重新按区域查询 Wire，把缺的主干补回（V1.0.11 补过 LX1/LX2 主线和 Q2.D/Q4.D 竖线） |
| 源极 3 脚横线"穿过"中间脚 | 中间脚空网 + `CHECKFLOATPIN` | 在中间脚坐标处把横线拆成两段 |
| 端点/总线不在 10 网格 | 每条 `NETOBJECTONGRID` | 全部坐标取 10 的倍数（总线 272→280 后 DRC 归零） |
| 改 `Name` 属性公式（`={Manufacturer Part}` → `={Value}` 等） | `ATTRMATCHCODE` | 不改公式；隐藏 Name 文字 + 用独立 Text 注值 |
| `replace` 换封装 | 封装符号几何差 >5% 被拒 | LED 0603→0805 用 `remove`+`add` 并对齐原点；电阻 0805 可直接 replace |
| `getPngFile` 同路径重复调用 | 返回旧图/超时 | 复制工程到新路径、新会话、唯一名字导出 |
| `.miora` 缓存文件 | 污染交付目录 | 已加 `.gitignore` 并删除 |
| 新加导线的 NET 文字 | 图上冒出小字 | 重新隐藏（`list_net2.py` 可列出非标签端点的 NET 属性） |

## 6. 遗留 / 未决事项（等用户拍板或下一阶段）

- **C3 电感 L1** `SRYH.1050.YF220MT00` 饱和电流 Isat ≈7A，低于实际工况 10.4A；用户说过"可以换感值"，规则要求 ≥15A —— 待换型。
- **C3 散热**：140W + 5S 无散热片偏高，用户说过"可以加散热片"—— 待选型/加铺铜或散热片。
- **MOS AER4051AE 的 Ciss 尚未核实**。
- **A4 标题栏**"绘制/审核"栏为空（`modifySchematicPageTitleBlock` 写不进）；BAT 框上下留白略大，可微调。
- **PCB 布局设计尚未开始**（仓库根目录仅有原理图；PCB 规则可参考 `E:\QQ\Download\mppt\PCB布局设计指南.md` 等）。
- 未查证：`case2_3s_65w_pd` 是否已更新到最新规则（0805、隐藏文字等）。

## 7. 接手第一步建议

1. `cd E:\QQ\Download\MakitaPD && git log --oneline -5 && git status --short`，确认干净。
2. 打开 `tests/case3_5s_140w_pd/output/case3_schematic.png` 看当前视觉效果；读 `skills/sch-style/SKILL.md` §2~§6 和 `skills/eda-build/SKILL.md` 的避坑条目。
3. 若用户继续提视觉修改：按「复制 `.eprj3` → 新路径开会话 → 用 API 重建/调整 → 校验 DRC 与网表 diff 必须为 0/0 → 新副本导 PNG、裁切 → 给用户看图」流程走，**每次只改用户点到的区块，不删器件**。
4. 改完提交：`git add -A && git commit -m "feat(C3-vX.Y.Z): ..."`，并同步更新 `MakitaPD140_V1.0_工程说明.md` 版本表、`tests/case3_5s_140w_pd/run.log` 及相应 Skill 实测条目。

## 8. 关键文件速查

- `skills/sch-style/SKILL.md`：绘图规范（直连规则、全桥/梳形画法、竖放几何坐标表、分区框规则、自检清单）
- `skills/eda-build/SKILL.md`：CLI 编排与 API 实测坑
- `skills/eda-verify/SKILL.md`：DRC/网表校验与改版判据
- `skills/power-spec/`：规格、IP2366 配置电阻（PSET 27kΩ / BAT_NUM 13kΩ / VSET 9.1kΩ，0805）、BOM
- `tests/case3_5s_140w_pd/{SPEC.md,prompt.md,expected.md,run.log}`
- `.worktmp/final_net4.json`：V1.0.6 黄金网表（校验基线）；`.worktmp/r111_geom.out` 等为当前几何缓存（非权威，以工程为准）
- 用户背景：电子信息工程 2023 级，正在同步写毕业论文（任务书/开题），沟通用简体中文，偏好直接给结论 + 具体操作。
