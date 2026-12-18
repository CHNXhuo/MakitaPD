---
name: sch-style
description: >-
  原理图绘制规范 Skill（schematic drafting style）。规定电源/地符号体系（GND=地(G)、AGND=模拟地(A)、
  PGND/机壳地=保护地(P)、Type-C SHIELD→GND）、连线规则（直连优先：只有 MCU 允许每脚网络标签，
  DC-DC/电池管理/LDO 等按数据手册典型应用电路直连成参考电路块）、自动网格+功能分区布局、位号+值显示、
  文字防重叠、多页/图框标题栏。被 eda-build 在放元件/连线/导出前引用；所有原理图输出必须符合。
  Trigger on: "原理图规范", "画图风格", "sch-style", "排版", "文字重叠", "网络标签", "直连", "参考电路", "电源符号", "GND符号".
---

# Sch Style — 原理图绘制规范

把"能连通"升级为"评审看得懂、SMT/调试好用"的原理图。依据：**IEC 60617 / GB/T 4728**（图形符号）、**IEC 61082-1 / IPC-2612-1**（图样编制）、**IEC 81346 / GB/T 5094**（参照代号）；并结合本项目 `Cycling_MPPT` 成图风格。

本 Skill 只管**画法与排版**（画成什么样）；电气连接正确性由 `eda-build` / `eda-verify` 负责。

## 1. 电源与地：一律用电源端口符号（net flag）

| 网络 | 符号/类型（编辑器菜单） | 用途 |
|---|---|---|
| `GND` | **地(G)** / `Ground` | 数字地/一般地；**Type-C 外壳 SHIELD 脚归 GND** |
| `AGND` | **模拟地(A)** / `AnalogGround` | 模拟信号参考地 |
| `PGND`、机壳地、保护地 | **保护地(P)** / `ProtectGround` | 功率地 / 机壳保护地 |

- **电源和地不许用网络标签命名**，必须用上面的电源/地符号；符号名即网络名（电源：`Power`，net 写实际网名如 `VCC`/`+5V`/`VBUS`/`VOUT`）。
- 地要区分时：`GND` / `AGND` / `PGND` 各走各的网络名，**不能用同名网络直接短接**；单点接地必须在图上显式画出桥接件：`AGND —0Ω— GND`、`PGND —磁珠— GND`，壳体保护地(P) 经 0Ω/安规电容接 GND（按 SPEC）。没有单点要求的普通地则统一用 `地(G)`。
- 摆放方向：`rotation=0` 时 **Power 朝上（引脚在下）、Ground 朝下（引脚在上）**（符号引脚紧贴目标引脚/导线，不留悬空）。
- API（先用 `doc api` 查签名/枚举，不凭记忆）：
  ```js
  await eda.sch_SourcePrimitiveComponent.addNetFlag({
    projectId, schematicName, pageName,
    type: 'Ground',            // Power | Ground | AnalogGround | ProtectGround
    net: 'GND',
    x, y, rotation: 0
  });
  ```
  先放 1 个 → 导出 PNG/读回核验锚点与引脚对齐 → 再批量放。

**实测（C1 v2，v4.1.128）**：锚点 (x,y) 即符号的连接引脚点，旋转绕锚点（引脚位置不变）。
朝向：`Power` rot0 朝上 / 90 朝左 / 180 朝下 / 270 朝右；`Ground` rot0 朝下 / 90 朝右 / 180 朝上 / 270 朝左。
**符号不能直接贴到引脚坐标上**（网表该脚会为空）——必须从引脚先画一段短导线，符号锚点落在导线端点上。
导线 net 名保留（断网用）；电源/地导线上的文字要**两处都做**才彻底消失（C1 v3 实测）：
① `sch_SourcePrimitiveAttribute.updateNetLabel({primitiveId:<NET属性id>, x:-500,y:-500})` 移出图页；② 在 `<page>.esch2` 里把该 `ATTR key="NET"` 的 `valueVisible` 改为 `false`（双向同步，等编辑器重载后生效）。只移坐标文字仍会显示。
**⚠️ 不要给 `addNetFlag` 生成的电源/地符号强加"Global Net Name"文字**（C1 v4 实测）：`updateAttribute({primitiveId:<flag>, key:'Global Net Name', valueVisible:true, x, y, rotation:90})` 写入后 GUI 会弹 **"符号 Ground-GND 的部件 Ground-GND.1 没有内容"**，用户必须再手动修。GND 名字靠导线 net 名或短 stub 标签显示即可（用户手动定稿版 v5 就是这么做的）；**以用户手动版为准，不再自动加符号文字**。
实测细节与改字踩坑见 §6。

## 2. 连线方式：直连优先，只有 MCU 允许"每脚网络标签"

**总则：能用导线直连就用导线直连；网络标签只用于"跨功能块对接"和"MCU 引脚"。** 芯片类型决定画法：

