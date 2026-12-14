# Requirement Polish Skills

把含混的需求打磨成清楚、可开工的任务，然后再交给 AI 编程助手执行。

本仓库收录三个技能的英文原文件与中文改编版。每个技能只做一件事，按下面的顺序使用即可。

## 三个技能

| 技能 | 一句话说明 |
| --- | --- |
| `in-your-own-words` | 用你自己的话复述用户的目标，以及他真正想解决的问题。 |
| `reframe` | 描述含糊时，给出这件事在业内准确的叫法，再用这些词把描述重写一遍。 |
| `sharpen` | 把任务做深而不是做大，然后重写提示词。 |

## 使用顺序

1. 先 `in-your-own-words`：先用大白话把需求复述一遍，确认双方理解一致。
2. 只有当描述仍然含糊时，才用 `reframe`：把模糊的说法换成行内准确的术语。
3. 最后用 `sharpen`：把任务从「更大」推向「更深」，并重写成可以直接交给 AI 的提示词。

不要跳过第一步，也不要对已经清楚的需求再跑 `reframe`，那样只会多绕一圈。

## 文件结构

```
.
├── LICENSE
├── README.md
├── skills/
│   ├── in-your-own-words/SKILL.md      # 英文原文件
│   ├── in-your-own-words-zh/SKILL.md   # 中文改编版
│   ├── reframe/SKILL.md
│   ├── reframe-zh/SKILL.md
│   ├── sharpen/SKILL.md
│   └── sharpen-zh/SKILL.md
└── tools/verify.sh
```

## 安装

把需要的技能目录整个复制到你所用工具的 skills 目录下，目录名就是 `SKILL.md` 所在的那一层。

### Claude Code

- 个人级：`~/.claude/skills/<skill-name>/`
- 项目级：`.claude/skills/<skill-name>/`

官方文档：https://code.claude.com/docs/en/skills

### Gemini CLI

- 个人级：`~/.gemini/skills/<skill-name>/` 或 `~/.agents/skills/<skill-name>/`
- 工作区级：`.gemini/skills/<skill-name>/` 或 `.agents/skills/<skill-name>/`

官方文档：https://geminicli.com/docs/cli/skills/

以上两处是目前确认的官方安装路径，其他工具的目录约定请以各自文档为准。

`-zh` 结尾的目录使用互不相同的技能名（`in-your-own-words-zh`、`reframe-zh`、`sharpen-zh`），因此可以和英文版同时安装，不会互相覆盖。

## 来源与许可

- 原作者：poteto（Lauren Tan），主页 https://github.com/poteto
- 上游仓库：https://github.com/cursor/plugins
- 本仓库取用的上游固定提交：`0a7e681e52d45436846fd182ca728e7d5b5f7435`，对应的上游目录 https://github.com/cursor/plugins/tree/0a7e681e52d45436846fd182ca728e7d5b5f7435/pstack
- 上游 pstack 目录的 main 分支浏览页：https://github.com/cursor/plugins/tree/main/pstack （仅便于浏览最新内容，本仓库复制的文件仍以上面的固定提交为准）
- 许可：MIT，见本仓库 `LICENSE`（版权归 Lauren Tan）

## 声明

- 本仓库中 `LICENSE` 与 `skills/in-your-own-words/SKILL.md`、`skills/reframe/SKILL.md`、`skills/sharpen/SKILL.md` 是从上述固定提交逐字节复制的上游文件，未做任何改动。
- `skills/*-zh/SKILL.md` 是在英文原文基础上的中文改编，含义与结构对应原文，但措辞经过改写，不属于上游内容。
- 本仓库不是官方仓库，也不代表上游作者的观点或授权；上游更新不会自动同步到这里，需要人工重新取用并复核。

---

# Requirement Polish Skills (English)

Turn a vague request into a task that is clear enough to start, then hand it to an AI coding agent.

This repository ships three skills as the original English source files plus Chinese adaptations. Each skill does one thing; use them in the order below.

## The three skills

| Skill | In one sentence |
| --- | --- |
| `in-your-own-words` | Restate the user's goal and the problem they are actually trying to solve, in your own words. |
| `reframe` | When the description is vague, supply the professional terms for what is being built, then rewrite the description with them. |
| `sharpen` | Make the task deeper rather than bigger, then rewrite the prompt. |

## Order of use

1. Start with `in-your-own-words` to confirm that both sides mean the same thing.
2. Use `reframe` only when the description is still unclear; it replaces loose wording with the terms practitioners actually use.
3. Finish with `sharpen` to push the task deeper and rewrite it as a prompt you can hand over directly.

Do not skip step 1, and do not run `reframe` on a request that is already clear.

## Layout

```
.
├── LICENSE
├── README.md
├── skills/
│   ├── in-your-own-words/SKILL.md      # English source
│   ├── in-your-own-words-zh/SKILL.md   # Chinese adaptation
│   ├── reframe/SKILL.md
│   ├── reframe-zh/SKILL.md
│   ├── sharpen/SKILL.md
│   └── sharpen-zh/SKILL.md
└── tools/verify.sh
```

## Install

Copy the whole skill directory into the skills folder of the tool you use; the directory name is the folder that holds `SKILL.md`.

### Claude Code

- Personal: `~/.claude/skills/<skill-name>/`
- Project: `.claude/skills/<skill-name>/`

Docs: https://code.claude.com/docs/en/skills

### Gemini CLI

- Personal: `~/.gemini/skills/<skill-name>/` or `~/.agents/skills/<skill-name>/`
- Workspace: `.gemini/skills/<skill-name>/` or `.agents/skills/<skill-name>/`

Docs: https://geminicli.com/docs/cli/skills/

These are the two confirmed sets of official paths; for other tools follow their own documentation.

Skill directories ending in `-zh` use distinct skill names (`in-your-own-words-zh`, `reframe-zh`, `sharpen-zh`), so they can be installed alongside the English versions without overwriting them.

## Source and license

- Author: poteto (Lauren Tan), https://github.com/poteto
- Upstream repository: https://github.com/cursor/plugins
- Pinned upstream commit used here: `0a7e681e52d45436846fd182ca728e7d5b5f7435`, upstream tree https://github.com/cursor/plugins/tree/0a7e681e52d45436846fd182ca728e7d5b5f7435/pstack
- Upstream `pstack` directory on the `main` branch, for browsing: https://github.com/cursor/plugins/tree/main/pstack (browse only; the files copied here still follow the pinned commit above)
- License: MIT, see `LICENSE` in this repository (copyright Lauren Tan)

## Statements

- `LICENSE`, `skills/in-your-own-words/SKILL.md`, `skills/reframe/SKILL.md` and `skills/sharpen/SKILL.md` are vendored verbatim from the pinned commit above, with no edits.
- `skills/*-zh/SKILL.md` are Chinese adaptations of those English files. They mirror the meaning and structure of the originals but the wording is rewritten and they are not upstream content.
- This is not an official repository and does not represent the upstream author's views or endorsement. Upstream changes are not synced automatically; re-vendoring and re-review are manual.
