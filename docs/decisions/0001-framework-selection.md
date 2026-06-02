# ADR 0001: 框架选型

## 状态

Accepted

## 背景

v1 旧项目已经积累了较多运行时设施，但 agent 核心不够显性。继续在旧项目上重构会增加认知负担。

v2 决定从 0 开始，并通过模块化方式同时完成项目构建和学习。

## 决策

采用：

```text
OpenAI Agents SDK
LlamaIndex
```

不采用：

```text
LangChain
LangGraph
```

## 理由

OpenAI Agents SDK 适合承载 agent 执行主干：

```text
Agent
Runner
tool calling
guardrails
tracing
sessions
handoffs
```

LlamaIndex 适合承载 RAG 和知识检索：

```text
document loading
chunking
indexing
retrieval
query engine
```

LangChain 和 LangGraph 暂不引入，原因是它们会与 OpenAI Agents SDK、LlamaIndex 产生 agent、tool、retriever、workflow 等概念重叠。

## 后果

正面影响：

```text
技术栈更少
学习主线更清楚
agent 执行和 RAG 检索职责分离
项目自有 evidence/eval/safety 不被框架隐藏
```

负面影响：

```text
复杂 checkpoint 和 human-in-the-loop 需要后续自己实现或重新评估
跨 provider 能力弱于 LangChain/LangGraph 生态
```

## 一句话

```text
OpenAI Agents SDK 负责 agent 怎么跑。
LlamaIndex 负责资料怎么检索。
deep-research 项目负责证据、引用、评测、安全和运行治理。
```
