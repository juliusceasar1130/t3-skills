---
name: t3-dev-pipeline-pro
description: >-
  T3 进阶全链路异构编排（零 Claude；需求讨论 → Spec 挑刺与人工硬闸门 → 分级实施 → 跨家族双轴只读复审）：
  支持 spec-only / full / from-spec / review-only 任意阶段切入，支持口头覆盖模型与动态防同源避让，
  默认本地 Muse-Glimmer 实施、Gemini Neon + Codex Astra 异构双审，2 轮未收敛先请示再升级 Codex。
  当用户要求走进阶/全链路/三方异构/含 Spec 审校的 T3 编排，或调用 /t3-dev-pipeline-pro 时使用。
---

# T3 进阶全链路异构编排（`t3-dev-pipeline-pro`）

面向中大型、高口径或跨模块开发任务的 4 阶段跨家族编排流程（**全程零 Claude**）：
**单一写者 + Spec 硬闸门 + 客观验证门 + 跨家族异构双审 + 主控防误报核验**。

## 1. 切入模式与小任务分流

根据用户意图自动识别入口（也可显式指定）：

| 模式 | 执行范围 | 适用场景 |
| :--- | :--- | :--- |
| **`spec-only`** | Phase 1 → Phase 2 → **⛔ 硬停等审核** | 仅完成需求澄清与 Spec 落盘，后续另行启动实施 |
| **`full`** | Phase 1 → Phase 2 → **⛔ 硬停等审核** → 确认后跑 Phase 3 → Phase 4 | 新特性全链路交付 |
| **`from-spec`** | Phase 3 → Phase 4 | Spec 已定稿，直接进入分级实施与异构复审 |
| **`review-only`** | Phase 4（含客观门） | 代码已就绪，仅跑异构双轴只读审核 |

**小任务劝退护栏**：进入 Phase 3 前，若预计改动 `≤ 2` 文件且无复杂业务口径/状态机，先向用户提示“走多子线程冷启动开销偏高，建议主控直接修改并跑测试”，用户坚持再派单。

---

## 2. 模型路由矩阵与防同源铁律（零 Claude）

> 优先级：**用户当次口头指定 > 下表默认路由**。项目护栏、客观门命令与关账清单直接读取当前仓库的 `AGENTS.md`（若无则向用户确认）。

| 阶段 / 角色 | 默认路由 (`providerInstanceId` / `model` / `options`) | 定位与触发条件 |
| :--- | :--- | :--- |
| **Orchestrator（主控）** | 当前会话（推荐 `antigravity` / `gemini-4-neon` / `{"thought_level": "high"}`） | 需求澄清、起草 Spec、亲跑客观门、核验审阅真伪、裁决与关账 |
| **Phase 2：Spec 交叉挑刺** | `codex` / `gpt-6.3-astra` / `{"reasoningEffort": "high"}` | 只读挑刺 Spec 逻辑死角与边界（按 §3.2 中高复杂度信号触发） |
| **Phase 3：实施 Tier 1（默认）** | `pi` / `ninfer-muse/Muse-Glimmer` / `{"thinking": "max"}` | Spec 清晰、边界明确的中小型批次（零云端配额，优先使用） |
| **Phase 3：实施 Tier F（前端/快改）** | `antigravity` / `gemini-helium` / `{"thought_level": "high"}` | 前端 UI/样式/交互调整或轻量快改 |
| **Phase 3：实施 Tier 2（高难/升级）** | `codex` / `gpt-6.2-sol` / `{"reasoningEffort": "medium"}` | 用户直接指定的复杂后端硬骨头，或 Tier 1 满 2 轮经用户批准接管（极难架构用户可指定 `gpt-6.3-astra`） |
| **Phase 4：审核 A（Standards）** | `antigravity` / `gemini-4-neon` / `{"thought_level": "high"}` | 仓库规范（`AGENTS.md`）、跨文件一致性与 Fowler 异味 |
| **Phase 4：审核 B（Spec & Logic）** | `codex` / `gpt-6.3-astra` / `{"reasoningEffort": "high"}` | 逐条核对 Spec、深逻辑/边界/SQL/并发缺陷 |

