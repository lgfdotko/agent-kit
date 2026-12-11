# agent-kit

简体中文 | [English](README.en.md)

个人跨 Agent 通用规则与 Skill 套件（Single Source of Truth），面向 **Antigravity (AGY)**、**Codex** 和 **DeepSeek Harness (`dsh`)**——让强模型像靠谱的资深工程师一样**会汇报、先对齐、重实证、可回退、安全提交**。

---

## 这个 Kit 能为你做什么

### 1. Tech Leader 式沟通（高效对齐与决策）
彻底告别 AI 动辄堆砌几百行源码碎屑、文件行号和术语墙的低效对话：
- 面对架构权衡、根因排查、方案对比或阶段汇报，默认以 **“资深工程师 → Tech Leader”** 视角输出——**先给结论、宏观框架与第一性原理**，确保你在 3–5 分钟内看懂全局并做决策，细节按需再下钻；
- 首次引入架构或领域专有概念时，先用 **1 句大白话 + 极简调用流** 讲清楚“为什么需要它、它干什么”，再进入实现层。

### 2. 先对齐、后动手（防 AI 自作聪明走偏）
- 涉及架构选型、边界变更、需求歧义或高风险改动时，动手前先用 3–5 句对齐目标、边界与验收标准，**未获拍板前只分析不改代码**；清晰无歧义的小改动则直接执行，拒绝形式主义；
- 接手既有项目或历史文档时，以源码和实测自证，**不盲信历史文档或前任改动结论**；
- 执行只读探测 / 试跑新目标任务时，**遇阻即停、保留现场、分级汇报**，严禁顺手打补丁绕过。

### 3. 无实证不宣称完成（验收硬纪律）
- 宣称“完成 / 修复 / 通过”前，必须刚执行过对应真实构建或测试命令并核对退出码与关键输出；
- 严禁通过跳过校验（如禁用 verifier）、弱化断言或局部碎片夹具冒充端到端通过。

### 4. 可回退、可复现、可交接的工作文档流（`doc-driven-workflow`）
- 面对多轮复杂任务或一次性暴露 3+ 个耦合问题，自动将过程记录沉淀到 `.workdocs/<topic>.md`（经全局 gitignore 或本地 `.git/info/exclude` 忽略，**永不污染业务仓库的 `.gitignore` 或提交历史**）；
- 固定 4 区块轻量化模板：**Checkpoint 回退锚点 / 共识账本 / 待议清单 / 复现与验收命令**，出错随时回退、换会话无缝交接。

### 5. 原子提交与确定性安全门禁（`safe-git-commit`）
- 禁止盲目 `git add -A`，按单一逻辑职责拆分为易审、可 `bisect` 的原子提交（核心代码甜区 **150–300 行**、提醒 **400 行**、硬上限 **500 行**；原子可编译优先，纯测试/文档独立计数）；
- 每次提交前由确定性脚本 [`pre-commit-audit.sh`](skills/safe-git-commit/scripts/pre-commit-audit.sh) 自动扫描暂存区，硬拦截 **密钥凭证**（优先调用 `gitleaks` + 内置正则兜底）、**宿主机路径/用户名/邮箱隐私** 以及 **`.workdocs/` 与临时草稿文件**；未经明确授权严禁 `git push`。

### 6. 一分钟论文简报（`paper-brief-zh`）
- 阅读、总结或概括论文时，默认输出 300–400 字的四段中文简报（**研究背景 / 现有工作不足 / 本文的核心洞察与思路 / 实验结果与对比**），核对数值、对比基线与图/表/页码出处，不补造证据；
- 第四段结束即收束，等用户追问再按需展开细节。

