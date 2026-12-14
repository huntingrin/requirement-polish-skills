# Requirement Polish Skills

把含混的需求打磨成清楚、可开工的任务，然后再交给 AI 编程助手执行。

本仓库收录四个技能：一个工作流技能，加三个单项技能；每个都有英文原文件与中文版。

## 从这里开始

日常使用只需要工作流技能 `requirement-polish`（中文用 `requirement-polish-zh`）。它会依次调用 `in-your-own-words` 复述需求、在描述含糊时用 `reframe` 换成行内准确的术语、再用 `sharpen` 把任务做深，最后交付一份可以直接复制的任务说明，外加一份检查清单。

三个单项技能仍然可以单独使用。

在 ColaSkill 上装 `requirement-polish` 这一条就够：它打包的是本仓库的 `skills/requirement-polish-zh`，三个中文参考技能和 `LICENSE` 已经放在同一个文件夹里，装完不需要另外安装。

从本仓库手动安装（不走 ColaSkill）时，只安装工作流技能是不够的：它要调用另外三个技能，缺任何一个都会断链。请按语言成套安装四个目录：

- 英文：`requirement-polish`、`in-your-own-words`、`reframe`、`sharpen`
- 中文：`requirement-polish-zh`、`in-your-own-words-zh`、`reframe-zh`、`sharpen-zh`

两组技能名互不相同，可以同时安装、共存。

## 四个技能

| 技能 | 一句话说明 |
| --- | --- |
| `requirement-polish` / `requirement-polish-zh` | 工作流技能：按顺序完成复述、按需重新表述、做深改写，最后给出任务说明与检查清单。 |
| `in-your-own-words` | 用你自己的话复述用户的目标，以及他真正想解决的问题。 |
| `reframe` | 描述含糊时，给出这件事在业内准确的叫法，再用这些词把描述重写一遍。 |
| `sharpen` | 把任务做深而不是做大，然后重写提示词。 |

## 使用顺序

1. 想省事就直接用 `requirement-polish`：它自动按「复述 → 按需 reframe → sharpen」走完整个顺序。
2. 单独使用三个技能时，先 `in-your-own-words`：用大白话把需求复述一遍，确认双方理解一致。
3. 只有当描述仍然含糊时，才用 `reframe`：把模糊的说法换成行内准确的术语。
4. 最后用 `sharpen`：把任务从「更大」推向「更深」，并重写成可以直接交给 AI 的提示词。

已经清楚的需求可以跳过 `reframe`，再跑一遍只会多绕一圈。「把这段提示词润色一下」这类请求可以直接用 `sharpen`。

## 文件结构

```
.
├── LICENSE
├── README.md
├── skills/
│   ├── requirement-polish/SKILL.md      # 工作流技能（本仓库原创）
│   ├── requirement-polish-zh/           # ColaSkill 打包上传的就是这个文件夹
│   │   ├── SKILL.md                     # 工作流技能中文版（本仓库原创）
│   │   ├── LICENSE                      # 与根目录 LICENSE 逐字节相同的副本
│   │   └── references/
│   │       ├── in-your-own-words-zh.md  # 与下方同名技能逐字节相同
│   │       ├── reframe-zh.md
│   │       └── sharpen-zh.md
│   ├── in-your-own-words/SKILL.md      # 英文原文件
│   ├── in-your-own-words-zh/SKILL.md   # 中文改编版
│   ├── reframe/SKILL.md
│   ├── reframe-zh/SKILL.md
│   ├── sharpen/SKILL.md
│   └── sharpen-zh/SKILL.md
├── tools/verify.sh
└── scripts/verify.sh
```

`skills/requirement-polish-zh/SKILL.md` 用相对路径读取同目录下的 `references/`，因此这个文件夹单独拿出来就是一个完整、可安装的技能。

## 安装

从本仓库手动安装时，把同一种语言的四个技能目录一起复制到你所用工具的 skills 目录下，目录名就是 `SKILL.md` 所在的那一层。只装工作流技能无法工作，因为它依赖另外三个。

从 ColaSkill 安装则只需要 `requirement-polish` 这一条：包内自带 `references/` 三个文件，解压后 `SKILL.md` 引用的每个文件都在包里。

### Claude Code

- 个人级：`~/.claude/skills/<skill-name>/`
- 项目级：`.claude/skills/<skill-name>/`

官方文档：https://code.claude.com/docs/en/skills

### Gemini CLI

- 个人级：`~/.gemini/skills/<skill-name>/` 或 `~/.agents/skills/<skill-name>/`
- 工作区级：`.gemini/skills/<skill-name>/` 或 `.agents/skills/<skill-name>/`

官方文档：https://geminicli.com/docs/cli/skills/

以上两处是目前确认的官方安装路径，其他工具的目录约定请以各自文档为准。

