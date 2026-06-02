# Module 0 学习笔记：项目地图和迁移边界

## 1. 这个模块学什么

Module 0 不写业务逻辑，只回答 4 个问题：

```text
项目为什么要从 0 开始？
最终技术栈是什么？
每个目录负责什么？
后续模块按什么顺序学习和实现？
```

这个模块的学习重点是生产级 agent 项目的架构边界。

## 2. 为什么从 0 开始

旧项目的问题不是某个文件写坏了，而是主线不清楚：

```text
后端运行时设施很多
agent 核心不够显性
prompt、tool calling、memory、context engineering 不容易看见
```

从 0 开始可以让学习路径更直接：

```text
先看懂 agent
再看懂工具
再看懂证据
再看懂 RAG
再看懂 runtime
```

## 3. 什么是 Runtime Shell

Runtime Shell 是 agent 外面的运行系统。

它负责：

```text
创建 run
保存状态
记录事件
处理超时
处理取消
提供 API / CLI
```

它不负责模型怎么思考。

## 4. 什么是 Agent Kernel

Agent Kernel 是 agent 的核心。

它负责：

```text
prompt
messages
tool calling
tool result
structured output
guardrails
report writing
```

v2 使用 OpenAI Agents SDK 承载 Agent Kernel。

## 5. 什么是 Evidence Layer

Evidence Layer 是 deep research 区别于普通聊天机器人的关键。

它负责：

```text
保存 source
给 source 分配 source_id
把 claim 和 source 绑定
检查 citation 是否真实
防止 writer 编造来源
```

这个层不完全交给 LlamaIndex，因为 citation 和事实追溯是项目自己的产品质量边界。

## 6. 什么是 RAG Layer

RAG Layer 负责资料检索。

v2 使用 LlamaIndex 学习并实现：

```text
Document
Node
Index
Retriever
QueryEngine
```

但 LlamaIndex 返回的是候选资料，不是最终事实。

## 7. 后续模块顺序

```text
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

## 8. 本模块完成标准

Module 0 完成后应该具备：

```text
新项目目录
README
architecture.md
框架选型 ADR
Module 0 学习笔记
```

完成这些以后，再进入 Module 1。