### 7. 一处维护，AGY / Codex / `dsh` 无损同步
- 所有 Skill 严格遵循 [Agent Skills (`SKILL.md`)](https://agentskills.io) 开放标准，统一按目标软链至 `~/.agents/skills/`（Codex / `dsh`）与 `~/.gemini/config/skills/`（AGY 全局目录），三家共享同一真源且无重复加载；
- 安装器 [`install.sh`](install.sh) 支持 `--dry-run` 预演与 `--uninstall` 无损还原，**绝不覆盖你原有的第三方 Skill 或自定义 `AGENTS.md` / `GEMINI.md`**。

---

## 快速开始

```bash
# 1. 克隆仓库到家目录
git clone git@github.com:lgfdotko/agent-kit.git ~/agent-kit
cd ~/agent-kit

# 2. 先预演（零写入，查看将对哪些路径生效）
./install.sh --dry-run --with-global-gitignore

# 3. 正式无损安装（同时配置全局忽略 .workdocs/）
./install.sh --with-global-gitignore
```

**推荐配套工具**：建议安装 [`gitleaks`](https://github.com/gitleaks/gitleaks)，供 `safe-git-commit` 执行完整密钥扫描（未安装时脚本会自动告警并降级到内置高置信度正则兜底）。

---

## 设计理念

在基础模型能力已经足够强的今天，过多重型 Skill 反而会制造仪式感、稀释注意力、拖慢模型表现。本仓库遵循 4 条克制原则：

1. **极薄常驻 Rule，按需加载 Skill**：常驻规则压缩在 ~30 行内，只装针对强模型高频通病的精准“刹车片”；具体流程、模板与脚本全部下沉到按需触发的 Skill 中。
2. **脚本做硬防线，模型做语义判断**：密钥泄露、路径隐私、草稿文件误提与行数统计交由确定性 Shell 脚本执行，不靠 LLM 肉眼碰运气。
3. **工作过程与正式交付物物理隔离**：探索记录留 `.workdocs/`，只有稳定结论才提炼进正式 `README.md` / `docs/`，从机制上杜绝仓库污染。
4. **单仓主干 + 声明式扩展**：深度定制的轻量 Skill 直接单仓托管；无需改动的第三方开源 Skill 记入 `upstream-skills.txt`，避免陷入 `git submodule` 维护泥潭。

---

## 仓库结构

```text
agent-kit/
├── README.md
├── LICENSE
├── install.sh                                  # 跨 Agent 无损安装 / 更新 / 卸载器
├── upstream-skills.txt                         # 预留清单：用于记录无需改动的第三方原版 Skill
├── rules/
│   └── core-collaboration.md                   # 极薄全局 Rule（常驻生效）
├── skills/
│   ├── doc-driven-workflow/                    # 工作文档驱动工作流（.workdocs/ 隔离）
│   │   ├── SKILL.md
│   │   └── references/workdoc-template.md
│   ├── paper-brief-zh/                         # 论文一分钟四段中文简报
│   │   └── SKILL.md
│   └── safe-git-commit/                        # 原子提交规范 + 确定性提交前审计
│       ├── SKILL.md
│       └── scripts/pre-commit-audit.sh
└── tests/
    └── test-kit.sh                             # 隔离临时 $HOME 自测套件（不触碰真实配置）
```

---

## 跨 Agent 映射与防覆盖机制

| 仓库来源 | AGY (Antigravity) | Codex | dsh (DeepSeek Harness) | 防覆盖机制 |
| :--- | :--- | :--- | :--- | :--- |
| `skills/<name>/` | `~/.gemini/config/skills/<name>` | `~/.agents/skills/<name>` | *(共用 `~/.agents/skills/<name>`)* | 逐子目录软链接；遇到同名非本仓目录自动跳过并报冲突 |
| `rules/core-collaboration.md` | `~/.gemini/config/rules/agent-kit-core.md` | `~/.codex/AGENTS.md` | `~/.dsh/AGENTS.md` | AGY 用独立文件软链接（不碰 `GEMINI.md`）；Codex / `dsh` 用 `BEGIN/END` 托管标记块追加/原地刷新，非空原文件首次修改前自动留 `.bak` |

---

## 常用运维与扩展

```bash
# 仅针对指定目标安装（可选组合：skills,agy,codex,dsh）
./install.sh --only skills,agy,codex

# 修改了 rules/core-collaboration.md 后刷新 Codex / dsh 的托管标记块
# （AGY 规则与共享 Skills 为软链接，修改即实时生效）
./install.sh

# 无损卸载：仅删除本仓创建的软链接与 BEGIN/END 托管块，原有内容毫发无损
./install.sh --uninstall --with-global-gitignore

# 运行隔离自测（在 /tmp 下临时 $HOME 中验证安装、冲突保护、卸载与审计脚本）
./tests/test-kit.sh
```

- **新增自写或深度定制 Skill**：在 `skills/<name>/SKILL.md` 下新建目录，重跑 `./install.sh` 即可接通三家 Agent。
- **直接复用开源原版 Skill**：将来源与版本记入 [`upstream-skills.txt`](upstream-skills.txt)。
- **项目级专属规范**：留在对应业务仓库自己的 `AGENTS.md` 与 `.agents/skills/` 中，与本仓库全局层自然叠加。

---

## 来源与上游致谢

| 模块 | 来源 | 说明 |
| :--- | :--- | :--- |
| **Tech Leader 式沟通范式** | 本仓库自写 | 针对强模型长回复信息过载问题设计的“结论与第一性原理优先 + 概念大白话前置”汇报规范。 |
| `rules/core-collaboration.md`（工程纪律部分） | 提炼自 [`obra/superpowers`](https://github.com/obra/superpowers) | 仅抽取 3 条高杠杆护栏（先对齐、源码自证/探测遇阻即停、无实证不宣称完成），舍弃重型强制流程。 |
| `skills/doc-driven-workflow` | 改编自 [`OthmanAdi/planning-with-files`](https://github.com/OthmanAdi/planning-with-files) | 将工作文档从项目根目录隔离到 `.workdocs/`（不入库），补齐 Git 回退锚点与待议清单。 |
| `skills/paper-brief-zh` | 本仓库自写 | 一分钟四段中文论文简报规范（背景、不足、洞察与思路、带出处的实验对比），默认收束、追问再展开。 |
| `skills/safe-git-commit` | 改编自社区 `atomic-commits` + [`gitleaks`](https://github.com/gitleaks/gitleaks) | 融合原子提交拆分（150–300 / 500 行阈值）与确定性提交前审计脚本（密钥 + 隐私 + 草稿拦截）。 |
