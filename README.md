# Colab Skill

在一台电脑上运行一次脚本，就能把同一份 [Colab Skill](skills/colab/SKILL.md) 安装到 Antigravity、Claude Code 和 Codex。它让助手知道如何用 Google Colab CLI 管理 GPU 会话、执行 Python、传输文件和保存训练结果。

## 一行安装

按操作系统选一条命令运行即可，无需登录 GitHub。这些命令会下载并执行 [v1.0.0 的安装脚本](https://github.com/Naasi-LF/colab-skills/releases/tag/v1.0.0)。想先查看脚本内容时，可以使用下方的离线安装方式。

**macOS / Linux**

```sh
curl -fsSL https://github.com/Naasi-LF/colab-skills/releases/download/v1.0.0/install.sh | sh
```

**Windows PowerShell**

```powershell
powershell -NoProfile -Command "iex (New-Object Net.WebClient).DownloadString('https://github.com/Naasi-LF/colab-skills/releases/download/v1.0.0/install.ps1')"
```

## 离线安装

从 [最新版本](https://github.com/Naasi-LF/colab-skills/releases/latest) 下载对应的单文件脚本，也可以通过 U 盘拷贝脚本。在文件所在目录打开终端，执行下面的命令。安装无需 Git、Python 或管理员权限。

**macOS / Linux** 下载 `install.sh` 后运行

```sh
sh ./install.sh
```

**Windows** 下载 `install.ps1` 后在 PowerShell 中运行

```powershell
.\install.ps1
```

Windows 需允许执行本地 PowerShell 脚本。如果设备限制执行脚本，请遵循设备管理策略。使用 WSL 的用户请在运行助手的同一环境中安装。

只有 Releases 里的脚本内嵌了技能。通过 Code → Download ZIP 或 Git 克隆时，请保留整个目录，在仓库根目录执行相同命令。

## 确认安装

每个工具会单独显示结果。`INSTALLED` 表示已安装，`OK` 表示内容一致。重新打开助手或开始新会话，试着问「用 Colab Skill 给我一条查看会话的命令，只显示命令」。Claude Code 中也可以输入 `/colab`。

如需只检查文件，不写入任何内容，在 macOS 或 Linux 运行 `sh ./install.sh --check`，在 Windows 运行 `.\install.ps1 -Check`。

| 本地工具 | 新安装时的用户目录 |
| --- | --- |
| [Antigravity](https://antigravity.google/docs/skills/) | `~/.gemini/config/skills/colab/` |
| [Claude Code](https://code.claude.com/docs/en/skills) | `~/.claude/skills/colab/`，支持 `CLAUDE_CONFIG_DIR` |
| [Codex](https://developers.openai.com/codex/skills/) | `~/.agents/skills/colab/` |

每个目录只写入一个 `SKILL.md`。如果新目录不存在，脚本会识别 Antigravity 的 `~/.gemini/antigravity/skills/colab/` 和 Codex 的 `$CODEX_HOME/skills/colab/`（默认 `~/.codex/skills/colab/`）中的已有技能，避免重复安装。

- `CONFLICT` 表示保留了已有的不同版本或链接。请先把需要保留的旧版移到技能目录之外，再重新运行。
- `MISSING` 表示只读检查时未找到文件。去掉检查参数即可安装。
- 遇到冲突或缺失时，脚本会继续检查其他工具，并返回非零退出码。卸载时仅移除本次显示为 `INSTALLED` 的文件。

## 第一次运行 Colab 任务

技能安装不会下载命令行工具、复制账号凭据或申请虚拟机。若电脑上没有 `colab` 命令，可在已装好 [uv](https://docs.astral.sh/uv/) 的环境中运行 `uv tool install google-colab-cli`。然后运行 `colab sessions`，按提示完成 Google 授权并查看会话。原技能中的命令示例基于 Colab CLI 0.8.1，部分示例使用 Bash 语法。

## 维护

修改 `skills/colab/SKILL.md` 后运行 `python3 test_install.py`（Windows 使用 `python test_install.py`），即可重新生成 `dist/` 下的两个独立脚本，并在临时用户目录测试本机可用的 Shell。也可在 Actions 中手动运行 **Test offline installers** 测试 Windows 和 Linux。发布时只需把 `dist/install.sh` 和 `dist/install.ps1` 附到新版本。
