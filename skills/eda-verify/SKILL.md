---
name: eda-verify
description: >-
  电气校验与闭环复验 Skill。对原理图工程跑 DRC、取网表、导出 BOM/工程包，
  逐项对照 SPEC.md 核验，不通过则定位回改并复验。通用校验流程。
  Trigger on: "DRC", "ERC", "电气校验", "验收", "网表导出", "复验",
  "增量改版", "eda verify".
---

# EDA Verify — 校验与闭环复验

工作流最后一道关：确认工程**电气正确、交付完整、与规格一致**，不通过则定位回改并复验。

## 独立性声明

本 Skill 的校验逻辑（打开文档 → DRC → 网表核对 → 导出 → 对照规格）适用于任何嘉立创EDA工程，不限于本项目。

## 依赖

- 官方 easyeda-cli skill（`SCH_Drc` / `SCH_Netlist` / `SCH_ManufactureData` / `SYS_FileManager`）
- `SPEC.md`（对照基准，来自 power-spec）
- `scripts/record_case.sh`

## 校验流程（C1 实测通过，2026-12-17）

```
0. 先让编辑器打开文档（关键，否则网表为空）：
   DMT_EditorControl.openDocument(documentUuid)
   DMT_EditorControl.waitForDocumentReady(documentUuid, 20000)
   sch_Document.waitForAllDocsConsistent({ timeoutMs: 60000 })
1. DRC：sch_Drc.check(true, false, true)
   → 返回数组，逐条看 type；区分 error / warning
2. 处理"有意不用"的引脚告警：
   CHECKFLOATPIN 常见于 Type-C 的 D+/D−/SBU 等
   → sch_SourcePrimitiveComponent.get({designator}) 取 primitiveId 与 pins
   → 按 pinNumber 筛（A6/A7/A8/B6/B7/B8），用 pinId 调：
     SCH_SourcePin.setNoConnect({
       projectId, schematicName, pageName, primitiveId, pinId, noConnect: true
     })
   → 重跑 sch_Drc.check，直到 error=0、warning=0
3. 取网表核对：
   sch_Netlist.getNetlist('JLCEDA') → JSON
   取 components[].pinInfoMap[pin].net，按 SPEC 的网络表逐引脚比对
4. 导出交付物（File 不落盘，统一 base64 回传再本地写）：
   sch_ManufactureData.getNetlistFile('name', 'JLCEDA')  → .enet
   sch_ManufactureData.getBomFile('name', 'csv')          → CSV（UTF-16LE）
   sch_ManufactureData.getPngFile('name')                 → PNG（复核用）
   sys_FileManager.getProjectFileByProjectUuid(projectUuid) → .epro2（zip）
   把 .epro2 里的 .epru 解出来再跑：
   lceda-pro format validate --file xxx.epru   → 期望 ok:true
5. 判定：全通过出报告；否则定位问题 → 回 eda-build 增量修 → 回到 1
```

## 量化判定标准

| 项 | 通过标准 |
|---|---|
| DRC | error = 0；warning 逐条说明（C1 通过：0 error / 0 warning） |
| 网表 | 导出成功，`pinInfoMap` 逐引脚与 SPEC 网络表一致 |
| BOM | 导出成功，器件数/位号/立创编号齐全（C1：17 元件 / 9 类料）；HALF_OFFLINE 下 `getBomFile` 报错时由 `.enet` 的 `components[*].props` 生成 |
| 源码合规 | `.epru` 经 `format validate` → ok:true；若报 `SCHEMA_REQUIRED` 且定位到 `NO_CONNECT` ATTR 缺样式字段，属云端对 API 属性精简的平台现象，记录说明即可（编辑器可开、DRC 正常），不要为过校验删 no-connect |
| 规格一致 | SPEC 关键参数与器件清单逐项对照，偏差 0 |
| 交付完整 | 网表 + BOM + 原理图 PNG + 工程（**HALF_OFFLINE：原生 `.eprj3` 文件夹**）+ 校验日志 |
| 产物格式 | ONLINE 模式：`.epro2` + `.epru`（无 `.eprj3`）；**HALF_OFFLINE 模式：`projects\<name>\<name>.eprj3` 文件夹（C1 v2 实测交付格式）** |

## 增量改版（需求变更时）

变更时：

1. **锁定未变约束**：SPEC 中未受影响的参数标记为锁定，不得重算；
2. **只改依赖链下游**：如仅输出电压 5V→6V，只重算该档位反馈/采样，拓扑与主控不变；
3. **复验**：改动部分重跑 DRC + 网表核对 + 规格对照；
4. **留证**：变更前后对比写进验证报告。

