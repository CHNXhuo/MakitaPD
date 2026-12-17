# 模型兼容性验证记录（赛事证据）

本目录存放「AI 驱动嘉立创 EDA 完成 MakitaPD 工程」的**实测验证记录**，用于赛事的多厂商兼容性加分核验。

## 原则

- 每条记录由 `scripts/record_case.sh` 在**实际执行命令时自动生成**，含时间戳、模型身份、原始命令与完整输出，不可手写伪造。
- 同一厂商/模型/版本的用例累加在同一个文件：`evidence/<厂商>/<模型>-<版本>.md`。
- 赛事只统计**提交时能拿出实测记录**的厂商。填了但没记录的不算，且属虚报。

## 用例编号（对应「参赛作品规划.md」验收表）

| 编号 | 用例 | 期望产物关键词 |
|---|---|---|
| A1 | `doctor` 桥连接 | `"connected":true` |
| A2 | `session list` 识别编辑器窗口 | `"sessionId"` |
| A3 | `mode query` 运行模式 | `"mode"` |
| A4 | `doc api` 查询工程接口 | `"callPath"` |
| A5 | 创建 .eprj3 工程 | 待补充 |
| A6 | 原理图元件+网络写入 | 待补充 |
| A7 | 网表/BOM 导出 + DRC | 待补充 |

## 如何生成某家模型的记录

在该模型驱动的工作会话里，对同一组用例执行（示例为 A1）：

```bash
bash scripts/record_case.sh 腾讯 混元 Hy A1 "doctor 桥连接" '"connected":true' -- doctor
bash scripts/record_case.sh 深度求索 DeepSeek V3.1 A1 "doctor 桥连接" '"connected":true' -- doctor
```

脚本会自动清掉本机注入的 `ELECTRON_RUN_AS_NODE` / `NODE_OPTIONS` 干扰变量（见 `scripts/ENV_SETUP.md`），保证 CLI 正常执行。

## 当前进度

- 腾讯 / 混元 Hy：A1–A4 已记录（见 `腾讯/混元-Hy.md`）。
- 深度求索 / DeepSeek：待用 DeepSeek 跑同一组用例后自动生成。
