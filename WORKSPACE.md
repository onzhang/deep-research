# 隔离工作区说明

本目录是 Deep Research Agent v2 的独立工作区：

```text
/home/zjw/projects/deep-research-agent-v2
```

## 边界

v2 从 0 开始构建，不在旧项目上继续重构。

旧项目：

```text
/home/zjw/projects/deep-research-agent-personal
```

只作为只读参考，不作为 v2 的代码来源，不直接迁移旧模块，不复用旧目录结构。

## 隔离规则

```text
独立 git 仓库
独立 .venv
独立 .env
独立 pyproject.toml
独立测试目录
```

## 允许参考旧项目的内容

可以参考：

```text
需求
已有文档
遇到过的问题
测试思路
运行时经验
```

不直接复制：

```text
旧 Orchestrator
旧 RunStore
旧 EventBus
旧 API
旧模型抽象
旧确定性 Planner/Summarizer/Writer
```

## 工作方式

每个模块独立推进：

```text
实现代码
补测试或评测
写学习笔记
更新 README 或 architecture
```

只有当前模块完成并讲清楚后，才进入下一个模块。
