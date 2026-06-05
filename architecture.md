# Architecture v2.0

> 基于 2026-06-05 架构调研重新设计，采用 LangGraph + OpenAI 技术栈

---

## 1. 核心原则

```text
迭代优于线性      - Reflection loop 而非单向流水线
状态驱动工作流    - StateGraph 显式管理研究进度
最小权限工具      - Tool Policy 控制安全边界
证据可追溯        - 每个 claim 都有 source binding
模块可独立测试    - 每层可单独验证和评估
```

---

## 2. 架构决策（基于调研）

### 2.1 技术栈变更

| 组件 | 原方案 | 新方案 | 原因 |
|------|--------|--------|------|
| 编排层 | OpenAI Agents SDK | **LangGraph** | StateGraph 原生支持循环/条件分支/持久化 |
| LLM 调用 | OpenAI SDK | **OpenAI SDK** | 保持不变 |
| RAG | LlamaIndex | **LlamaIndex** | Agentic RAG 模式的最佳选择 |
| 状态管理 | 自建 | **LangGraph State** | 框架内置，支持持久化 |

### 2.2 架构模式选择

基于 Anthropic "Building Effective Agents" 指南：

```
Deep Research = Orchestrator-Workers + Evaluator-Optimizer + Reflection
```

- **Orchestrator-Workers**：Planner 分解任务 → Researchers 并行执行
- **Evaluator-Optimizer**：Critic 评估 → 不足则重新研究
- **Reflection**：Generate → Critique → Refine 循环

---

## 3. 系统架构

### 3.1 整体架构图

```text
┌─────────────────────────────────────────────────────────────┐
│                        CLI / API                             │
└─────────────────────┬───────────────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────────────┐
│                   Runtime Orchestrator                       │
│  - Session Management                                        │
│  - Timeout & Cancellation                                    │
│  - Event Streaming                                           │
└─────────────────────┬───────────────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────────────┐
│              LangGraph StateGraph (核心编排层)               │
│                                                              │
│  ┌──────────┐    ┌──────────┐    ┌──────────┐              │
│  │ Planner  │───▶│Researcher│───▶│  Critic  │              │
│  └──────────┘    └────┬─────┘    └────┬─────┘              │
│       │               │               │                     │
│       │               │               │ (不足则循环)         │
│       │               └───────────────┘                     │
│       │                                                     │
│       ▼                                                     │
│  ┌──────────┐    ┌──────────┐    ┌──────────┐              │
│  │  Writer  │───▶│ Reviewer │───▶│Publisher │              │
│  └──────────┘    └────┬─────┘    └──────────┘              │
│                       │                                     │
│                       │ (需修改则返回 Writer)                │
│                       └──────────┘                          │
└─────────────────────┬───────────────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────────────┐
│                   Research State                             │
│  - original_query: str                                       │
│  - sub_questions: List[Question]                             │
│  - findings: Dict[question_id, List[Finding]]                │
│  - sources: List[Source]                                     │
│  - iterations: int                                           │
│  - status: PlanningEnum                                      │
│  - context_window: List[str]                                 │
└─────────────────────┬───────────────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────────────┐
│                  Tool Layer (with Policy)                    │
│  - web_search (rate limit, domain whitelist)                │
│  - fetch_url (SSRF protection)                               │
│  - retrieve_corpus (LlamaIndex Agentic RAG)                  │
│  - save_finding (Evidence Store)                             │
└─────────────────────┬───────────────────────────────────────┘
                      │
┌─────────────────────▼───────────────────────────────────────┐
│               Evidence & Citation Layer                      │
│  - SourceStore: 存储原始来源                                 │
│  - CitationLedger: 追踪引用关系                              │
│  - ClaimSourceBinding: claim ↔ source 绑定                  │
└──────────────────────────────────────────────────────────────┘
```

### 3.2 LangGraph StateGraph 定义

```python
from langgraph.graph import StateGraph, START, END
from typing import TypedDict, List, Annotated
import operator

class ResearchState(TypedDict):
    """研究状态（在整个 graph 中传递）"""
    original_query: str
    sub_questions: List[str]
    findings: Annotated[List[dict], operator.add]  # 累加模式
    sources: Annotated[List[dict], operator.add]
    iterations: int
    max_iterations: int
    status: str  # "planning" | "researching" | "critiquing" | "writing" | "reviewing" | "done"
    critique_feedback: str
    draft_report: str

# 构建 StateGraph
graph = StateGraph(ResearchState)

# 添加节点
graph.add_node("planner", plan_research)
graph.add_node("researcher", conduct_research)
graph.add_node("critic", critique_findings)
graph.add_node("writer", write_draft)
graph.add_node("reviewer", review_draft)
graph.add_node("publisher", publish_report)

# 定义边
graph.add_edge(START, "planner")
graph.add_edge("planner", "researcher")

# 条件边：研究是否充分？
graph.add_conditional_edges(
    "researcher",
    should_continue_research,
    {
        "continue": "researcher",  # 继续研究（未超预算）
        "critique": "critic"        # 进入批判环节
    }
)

# 条件边：批判结果
graph.add_conditional_edges(
    "critic",
    evaluate_critique,
    {
        "sufficient": "writer",     # 信息充足，开始写作
        "insufficient": "researcher" # 信息不足，重新研究
    }
)

graph.add_edge("writer", "reviewer")

# 条件边：审查结果
graph.add_conditional_edges(
    "reviewer",
    evaluate_review,
    {
        "approved": "publisher",    # 通过，发布
        "revise": "writer"          # 需修改，返回写作
    }
)

graph.add_edge("publisher", END)
```

