# Architecture

## 1. 原则

v2 从 0 开始，不在旧项目上继续重构。旧项目只作为需求和历史参考。

核心原则：

```text
少框架
清边界
每个模块可学习
每个模块可测试
证据和引用由项目自己控制
```

## 2. 目标架构

```text
API / CLI
  |
Runtime
  - run lifecycle
  - events
  - timeout
  - persistence
  |
Agents
  - Planner Agent       -> OpenAI Agents SDK
  - Researcher Agent    -> OpenAI Agents SDK
  - Reviewer Agent      -> OpenAI Agents SDK
  - Writer Agent        -> OpenAI Agents SDK
  |
Tools
  - web_search
  - fetch_url
  - retrieve_corpus
  - save_source
  |
RAG
  - LlamaIndex
  |
Evidence
  - SourceStore
  - CitationLedger
  - ClaimSourceBinding
  |
Quality
  - eval datasets
  - graders
  - safety tests
  - traces
```

## 3. 目录职责

```text
src/deep_research_v2/agents
  OpenAI Agents SDK agent 定义和运行封装。

src/deep_research_v2/prompts
  planner、researcher、writer、reviewer、safety、citation prompt。

src/deep_research_v2/tools
  agent 可调用工具，以及工具权限、预算和错误包装。

src/deep_research_v2/evidence
  source、claim、citation 的项目自有证据层。

src/deep_research_v2/context
  把用户问题、任务状态、source 片段和 memory hit 组织进模型上下文。

src/deep_research_v2/safety
  prompt injection、SSRF、secret redaction、tool policy。

src/deep_research_v2/evals
  自动化评测数据集和 grader。

src/deep_research_v2/runtime
  run lifecycle、事件、持久化、取消、超时。

src/deep_research_v2/api
  后续 FastAPI 接入层。
```

## 4. 不做什么

v2 第一版不做：

```text
不接 LangChain
不接 LangGraph
不迁移旧项目代码
不先做复杂 API
不先做向量数据库
不把网页正文直接塞进 system prompt
```

这些限制是为了保证主线清楚。
