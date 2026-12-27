# t3-skills

T3 编排技能的 monorepo。仓库是两个技能的唯一源，客户端目录只通过 Junction 指向仓库内的 `skills/`。

## 包含技能

| 技能 | 用途 |
| :--- | :--- |
| `t3-impl-dual-review` | 基础版：代码实施 + 双轴只读复审 |
| `t3-dev-pipeline-pro` | 进阶版：需求讨论 → Spec 硬闸门 → 分级实施 → 跨家族异构双审（零 Claude） |

## 目录结构

```text
t3-skills/
├── skills/
│   ├── t3-impl-dual-review/
│   │   ├── SKILL.md
│   │   └── references/brief-templates.md
│   └── t3-dev-pipeline-pro/
│       ├── SKILL.md
│       └── references/brief-templates.md
└── scripts/
    ├── install.ps1
    └── uninstall.ps1
```

## 安装

在 PowerShell 中运行：

```powershell
cd F:\000_dev\t3-skills
.\scripts\install.ps1
```

只安装指定技能：

```powershell
.\scripts\install.ps1 -Skill t3-dev-pipeline-pro
```

安装脚本会为 Antigravity、Claude、Codex、Pi 四端创建 Junction，指向仓库内的技能目录。已有指向其他位置的链接会先移除再重建；真实目录不会被删除，脚本会报错并停下。

## 卸载

```powershell
.\scripts\uninstall.ps1
```

只卸载指定技能：

```powershell
.\scripts\uninstall.ps1 -Skill t3-impl-dual-review
```

卸载只移除指向本仓库的 Junction，不删除仓库源文件。

## 更新

```powershell
git pull
```

因为客户端 Junction 指向仓库路径，拉取更新后技能立即生效，不需要重新安装。

## 维护约定

- 只在仓库内修改技能；不要直接改客户端目录下的文件。
- 修改模型路由、轮次上限或触发规则时，同步更新 `CHANGELOG.md`。
- 两个技能各自独立；`scripts/` 只负责安装/卸载，不承载技能流程逻辑。