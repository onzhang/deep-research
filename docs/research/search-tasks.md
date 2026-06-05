# Agent 架构调研任务清单

## 搜索任务 1: OpenAI Swarm 架构模式
**搜索关键词**: `OpenAI Swarm agent orchestration handoffs patterns`
**期望内容**:
- Swarm 的 agent 协作模式
- handoff 机制的设计
- 多 agent 编排的最佳实践
- 示例代码和架构图

---

## 搜索任务 2: Anthropic 构建有效 Agent 的指南
**搜索关键词**: `Anthropic building effective agents best practices`
**期望内容**:
- Anthropic 推荐的 agent 设计模式
- Workflows vs Agents 的选择建议
- Prompt 设计原则
- Tool use 最佳实践

---

## 搜索任务 3: Reflection / Critique 模式
**搜索关键词**: `agent reflection pattern critique loop self-correction`
**期望内容**:
- Reflection 模式的定义和实现
- Critique-driven improvement 循环
- Self-correction 机制
- 实际案例和代码示例

---

## 搜索任务 4: Agentic RAG 架构
**搜索关键词**: `agentic RAG architecture pattern routing planning`
**期望内容**:
- Agentic RAG vs 传统 RAG 的区别
- Query planning 和 routing 策略
- Multi-document reasoning
- LlamaIndex / LangChain 的实现

---

## 搜索任务 5: GPT-Researcher 架构
**搜索关键词**: `GPT-researcher architecture design multi-agent research`
**期望内容**:
- GPT-Researcher 的整体架构
- Research agent 的工作流程
- 多 agent 协作设计
- Evidence 和 citation 处理

---

## 搜索任务 6: LangGraph 研究 Agent 模式
**搜索关键词**: `LangGraph research agent pattern state graph`
**期望内容**:
- LangGraph 的 state graph 设计
- Research agent 的实现模式
- 循环和条件分支的处理
- Memory 和 context 管理

---

## 搜索任务 7: Multi-Agent System 设计模式
**搜索关键词**: `multi-agent system design patterns coordinator worker`
**期望内容**:
- Coordinator-Worker 模式
- Hierarchical agent 架构
- Agent 间通信机制
- 并发和同步策略

---

## 搜索任务 8: Research Agent 状态管理
**搜索关键词**: `research agent state management working memory iterative exploration`
**期望内容**:
- Working memory 设计
- Research state 的数据结构
- 迭代探索 vs 线性流水线
- Context 的动态组装

---

## 搜索任务 9: Deep Research 产品分析
**搜索关键词**: `Perplexity Deep Research architecture how it works`
**期望内容**:
- Perplexity Deep Research 的工作原理
- 查询分解和规划
- Source selection 策略
- 报告生成流程

---

## 搜索任务 10: Agent Safety 和 Guardrails
**搜索关键词**: `agent safety guardrails prompt injection tool policy`
**期望内容**:
- Prompt injection 防护
- Tool policy 设计
- Output validation
- SSRF 和安全边界

---

## 返回格式建议

对于每个搜索任务，请提供：

```markdown
## 搜索任务 N: [标题]

### 搜索结果摘要
[2-3 句话概述]

### 关键发现
- 发现点 1
- 发现点 2
- 发现点 3

### 重要链接
- [标题](URL)
- [标题](URL)

### 代码示例或架构图（如有）
```python
# 示例代码
```

### 与我的项目的关联
[这个模式如何应用到 deep-research-agent-v2]
```

---

**完成后请把所有结果整理成一个 Markdown 文件发给我！**
