---
name: eda-build
description: >-
  嘉立创EDA工程构建 Skill。编排官方 easyeda-cli，把 SPEC.md 变成可编辑、可核验的原生工程：
  doctor 探测 → open 建会话 → doc api 查接口 → invoke 建工程/放元件/连网络 → 导出交付物。
  不重复造轮子，专注编排与顺序正确性。
  Trigger on: "画原理图", "建工程", "eda build", "放元件", "连网络",
  "生成eprj3", "自动画图".
---

# EDA Build — 规格到工程

把 `SPEC.md` 变成嘉立创EDA原生工程。本 Skill 是**编排者**——底层调用官方 `easyeda-cli` skill 的 CLI，负责正确的调用顺序、等待屏障、失败重试。

## 独立性声明

本 Skill 只认 `SPEC.md` 和一份"器件清单（含立创编号）"，不认具体项目名。任何符合 power-spec 输出的规格都能驱动它建工程。

## 依赖

- 官方 `easyeda-cli` skill（已安装在 `~/.workbuddy/skills/easyeda-cli`）
- 嘉立创EDA专业版桌面客户端 v4.1.128+（v41.2.1 旧版无 CLI），GUI 已开、已登录
- 本仓库 `scripts/record_case.sh`（清环境变量 + 自动留证）
- `skills/sch-style/SKILL.md`（绘制规范：电源/地符号、网络标签、网格分区、文字防重叠；放元件/连线/导出前必读）

## 实测调用顺序（C1 实测通过，2026-12-17）

```
0. doctor / mode query        → connected:true；记下当前 mode（ONLINE=云端工程；HALF_OFFLINE=本地工程，直接落盘 .eprj3 文件夹）
1. open --headless true       → 拿 sessionId（独立会话，不动你的 GUI 窗口）
2. doc api --class-name X     → 先查签名再调用，不凭记忆
3. invoke（建工程）：
   createProject(唯一名) → projectUuid      ← 立刻写进 run.log / state
   openProject(projectUuid) + waitForReady(projectUuid)
   createSchematic() → schematicUuid
   getSchematicInfo(schematicUuid) → 取 pages[].name 与页面 document uuid
   ☆ 重试时先判断工程是否已建（看 run.log 里的 uuid），别再 createProject
4. 放元件（Source API）：
   lib_Device.getByLcscIds('Cxxxxx') → 核对器件（search 的编号不可靠）
   lib_Device.get(devUuid, libUuid) → symbolUuid / subPartNames[0]
   sch_SourcePrimitiveComponent.add({
     projectId, schematicName, pageName, libraryUuid, name, subPartName,
     designator, x, y, rotation
   })
5. 连网络（严格执行 skills/sch-style/SKILL.md）：
   sch_SourcePrimitiveComponent.get({..., designator}) → 读回每个 pin 的绝对坐标 (pin.x, pin.y)
   a) 电源/地一律用电源符号（addNetFlag），不用网络标签：
      GND→Ground 地(G)；AGND→AnalogGround 模拟地(A)；PGND/机壳地→ProtectGround 保护地(P)；
      VCC/+5V/VBUS/VOUT→Power（net 写实际网名）
      sch_SourcePrimitiveComponent.addNetFlag({projectId,schematicName,pageName,type,net,x,y,rotation:0})
   b) 连线方式（sch-style §2 直连优先）：
      · MCU 允许每脚短 stub(10–15) + 网络标签（sch_SourcePrimitiveWire.add({line,net}) 或 addNetLabel）；
      · DC-DC / 电池管理 / LDO / 运放比较器等**必须直连**：照数据手册 Typical Application，把芯片与电感、
        输入/输出电容、自举电容、续流二极管、反馈分压、EN 上下拉等用导线连成紧凑参考电路块
        （左进右出、上电源下地；SW–电感–输出电容成直线；FB 中点直连绕回；EP/GND→PGND）；
      · 只有块对外接口才用网络标签/电源符号；不拉长线；未命名局部节点可不标；Type-C SHIELD→GND
   c) 单点接地（AGND—0Ω—GND、PGND—磁珠—GND 等）必须显式画出；未用引脚设 no-connect
   d) 不同 net 的 stub 端点不得重合（先算碰撞；C1 就撞过一对，缩短后避开）
   e) 布局按 sch-style：功能分区（左输入/保护→中控制→右功率/输出）、间距≥100、
      位号+值双显示且不重叠、多页按功能分、标题栏填全
6. 校验前必须先开文档：
   DMT_EditorControl.openDocument(documentUuid)
   DMT_EditorControl.waitForDocumentReady(documentUuid, 20000)
   sch_Document.waitForAllDocsConsistent({ timeoutMs: 60000 })
   sch_Netlist.getNetlist('JLCEDA') → 逐引脚核对（components[].pinInfoMap[pin].net）
7. DRC：sch_Drc.check(true, false, true)
8. 导出交付物（File 不能直接落盘，见下）：
   sch_ManufactureData.getNetlistFile('name','JLCEDA')
   sch_ManufactureData.getBomFile('name','csv')
   sch_ManufactureData.getPngFile('name')
   sys_FileManager.getProjectFileByProjectUuid(projectUuid) → .epro2（zip，含 .epru）
   → arrayBuffer() → base64 → 回传 → 本地解码写盘
9. 保存（必须！否则 --destroy 丢弃未保存编辑）：
   await eda.sch_Document.save();
   await eda.sch_Document.waitForAllDocsConsistent({ timeoutMs: 60000 });
   保存后重取一次网表，确认 pinInfoMap[*].net 非空，再导出交付物
10. session close --session <id> --destroy
   （已 save 的云端工程不会丢；C1 实测：忘 save 时 49 条导线全丢、只剩元件）
```

