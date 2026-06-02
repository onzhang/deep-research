# 本地环境设置

## 当前隔离状态

本项目已经有独立工作区：

```text
/home/zjw/projects/deep-research-agent-v2
```

并已初始化：

```text
独立 git 仓库
独立 .venv
独立 .env.example
独立 pyproject.toml
```

## 虚拟环境说明

当前系统缺少 `ensurepip`，直接执行：

```bash
python3 -m venv .venv
```

会失败，并提示需要安装 `python3.10-venv`。

因此目前 `.venv` 使用以下方式创建：

```bash
python3 -m venv --without-pip .venv
```

这意味着：

```text
.venv/bin/python 可用
pip 暂不可用
依赖暂未安装
```

Module 0 不需要外部依赖，因此不影响当前阶段。

## 后续依赖安装

进入 Module 1 前，需要先补齐系统 venv/pip 能力，然后重新创建 `.venv` 并安装依赖：

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -e ".[dev]"
```

如果系统仍缺 `python3.10-venv`，需要先安装对应系统包。