`-zh` 结尾的目录使用互不相同的技能名（`requirement-polish-zh`、`in-your-own-words-zh`、`reframe-zh`、`sharpen-zh`），因此可以和英文版同时安装，不会互相覆盖。

## 校验

```
bash scripts/verify.sh
bash scripts/verify.sh --remote
```

`scripts/verify.sh` 只是把参数原样转给 `tools/verify.sh`，两个入口等价；需要代理时用 `bash scripts/verify.sh --proxy <proxy-url> --log <file>`。

两种模式都需要已安装并登录的 `gh`（GitHub CLI）。上游文件与远程文件都通过 `gh api` 获取，不使用本地缓存；没有 `gh` 时脚本会直接报错退出。

如果访问 GitHub 需要走本机代理，用 `bash scripts/verify.sh --proxy <proxy-url>`；代理地址只出现在命令行，不写进脚本或仓库。

## 来源与许可

- 原作者：poteto（Lauren Tan），主页 https://github.com/poteto
- 上游仓库：https://github.com/cursor/plugins
- 本仓库取用的上游固定提交：`0a7e681e52d45436846fd182ca728e7d5b5f7435`，对应的上游目录 https://github.com/cursor/plugins/tree/0a7e681e52d45436846fd182ca728e7d5b5f7435/pstack
- 上游 pstack 目录的 main 分支浏览页：https://github.com/cursor/plugins/tree/main/pstack （仅便于浏览最新内容，本仓库复制的文件仍以上面的固定提交为准）
- 本仓库原创：`skills/requirement-polish/SKILL.md` 与 `skills/requirement-polish-zh/SKILL.md` 是本仓库编写的工作流技能，不是上游文件，同样以 MIT 许可发布
- 许可：MIT，见本仓库 `LICENSE`（版权归 Lauren Tan）

## 声明

- 本仓库中 `LICENSE` 与 `skills/in-your-own-words/SKILL.md`、`skills/reframe/SKILL.md`、`skills/sharpen/SKILL.md` 是从上述固定提交逐字节复制的上游文件，未做任何改动。
- `skills/requirement-polish/SKILL.md` 与 `skills/requirement-polish-zh/SKILL.md` 是本仓库原创的工作流技能，不属于上游内容，以 MIT 许可发布；`LICENSE` 文件未做改动。
- `skills/in-your-own-words-zh/SKILL.md`、`skills/reframe-zh/SKILL.md`、`skills/sharpen-zh/SKILL.md` 这三个文件是在英文原文基础上的中文改编，含义与结构对应原文，但措辞经过改写，不属于上游内容。
- 本仓库不是官方仓库，也不代表上游作者的观点或授权；上游更新不会自动同步到这里，需要人工重新取用并复核。

---

# Requirement Polish Skills (English)

Turn a vague request into a task that is clear enough to start, then hand it to an AI coding agent.

This repository ships four skills: one workflow skill plus three individual skills, each as an original English source file plus a Chinese version.

## Start here

For everyday use, all you need is the workflow skill `requirement-polish` (use `requirement-polish-zh` for Chinese). It calls `in-your-own-words` to restate the request, `reframe` when the description is unclear, and then `sharpen`, and finishes by delivering a copy-ready task brief plus a checklist.

The three individual skills can still be used on their own.

On ColaSkill, the single entry `requirement-polish` is enough: it packs this repository's `skills/requirement-polish-zh`, so the three Chinese reference skills and the `LICENSE` already sit in the same folder and nothing else needs installing.

When installing by hand from this repository instead of ColaSkill, installing the workflow skill alone does not work: it calls the other three, so a missing one breaks the chain. Install four directories together per language:

- English: `requirement-polish`, `in-your-own-words`, `reframe`, `sharpen`
- Chinese: `requirement-polish-zh`, `in-your-own-words-zh`, `reframe-zh`, `sharpen-zh`

The two language groups use distinct skill names, so they can be installed side by side.

## The four skills

| Skill | In one sentence |
| --- | --- |
| `requirement-polish` / `requirement-polish-zh` | Workflow skill: restate, reframe only when needed, then sharpen, and finish with a task brief and checklist. |
| `in-your-own-words` | Restate the user's goal and the problem they are actually trying to solve, in your own words. |
| `reframe` | When the description is vague, supply the professional terms for what is being built, then rewrite the description with them. |
| `sharpen` | Make the task deeper rather than bigger, then rewrite the prompt. |

## Order of use

1. For the shortest path, use `requirement-polish`: it runs the whole sequence — restate, reframe if needed, sharpen — automatically.
2. When using the individual skills, start with `in-your-own-words` to confirm that both sides mean the same thing.
3. Use `reframe` only when the description is still unclear; it replaces loose wording with the terms practitioners actually use.
4. Finish with `sharpen` to push the task deeper and rewrite it as a prompt you can hand over directly.

