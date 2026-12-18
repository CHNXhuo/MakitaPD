# C3 规格文档 SPEC.md

> 由 `power-spec` Skill 产出，并整合 `MakitaPD140_V1.0_工程说明.md`（V1.0.5 定稿）与
> IP2366 datasheet V1.20（Figure 11 标准 LED 版）。拓扑判断与参数计算均为真实电学推导，可核验。

## 五类结构化参数

| 类别 | 内容 |
|---|---|
| 输入 | Type-C PD 20V/5A = 100W（Sink）；5S 满电 21.0V，芯片升压至 21V 完成满充 |
| 输出 | Type-C PD3.1 EPR：5/9/12/15V⎓3A、20V⎓5A、28V⎓5A = 140W（Source）；需 5A E-mark 线才广播 28V 档 |
| 电池 | 牧田 21V 5S2P，18650×10，标称 18.5V（15.0–21.0V），6Ah / 111Wh |
| 功率 | 充 100W / 放 140W（PSET 一颗 27k 同时覆盖）；开关频率 250kHz；待机 5µA |
| 接口 | 单 Type-C 16P 全功能口（CC1/CC2、D+/D- 直连，不串 5.1k），双向 DRP；按键 SW1 + 4 颗电量 LED |

## 拓扑判断

- 充电：PD 输入 20V **<** 5S 满电 21.0V → 纯降压无法充满，必须升压。
- 放电：电池 15.0–21.0V **<** 输出 28V → 必须升压；20V/5A 档既可降压也可升压。
- 单口双向 + 单电感 H 桥：Q1/Q2 为输入侧半桥（LX1），Q3/Q4 为电池侧半桥（LX2），L1 跨 LX1–LX2
  → **单电感同步升降压（4 开关 Buck-Boost），双向**（IP2366 原生支持 2–6S、充 100W / 放 140W）。
- 依据：两端电压区间交叉（15–21V 与 5–28V），升降压是唯一同时覆盖充电升压 + 放电多档的拓扑。

## 参数计算

- 充电电流：`I_chg = 100W / 21.0V ≈ 4.76A`（≈0.8C，18650 可接受；硬件上限 5A/100W）。
- 放电电流（电池侧 @15V 截止）：`I_bat ≈ 140W / (0.9 × 15V) ≈ 10.4A`；2P 并联每节约 5.2A，余量充足。
- 续航参考：`t ≈ 111Wh × 0.9 / 140W ≈ 0.71h（约 40 分钟）`。
- 采样电阻：官方 5mΩ（R2 输入侧、R4 电池侧）；`V = 8A × 5mΩ = 40mV`，损耗 `I²R ≈ 0.32W`（1206 1W 封装 ≥3 倍余量）。
  （4mΩ 会使阈值偏移 25%，不用。）
- 配置电阻（焊死，勿用可调）：
  - `PSET(pin29) = 27kΩ → 140W 档`（充电侧硬件上限 100W，放电 140W；⚠️ 充电是否自然限 100W **待实测**）
  - `BAT_NUM(pin27) = 13kΩ → 5S`
  - `VSET(pin30) = 9.1kΩ → 4.2V/串`（⚠️ 勿用 27k，会开启 print 功能）
  - `RNTC(pin32) = 10kΩ 0805 B=3380 + C22 100nF`；`CC_BDO(pin24) 悬空（不贴 RCC_BDO）→ 默认 Sink，插充电器自动唤醒`
  - EN：`R35 10k 下拉 + R34 43k → SW1 → BAT`，按下 `V_EN ≈ 3.96V < 5V`（长按 10s 复位）。
- 自举电容：C16/C17 = 0.1µF（BST1–LX1 / BST2–LX2）。
- LED 限流：R32/R33 = 100Ω（pin39/pin38 三线反并联驱动 D1–D4，标准 LED 版）。

## 选型方向（已查库补齐，LCSC 编号见下）

- 主控 U1：**IP2366_BZ_D**（`C9900272921`），QFN-40 5×5，2–6S 双向同步升降压，**标准 LED 版固件**。
- H 桥 Q1–Q4：**AER4051AE**（`C9900292685`），NMOS PDFN5060/DFN5×6。
- 电感 L1：**SRYH.1050.YF220MT00**（`C53308997`），22µH 11×10mm 屏蔽电感（⚠️ 饱和电流 ≥15A 需下单前核对规格书）。
- 采样 R2/R4：**WW12NR005FTL**（`C5356684`），5mΩ 1206 1% 1W 合金电阻；R5 路径旁路 **LRAM12CFTR000**（`C5121027`）0Ω 1206 1W。
- 电容：C4/C5/C10/C11 = `GRM32ER71H226KE15L` 22µF 50V X7R 1210（`C9900186844`）；
  C7/C8 = `RVT1V101M0607` 100µF 35V 固态（`C970686`）；
  C12/C13/C25/C26 = `CL21B225KBYNNWE` 2.2µF 50V X7R 0805（`C6534398`）；
  C1 470nF `C13967`、C2 1µF `C28323`、C16/C17/C22 100nF `C5137467`。