---

## 4. Agent 角色定义

### 4.1 Planner Agent
**职责**：查询分解和研究规划

- **输入**：用户原始问题
- **输出**：sub_questions (List[str])
- **工具**：无（纯 LLM 推理）
- **模型**：gpt-4o-mini（规划不需要最强模型）

**Prompt 要点**：
```
- 将问题分解为 3-7 个可独立研究的子问题
- 子问题应该覆盖不同角度（事实/原因/影响/对比）
- 避免重复和过度细分
```

### 4.2 Researcher Agent
**职责**：并行执行研究任务

- **输入**：sub_questions, current_findings
- **输出**：findings, sources
- **工具**：web_search, fetch_url, retrieve_corpus
- **模型**：gpt-4o（需要深度理解和信息提取）
- **并发**：`asyncio.gather` 并行处理多个子问题

**实现模式**：Coordinator-Worker
```python
async def conduct_research(state: ResearchState):
    tasks = [research_single_question(q) for q in state["sub_questions"]]
    results = await asyncio.gather(*tasks)
    return {"findings": results, "iterations": state["iterations"] + 1}
```

### 4.3 Critic Agent
**职责**：评估研究质量（Reflection Pattern）

- **输入**：original_query, findings, sources
- **输出**：critique_feedback, decision (sufficient/insufficient)
- **工具**：无（纯评估）
- **模型**：gpt-4o

**评估维度**：
```
1. 来源充分性：是否有足够的高质量来源
2. 信息完整性：是否回答了所有子问题
3. 观点平衡性：是否存在明显偏见
4. 时效性：来源是否过时
```

### 4.4 Writer Agent
**职责**：生成研究报告草稿

- **输入**：findings, sources, critique_feedback
- **输出**：draft_report
- **工具**：无
- **模型**：gpt-4o

**输出格式**：
```markdown
# [标题]

## 摘要
[2-3 段总结]

## 核心发现
1. [发现1] [来源]
2. [发现2] [来源]

## 详细分析
### [子问题1]
[分析内容]

### [子问题2]
[分析内容]

## 结论
[综合结论]

## 参考来源
- [来源1]
- [来源2]
```

### 4.5 Reviewer Agent
**职责**：审查报告质量（Quality Gate）

- **输入**：draft_report, findings
- **输出**：review_feedback, decision (approved/revise)
- **工具**：无
- **模型**：gpt-4o-mini

**审查点**：
```
1. 引用完整性：每个关键 claim 是否都有引用
2. 逻辑连贯性：段落之间是否流畅
3. 格式规范：是否符合输出模板
4. 事实准确性：是否与 findings 一致
```

### 4.6 Publisher Agent
**职责**：最终发布和格式化

- **输入**：draft_report
- **输出**：final_report (Markdown + metadata)
- **工具**：save_report
- **模型**：无（纯格式化处理）

---

## 5. 目录结构（重构后）

```text
src/deep_research_v2/
│
├── agents/                    # Agent 定义
│   ├── __init__.py
│   ├── planner.py            # Planner Agent
│   ├── researcher.py         # Researcher Agent
│   ├── critic.py             # Critic Agent (Reflection)
│   ├── writer.py             # Writer Agent
│   ├── reviewer.py           # Reviewer Agent
│   └── publisher.py          # Publisher Agent
│
├── graph/                     # LangGraph 编排层（新增）
│   ├── __init__.py
│   ├── state.py              # ResearchState 定义
│   ├── builder.py            # StateGraph 构建
│   ├── conditions.py         # 条件边逻辑
│   └── checkpoints.py        # 持久化配置
│
├── prompts/                   # Prompt 模板
│   ├── __init__.py
│   ├── planner.py
│   ├── researcher.py
│   ├── critic.py             # Reflection prompt
│   ├── writer.py
│   ├── reviewer.py
│   └── safety.py
│
├── tools/                     # Tool 层
│   ├── __init__.py
│   ├── web_search.py
│   ├── fetch_url.py
│   ├── retrieve_corpus.py    # LlamaIndex Agentic RAG
│   ├── policy.py             # Tool Policy（新增）
│   └── wrappers.py           # 错误处理和重试
│
├── evidence/                  # 证据和引用层
│   ├── __init__.py
│   ├── source_store.py
│   ├── citation_ledger.py
│   └── binding.py
│
├── rag/                       # Agentic RAG（新增）
│   ├── __init__.py
│   ├── query_planner.py      # Query Decomposition
│   ├── retriever.py          # LlamaIndex retriever
│   ├── reranker.py           # 结果重排
│   └── self_correction.py    # 检索质量评估
│
├── safety/                    # 安全层
│   ├── __init__.py
│   ├── guardrails.py         # 输入/输出护栏
│   ├── tool_policy.py        # 工具访问控制
│   ├── ssrf_protection.py    # SSRF 防护
│   └── pii_filter.py         # PII 过滤
│
├── runtime/                   # 运行时
│   ├── __init__.py
│   ├── orchestrator.py       # 总调度器
│   ├── session.py            # Session 管理
│   ├── events.py             # 事件系统
│   └── persistence.py        # 状态持久化
│
├── evals/                     # 评测
│   ├── __init__.py
│   ├── datasets.py
│   ├── graders.py
│   └── metrics.py
│
├── api/                       # API 层
│   ├── __init__.py
│   └── server.py             # FastAPI
│
└── cli.py                     # CLI 入口
```

