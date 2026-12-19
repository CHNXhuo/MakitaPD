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
- 领域读取参考（用到对应芯片时读）：`references/ip2366-i2c.md`（IP2366_I2C 通信铁律 + 关键寄存器，仅 I²C 型号）。芯片专属知识，不写进通用校验流程。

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

## 网络标记三态扫描 + 悬空审计（视觉整理类必做）

来源方法论：lceda-operation-notes（`references/lceda-api-safety.md`）。它用 `sch_Primitive*` / Run API Gateway，咱们用 `sch_Source*` / `sch_Document` CLI（v4.1.128），**API 名不同但方法通用**——吸收方法，不照搬调用。

**改导线/标签/符号后，网表对得上不等于图干净**——还要确认没有"视觉上悬空"的网络标记。扫描时分三类标记，不要只看报错的那一类：

1. 根 `_NETLABEL_` 属性（`ATTR key="_NETLABEL_"`, `parentId:"$$root"`）——悬空的视觉标签候选；白色小字/极小字号(None)也算，别只过滤可见文字。
2. 导线上的 `key:"NET"` 属性（`ATTR` 挂在导线/lineGroup 上）——**空 NET 属性不一定是错**，很多导线内部就带空 net 记录，别按值删。
3. 电源/地符号（`COMPONENT` + 子属性 `Name` / `Global Net Name`）——它可能电气上悬空而根 `_NETLABEL_` 数为 0。

**悬空判定（netflag）**：读 `<page>.esch2`，建导线端点/线段索引（ tolerance ≈ 0.75 单位）。符号的连接点（本项目实测＝COMPONENT 的 x/y 锚点）必须被满足其一：有一条**真实非零长度**导线段穿过/端点落在该点，或有**外来器件引脚**落在该点（坐标容差内）。注意：
- 排除符号自身引脚，否则每个符号都"自连"，真悬空的会被漏掉；
- 零长度导线落同点**不算**有效证据，除非另有真实导线段或外来引脚；
- 电气连通后还要做**视觉归属**检查：电源符号要落在"拥有/消耗该网络"的模块里，落在隔壁时钟/复位块里即使网表对也算可读性不合格。

**修完重新全量扫一遍**：根 `_NETLABEL_` 悬空数应为 0、`dangling` netflag 数为 0、且预期网络不变。

**防匿名网名（关键）**：`valueVisible:false` 可能被编辑器归一化回 `true`；移动已有 NET 标签属性还可能让编辑器把可见标签重建成根 `_NETLABEL_`，文字还在但真实网名变成 `$3Nxxx` 匿名网名。**因此每次改完网络标记，判据是导出的网表在受影响引脚上是预期网名**（不是截图、也不是"属性还在"）。C1 的 `$1N60/SHOWDANDLING` 断网就是这类。

**网表对照必须以「已验收的黄金网表」为基准（C3 血泪教训）**：改版后导出 `getNetlist` 与项目里早先验收过的净表/`.enet` 逐脚比对，**不一致时先怀疑新版接错了，不要默认旧文件"过时"直接忽略**。C3 V1.0.7 手工重排后 U1 40 脚整体镜像错位（pin5 VBUS 接到 DMC、pin15 LG1 接到 GND）、Q1–Q4 三个并联源/漏脚只连一脚、C10/C11/C13 的 BAT 端与 BAT1 全空；当时以"旧 enet 是 V1.0.6 的、没更新"为由放过了，直到 V1.0.9 重排才发现并修回。做法：临时开一个 headless 会话读「当前工程」`getNetlist` → 与黄金网表按 Designator + pinNumber 比 `pinInfoMap[*].net`；有差异逐条列（ref,pin,old,new）定位是哪几颗；差异若是 pin1↔pin2 对调且器件无极性（R/C）可接受，否则是错接。

## 量化判定标准