**动态防同源铁律（强制执行）**：
- 若本次实施者属于 **`codex`**（含用户直接指定或升级接管），**审核 B（Spec & Logic）自动切换为 `antigravity` / `gemini-4-neon` + `{"thought_level": "xhigh"}`**，严禁 Codex 审自己；
- 若本次实施者属于 **`antigravity`（如 `gemini-helium`）**，审核 B 必须保持 **`codex` / `gpt-6.3-astra` (`high`)**，确保核心逻辑审阅跨家族。

---

## 3. 四阶段执行状态机

### Phase 1. 需求讨论与口径澄清（`spec-only` / `full`）

1. **术语与既有口径前置读取**：检查仓库根是否存在 `GLOSSARY.md`（存在则先读并严格沿用其术语，不存在则静默跳过，不预建）；同步检查 `AGENTS.md` 指向的领域文档/知识库（如有），核对既有口径。
2. 结合现有代码与数据/配置现状，列出模糊边界、隐含假设与关键取舍选项，向用户结构化确认。
3. **完成判据**：用户确认《需求与口径共识清单》，无未决核心业务歧义。

### Phase 2. Spec 起草、异构挑刺与人工硬闸门（`spec-only` / `full`）

1. 主控起草详细 Spec（背景与目标、文件变更白名单、接口/SQL/状态契约、单测矩阵、验收门、分批计划）。
2. **Spec 异构挑刺判定**（用户口头开关优先；否则命中以下任意 1 条即开启）：
   - 预计涉及 **≥ 3 个文件/模块** 或跨层联动；
   - 涉及 **数据口径 / 统计公式 / 状态机 / 并发 / 数据库时间与边界处理**；
   - 修改 **公共接口契约或底层基建**（影响既有调用方/测试）。
   - 命中时：先调用 `orchestrator_capabilities` 核验路由可用，读取 [references/brief-templates.md](references/brief-templates.md) §1，派 1 个只读 `delegate_task`（`role: "review"`, `mode: "async"`, `title: "[Spec审校] <主题>"`）给 `codex / gpt-6.3-astra (high)` 挑刺；主控核验每条建议真伪，将合理修订写入 Spec 落盘。
3. **⛔ 人工审核硬闸门（必停）**：
   - Spec 落盘后**立即停止并向用户呈报**：Spec 文件路径、已拍板项、Spec 挑刺修订摘要、以及仍需用户确认的开放项；
   - **未获得用户明确批准，严禁进入 Phase 3**。`spec-only` 模式到此结束；`full` 模式等用户回复批准后继续。
4. **完成判据**：Spec 已落盘且获用户明确批准开工。

### Phase 3. 分级实施与主控客观验证门（`from-spec` 起跑点）

1. **Preflight 定锚**：
   - 调用 `orchestrator_capabilities` 核验实施者与双轴审阅者 `(providerInstanceId, model, options)` 均可用（任一不可用直接报错停止，**绝不擅自换模型**）；
   - 固定基线 `git rev-parse HEAD`，检查 `git status` 定 `isolation`：单实施者或工作区有未提交 Spec/配置 → `shared`（默认）；多实施者并行改互不相交模块或要求独立 PR → 先提交 Spec 再 `worktree`；
   - 按规模拆批：`≤ 3` 文件 1 批；跨模块 + 单测 2 批（批次 A 业务实现 → 批次 B 单测，用 `t3_thread_send` 续接同一执行线程）；确定每批文件白名单与禁止触碰清单。
2. **Dispatch 派单**：读取 [references/brief-templates.md](references/brief-templates.md) §2 装配自包含 Brief，调用 `delegate_task`（`role: "implementation"`, `mode: "async"`, `title: "[执行-<Tier>] <任务/批次名>"`），记录 `taskId`、`childThreadId`、`link`，等待唤醒不轮询。
3. **主控客观验证门（短路防浪费）**：
   - 核对 `git status` 与 `git diff --stat` 是否严格落在白名单内；
   - 主控亲自执行 `AGENTS.md` 规定的客观校验（单测、资产校验、Linter、只读实库对账或构建，不轻信实施者自报）；
   - **任一项失败则跳过 Phase 4**，直接带复现命令与报错打回原执行线程（计入当批返工轮次）。
