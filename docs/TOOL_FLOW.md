# 工具调用流程与异常处理

本文档说明 AI 工作流如何调用嘉立创 EDA CLI，以及遇到异常时的分类处理策略。这是审核明确要求的补充材料——证明工作流不只是"能跑一次"，而是**流程可审计、异常可恢复**。

## 1. 完整工具调用链

```
用户自然语言需求
    │
    ├─[align-first]─ 复述需求 + 待确认项，等确认
    │
    ├─[power-spec]─ 规格拆解 + 拓扑判断 + 参数计算 + 选型/旧 BOM 复用 → SPEC.md + BOM.md
    │
    ├─[eda-build]─
    │    ① doctor            探测 bridge（connected/versionMatch）
    │    ② doc api --search  现查 API 签名（不凭记忆）
    │    ③ open --path       建/开会话，取 sessionId
    │    ④ invoke --code     放元件 / 连网络 / 设属性
    │    ⑤ waitForPersistReady + waitForAllDocsConsistent
    │    ⑥ 校验 .eprj3 落盘 + 元件数
    │
    ├─[eda-verify]─
    │    ⑦ ERC / DRC
    │    ⑧ 导出网表 / BOM / 制造文件
    │    ⑨ 对照 SPEC.md 逐项核验
    │    ⑩ 不通过 → 增量改 → 回 ④
    │
    └─[record_case.sh]─ 每一步自动留证（时间戳+模型+命令+输出+PASS/FAIL）
```

## 2. 调用规范

### 环境（Windows 本机必读）

每条 CLI 命令都经 `scripts/record_case.sh` 包装，脚本内置清变量：

```bash
env -u ELECTRON_RUN_AS_NODE -u NODE_OPTIONS lceda-pro <cmd>
```

两个注入变量都必须清除——详见 `ENV_SETUP.md`。

### 先发现后行动

- 任何 API 在使用前用 `doc api --class-name <Class> --method-name <method>` 查真实签名；
- `doc` 用渐进式查询：`--search` → `--class-name` → `--method-name`，禁止裸跑 `doc api`（会 dump 全命名空间耗尽上下文）。

### 等待屏障

写操作是**入队**而非立即落盘，两个屏障独立：

| 下一步需求 | 屏障 |
|---|---|
| 关工程/交付/另一进程读盘 | `SCH_SourceDocument.waitForPersistReady` |
| 读网表/DRC/连线 | `SCH_Document.waitForAllDocsConsistent` |

### 留证

每次调用同时写证据文件，保证"模型兼容性验证"可核验：

```bash
bash scripts/record_case.sh 腾讯 混元 Hy T1 "doctor 桥连接" '"connected":true' -- "$CLI" doctor
```

## 3. 异常处理（6 类场景）

| # | 场景 | 识别信号 | 恢复策略 | 是否需用户介入 |
|---|---|---|---|---|
| 1 | **bridge 未连接** | `doctor` → `connected:false` | 不盲目重试；等用户打开并登录 GUI | 是（开 GUI） |
| 2 | **CLI/bridge 版本不符** | `versionMatch:false` | 提示重启编辑器；持续则升级客户端 | 是（重启/升级） |
| 3 | **CLI 被裁剪 / 参数不解析** | 任何参数都只出版本表 + `exit by single instance lock` | 反编译 `app.js` 确认无 CLI 分发 → 升级到 v4.1.70+ 完整版（本作品踩过，见 ENV_SETUP 坑 1） | 是（升级） |
| 4 | **写盘后读到旧值** | invoke 成功后读网表是旧的 | 补等待屏障后重读，不判为写失败 | 否（自动） |
| 5 | **invoke 超时** | `REQUEST_TIMEOUT` | 提高 `--timeout`、拆小批次；因代码未被中断，避免盲目重跑有副作用的操作 | 否（自动） |
| 6 | **DRC/规格不符** | error > 0 或对照 FAIL | 定位具体网络/器件 → eda-build 增量改 → 复验；区分"画图错"与"规格错" | 否（自动） |

### 需求变更的异常处理（增量改版）

需求变更是特殊的"输入异常"，处理原则：

1. **锁定未变约束**：SPEC 中未受影响的参数标记锁定，禁止重算；
2. **只走依赖链下游**：如 65W→100W 只重算电流/采样电阻/电感/线材，拓扑与主控不变（见 C2 案例）；
3. **检查非显然约束**：协议层约束（如 5A 档必须 E-mark 线）不是纯电气计算能推出的，需显式检查清单；
4. **对比留证**：变更前后差异写入 VERIFY.md。

## 4. 异常处理的实证

本作品自身就经历并解决了上述异常，是"异常可恢复"的真实证据：

- **场景 3（CLI 被裁剪）**：旧版 `lceda-pro v41.2.1-.2` 反编译确认无 CLI 分发 → 升级 `.6` 后 `CLI usable:true`。
- **场景 1/2（bridge/版本）**：升级后 `doctor` 返回 `connected:true, versionMatch:true`。
- **环境变量注入**：`ELECTRON_RUN_AS_NODE` + `NODE_OPTIONS` 双变量干扰 → 包装脚本统一清除。
- **需求变更**：C2 案例 65W→100W 增量改版演示。

这些过程被完整记录在 `ENV_SETUP.md` 和各案例的 `run.log` 中，构成可核验的异常处理证据链。