| 芯片类型 | 画法（硬规则） |
|---|---|
| MCU / 主控（脚多、跨页） | **允许**每个脚都引出短 stub + 网络标签（GPIO/通信/控制统一标签）；电源脚仍用电源符号 + 就近去耦电容直连 |
| DC-DC（Buck/Boost/Buck-Boost、四开关桥、MPPT 功率级） | **必须直连**：芯片与电感、输入/输出电容、自举电容、续流二极管、反馈分压、EN 上下拉、吸收/稳压件全部用导线按数据手册 **Typical Application** 的相对位置连成一个紧凑"参考电路块" |
| 电池管理 / 充电 IC / 电量计 / 保护 | **必须直连**：电感、采样电阻、功率 MOS、滤波电容、LED/按键、电压采样分压直连到脚 |
| LDO / 基准 / 运放 / 比较器 / 栅驱动 / 接口保护 | 同上，**按典型参考电路直连**；比较器的分压、上拉、滤波电容贴脚摆放直连 |

### 2.1 参考电路块（照数据手册 Typical Application 摆）

1. **先翻数据手册的典型应用电路**（Typical Application / 参考设计），按"左输入 → 中芯片/电感 → 右输出，上电源下地"复现拓扑；**外围元件的相对位置尽量和手册图一致**。
2. 导线最短、回路面积最小：
   - 输入电容紧贴 `VIN–GND`；自举电容跨 `BST–SW`；
   - `SW—电感—输出电容—地` 排成一条直线/紧凑环；续流二极管 `SW→PGND` 紧贴 SW 脚；
   - 反馈分压电阻在输出与地之间竖直成一列（或横排），**中点导线直连 FB**（必要时从 FB 脚绕线回抽头，像手册图那样从上方绕回）；输出侧可带稳压管/假负载（如 0Ω+稳压管）；
   - `EN` 按手册直连（接 VIN 或电阻分压）、`DIM/NC/MODE` 按手册接地或 no-connect、`EP/GND` 接 `PGND`；
   - 功率地与信号地按 §1 用 `PGND/GND` 符号区分；去耦电容接同侧地符号。
3. **只有块对外的接口**（输入电源来源 `VCCIN`/`VBUS`、输出 `5V_BUCK`/`VOUT`、使能/状态/通信信号）才在块的边界放电源符号或网络标签；**块内一律导线直连**。
4. 参考版式（MP9486AGN-Z，用户认可的样式）：`VCCIN(Power)+C25 10µF→PGND` 接 `VIN`；`BST—C10 100nF—SW`；`SW—L2 22µH—输出节点`；`SW—D11 SS220—PGND`；`输出—C11 10µF—PGND`；`输出—R13 10k—R14 590k—PGND`，中点绕回 `FB`；`EN` 按手册直连；`EP/GND/DIM→PGND`；输出侧 `R1 0Ω—D25 BZT52C15` 稳压。
5. 电源类芯片**禁止**"每脚短 stub + 网络标签"——虽然电气等价，但看不出拓扑，评审/对照手册困难。

### 2.2 网络标签（net label）

参考 `Cycling_MPPT` 的画法：**跨功能块的信号靠"引脚短 stub + 网络标签"对接，不拉长线贯穿整页。**

- **MCU 可以每脚都打标签**；其他芯片只有"对块外信号"才打标签（见 §2.1 第 3 条）。
- 网络标签只挂在**芯片/连接器引脚**或信号节点引出的短导线（stub，10–15 单位）上；同名标签自动同网。
- **未分配名字的局部节点允许不标**（靠导线连通即可），不要为了"好看"乱起名字。
- 电源/地不用网络标签（见 §1）。
- 标签水平放置、不压器件本体/引脚/其他标签；同一列多条时上下错开 ≥15 单位。导线横平竖直，stub 端点不得跨网重合（碰撞检查）；所有 stub 端点/拐点坐标落在 10 的网格上（否则 DRC `NETOBJECTONGRID`）。
- 未用引脚显式 `no-connect`（不要留悬空）。

## 3. 布局与文字（防重叠）

- **功能分区**（左→右，A4 可用区均匀分布，不挤左半边）：
  输入/接口与保护（Type-C、保险丝/防反、CC 电阻）→ 控制/模拟（主控、采样、基准）→ 功率级/储能 → 输出/电池/排针。
- **自动网格**：元件中心横/纵间距 **≥100 单位**；同类器件对齐成行成列；每区留 ≥20 空隙。
- **位号 + 值都显示**（如 `R4 5.1k`、`C1 10uF`、`L1 1uH`）；**位号在元件上方、值在下方**固定摆位，不与相邻器件、导线、标签重叠。
- **多页**：小设计单页分区即可；≥2 个明显功能块时按功能分页（一页一功能，跨页用同名网络标签），页码写"页 X 共 Y"。
- **图框/标题栏**（按 `Cycling_MPPT`）：A4；分区 6×4（0.1 inch）；标题栏填：原理图名 / 板子名 / 图页名 / **页 X 共 Y** / 版本 / 尺寸 / 绘制 / 审核 / 日期。空项留白或写"-"，不编造。

## 4. 导出前自检（看 PNG/截图逐项打勾，不通过就改坐标/摆位）

