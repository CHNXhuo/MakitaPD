# C1 预期结果与实测状态（v2 · 半离线 .eprj3 + sch-style）

| 验收项 | 预期 | 实测 |
|---|---|---|
| 拓扑判断 | Boost 升压（Vin 3.0–4.2V 恒低于 5V） | ✅ 与 SPEC 一致 |
| 规格完整度 | 五类参数齐全 | ✅ 5/5 |
| 参数计算 | I_in=3.62A@3.0V、续航≈1.02h、采样电阻 15mΩ | ✅ |
| 工程生成 | 原生 `.eprj3` 可打开，元件数≈15 | ✅ **`.eprj3` 文件夹**；17 个元件（U1、L1、C1-C3、R1-R5、D1-D3、SW1、J1-J3） |
| 原理图规范（sch-style） | 电源/地用符号、信号 stub+标签、功能分区、位号+值不重叠 | ✅ 24 个电源/地符号；23 个信号 stub 标签；间距≥100；位号+值显示 |
| ERC/DRC | error = 0 | ✅ 0 error / 0 warning（6 个未用引脚 no-connect；电源导线标签移页外） |
| 交付物 | 网表 + BOM + 工程 | ✅ `.eprj3/` + 网表 + BOM + PNG |

**状态：C1 已完成（规格 + 工程 + 校验 + 导出，半离线原生 .eprj3）。** 详见 `run.log` 与 `output/`：

- `output/MakitaPD_C1_1S_5V2A.eprj3/`（原生工程文件夹）
- `output/case1_netlist.enet`（网表，56.6KB）
- `output/case1_bom.csv`（BOM，17 个元件 / 9 类料，全带立创编号）
- `output/case1_schematic.png`（原理图，A4）

> 说明：本次在半离线模式下重跑，工程原生落盘为 `.eprj3` 文件夹（符合赛事"以 .eprj3 工程文件为起点"）。v1 的 ONLINE `.epro2/.epru` 已由 v2 取代。

**v3（2026-12-17 22:32，按 MPPT 风格在嘉立创原位重排）**：17 器件/55 脚网表逐脚一致；DRC 0；布局改为 3 行 LED 成列 + 3 行电容成列 + J1/CC/U1/SW1/L1/J2/J3 紧凑分区，位号/值贴紧、信号标签贴 stub 端、GND 符号带文字（详见 `run.log` v3 节）。

**v4（2026-12-17 22:56，直连参考电路版）**：U1 IP5306 与 C1/C2/C3/L1/R1-3/D1-3/SW1 全部导线直连（照数据手册典型应用：VIN-C1、BAT-L1-SW、VOUT-C3、LED1-3→R→LED→GND、KEY→SW1→GND）；无任何网络标签，仅电源/地符号与 13 个 GND 文字；网表 55 脚一致、DRC 0、重载复核通过（详见 `run.log` v4 节）。
