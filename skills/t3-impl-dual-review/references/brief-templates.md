# T3 跨 Agent 编排模板（1 执行 + 2 审核）

按需查阅：派单读 §1，发起双轴审核读 §2，打回返工读 §3，最终关账读 §4。

---

## §1. Implementer Task Brief（首次 `delegate_task` / 续批 `t3_thread_send`）

> `delegate_task` 不继承父线程历史，务必写齐绝对路径、已拍板项、白名单与硬护栏；不要粘贴大段闲聊历史。

```markdown
## 任务目标
<1~2 句明确本批交付目标与验收结果>

## 权威上下文（必读）
- 详细规格书：`<绝对路径>`（重点章节：<§X.Y>）
- 参考实现：`<绝对路径>`
- 已拍板默认值（直接采用，不再反问）：
  1. <已拍板项 1>
  2. <已拍板项 2>

## 文件边界（严格遵守）
- 允许新增/修改（白名单）：
  - `<路径 1>`
  - `<路径 2>`
- 禁止触碰：
  - `<已落盘配置/无关文件>`
  - 严禁重构白名单之外的代码

## 项目硬护栏
- <从当前仓库 AGENTS.md 注入：虚拟环境命令、代码红线>
- 严禁执行 `git commit` / `git push`
- 严禁修改任务追踪系统/知识库笔记（实施者禁止写入；主控按子批里程碑更新进度，全部批次通过后统一关账）

## 完成前必跑自检
1. `<自检命令 1>`
2. `<自检命令 2>`

## 回报格式
完成后仅输出：
1. 实际新增/修改的文件清单（逐条说明改了什么）
2. 每条自检命令的退出码与关键输出
3. 发现的风险、边界假设或需主控确认的事项（若无写“无”）
```

续批（如批次 B 单测）走 `t3_thread_send` 时，只需补充本批目标、新增文件白名单与自检命令，无需重复粘贴首轮上下文。

---

## §2. Dual-Axis Read-Only Reviewer Prompts（并行双轴）

两条 `delegate_task` 共用基线：
- **只读原则**：严禁修改任何仓库文件或执行写入型命令；发现问题以「文件:行号 + 依据 + 期望值」回报。
- **审查范围**：`git diff <baseline-sha>` 及本次新增的未跟踪文件（列出具体文件路径，避免把历史无关改动混入评审）。若在独立 worktree 且无法直读父工作区，则直接附完整 `git diff --binary` 补丁与新增文件全文。

### §2.1 Standards 轴（`title: "[审核-Standards] <任务/批次名>"`）

```markdown
你是独立代码审核员（Standards 轴），严格只读，不得修改任何文件。

## 审查范围
- 基线 commit：`<baseline-sha>`
- 请检查 `git diff <baseline-sha> -- <白名单文件>` 以及新增文件：`<新增文件列表>`
- （如为复审，附上：原始任务目标 + 上轮 Standards 缺陷清单 + 实施者异议）

## 规范来源
- 必读仓库规范：`<AGENTS.md 等路径列表>`

## Fowler 异味基线（默认启发式；仓库明文规范优先覆盖本基线）
- Mysterious Name（命名不表意）
- Duplicated Code（重复逻辑）
- Feature Envy（过度访问他类数据）
- Data Clumps（固定字段组反复成群传参）
- Primitive Obsession（原始类型硬顶领域概念）
- Repeated Switches（重复分支判断）
- Shotgun Surgery（单一逻辑变更散落多处）
- Divergent Change（单文件因多重无关原因被改）
- Speculative Generality（超出 Spec 的过度抽象/预留参数）
- Message Chains（过长链式调用）
- Middle Man（空壳转发层）
- Refused Bequest（继承却忽略大部分父类行为）

## 输出要求（400 词以内，中文）
1. **硬规范违背（P0/P1）**：逐条给 `文件:行号` + 引述违反的仓库规范条款 + 正确写法。
2. **基线异味判断（标明判定级别）**：命名异味并引用代码片段；已由工具强制检查的项跳过。
3. **结论**：`PASS` 或 `FAIL`（有任一 P0/P1 即 FAIL）。
```

### §2.2 Spec 轴（`title: "[审核-Spec] <任务/批次名>"`）

```markdown
你是独立代码审核员（Spec 轴），严格只读，不得修改任何文件。

## 审查范围
- 基线 commit：`<baseline-sha>`
- 请检查 `git diff <baseline-sha> -- <白名单文件>` 以及新增文件：`<新增文件列表>`
- （如为复审，附上：原始任务目标 + 上轮 Spec 缺陷清单 + 实施者异议）

## 权威规格来源
- Spec 文件：`<绝对路径>`（适用章节：<§X~§Y>）
- 已拍板补充项：`<列出已确认默认值>`

## 输出要求（400 词以内，中文）
逐条对照 Spec 检查并引述 Spec 原文：
1. **漏实现 / 部分实现（P0/P1）**：Spec 要求但代码中缺失或残缺的条目。
2. **范围蔓延 Scope Creep（P1）**：代码中出现但 Spec 未要求的新增行为或无关重构。
3. **实现偏差（P0/P1）**：看似已实现但逻辑/边界/口径与 Spec 不符之处。
4. **结论**：`PASS` 或 `FAIL`（有任一 P0/P1 即 FAIL）。
```

---

## §3. Defect Rework Ticket（`t3_thread_send` 打回原执行线程）

```markdown
## 第 <1|2> 轮定点修复（限以下缺陷，不新增需求）

请仅修复下列客观门 / 独立审核发现的问题，严禁触碰无关代码：

1. **[P0/P1][<Objective|Standards|Spec>] `<文件:行号>`**
   - 现象与依据：<报错输出 / 规范条款 / Spec 原文>
   - 期望行为：<明确的修复目标>
2. ...

## 修复后必跑自检
- `<命令>`

修复完成后按原回报格式输出改动与自检结果（仍禁止 git commit）。
```

---

## §4. Closeout Summary（最终交付给用户）

```markdown
### 执行与审核链路
- 执行线程：<verbatim implementer thread link>
- Standards 审核：<verbatim standards reviewer thread link(s)>
- Spec 审核：<verbatim spec reviewer thread link(s)>

### 客观门与双轴结果
- 客观门：<关键命令与通过摘要>
- Standards 轴：<PASS + P2 备忘（如有）>
- Spec 轴：<PASS + 核对摘要>

### 变更文件清单（未提交）
- `M <path>`
- `A <path>`

### 建议 Commit Message
`<type>(<scope>): <中文摘要>`
```
