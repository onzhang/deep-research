# Deep Research Agent v2

这是一个从 0 开始的新项目，不迁移旧项目代码，不继承旧项目的模块边界。

## 技术栈

```text
OpenAI Agents SDK
  agent 执行、tool calling、guardrails、tracing、sessions、handoffs

LlamaIndex
  RAG、文档索引、历史资料检索、知识库查询

项目自有模块
  prompts、context builder、source store、citation ledger、eval、safety、runtime、API / CLI
```

明确不使用：

```text
LangChain
LangGraph
```

## 目标

v2 的目标不是最快做出 demo，而是构建一个你能逐层学懂的生产级 deep-research agent：

```text
Module 0: 项目地图和迁移边界
Module 1: OpenAI Agents SDK 基座
Module 2: Prompt Engineering
Module 3: Tool Calling
Module 4: LlamaIndex RAG
Module 5: Evidence & Citation
Module 6: Context Engineering
Module 7: Safety
Module 8: Eval
Module 9: Runtime
Module 10: Observability
```

每完成一个模块，同时交付：

```text
代码
测试或评测
学习笔记
运行说明
```

## 当前状态

当前处于 Module 0：项目地图和迁移边界。

本阶段只定义项目方向、目录结构和学习路线，不写 agent 业务逻辑。
