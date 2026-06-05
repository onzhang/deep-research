# ADR 0003: 技术栈切换 - 从 OpenAI Agents SDK 到 LangGraph

## 状态
已接受 (2026-06-05)

## 背景
在项目 Module 0 阶段，原计划使用 OpenAI Agents SDK 作为核心编排框架。但在完成架构调研后，发现当前主流 research agent 架构已经演进到更成熟的模式，需要重新评估技术选型。

### 调研发现
基于 2026-06-05 完成的架构调研（`docs/research/agent-architecture-research.md`），关键发现：

1. **GPT-Researcher 多 agent 版本使用 LangGraph**
2. **LangGraph 是当前 research agent 的主流编排框架**
3. **Research agent 需要循环和条件分支**（Reflection Pattern）
4. **状态管理和持久化是核心需求**

### 原方案的局限
OpenAI Agents SDK 的设计目标：
- 主要面向**单 agent 场景**
- Handoff 机制适合**对话转接**
- 缺少显式的**状态图（StateGraph）**
- 循环控制需要**自己实现**

Deep Research Agent 的需求：
- **多 agent 协作**（Planner → Researcher → Critic → Writer → Reviewer）
- **迭代循环**（研究不足 → 重新研究；报告不通过 → 重新撰写）
- **条件分支**（评估结果决定下一步）
- **状态持久化**（长时运行的研究任务）

**不匹配度较高**。

---

## 决策

**采用 LangGraph + OpenAI 技术栈**，替换原有的 OpenAI Agents SDK。

### 新技术栈

| 组件 | 框架/库 | 版本 | 职责 |
|------|---------|------|------|
| 编排层 | **LangGraph** | >=0.2.0 | StateGraph、循环、条件分支、持久化 |
| LLM 调用 | **OpenAI Python SDK** | >=1.0.0 | GPT-4o/GPT-4o-mini API 调用 |
| LangChain Core | **langchain-core** | >=0.3.0 | 基础类型（Document、Message） |
| OpenAI 集成 | **langchain-openai** | >=0.2.0 | ChatOpenAI 封装 |
| RAG | **LlamaIndex** | >=0.12.0 | Agentic RAG、文档索引 |
| 数据验证 | **Pydantic** | >=2.7.0 | State 类型定义 |

### 为什么选择 LangGraph

#### 1. StateGraph 原生支持循环
```python
# LangGraph 循环示例
graph.add_conditional_edges(
    "critic",
    evaluate_critique,
    {
        "sufficient": "writer",      # 继续下一步
        "insufficient": "researcher"  # 返回重新研究（循环）
    }
)
```

OpenAI Agents SDK 需要自己实现循环控制逻辑。

#### 2. 显式状态管理
```python
class ResearchState(TypedDict):
    original_query: str
    sub_questions: List[str]
    findings: Annotated[List[Finding], operator.add]  # 累加合并
    iterations: int
    status: str
```

State 在整个 graph 中自动传递和更新，不需要手动管理。

#### 3. 持久化内置支持
```python
from langgraph.checkpoint.sqlite import SqliteSaver

checkpointer = SqliteSaver.from_conn_string("research.db")
graph = builder.compile(checkpointer=checkpointer)
```

支持中断恢复、增量执行、状态快照。

#### 4. 生产级案例丰富
- GPT-Researcher 的 7-Agent 团队版本
- LangChain 官方的 Multi-Agent Collaboration 教程
- 大量 research assistant 参考实现

#### 5. 与 LlamaIndex 兼容
LangGraph 和 LlamaIndex 可以无缝集成：
```python
# LlamaIndex retriever 作为 LangGraph 工具
def retrieve_corpus(state: ResearchState):
    retriever = LlamaIndexRetriever(...)
    results = retriever.retrieve(state["query"])
    return {"findings": results}
```

---

## 权衡

### 优势
✅ **开箱即用的循环和条件分支**  
✅ **显式状态管理，易于调试**  
✅ **持久化内置，支持长时任务**  
✅ **丰富的 research agent 参考实现**  
✅ **与 LlamaIndex 无缝集成**  
✅ **活跃的社区和文档**  

### 劣势
⚠️ **需要学习 LangGraph 概念**（StateGraph、Node、Edge）  
⚠️ **增加一个依赖**（langchain-core）  
⚠️ **不是 OpenAI 官方出品**（但 LangChain 是行业标准）  

### 放弃的能力（OpenAI Agents SDK）
- Swarm handoff 模式（可以在 LangGraph 中实现类似功能）
- OpenAI 原生的 function calling 封装（直接用 OpenAI SDK）

---

## 实施计划

### 第一阶段：依赖迁移
- [x] 更新 `pyproject.toml`
- [x] 移除 `openai-agents` 依赖
- [x] 添加 `langgraph`、`langchain-core`、`langchain-openai`

### 第二阶段：架构重构
- [x] 重写 `architecture.md`
- [x] 定义 `ResearchState` 数据结构
- [x] 设计 StateGraph 流程图
- [x] 明确模块边界（ADR 0002）

### 第三阶段：实现（Module 1）
- [ ] 实现 `graph/state.py`
- [ ] 实现 `graph/builder.py`
- [ ] 实现 `graph/conditions.py`
- [ ] 编写第一个端到端测试

---

## 迁移风险

### 风险 1：学习曲线
**影响**：团队需要学习 LangGraph 概念  
**缓解**：
- Module 1 专门学习 LangGraph 基础
- 提供详细的学习笔记（`docs/learning/01-langgraph-basics.md`）
- 参考 GPT-Researcher 的实现

### 风险 2：API 变更
**影响**：LangGraph 仍在快速迭代，API 可能变化  
**缓解**：
- 锁定版本 `langgraph>=0.2.0,<0.3.0`
- 封装 LangGraph API，降低直接依赖
- 关注 LangGraph changelog

### 风险 3：性能
**影响**：LangGraph 的开销是否影响性能  
**缓解**：
- 在 Module 1 阶段进行性能基准测试
- 如果性能不达标，评估是否需要自建编排层

---

## 参考资料

### 调研报告
- [Agent 架构调研报告](../research/agent-architecture-research.md)
- 搜索任务 6: LangGraph 研究 Agent 模式
- 搜索任务 5: GPT-Researcher 架构

### LangGraph 官方文档
- [LangGraph Overview](https://docs.langchain.com/oss/python/langgraph/overview)
- [StateGraph API](https://docs.langchain.com/oss/python/langgraph/concepts#stategraph)
- [Persistence](https://docs.langchain.com/oss/python/langgraph/persistence)

### 参考实现
- [GPT-Researcher Multi-Agent](https://github.com/assafelovic/gpt-researcher/tree/master/multi_agents)
- [LangGraph Multi-Agent Collaboration](https://langchain-ai.github.io/langgraph/tutorials/multi_agent/multi_agent_collaboration/)

---

## 审批

| 角色 | 姓名 | 日期 | 决策 |
|------|------|------|------|
| 架构师 | zjw | 2026-06-05 | 已批准 |

---

*ADR 0003 - 技术栈切换*