- 其他：D1–D4 `KT-0805R`（`C2295`）、SW1 `TS-1101-C-W`（`C318938`）、USB `TYPE-C16PIN`（`C393939`）、
  RNTC `HNTC0805-103F3380FB`（`C49247661`）、R1 `AC0805FR-0751RL`（`C144556`）、R3 `FRC0805F10R0TS`（`C2907220`）、
  R6–R9 `RE0805FAR000`（`C51934133`）、R32/R33 `0805W8F1000T5E`（`C17408`）、R34 `0805W8F4302T5E`（`C17695`）、
  R35 `0805W8F1002T5E`（`C17414`）、RPSET `0805W8F2702T5E`（`C17593`）、RBAT_NUM `0805W8F1302T5E`（`C17455`）、
  RVSET `0805W8F9101T5E`（`C17855`）。
- 说明：所选 LCSC 编号由嘉立创 EDA 系统库在线查得；**系统库未返回实时库存/单价字段**，下单以当日立创商城页面为准。

## 典型电路要素（按 datasheet V1.20 Figure 11 标准 LED 版，只画生效件 44 颗）

- 输入/旁路：Type-C VBUS → R5 0Ω → VIN_RAW（Q5 路径 MOS 认证用，不画/不焊）；C4/C5 22µF + C7 100µF 到 GND；
  VBUSI(7)、VIO(8)+C12 2.2µF 接 VIN_RAW；VBUS(5) 接 Type-C VBUS；VBUSG(6) NC。
- 输入采样：R2 5mΩ（VIN_RAW→VIN_SW）；CSP1(9)=VIN_RAW；CSN1(10) 经 R1 51Ω→VIN_SW；C1 470nF 跨 CSP1–CSN1。
- 功率级：Q1 高边(VIN_SW→LX1，栅经 R7 0Ω←HG1/12)、Q2 低边(LX1→GND，栅经 R6←LG1/15)、
  L1 22µH 跨 LX1–LX2、Q3 高边(BAT_SW→LX2，栅经 R8←HG2/19)、Q4 低边(LX2→GND，栅经 R9←LG2/16)；
  C16/C17 0.1µF 自举（BST1/13–LX1、BST2/18–LX2）；PCIN(11)=VIN_SW、PCON(20)=BAT_SW 直连。
- 电池采样：R4 5mΩ（BAT_SW→BAT）；CSP2(22)=BAT 侧；CSN2(21) 经 R3 10Ω→BAT_SW；C2 1µF 跨 CSN2–BAT。
- 电池滤波：C10/C11 22µF + C8 100µF（BAT→GND）；C13 2.2µF（BAT→GND）。
- 配置/去耦：RPSET 27k、RBAT_NUM 13k、RVSET 9.1k、RNTC 10k∥C22 100nF 均到 GND；
  VCC5V(25)→C25 2.2µF、VCCIO(28)→C26 2.2µF；AGND(26)、EP(41) 与全部功率地共 GND；TEST1~5(40,1~4) NC。
- 接口/控制：CC1(37)/CC2(34) 直连 Type-C CC；DPC(35)/DMC(36) 接 D+/D-（DP1+DP2 / DN1+DN2）；
  EN(33) 接 R35 10k 下拉与 R34 43k→SW1→BAT；LED：pin39(GPIO20)–R32 100Ω、pin38(GPIO19)–R33 100Ω、
  pin31(GPIO1) 三线反并联 D1–D4（D1∥D2 反向并联于 LED_A–LED_C，D3∥D4 反向并联于 LED_B–LED_C）。
- **不画/不贴（NC）**：Q5；C14/C15 3.3nF + R21/R22 2Ω 吸收 RC；RCC_BDO（CC_BDO 悬空）；R23/R24、C3、R10、R11/R17（I²C 版或 Figure 11 不存在）。

## 本工程 BOM（44 颗生效件）