---

## 6. 数据流设计

### 6.1 主流程（Happy Path）

```text
用户提问
  ↓
[Planner] 生成 sub_questions
  ↓
[Researcher] 并行研究（asyncio.gather）
  ↓ findings + sources
[Critic] 评估 → sufficient
  ↓
[Writer] 生成草稿
  ↓
[Reviewer] 审查 → approved
  ↓
[Publisher] 发布最终报告
```

### 6.2 迭代循环（Reflection Loop）

```text
[Researcher] 初次研究
  ↓
[Critic] 评估 → insufficient（信息不足）
  ↓
[Researcher] 重新研究（加入新的子问题或深化现有问题）
  ↓
[Critic] 再次评估 → sufficient
  ↓
继续后续流程...
```

### 6.3 报告修订循环

```text
[Writer] 生成草稿 v1
  ↓
[Reviewer] 审查 → revise（引用不完整）
  ↓
[Writer] 修订草稿 v2（补充引用）
  ↓
[Reviewer] 再次审查 → approved
  ↓
发布
```

---

## 7. 关键设计模式应用

### 7.1 Swarm Handoff（Agent 间转交）
虽然主流程是 StateGraph 控制，但 Researcher 内部可以使用 peer-to-peer handoff：

```python
# Researcher 发现需要专家意见时
if requires_expert_analysis(finding):
    handoff_to_agent("domain_expert", context=finding)
```

### 7.2 Agentic RAG（智能检索）
在 `retrieve_corpus` 工具中集成：

```python
def retrieve_corpus(query: str, state: ResearchState):
    # 1. Query Planning
    sub_queries = decompose_query(query)
    
    # 2. Parallel Retrieval
    results = [retriever.retrieve(q) for q in sub_queries]
    
    # 3. Self-Correction
    if not is_sufficient(results):
        refined_query = refine_query(query, results)
        results = retriever.retrieve(refined_query)
    
    return results
```

### 7.3 Tool Policy（安全边界）

```python
TOOL_POLICIES = {
    "web_search": {
        "rate_limit": "20/min",
        "max_results": 10,
        "timeout": 30,
        "blocked_domains": ["internal.*", "localhost"]
    },
    "fetch_url": {
        "allowed_schemes": ["http", "https"],
        "blocked_ips": ["127.0.0.0/8", "10.0.0.0/8"],
        "max_size_mb": 5,
        "timeout": 15
    }
}
```

---

## 8. 不做什么（更新）

v2 第一版不做：

```text
✗ 不做向量数据库（LlamaIndex 可选接入，但不强制）
✗ 不把网页正文直接塞进 system prompt（用 RAG 检索）
✗ 不做实时流式输出（先做批处理，streaming 是 v2.1）
✗ 不做多租户（单用户场景优先）
✗ 不做复杂的 agent 层级（扁平 6-agent 团队）
```

---

## 9. 技术债务和未来优化

### 9.1 已知限制
- **Token 消耗**：迭代循环会增加 token 消耗，需要监控和优化
- **延迟**：顺序执行的 Critic/Reviewer 会增加总延迟
- **并发限制**：`asyncio.gather` 需要配合 rate limit

### 9.2 优化方向（v2.1+）
- **增量研究**：只重新研究不足的部分，而非全部重来
- **缓存机制**：相似查询的结果复用
- **多模态**：支持图片/表格的提取和分析
- **Human-in-the-loop**：关键决策点支持人工介入

---

## 10. 对比：v1 vs v2 架构

| 维度 | v1（原设计） | v2（重构后） |
|------|-------------|-------------|
| 编排框架 | OpenAI Agents SDK | **LangGraph** |
| 工作流 | 线性流水线 | **迭代循环（Reflection）** |
| 状态管理 | 自建 | **LangGraph State** |
| Agent 协作 | Supervisor 模式 | **Coordinator-Worker + Peer** |
| 质量控制 | 无显式 Critic | **Critic + Reviewer 双重检查** |
| RAG 模式 | 传统 RAG | **Agentic RAG** |
| 安全 | 基础检查 | **Tool Policy + Guardrails** |
| 持久化 | 待实现 | **LangGraph 内置** |

---

*架构设计 v2.0 - 基于 2026-06-05 最新 agent 架构模式调研*