- [ ] 所有 GND/电源都是电源符号，没有用网络标签冒充 GND/+5V/VCC
- [ ] GND→地(G)、AGND→模拟地(A)、PGND/机壳地→保护地(P)；Type-C SHIELD→GND
- [ ] 单点接地（0Ω/磁珠）已在图上显式画出
- [ ] **MCU 以外**的芯片（DC-DC/电池管理/LDO/运放/比较器等）与外围无源件**导线直连**，没有每脚 stub+标签
- [ ] 参考电路块与数据手册 Typical Application 拓扑/相对位置一致（输入/输出电容、自举、续流、反馈分压、EN、EP 逐一对照）
- [ ] 跨块信号是"pin 短 stub + 同名网络标签"，没有长线贯穿整页
- [ ] 位号+值均显示且**文字互不重叠**（位号/值/网络名/引脚名都检查）
- [ ] 功能分区清晰、元件不挤在左半边、无大片空白
- [ ] 多页/页码与标题栏已填（不缺绘制/版本/日期）
- [ ] stub 端点无跨网碰撞；未用引脚有 no-connect

## 5. 反例（禁止）

| 反例 | 正确做法 |
|---|---|
| 每个引脚拉 15 单位短线，写 `net:'GND'` 当接地 | 用 `Ground` 电源符号 `net:'GND'` |
| 用 net 标签命名 `+5V`/`VCC`/`GND` | 用 `Power`/`Ground` 电源符号 |
| 导线从 Type-C 一路拉到主控 | MCU 引脚处短 stub + 同名网络标签 |
| 元件每 40 单位一个，文字全叠在一起 | 间距 ≥100、位号在上/值在下、标签错行 |
| 全页挤在左半边，右边空白 | 按功能分区均匀铺满 A4 |
| **DC-DC/电池管理/LDO 每个脚都拉 stub 打网络标签** | **照数据手册典型应用电路直连**，块内导线（只有块对外接口才用标签/电源符号） |
| 电感、自举电容、反馈电阻散落在页面各处靠标签连 | 按"左进右出、上电源下地"贴芯片成块：输入电容贴 VIN、自举跨 BST-SW、SW–电感–输出电容成直线、FB 中点直连并绕回 |

## 6. 编辑器实测要点（嘉立创专业版 v4.1.128，C1 v3 窗口原位重排）

- **移动/旋转**：`sch_SourcePrimitiveComponent.update({projectId,schematicName,pageName,primitiveId,x,y,rotation})`；改完先 `waitForAllDocsConsistent`，导 PNG 局部放大核对。
- **改文字位置**（位号在上、值在下、贴紧器件）：`updateAttribute({primitiveId, key:'Designator'|'Name', x, y})`；值文字在 `Name` 键（IP5306 等取自库 Value），`Designator` 压符号时上移到符号上方。
- **信号 stub 标签位置**：`sch_SourcePrimitiveAttribute.updateNetLabel({projectId,schematicName,pageName, primitiveId:<NET属性id>, x, y})`；NET 属性 id 从 `<page>.esch2` 页文档里按 `ATTR key="NET"` + `parentId`（导线）提取。
- **⚠️ 千万不要用 `sch_SourcePrimitiveComponent.update({primitiveId, properties:{...}})` 改器件属性文字**（如把 Name 改成字面值）：会让该器件在当前会话失去 Device/Footprint 绑定 → DRC 报 `MISSDEVICE / MISSFOOTPRINT / ATTRMATCHCODE`，还属性、改磁盘都清不掉。**修复**：`sch_SourcePrimitiveComponent.replace({projectId,schematicName,pageName, primitiveId, libraryUuid:'0819f05c4eef4c71ace90d822a990e87', name:'<器件库名，如 TS-1101-C-W>'})` 从系统库重绑；替换后 DRC 归零，值文字也自动按库值显示（SW1 修好后值 `TS-1101-C-W` 正常显示）。
- **已有工程原地重排流程**（不动网表/位号/封装）：备份 `sch/` → 读回全部器件+pin 坐标+导线+标签 → 移器件 → 删旧导线/符号/标签 → 按新布局重连（每段导线带 net）→ 重放电源/地符号 → 标签定位/隐藏 → PNG 检查 → 网表逐脚核对 → DRC 0 → `sch_Document.save()` → 重开副本复核。
- **布局样式（C1 v3，用户认可）**：同类成列对齐（如 LED 3 行、电容 3 行同 y）；总线下引/上引分段不打 T 接；MCU 居中、引脚端叠排 stub 标签；接插件在边侧；位号/值紧贴器件。**但电源类 IC 必须按 §2.1 直连参考电路，不要照搬"每脚 label"那一套。**
- **校验闭环**：每次编辑后 `waitForAllDocsConsistent({timeoutMs:15000})` → `sch_Drc.check(true,false,true)` → `sch_Document.save()` → 重新载入/副本重查 DRC 仍为 0；导 PNG 用局部放大（canvas 裁切/浏览器缩放）逐块看文字与连线。