| 位号 | 型号 | 值 | 封装 | 立创编号 | 数量 |
|---|---|---|---|---|---|
| U1 | IP2366_BZ_D | IP2366 | QFN-40 5×5 | C9900272921 | 1 |
| Q1/Q2/Q3/Q4 | AER4051AE | NMOS | PDFN5060 | C9900292685 | 4 |
| L1 | SRYH.1050.YF220MT00 | 22µH | SMD 11×10mm | C53308997 | 1 |
| R2/R4 | WW12NR005FTL | 5mΩ 1W 1% | 1206 | C5356684 | 2 |
| R5 | LRAM12CFTR000 | 0Ω 1W | 1206 | C5121027 | 1 |
| R1 | AC0805FR-0751RL | 51Ω | 0805 | C144556 | 1 |
| R3 | FRC0805F10R0TS | 10Ω 1% | 0805 | C2907220 | 1 |
| R6–R9 | RE0805FAR000 | 0Ω | 0805 | C51934133 | 4 |
| R32/R33 | 0805W8F1000T5E | 100Ω | 0805 | C17408 | 2 |
| R34 | 0805W8F4302T5E | 43kΩ | 0805 | C17695 | 1 |
| R35 | 0805W8F1002T5E | 10kΩ | 0805 | C17414 | 1 |
| RPSET | 0805W8F2702T5E | 27kΩ | 0805 | C17593 | 1 |
| RBAT_NUM | 0805W8F1302T5E | 13kΩ | 0805 | C17455 | 1 |
| RVSET | 0805W8F9101T5E | 9.1kΩ | 0805 | C17855 | 1 |
| RNTC | HNTC0805-103F3380FB | 10kΩ B=3380 | 0805 | C49247661 | 1 |
| C1 | CL21B474KBFNNNE | 470nF 50V X7R | 0805 | C13967 | 1 |
| C2 | CL21B105KBFNNNE | 1µF 50V X7R | 0805 | C28323 | 1 |
| C4/C5/C10/C11 | GRM32ER71H226KE15L | 22µF 50V X7R | 1210 | C9900186844 | 4 |
| C7/C8 | RVT1V101M0607 | 100µF 35V | SMD D6.3×L7.7 | C970686 | 2 |
| C12/C13/C25/C26 | CL21B225KBYNNWE | 2.2µF 50V X7R | 0805 | C6534398 | 4 |
| C16/C17/C22 | FCC0805B104K500DT | 100nF 50V X7R | 0805 | C5137467 | 3 |
| D1–D4 | KT-0805R | 红色 LED | 0805 | C2295 | 4 |
| SW1 | TS-1101-C-W | 轻触开关 | SMD 6×3.6mm | C318938 | 1 |
| USB | TYPE-C16PIN | Type-C 16P 母座 | SMD 卧贴 | C393939 | 1 |
| **合计** | 24 类料号 | — | — | — | **44** |

## 网络表（37 个网络，144 个带网络引脚；9 个 NC 引脚）

`VBUS VIN_RAW VIN_SW LX1 LX2 BAT_SW BAT CSN1 CSN2 BST1 BST2 HG1 LG1 HG2 LG2 Q1G Q2G Q3G Q4G
VCC5V VCCIO EN KEY LED20 LED19 LED_A LED_B LED_C NTC RVSET RPSET RBAT_NUM CC1 CC2 DPC DMC GND`

## 量化自检

- [x] 五类参数齐全（5/5）
- [x] 拓扑判断含 Vin/Vout 范围 + 结论 + 电压依据
- [x] 每个功率数有计算公式和取值
- [x] 配置电阻/典型电路要素按 datasheet Figure 11 核对
- [x] 料号（LCSC）覆盖 44/44 颗生效件
- [x] 待核实项已标注：PSET=27k 时充电侧自然限 100W（待实测）、L1 饱和电流 ≥15A（待核规格书）、系统库无实时库存/价格
- [x] 与工程说明差异已记录：Figure 11 中 R5 为旁路路径（Q5 不画不焊）；EN 按 Figure 11 改为 SW1→R34 43k→BAT + R35 10k 下拉；CC_BDO 悬空默认 Sink


## 修订记录 V1.0.6（2026-12-18，用户决策 1C/2B/3A/4B）

- **1C 连线**：功率级（Q1–Q4/L1/C16/C17/R6–R9）、输入与电池采样（R1–R5/C1/C2/BAT 电容及 U1 7–11、21–23）、配置（RVSET/RPSET/RBAT_NUM/RNTC+C22/C25/C26）、LED 网络（R32/R33/D1–D4）全部用导线直连；CC1/CC2/DPC/DMC/EN 等控制脚保留短 stub + 网络标签；电源/地仍用电源/地符号。
- **2B 幅面**：单页 A3（1655×1170，Drawing-Symbol_A3），标题栏单页 P1。
- **3A 布局**：按 IP2366 datasheet V1.20 Figure 11 与常见开源 IP2366 版式重排（H 桥在上方、U1 居中、输入在左、电池/配置/LED 在右）。
- **4B 大电流端子**：新增 `BAT1`（XT60PW-M，LCSC C98732，30A）作为 B+/B− 大电流端子预留符号：pin2(+)→BAT，pin1(−)→GND，pin3/pin4 机械脚 NC；PCB 阶段改为立式铜片取电触点。
- **校验**：A3 单页；DRC 0 error / 0 warning；网表 45 元件，对照原 44 元件网络逐脚一致（仅新增 BAT1.1=GND、BAT1.2=BAT）。