## 实测硬约束（C1 踩出来的坑，必须遵守）

- **写完必须显式 `save()` 再 `--destroy`**：`--destroy` 丢弃未保存编辑。C1 第一次因漏 `sch_Document.save()`，元件（自动保存）留下、49 条导线全丢——GUI 只见元件无导线、网表 net 全空；删掉重来浪费时间。
- **两套 UUID 别混**：`schematicUuid` ≠ 页面 `documentUuid`。不 `openDocument(documentUuid)` 直接取网表会返回空。
- **`createProject` 不会自动打开工程**：不 `openProject` 时 `createSchematic()` 返回 `undefined`。
- **重试必须幂等**：每次都 `createProject` 会让云端多出空工程——C1 因此多建了一个空的 `MakitaPD_C1_1S_5V2A`，在 GUI 里打开正是空白。建完 uuid 立刻记录。
- **`getAllProjectsUuid()` 在新的 headless 会话返回 `[]`**：不能靠它判重/找回工程，恢复靠 run.log 里记下的 uuid。
- **⚠️ 交付副本 ≠ 用户 GUI 工作工程，改前先确认用户看的是哪份**（C1 v7 踩坑）：`output/MakitaPD_C1_1S_5V2A.eprj3` 是从 `E:\Documents\LCEDA-Pro\projects\C1_user_check` 复制出的交付副本，是**两份独立工程**。用户 GUI 打开的通常是 `C1_user_check`。只改 output 副本 → 用户界面看不到（"怎么没看到"）。判断/操作用户正在看的工程：`lceda-pro session list` 找 `status:alive, headless:false, path:...C1_user_check` 的会话 id，直接 `invoke --session <该id>` 就地改（界面即时刷新），改完在该会话里 `sch_Document.save()` 落盘；再决定是否同步交付副本。改用户会话属于写操作，先告知用户。
- **ONLINE 模式没有 `.eprj3` 文件夹**：`mode switch` 被锁（`MODE_SWITCH_LOCKED`），只能导出 `.epro2`。
  **切到 HALF_OFFLINE 后，`createProject(name,…)` 直接在 `E:\Documents\LCEDA-Pro\projects\<name>\` 落盘原生 `.eprj3` 文件夹**（含 `<name>.eprj3` 元数据 + `sch/` + `pcb/` + `panel/`），复制该文件夹即交付（C1 v2 实测）。
- **半离线新会话打开已有工程**：`openProject(pid)` → `waitForReady(pid)` → 确认 `getCurrentProjectInfo()` 非空 → 再 `openDocument(pageUuid)` + `waitForDocumentReady`；若 `sch_Drc.check` 报 `doctype(-1) not support check sch drc`，是文档没开好（工程未 ready 时就 openDocument），重开即可。
- **`createSchematic()` 会在 HALF_OFFLINE 也自动生成一个 `Schematic1_1` 空图**：用 `dmt_Schematic.deleteSchematic(多余 uuid)` 删掉，只留 `Schematic1`（页 `P1`）。
- **`addNetFlag` 的锚点 (x,y) 就是符号的连接引脚点**（旋转围绕锚点，引脚不动）：
  `Power`：rot0=朝上 ｜ 90=朝左 ｜ 180=朝下 ｜ 270=朝右；
  `Ground`：rot0=朝下 ｜ 90=朝右 ｜ 180=朝上 ｜ 270=朝左（实测 PNG 确认）。
- **⚠️ 符号直接贴在引脚坐标上不连通**：`addNetFlag` 锚点与引脚坐标重合（无导线）→ 网表该脚 `net` 为空（C1 v2 踩了 9 个脚）。必须从引脚画一段短导线到符号锚点（导线与符号端点重合）。
- **⚠️ 导线 net 名不能省**：把 `wire.net` 设为空只是不显示文字，但**多段导线转角 / 汇流节点处几何不合并**（网表出现 `$1Nxx` 自动网名、DRC `SHOWDANDLING`）。**所有导线保留 net 名**；电源/地的网名靠符号与同名导线共同保证。
- **隐藏导线上的 NET 文字（两处都做，C1 v3 实测）**：① `sch_SourcePrimitiveAttribute.updateNetLabel({projectId,schematicName,pageName, primitiveId:<NET属性id>, x:-500, y:-500})` 把标签移到页外（id 从 `<page>.esch2` 页文档里找 `ATTR key="NET"` 的 `id` 与 `parentId`）；② 在 `<page>.esch2` 里把对应 `ATTR key="NET"` 的 `valueVisible` 改成 `false`（双向同步，编辑器重载后生效）。只做 ① 文字仍显示。信号 stub 的标签保留显示。
- **批量隐藏网名/引脚名（C3 实测，纯显示属性零电气风险）**：要整页清爽（隐藏所有 NET label、可选连 Pin Name 一起隐藏），**直接改 `<page>.esch2`** 最快：逐行 `split('||')`，对 `ATTR` 且 `key in ('NET','Pin Name')` 的项设 `valueVisible=false` 再写回。注意每行末尾有 `|` 结尾符，解析第二段的 JSON 前要 `.rstrip('|')`，否则 `Extra data` 报错。改完用 `git diff` 验证：把 `valueVisible:(true|false)` 归一化后比较,每对 +/- 行应完全相同、0 个其他差异——这在数学上证明电气零变化（导线 WIRE/引脚 PIN 一字节没动）。C3 一次隐藏 178 NET + 61 PinName，网表逐脚比对 PASS、DRC 条数不变。取舍：只隐藏 NET 保留 Pin Name（对齐开源 EVM 图）或连 Pin Name 一起隐藏（最清爽）；按用户要求定，别为迁就截图牺牲正确状态。
- **⚠️ `getPngFile` 对同一工程路径有缓存 + 大图导出易超时**：重工程（如 C3 esch2 1.4MB/16840 行）反复导出 PNG 会 `REQUEST_TIMEOUT`，且同一路径 reopen 后导出的是**旧缓存画面**（改了磁盘属性却仍显示旧网名）。可靠做法：① 在**全新路径**的副本上导出（复制工程到新 `.eprj3` 目录名，避免旧路径缓存）；② 导出前先 `getCurrentProjectInfo` 预热、确保返回非 null（返回 null 说明工程没加载好，此时 DRC 会报 `doctype(-1)`、PNG 会卡）；③ 一次 invoke 里 `openDocument`+`waitForDocumentReady`+`waitForAllDocsConsistent`+`getPngFile` 一起做,别重复 openDocument（已打开再 open 会卡）。若新路径预热仍 null，直接用已成功导出过的副本 PNG（状态一致即可）。
- **整页重排配方（C3 V1.0.9，多脚芯片按 MCU 每脚 stub+标签）**：① `sch_Document.getElementsInRegion({region:{minX:0,minY:0,maxX:1700,maxY:1200},types:['Wire','NetLabel','NetFlag']})` 列全页导线/标签/符号，逐个 `sch_SourcePrimitiveWire.remove` / `sch_SourcePrimitiveAttribute.removeNetLabel` / `sch_SourcePrimitiveComponent.removeNetFlag` 删（删完再查一遍计数，C3 漏了 3 根旧线，导致 3 个 `$1Nxxx` SHOWFLOATING）；② 45 器件 `update({primitiveId,x,y,rotation})` 平移到分区（垂直电容 `rot+180` 让信号在上/GND 在下）；③ 按黄金网表 + `get` 读到的每脚世界坐标生成 20 长 stub：`sch_SourcePrimitiveWire.add({line:[[px,py],[ex,ey]],net})` + 非 GND 用 `addNetLabel({net,x:ex,y:ey,rotation:0|90})`、GND 用 `addNetFlag({type:'Ground',net:'GND',x:ex,y:ey,rotation:0下/180上/90右/270左})`；方向按"引脚在器件包围盒哪条边"判（多行器件的左右行要整行统一朝下/上，按 dx/dy 判会互撞）。④ 分区框用 `SCH_SourcePrimitiveRectangle.add({x,y,width,height})` 和 `SCH_SourcePrimitiveText.add({text,x,y})`；**批量 remove/add 矩形/文本会让 invoke 挂起超时** → 一次 invoke 只做一个操作（每条一个独立 cjs 文件），间隔 0.3–0.5s；bash `for id in $(cat file)` 若文件是 Windows CRLF 要把 `\r` 去掉，否则 cjs 报 SYNTAX_ERROR。
- **⚠️ 每次原理图绘制/修改完成后，必须导出 PNG 并在回复里给用户看**（present_files 附图，用户原话"每次原理图绘制后要导出 png 给用户看，方便不用打开嘉立创"）；不要只报"改好了"。用户看不到改动前先确认改的工程路径对不对。
- **分区框规则（详见 sch-style §3.1）**：框必须包住本块全部内容（符号体+位号+值+stub+标签文字+GND 符号），四边 padding ≥40 且均匀；框按行列栅格对齐（同列/同行边对齐、间距 40，避让右下标题栏）；框坐标由"内容 bbox+padding"脚本算，不拍脑袋。**`sch_SourcePrimitiveRectangle` 只有 `add` / `remove`（无 update/移动/拉伸）**——改框=remove+add，逐条 invoke（批量删/加矩形或文本会挂起）。
- **功率级 MOS 全桥直连（sch-style §2.3）**：多脚芯片每脚 stub+标签 ≠ 功率级也贴标签。Q1–Q4/L1/C16/C17/R6–R9 必须导线直连搭成全桥：左右两臂各上管(D上)下管(D上)叠放、S 与下管 D 直连成中点，L1 水平跨两中点，自举电容竖直立在 LX 线上，栅极电阻水平贴栅极；只有对外接口（VIN_SW/BAT_SW/HG1/LG1/HG2/LG2/BST1/BST2）用标签。**源极 3 个并联脚横线必须在中间脚拆成两段**（导线"穿过"引脚中间不算连接 → 该脚空网 + `CHECKFLOATPIN`）。
- **主控竖放（用户偏好，sch-style §2.4）**：40 脚 IP2366 `rotation:0` = 竖放（左列 pin1..20 at cx-55；右列 41/40..22/21 at cx+55），stub 左右各 20、标签水平贴端点；`rotation:90` 才是横放。旋转/镜像前先写探测脚本 `update` + `get` 读回 pins 确认几何（Q rot0 = 漏极朝上 cy+20 / 源极朝下 3 脚 cy-20 / 栅极左 cx-30；mirror:true 栅极右 cx+30 且 pin1/pin2 左右互换；R/L rot0 pin1 左 pin2 右；C rot270 pin1 上 pin2 下）。
- **⚠️ 重建导线后 NET 文本又变可见**：`sch_SourcePrimitiveWire.add({net})` 默认给导线写 `ATTR key=NET valueVisible:true`（在导线中点显示红色小字，如 LX1/GND/Q1G——C3 V1.0.10 重建后出现 16 条）。stub 端点上的 addNetLabel 会把该属性挪到端点显示为蓝色标签（正常）；**无标签的内部直连导线**的文字要在保存后改 `<page>.esch2`：对"ATTR key=NET 且 (x,y) 不在 Label 端点集合"的行把 `valueVisible:false`，重开/新副本导 PNG 确认（电气零变化，网表/DRC 复核。GND 符号旁的 GND 小字来自符号本身/存量行为，保留）。上一版要留证：改完 `git diff` 只应看到 `valueVisible` 翻转。
- **重排 save 前的四条自保（C3 V1.0.11 实测）**：① move 前 dump 每器件 `mirror` 并原样带回（J1 mirror:true，改 false 引脚翻边整块断网）；② 删导线会连带吞掉相邻同端点线（删 Q1.S 后 LX1 主线/ Q2.D 竖线消失）→ 删完重查区域补齐；③ 新加导线 NET 文本又可见 → 再隐藏一次（esch2 `valueVisible:false` + `updateNetLabel(-500,-500)`）；④ 引脚坐标按实测（C1/C2 电容 pin ±15 not ±20；D 竖放 rot90 用 cx=X-14、rot270 用 cx=X+14 使 pin 落 X），所有端点/总线 10 倍数 → DRC 0/0。
- **并联 3 脚用"梳形"接法**：3 脚各引 10 竖线 → 横杠汇流 → 中点单根竖线接网络（不要三脚横线直接落在主线上形成 3 个 T 点，也不要一根线穿中脚）。
- **不要隐藏器件自带的值文字**（D2/D4 的 Name 被隐藏过，需恢复）；自由 Text 值注放原生值槽位 (x+15, y-10)。
- **⚠️ 改器件 Name 公式会触发 `ATTRMATCHCODE`**（C3 实测）：把 Name 从 `={Manufacturer Part}` 改成 `={Value}` 或字面值（long 型号想显示短值）→ DRC 报 `ATTRMATCHCODE`（属性与库默认不一致）；只改 `Value` 属性不报。正解：恢复原 Name 公式，用 `updateAttribute({primitiveId,key:'Name',valueVisible:false})` 隐藏长文字，再用 `SCH_SourcePrimitiveText.add` 在器件旁加自由文本"22uF/10kΩ"。`update({properties})` 必须整表提交并剔除保留键（Symbol/Footprint/Device/Unique ID/Reuse Block/Group ID/Channel ID），否则 `PARAM_INVALID`。
- **⚠️ 不要给 API 加的 GND/电源符号强加 Global Net Name 文字**：`updateAttribute({primitiveId:<flag>, key:'Global Net Name', valueVisible:true, x, y, rotation:90})` 会在 GUI 触发"符号 Ground-GND 的部件 Ground-GND.1 没有内容"（C1 v4 实测，用户手动修了一轮）。GND 网名用导线 net 名/短 stub 标签显示即可；用户手动定稿版 v5 即此做法。信号 stub 标签位置用 `updateNetLabel` 改 x/y（贴 stub 端）。
- **⚠️ 别用 `update({primitiveId, properties:{...}})` 改器件文字**：C1 v3 把 SW1 的 Name 改成字面值后，该器件在会话里失绑（DRC `MISSDEVICE/MISSFOOTPRINT/ATTRMATCHCODE`），改回属性/还原磁盘都不消失。用 `sch_SourcePrimitiveComponent.replace({projectId,schematicName,pageName, primitiveId, libraryUuid:'0819f05c4eef4c71ace90d822a990e87', name:'<器件库名，如 TS-1101-C-W>'})` 从系统库重绑：DRC 归零、值文字正常显示。只改文字位置用 `updateAttribute({primitiveId, key:'Designator'|'Name', x, y})`。
- **⚠️ 换封装：符号几何兼容才能 `replace`；不兼容改 `remove`+`add` 并对齐引脚坐标**（C1 v7 实测）。`replace` 有内部容差判定（无跳过开关），符号外框/引脚相对坐标偏差 >5% 会返回 `REPLACE_REJECTED` 且完全不改：0603/0805 **电阻**共用符号、replace 成功；0603/0805 **LED** 符号外框宽 21 vs 27 → 所有 0805 红灯候选（KT-0805R/C2295、GL0805UR01、SF-Red 等）全被拒。此时 `update(properties)` 改制造属性会触发 `ATTRMATCHCODE` warn（属性与器件绑定不一致），不可取。正解：先 `lib_Device.getByLcscIds` 拿新料号，**受控实验**测新符号引脚相对原点偏移（在备份副本 `open --path X.eprj3`（目录名须以 .eprj3 结尾）+ `add` 到空白处 `get` 引脚；本例 0805 LED 相对原点 y=-14、x=±20，0603 为 y=0、x=±20），再 `remove` 旧件 + `add` 新件到「原点 = 原引脚y - 新y偏移」的位置（如原 y610 → 新原点 y624），使引脚精确落回原导线端点，**导线一根不动**。分步做、每步 `get` 读回（批量混写会"表面成功"实则未生效，`durationMs` 异常小即信号）。落盘后新 LED 的 COMPONENT `partId` 是库符号 subPart 名（KT-0805R → `E6C0805UR.1`），属正常绑定。改完导出网表与旧版逐脚比对 `pinInfoMap[*].net`，全等才算只改封装未动电气。
- **DRC `NETOBJECTONGRID`**：stub 端点/导线坐标要落在 10 的网格上（478/466 → 改 480/470 即清零）。
- **位号压着符号图形**（D1–D3 的位号压在 LED 箭头、SW1 位号压在开关符号）：`sch_SourcePrimitiveComponent.updateAttribute({projectId,schematicName,pageName, primitiveId, key:'Designator', x, y})` 改到符号上方（C1 v2：D 位号 y+38，SW1 y+30）。
- **HALF_OFFLINE 下 `sch_ManufactureData.getBomFile()` 报错**（`Cannot read properties of undefined (reading 'uuid')`，带/不带参数都报）→ BOM 改由导出的 `.enet` 中 `components[*].props`（Manufacturer Part / Value / Supplier Part / Supplier Footprint / LCSC Part Name）自行汇总 CSV。
- **`modifySchematicPageTitleBlock` 返回 `true` 但字段没写入**（重读仍空）→ 标题栏暂用默认（绘制/审核空），不要谎称已填。
- **`saveFile` 会弹保存对话框**：headless 不可用，一律 `arrayBuffer → base64 → 本地写`；base64 转换按 0x8000 分块，避免栈溢出。
- **`getDocumentSource()` 的文本不能当校验源**：`format validate` 报缺 META 等 67 项；用 `.epro2` 里的 `.epru`，实测 `format validate` 返回 `ok:true`。
- **BOM CSV 是 UTF-16LE**（带 BOM），解码时要注意。
- **引脚过滤用 `pinNumber`**（如 `A6/A7/A8/B6/B7/B8`），不要用 `pinName`（`DP1/DN1/…`）。
- **大输出别直接喷 stdout**：导出/网表 base64 先重定向到临时文件再解析，避免上下文被撑爆。
- **调用参数**：`invoke --session <id> --code-file <file> --timeout <ms>`；批量写操作给足超时（C1 的 49 条线给了 120s）。

## API 安全通则（吸收自 lceda-operation-notes，方法论层）

来源：GitHub `TigerBruce/lceda-operation-notes`。它走 `sch_Primitive*` + Run API Gateway（V3.2.x），咱们走 `sch_Source*` + CLI（v4.1.128）。**下列 A 类通用，B 类是 Gateway 特有、仅作了解，不要照搬到本工具链。**

**A. 通用（必须遵守）**
- **每次写有界超时 + 读回计划 + 回退路径**：没有读回手段或回退方案就不写。脆弱 API 先在草稿页试，再上正式页。
- **首次只读逐个调用，不要一次混多个 API**：混调曾在现场返回 500 并断 WebSocket；咱们调试时也一次 `invoke` 干一件事、先看返回再下一步。
- **批量写"表面成功"也可能部分生效**：不要重放同一批；逐个对象读回确认，再单独 `save()`。写后必须读回验证（坐标/net/属性），别信返回值。
- **netflag 只能"新建替换"不能直接改**：电源/地符号不是普通元件，`modify`/`update` 位置会报"仅当器件类型为元件时允许使用"。移动符号＝**先加新符号 → 读回确认 → 再按 primitiveId 删旧符号**（避免中途失败把唯一的电源/地符号删掉）。咱们用 `addNetFlag` / `removeNetFlag` 同理（见 sch-style §1）。
- **导线按共享坐标并网络**：信号线的拐点/端点若压到相邻 GND/电源线的端点，网表里会并成同一个 net（3 脚晶振 HSE_IN 压到 GND 端点就变 GND）。信号 dogleg 要绕开相邻电源/地端点；**每次改线后导出网表核对受影响引脚**，不能只看截图。
- **文字对齐**：多行文本常被编辑器居中而忽略左对齐请求——按最长行的视觉中心放 x 锚点；网表/文字的 `valueVisible` 可能被归一化，判据用读回+网表。

**B. Gateway 特有（了解即可，本 CLI 工具链不适用）**
- `modify` 为双参数 `modify(primitiveId, patchObject)`（非 `modify({primitiveId,…})`）；矩形框 `get` 读回负 Y、`modify` 要写视觉正 Y（翻转陷阱）；HTTP 500 视为未知状态先读回再重试；`/health` 与 `/execute` 不并行、桥接端口 49620–49629 自动重连窗口 25–30s。这些是 Run API Gateway 的行为，用 CLI 时不会遇到；若将来改用 Gateway 再按原文核验。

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
| `createSchematic()` 返回 undefined | 工程还没 open：先 `openProject(uuid)` + `waitForReady(uuid)` |
| `getNetlist()` 返回空 | 还没 `openDocument(documentUuid)` + `waitForDocumentReady`；或未 `waitForAllDocsConsistent` |
| 重开后只剩元件、无导线 / net 全空 | 漏了 `sch_Document.save()`：重建导线后务必 save；不要只加不存 |
| 工程列表多出空工程 | 重试又 `createProject` 了：用 run.log 里的 uuid 复用，别重复建 |
| invoke REQUEST_TIMEOUT | 提高 `--timeout`，拆分批次；有副作用的步骤（createProject/add）重试前先查状态，避免重复 |
| 写后读到旧值 | 补等待屏障，不判定为写失败 |
| 元件引脚坐标对不上 | 用 `sch_SourcePrimitiveComponent.get({designator})` 读回的绝对坐标，不要用 symbol geometry 自己推 |

## 量化自检

- [ ] 每步调用都有留证记录（时间戳+命令+输出）
- [ ] `run.log` 里记下了 projectUuid / schematicUuid / documentUuid
- [ ] 元件数与 SPEC 器件清单偏差 0，设计位号无重复
- [ ] 每条 stub 的端点无跨 net 碰撞；网表逐引脚核对通过
- [ ] 交付物齐全（网表/BOM/原理图/工程包/源码校验 ok:true）
- [ ] 关会话前已 `sch_Document.save()` 且重取网表确认 net 非空（不能只看元件数）
- [ ] 会话已正确关闭（无残留 CLI 窗口）
- [ ] 导出 PNG 复核（对照 sch-style）：电源/地均为符号、MCU 以外芯片外围为直连参考电路（无每脚标签）、位号+值无重叠、功能分区/标题栏齐全
- [ ] 电源/地导线标签已移页外（`updateNetLabel x:-500,y:-500` + `.esch2` 里 `valueVisible:false`），图上仅剩符号名 + 信号网络标签
- [ ] 每个电源/地符号都经一段导线连到引脚（不能直贴）；无 `$1Nxx` 自动网名残留
- [ ] DRC 0/0、网表逐脚核对通过；`sch_Document.save()` 后重开副本复核通过
- [ ] 参考样例：C1 v3（半离线 `.eprj3`，17 元件 / 55 脚逐脚核对一致 / DRC 0/0，按 MPPT 风格重排）见 `tests/case1_1s_5v2a/`
