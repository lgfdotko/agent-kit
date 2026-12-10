# agent-kit

个人跨 Agent 通用规则与 Skill 仓库（Single Source of Truth），面向 **Antigravity (AGY)**、**Codex** 和 **DeepSeek Harness (`dsh`)** 提供统一、无损、可复现的工程协作规范。

---

## 设计理念

1. **极薄常驻 Rule，不拖慢强模型**：常驻全局规则控制在 ~30 行内，只保留针对强模型高频通病的精准“刹车片”（Tech Leader 式沟通、先对齐后动手、源码自证、无实证不宣称完成），不堆砌繁琐的强制流程。
2. **开放标准，一份 Skill 三家共用**：严格遵循 [Agent Skills (`SKILL.md`)](https://agentskills.io) 目录规范，统一挂载到 `~/.agents/skills/`，AGY / Codex / `dsh` 原生共享。
3. **无损安装，绝不覆盖旧配置**：逐 Skill 软链接（冲突自动跳过）、AGY 独立规则文件、Codex / `dsh` 单文件采用 `BEGIN/END` 托管标记块追加，不破坏你原有的任何 Skill 或自定义 `AGENTS.md`。
4. **脚本硬门禁 + 模型语义复核**：把密钥扫描（`gitleaks`）、宿主机隐私检查、临时文档拦截、提交行数约束全部做成确定性脚本，不靠 LLM 肉眼硬扛。

---

## 快速开始

```bash
# 1. 克隆仓库到家目录
git clone git@github.com:lgfdotko/agent-kit.git ~/agent-kit
cd ~/agent-kit

# 2. 先预演（零写入，查看将对哪些路径生效）
./install.sh --dry-run --with-global-gitignore

# 3. 正式无损安装（含全局忽略 .workdocs/）
./install.sh --with-global-gitignore
```

**推荐配套工具**：建议在系统中安装 [`gitleaks`](https://github.com/gitleaks/gitleaks)，供 `safe-git-commit` 执行完整密钥扫描（未安装时脚本会自动告警并降级到内置高置信度正则兜底）。

---

## 仓库结构与组件说明

```text
agent-kit/
├── README.md
├── LICENSE
├── install.sh                                  # 跨 Agent 无损安装 / 更新 / 卸载器
├── upstream-skills.txt                         # 预留清单：用于记录无需改动的第三方原版 Skill
├── rules/
│   └── core-collaboration.md                   # 极薄全局 Rule（常驻生效）
├── skills/
│   ├── doc-driven-workflow/                    # 工作文档驱动工作流（.workdocs/ 物理隔离）
│   │   ├── SKILL.md
│   │   └── references/workdoc-template.md
│   └── safe-git-commit/                        # 原子提交规范 + 确定性提交前审计
│       ├── SKILL.md
│       └── scripts/pre-commit-audit.sh
└── tests/
    └── test-kit.sh                             # 隔离临时 $HOME 自测套件（不触碰真实配置）
```

### 核心组件一览

- **[`rules/core-collaboration.md`](rules/core-collaboration.md)**（常驻）：
  - **Tech Leader 汇报范式**：先给结论与第一性原理（3–5 分钟看懂），新概念先大白话 + 极简流程。
  - **先对齐、后动手**：非平凡改动先对齐目标、边界与验收标准；源码自证不盲信历史文档；只读探测任务遇阻即停不擅自修补。
  - **验收纪律**：无当次真实命令退出码与输出，禁止宣称完成或通过。
  - **按需触发钩子**：多轮复杂任务触发 `doc-driven-workflow`，提交代码强制触发 `safe-git-commit`。
- **[`skills/doc-driven-workflow`](skills/doc-driven-workflow/SKILL.md)**（按需）：
  - 多阶段或 3+ 耦合问题任务的过程文档统一放在 `.workdocs/<topic>.md`（自动通过全局 gitignore 或本地 `.git/info/exclude` 忽略，不污染业务仓库 `.gitignore`）。
  - 固定 4 区块模板：**Checkpoint 回退锚点 / 共识账本 / 待议清单 / 复现与验收命令**，便于回退、复现与跨会话交接。
- **[`skills/safe-git-commit`](skills/safe-git-commit/SKILL.md)**（按需）：
  - 禁止盲目 `git add -A`，按单一职责拆原子提交（核心代码甜区 **150–300 行**、提醒 **400 行**、硬上限 **500 行**；原子可编译优先，纯测试/文档独立计数）。
  - 每次提交前运行 [`pre-commit-audit.sh`](skills/safe-git-commit/scripts/pre-commit-audit.sh)，自动拦截密钥（`gitleaks` + 正则）、硬编码本机路径/用户名/邮箱、`.workdocs/` 与草稿文件（`HANDOFF*`、`NOTES*`、带日期戳草稿等）以及超限提交。

---

## 跨 Agent 映射与防覆盖机制

| 仓库来源 | AGY (Antigravity) | Codex | dsh (DeepSeek Harness) | 防覆盖机制 |
| :--- | :--- | :--- | :--- | :--- |
| `skills/<name>/` | `~/.agents/skills/<name>` | *(共用)* | *(共用)* | 逐子目录软链接；遇到同名非本仓目录自动跳过并报冲突 |
| `rules/core-collaboration.md` | `~/.gemini/config/rules/agent-kit-core.md` | `~/.codex/AGENTS.md` | `~/.dsh/AGENTS.md` | AGY 用独立文件软链接（不碰 `GEMINI.md`）；Codex / `dsh` 用 `BEGIN/END` 托管标记块追加/原地刷新，非空原文件首次修改前自动留 `.bak` |

---

## 常用运维命令

```bash
# 仅针对指定目标安装（可选组合：skills,agy,codex,dsh）
./install.sh --only skills,agy,codex

# 修改了 rules/core-collaboration.md 后刷新 Codex / dsh 的托管标记块
# （AGY 规则与共享 Skills 为软链接，修改即实时生效）
./install.sh

# 无损卸载：仅删除本仓创建的软链接与 BEGIN/END 托管块，原内容毫发无损
./install.sh --uninstall --with-global-gitignore

# 运行隔离自测（在 /tmp 下临时 $HOME 中验证安装、冲突保护、卸载与审计脚本）
./tests/test-kit.sh
```

### 扩展指南

- **新增自写或深度定制 Skill**：直接在 `skills/<name>/SKILL.md` 下新建目录，重跑 `./install.sh` 即可接通三家 Agent。
- **直接复用开源原版 Skill**：无需改动的社区 Skill 记录在 [`upstream-skills.txt`](upstream-skills.txt) 中锁定版本管理，避免引入 `git submodule` 维护负担。
- **项目级专属规范**：留在对应业务仓库自己的 `AGENTS.md` 与 `.agents/skills/` 中，与本仓库全局层自然叠加。

---

## 上游灵感与溯源

| 组件 | 参考来源 | 适配说明 |
| :--- | :--- | :--- |
| `rules/core-collaboration.md` | [`obra/superpowers`](https://github.com/obra/superpowers) | 仅提炼 3 条核心护栏（先对齐、源码自证/探测遇阻即停、无实证不宣称完成）并结合 Tech Leader 汇报风格，舍弃重型强制流程。 |
| `skills/doc-driven-workflow` | [`OthmanAdi/planning-with-files`](https://github.com/OthmanAdi/planning-with-files) | 将过程文档从项目根目录隔离到 `.workdocs/`（不入库），补齐 Git 回退锚点与待议清单。 |
| `skills/safe-git-commit` | 社区 `atomic-commits` 规范 + [`gitleaks`](https://github.com/gitleaks/gitleaks) | 融合原子提交拆分（150–300 / 500 行阈值）与确定性提交前审计脚本（密钥 + 隐私 + 草稿拦截）。 |