A requirement that is already clear can skip `reframe` — running it there only adds a lap. A request such as "polish this prompt" can go straight to `sharpen`.

## Layout

```
.
├── LICENSE
├── README.md
├── skills/
│   ├── requirement-polish/SKILL.md      # workflow skill (original to this repo)
│   ├── requirement-polish-zh/           # the folder ColaSkill packs and uploads
│   │   ├── SKILL.md                     # workflow skill, Chinese (original to this repo)
│   │   ├── LICENSE                      # byte-identical copy of the root LICENSE
│   │   └── references/
│   │       ├── in-your-own-words-zh.md  # byte-identical to the skill below
│   │       ├── reframe-zh.md
│   │       └── sharpen-zh.md
│   ├── in-your-own-words/SKILL.md      # English source
│   ├── in-your-own-words-zh/SKILL.md   # Chinese adaptation
│   ├── reframe/SKILL.md
│   ├── reframe-zh/SKILL.md
│   ├── sharpen/SKILL.md
│   └── sharpen-zh/SKILL.md
├── tools/verify.sh
└── scripts/verify.sh
```

`skills/requirement-polish-zh/SKILL.md` reads `references/` relatively from its own directory, so that folder on its own is a complete, installable skill.

## Install

When installing by hand from this repository, copy the four skill directories of one language together into the skills folder of the tool you use; the directory name is the folder that holds `SKILL.md`. The workflow skill alone will not work, because it depends on the other three.

Installing from ColaSkill needs only the single entry `requirement-polish`: the package ships the three `references/` files, so every file `SKILL.md` points at is already inside it.

### Claude Code

- Personal: `~/.claude/skills/<skill-name>/`
- Project: `.claude/skills/<skill-name>/`

Docs: https://code.claude.com/docs/en/skills

### Gemini CLI

- Personal: `~/.gemini/skills/<skill-name>/` or `~/.agents/skills/<skill-name>/`
- Workspace: `.gemini/skills/<skill-name>/` or `.agents/skills/<skill-name>/`

Docs: https://geminicli.com/docs/cli/skills/

These are the two confirmed sets of official paths; for other tools follow their own documentation.

Skill directories ending in `-zh` use distinct skill names (`requirement-polish-zh`, `in-your-own-words-zh`, `reframe-zh`, `sharpen-zh`), so they can be installed alongside the English versions without overwriting them.

## Verification

```
bash scripts/verify.sh
bash scripts/verify.sh --remote
```

`scripts/verify.sh` just forwards its arguments verbatim to `tools/verify.sh`, so the two entries are equivalent; when a proxy is needed use `bash scripts/verify.sh --proxy <proxy-url> --log <file>`.

Both modes require an installed and authenticated `gh` (GitHub CLI). Upstream and remote files are fetched with `gh api` and no local cache is used; without `gh` the script exits immediately with an explicit error.

If reaching GitHub needs a local proxy, use `bash scripts/verify.sh --proxy <proxy-url>`; the address only ever appears on the command line, never in the script or the repository.

## Source and license

- Author: poteto (Lauren Tan), https://github.com/poteto
- Upstream repository: https://github.com/cursor/plugins
- Pinned upstream commit used here: `0a7e681e52d45436846fd182ca728e7d5b5f7435`, upstream tree https://github.com/cursor/plugins/tree/0a7e681e52d45436846fd182ca728e7d5b5f7435/pstack
- Upstream `pstack` directory on the `main` branch, for browsing: https://github.com/cursor/plugins/tree/main/pstack (browse only; the files copied here still follow the pinned commit above)
- Original to this repository: `skills/requirement-polish/SKILL.md` and `skills/requirement-polish-zh/SKILL.md` are workflow skills written here, not upstream files, released under MIT
- License: MIT, see `LICENSE` in this repository (copyright Lauren Tan)

## Statements

- `LICENSE`, `skills/in-your-own-words/SKILL.md`, `skills/reframe/SKILL.md` and `skills/sharpen/SKILL.md` are vendored verbatim from the pinned commit above, with no edits.
- `skills/requirement-polish/SKILL.md` and `skills/requirement-polish-zh/SKILL.md` are workflow skills original to this repository, not upstream content, released under MIT; the `LICENSE` file is unchanged.
- `skills/in-your-own-words-zh/SKILL.md`, `skills/reframe-zh/SKILL.md` and `skills/sharpen-zh/SKILL.md` are Chinese adaptations of the English files. They mirror the meaning and structure of the originals but the wording is rewritten and they are not upstream content.
- This is not an official repository and does not represent the upstream author's views or endorsement. Upstream changes are not synced automatically; re-vendoring and re-review are manual.
