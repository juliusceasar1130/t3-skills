---
name: t3-impl-dual-review
description: >-
  T3 跨 Agent 编排流程（1 个执行 + 2 个独立只读审核）：通过 delegate_task 派发外部模型实施，
  主控过客观验证门后并行启动 Standards + Spec 双轴审核，返工最多 2 轮。
  当用户要求把开发任务派给其他模型/Provider 实施并由双轴独立审核，或调用 /t3-impl-dual-review 时使用。
---

# T3 跨 Agent 编排（1 执行 + 2 独立只读审核）

主控（当前线程）以**单一写者 + 客观门 + 双轴只读独立审核**闭环交付代码，禁止实施者自审关账。

## 角色与权限边界

| 角色 | 载体 | 写权限 | 核心职责 |
| :--- | :--- | :--- | :--- |
| **Orchestrator（主控）** | 当前线程 | 仅 1~2 行微小瑕疵与最终关账文档 | 定锚、派单、亲跑客观门、汇总双轴、裁决熔断、统一关账 |
| **Implementer（1 执行）** | `delegate_task`（`role: "implementation"`） | **唯一业务代码写者**（限当批白名单） | 按自包含 Brief 实现代码、跑自检、按缺陷回单定点修复 |
| **Reviewers（2 审核）** | 2 × 并行 `delegate_task`（`role: "review"`） | **严格只读** | 分别独立审查 **Standards 轴** 与 **Spec 轴**，互不干扰 |

## 默认角色与模型 Profile

> 用户当次口头指定的 Provider / 模型 / 思考强度 / `isolation` 优先级高于下述默认值；项目专属护栏、客观门命令与关账清单直接读取当前仓库的 `AGENTS.md`（若无则向用户确认）。

| 角色 | `providerInstanceId` | `driverKind` | `model` | `options` | `isolation` |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Implementer（1 执行）** | `pi` | `pi` | `ninfer-muse/Muse-Glimmer` | `{"thinking": "max"}` | `shared` |
| **Reviewer-Standards（规范审核）** | `antigravity` | `antigravity` | `gemini-4-neon` | `{"thought_level": "high"}` | `shared` |
| **Reviewer-Spec（规格审核）** | `antigravity` | `antigravity` | `gemini-4-neon` | `{"thought_level": "high"}` | `shared` |

---

## 执行状态机（6 步）

### Step 1. Preflight（前置定锚）

1. 调用 `orchestrator_capabilities` 核验 Implementer 与 Reviewers 的 `(providerInstanceId, model, options)` 均可用；若任一不可用，直接向用户报错并停止，**绝不擅自换模型或降级**。
2. 固定基线 `git rev-parse HEAD`，检查 `git status`，确定 `isolation`：
   - 单实施者，或工作区有未提交 Spec/配置 → `isolation: "shared"`（默认）；
   - 多实施者并行改互不相交模块，或用户明确要求独立分支/PR → 先提交 Spec，再用 `isolation: "worktree"`。
3. 确认 Spec 无未拍板项，按规模规划批次：
   - `≤ 3` 文件：1 批；
   - 跨模块 + 单测：2 批（批次 A 业务代码 → 批次 B 单测，用 `t3_thread_send` 续接同一执行线程）；
   - 大型跨层特性：按独立边界拆多批。
4. **完成判据**：路由全部验证可用、基线 SHA 固定、每批文件白名单与禁止触碰清单明确。

### Step 2. Dispatch Implementer（单写者派单）

1. 读取 [references/brief-templates.md](references/brief-templates.md) §1，装配**自包含 Brief**（`delegate_task` 不继承父历史）：绝对路径指针、已拍板项、文件白名单与禁碰清单、项目护栏、必跑自检命令与固定回报格式。
2. 调用 `delegate_task`：
   - `role: "implementation"`、`mode: "async"`、`isolation` 按 Step 1；
   - `title: "[执行] <任务/批次名>"`；
   - `target` 显式写入 `providerInstanceId`、`driverKind`、`model`、`options`。
3. 记录 `taskId`、`childThreadId` 与 `link`，结束本轮等待唤醒，不做轮询。
4. **完成判据**：执行线程结束并回报变更文件清单与自检结果。

### Step 3. Objective Gate（主控客观验证门）

