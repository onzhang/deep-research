# Windows 迁移说明

本文说明如何把 v2 项目迁移到 Windows 主机。

## 1. 推荐目标路径

建议放在：

```powershell
C:\Users\<你的用户名>\projects\deep-research-agent-v2
```

不要放在：

```powershell
C:\Program Files
C:\Windows
```

这些目录权限复杂，容易影响 Python 虚拟环境和依赖安装。

## 2. Windows 前置要求

需要：

```text
Python 3.10+
Git for Windows
PowerShell 5+
```

推荐：

```text
Windows Terminal
VS Code 或 Cursor
```

## 3. 初始化方式

在项目根目录执行：

```powershell
.\scripts\setup_windows.ps1
```

脚本会执行：

```text
创建 .venv
升级 pip
安装项目和 dev 依赖
根据 .env.example 创建 .env
```

## 4. 激活虚拟环境

```powershell
.\.venv\Scripts\Activate.ps1
```

如果 PowerShell 阻止脚本执行，可以只对当前进程放开：

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

然后重新执行激活命令。

## 5. 运行测试

```powershell
.\scripts\test_windows.ps1
```

## 6. 环境变量

复制 `.env.example` 后，在 `.env` 中填写：

```text
OPENAI_API_KEY=
```

不要把 `.env` 提交到 git。

## 7. 从服务器迁移的几种方式

### 方式 A: Git

适合长期开发。把 v2 推到一个私有仓库，然后在 Windows 上 clone。

### 方式 B: scp

适合你给出 Windows SSH 地址时直接传输。

### 方式 C: 压缩包

适合手动下载。打包时应排除：

```text
.venv
.git
__pycache__
.pytest_cache
.ruff_cache
```

## 8. 注意事项

Windows 上不要迁移 Linux 的 `.venv`。

虚拟环境必须在 Windows 本机重新创建：

```powershell
py -3.10 -m venv .venv
```

原因是 Linux 和 Windows 的虚拟环境目录结构不同。