4. **完成判据**：零越界改动且全部客观验证门通过。

### Phase 4. 异构双轴审核、防误报核验与关账（`review-only` 起跑点）

1. **发起并行异构双审**：
   - 应用 §2 **动态防同源铁律**确定两轴模型；
   - 读取 [references/brief-templates.md](references/brief-templates.md) §3，并行启动 2 个只读 `delegate_task`（`role: "review"`, `mode: "async"`）：
     - `title: "[审核-Standards] <任务/批次名>"`
     - `title: "[审核-Spec] <任务/批次名>"`
   - 严格限定审查范围为 `git diff <baseline> -- <白名单文件>` 与新增文件，禁止审阅员全仓漫游；若审核方在独立 worktree 且无法直读父工作区，先本地生成 `git diff --binary <baseline>` 与新增文件全文贴入任务书。
2. **主控事实核验（Transport Layer Guard）与独立汇总**：
   - 收到双轴结构化回报后，主控**逐条回源码核验每条 P0/P1 的真实性**，过滤审阅误报（在汇总中标注剔除理由）；
   - 按 `## Standards` 与 `## Spec` 分列呈现（不跨轴合并重排），分级为：真实 P0/P1（必修）、Micro-fix（1~2 行微小瑕疵，主控直接修并重跑客观门）、P2（备忘不阻断）。
3. **受控返工与请示升级阶梯**：
   - 同一批次同一 Tier 最多返工 **2 轮**（首审 → 最多打回修复并复验 2 次；切入下一批次重置计数）；
   - 读取 [references/brief-templates.md](references/brief-templates.md) §4 整理已核实的缺陷回单（不夹带新需求），用 `t3_thread_send` 发回原执行线程修复；修完重跑 Phase 3 客观门，并对未通过轴**另起全新 `delegate_task` 审核线程**复验（附上原始 Brief、上轮缺陷与异议）；
   - **Tier 1 熔断与请示升级**：若 Tier 1（`Muse-Glimmer` / `Helium`）满 2 轮仍存在真实 P0/P1，或出现反复改坏既有测试/持续越界（卡死或跑偏用 `task_cancel` 终止，不用 `t3_thread_interrupt`），**主控立即停止并向用户呈报阻塞点，明确请示是否升级切换 `Codex / gpt-6.2-sol (medium)` 接管收口（获批后最多再给 1 轮，且自动触发防同源切走 Spec 审阅轴）**；
   - 若 Tier 2 满轮仍未收敛，彻底熔断交用户裁决。
4. **续批与统一关账**：
   - 若仍有下一批，先执行下述「**子批里程碑落笔**」再用 `t3_thread_send` 续接执行线程重复 Phase 3~4；
   - **子批里程碑落笔（多子批阶段，工具无关）**：在**门控放行进入执行**（上一状态为待确认/待授权、首个子批派单时）、**每个子批双轴 `PASS` 后**以及**熔断升级/遇阻暂停时**，主控立即更新项目任务追踪（保留阶段级整数游标不变、**不勾选整批 Steps**、不做最终提交呈报）：更新状态说明尾注、原地覆盖唯一进度/交接快照（写清已通过子批、当前执行子批、最新证据、门控与下一步）、追加变更记录并同步看板摘要；若项目 `AGENTS.md` 规定了只读自检命令，同步运行确认退出码 `0`。若项目启用了外部任务系统（如 BM），按项目 `AGENTS.md` 约定格式执行。
   - **全批次双轴通过后（统一关账）**：由**主控**按仓库 `AGENTS.md` 统一勾选整批 Steps、更新变更日志、文档与任务系统（若本轮沉淀了新领域黑话/术语，提示按仓库约定用 `/domain-modeling` 更新 `GLOSSARY.md`）；
   - 按 [references/brief-templates.md](references/brief-templates.md) §5 交付：变更文件清单、所有子线程原始 `link`（逐字保留）、以及建议中文 commit message（严格遵守仓库是否允许自主 commit 的规则）。
5. **完成判据**：双轴全部通过（无未解真实 P0/P1）、关账同步完成且交付摘要齐全。