| 项 | 通过标准 |
|---|---|
| DRC | error = 0；warning 逐条说明（C1 通过：0 error / 0 warning） |
| 网表 | 导出成功，`pinInfoMap` 逐引脚与 SPEC 网络表一致 |
| BOM | 导出成功，器件数/位号/立创编号齐全（C1：17 元件 / 9 类料）；HALF_OFFLINE 下 `getBomFile` 报错时由 `.enet` 的 `components[*].props` 生成 |
| 源码合规 | `.epru` 经 `format validate` → ok:true；若报 `SCHEMA_REQUIRED` 且定位到 `NO_CONNECT` ATTR 缺样式字段，属云端对 API 属性精简的平台现象，记录说明即可（编辑器可开、DRC 正常），不要为过校验删 no-connect |
| 规格一致 | SPEC 关键参数与器件清单逐项对照，偏差 0 |
| 交付完整 | 网表 + BOM + 原理图 PNG + 工程（**HALF_OFFLINE：原生 `.eprj3` 文件夹**）+ 校验日志；**PNG 必须实际给用户看（present 到回复）**——每次画完/改完原理图都要给，不要只报"改好了"让用户开嘉立创 |
| 改版对比 | 网表逐脚 diff=0（与黄金网表比）、DRC 条数不增（V1.0.11 起已可做到 DRC 0/0：D 引脚与所有导线/标签落 10 网格；若仍有存量 `NETOBJECTONGRID` 须逐条说明）；PNG 目视复核通过 |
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
| 截图 PNG 文件大小非零但图是黑的/桌面/旧画面 | 屏幕休眠或视区没固定：截图前保持唤醒、先 `zoomToRegion` 固定视区、等 1500–1800ms；PNG 必须**打开目视或像素采样**，非全黑/全白/桌面才算证据（lceda-operation-notes 实测） |
| 改完 NET 标签属性，文字还在但网表该脚变 `$3Nxxx`/空 | 编辑器把可见标签重建成根 `_NETLABEL_`、真网名丢了：以网表判据为准，回 eda-build 把导线 net 名补回（不显示文字用 eda-build 的"移页外+valueVisible:false"做法），重导网表核对引脚 |
| 网表出现 `$1Nxx` 自动网名 / DRC `SHOWDANDLING` | 导线 net 名为空或漏名（多段转角/汇流处断开）→ 回 eda-build 把所有导线补回 net 名（不显示文字用 `updateNetLabel` 移页外） |
| DRC `NETOBJECTONGRID`（warn） | 导线端点/标签坐标不在 10 网格上 → 调到 10 的倍数（改完重跑 DRC）；**重排时器件新坐标也要落 10 网格**（x 带 5 尾同样会报）。整块平移 dx/dy 取 5 的倍数可保持奇偶性 |
| DRC `CHECKFLOATPIN` 指向 MOS 的 pin2（中间那个并联脚） | **导线"穿过"引脚中间不算连接**——EDA 只认导线端点接到引脚。把横线在该引脚坐标处拆成两段（如 `cx→cx+10`、`cx+10→cx+20`），每脚都落在导线上（C3 V1.0.10 实测） |
| 重开工程后网表变了 / 符号脚 net 为空 | 符号直贴引脚（没经导线）或漏 save → 回 eda-build 补短导线并 save；重开后必须再次逐引脚核对网表 |
| HALF_OFFLINE `getBomFile` 抛 `reading 'uuid'` | 平台接口缺陷：由 `.enet` 的 `components[*].props` 生成 BOM，并在 run.log 写明来源 |

## 输出：`VERIFY.md`（或 `run.log` 的校验段）

含 DRC 结果、网表逐引脚核对、导出清单、规格对照表（逐项 PASS/FAIL）、遗留问题、增量改版记录（若有）。

## 量化自检

- [ ] DRC error = 0 或有逐条说明
- [ ] 网表逐引脚核对通过（不是只看有输出），受影响引脚网名未被改成 `$3Nxxx` 匿名网名
- [ ] 改过导线/标签/符号后做过网络标记三态扫描：根 `_NETLABEL_` 悬空 0、dangling 电源/地符号 0、预期网络不变
- [ ] 截图已目视/像素校验（非全黑/全白/桌面/旧画面），**并把 PNG 给用户看**（present 到回复；每次原理图改动都要）
- [ ] 改版后网表逐脚 diff=0、DRC 条数不增（与改前比）
- [ ] 目视核对 sch-style：MCU 以外芯片（DC-DC/电池管理/LDO/运放等）与外围件**导线直连**、布局与数据手册典型应用电路一致，无"每脚标签"；电源/地为符号；位号+值无重叠
- [ ] 交付物齐全：网表 / BOM / PNG / 工程包 / run.log
- [ ] `.epru` 通过 `format validate`，或 `SCHEMA_REQUIRED` 已定位为平台 no-connect 字段精简并写明
- [ ] SPEC 关键参数对照齐全率 100%
- [ ] 若发生变更，锁定约束未被改动（对比记录为证）
- [ ] 每步校验都有留证