## 异常处理

| 现象 | 处理 |
|---|---|
| `getNetlist()` 返回空 | 先 `openDocument(documentUuid)` + `waitForDocumentReady` + `waitForAllDocsConsistent`，再取 |
| DRC 有 error | 定位到具体网络/器件，回 eda-build 增量修，不忽略 |
| DRC warning（`CHECKFLOATPIN`） | 若为有意不用引脚：`SCH_SourcePin.setNoConnect`（按 pinNumber 找 pinId）；否则当 error 处理 |
| 导出拿到的是 File 对象而非内容 | 用 `arrayBuffer()` 分块转 base64 回传，本地写盘；`saveFile` 会弹窗不能用 |
| BOM 打开乱码 | UTF-16LE 解码 |
| `format validate` 对 `getDocumentSource()` 输出报错 | 缺 META 等 67 项，非规范导出；改用 `.epro2` 内的 `.epru` |
| `.epru` 仍报 70 条 `SCHEMA_REQUIRED`（`NO_CONNECT` ATTR 缺 `keyVisible/valueVisible/rotation/color/...`） | 云端保存会精简 API 创建的 NO_CONNECT 记录字段（编辑器加载自动补默认值，DRC/网表正常）。属平台现象：在报告中注明，不要删 no-connect（否则 DRC 回到 6 条 `CHECKFLOATPIN`） |
| GUI 里只见元件不见导线 | 上游漏了 `sch_Document.save()`（`--destroy` 丢未保存编辑）；回 eda-build 重加导线并保存，save 后再导出 |
| 想导出 `.eprj3` 但切换模式被拒 | ONLINE 模式 `mode switch` 锁死（`MODE_SWITCH_LOCKED`）；ONLINE 交付用 `.epro2`，切 HALF_OFFLINE 后工程直接落盘 `.eprj3` 文件夹 |
| DRC 报某器件 `MISSDEVICE / MISSFOOTPRINT / ATTRMATCHCODE` | 该器件被 `update(properties=…)` 改过属性导致会话内失绑 → `sch_SourcePrimitiveComponent.replace({..., libraryUuid:'0819f05c4eef4c71ace90d822a990e87', name:'<器件库名>'})` 从系统库重绑（C1 v3 的 SW1 实测） |
| 电源类芯片外围是"每脚 stub+标签" | 不合 sch-style §2：DC-DC/电池管理/LDO 等要照数据手册典型应用电路**直连**成参考电路块（只有 MCU 允许每脚标签）→ 回 eda-build 改直连 |
| 网表读到的仍是旧值 | 补 `waitForAllDocsConsistent` 后重读 |
| 网表出现 `$1Nxx` 自动网名 / DRC `SHOWDANDLING` | 导线 net 名为空或漏名（多段转角/汇流处断开）→ 回 eda-build 把所有导线补回 net 名（不显示文字用 `updateNetLabel` 移页外） |
| DRC `NETOBJECTONGRID`（warn） | 导线端点/标签坐标不在 10 网格上 → 调到 10 的倍数（改完重跑 DRC） |
| 重开工程后网表变了 / 符号脚 net 为空 | 符号直贴引脚（没经导线）或漏 save → 回 eda-build 补短导线并 save；重开后必须再次逐引脚核对网表 |
| HALF_OFFLINE `getBomFile` 抛 `reading 'uuid'` | 平台接口缺陷：由 `.enet` 的 `components[*].props` 生成 BOM，并在 run.log 写明来源 |

## 输出：`VERIFY.md`（或 `run.log` 的校验段）

含 DRC 结果、网表逐引脚核对、导出清单、规格对照表（逐项 PASS/FAIL）、遗留问题、增量改版记录（若有）。

## 量化自检

- [ ] DRC error = 0 或有逐条说明
- [ ] 网表逐引脚核对通过（不是只看有输出）
- [ ] 目视核对 sch-style：MCU 以外芯片（DC-DC/电池管理/LDO/运放等）与外围件**导线直连**、布局与数据手册典型应用电路一致，无"每脚标签"；电源/地为符号；位号+值无重叠
- [ ] 交付物齐全：网表 / BOM / PNG / 工程包 / run.log
- [ ] `.epru` 通过 `format validate`，或 `SCHEMA_REQUIRED` 已定位为平台 no-connect 字段精简并写明
- [ ] SPEC 关键参数对照齐全率 100%
- [ ] 若发生变更，锁定约束未被改动（对比记录为证）
- [ ] 每步校验都有留证