1. 核对 `git status` 与 `git diff --stat`：若出现白名单外改动，立即视为阻断问题。
2. 主控亲自执行项目客观门命令（测试、资产校验、Linter、只读实库对账或构建；不以实施者自报替代）。
3. **完成判据**：零越界修改且客观门全部通过。任一项失败则跳过 Step 4，直接带复现命令与报错进入 Step 5。

### Step 4. Dual-Axis Review（双轴并行只读审核）

1. 读取 [references/brief-templates.md](references/brief-templates.md) §2；读取当前仓库 `AGENTS.md`（及其引用的规范文档）确定 Standards 参考文档清单。
2. 同期并行发起 **2 个独立只读 `delegate_task`**（`role: "review"`、`mode: "async"`）：
   - `title: "[审核-Standards] <任务/批次名>"` — 对照仓库规范 + Fowler 12 项异味基线审查 diff；
   - `title: "[审核-Spec] <任务/批次名>"` — 对照 Spec 审查漏项、范围蔓延与错误实现（逐条引述 Spec 原文）。
   - 若审核方运行在独立 worktree 或无法直读工作区改动，先本地生成 `git diff --binary <baseline>`（含必要新增文件）并贴入审核任务书。
3. 两个审核线程全部返回后，分列 `## Standards` 与 `## Spec` 汇总（保留双轴独立，不跨轴合并重排），并分级：
   - **P0/P1（阻断/必修）**：硬规范违背、Spec 漏项/偏离、逻辑缺陷、越界重构 → 进 Step 5；
   - **Micro-fix（1~2 行微小瑕疵）**：拼写/注释/格式 → 主控直接修并重跑 Step 3；
   - **P2（建议）**：记录留备，不阻断。
4. **完成判据**：双轴审核均返回并完成独立汇总与分级；若无 P0/P1 则进入 Step 6。

### Step 5. Rework Loop & Circuit Breaker（受控返工与 2 轮熔断）

1. 返工上限：**同一批次最多 2 轮**（首审 → 最多打回修复并复验 2 次；切入下一批次重置计数）。
2. 读取 [references/brief-templates.md](references/brief-templates.md) §3，整理结构化缺陷回单（每条含 `文件:行号 + 违规/Spec 依据 + 期望修改`，**不夹带新需求**），用 `t3_thread_send` 发回原执行线程定点修复。
3. 执行线程修复完成后，重新执行 **Step 3 客观门**；通过后对未通过的轴**另起全新 `delegate_task` 审核线程**复验（在任务书内附上原始 Brief、上轮缺陷清单与任何异议，避免原审阅线程确认偏误）。
4. **熔断触发**：满足任一条件即停止循环，向用户呈报阻塞点与处置选项（人工拍板 / 换模型接管）：
   - 第 2 轮返工复验后仍存在 P0/P1；
   - 实施者反复改坏既有测试、持续越界修改或陷入死循环（卡死/跑偏时用 `task_cancel` 终止，不用 `t3_thread_interrupt`）。
5. **完成判据**：复验通过，或熔断并清晰上报阻塞点。

### Step 6. Next Batch / Closeout（续批与统一关账）

1. 若仍有后续批次（如批次 B 单测），先执行下述「**子批里程碑落笔**」，再用 `t3_thread_send` 续接同一执行线程下发下一批白名单，重复 Step 2~5。
   - **子批里程碑落笔（多子批阶段，工具无关）**：在**门控放行进入执行**（待授权→执行中）、**每个子批双轴 `PASS` 后**以及**熔断/遇阻暂停时**，主控立即更新项目任务追踪（保留阶段级整数游标不变、**不勾选整批 Steps**、不做最终提交呈报）：更新状态说明尾注、原地覆盖唯一进度/交接快照（写清已通过子批、当前执行子批、最新证据、门控与下一步）、追加变更记录并同步看板摘要；若项目 `AGENTS.md` 规定了只读自检命令，同步运行确认退出码 `0`。若项目启用了外部任务系统（如 BM），按项目 `AGENTS.md` 约定格式执行。
2. 全批次双轴通过后，由**主控**统一完成仓库关账（按当前仓库 `AGENTS.md` 约定勾选整批 Steps、更新变更日志、文档与任务追踪系统）。
3. 按 [references/brief-templates.md](references/brief-templates.md) §4 向用户交付：完整变更文件清单、所有子线程的原始 `link`（逐字保留，不用纯标题或裸 ID）、以及建议提交信息（遵循仓库是否允许自主 commit 的规则）。
4. **完成判据**：关账文档同步完成且交付摘要齐全。
