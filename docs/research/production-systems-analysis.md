# 生产级 Deep Research 系统架构分析

> 基于真实开源项目和商业产品的架构调研
> 
> 调研日期：2026-06-05

---

## 1. 主流开源项目架构分析

### 1.1 GPT Researcher (★23k+ stars)

**项目定位**：最流行的开源 autonomous research agent

**核心架构**：

```text
┌─────────────────────────────────────────┐
│  Master Agent (Orchestrator)            │
│  - 分解研究问题                          │
│  - 生成搜索查询                          │
│  - 协调子任务                            │
└─────────────────────────────────────────┘
              ↓
┌─────────────────────────────────────────┐
│  Parallel Search                         │
│  - 并行执行多个搜索查询                  │
│  - 爬取多个来源                          │
└─────────────────────────────────────────┘
              ↓
┌─────────────────────────────────────────┐
│  Context Aggregation                     │
│  - 聚合所有搜索结果                      │
│  - 提取相关片段                          │
│  - 按相关度排序                          │
└─────────────────────────────────────────┘
              ↓
┌─────────────────────────────────────────┐
│  Report Generation                       │
│  - 基于聚合的上下文生成报告              │
│  - 添加引用                              │
└─────────────────────────────────────────┘
```

**关键设计决策**：

1. **单次规划，并行执行**
   - Master Agent 只执行一次规划
   - 生成 N 个搜索查询后并行执行
   - **没有迭代循环**

2. **Context Window 管理**
   ```python
   # 核心逻辑：把所有搜索结果塞进一个大的 context
   context = aggregate_all_sources(search_results)
   report = llm.generate(
       prompt=f"基于以下信息写报告:\n{context}",
       max_tokens=8000
   )
   ```

3. **工具集**
   - web_search (Tavily, SerpAPI, DuckDuckGo)
   - scraper (BeautifulSoup, Playwright)
   - 不使用 RAG/向量检索

**优势**：
- 实现简单，容易理解
- 并行搜索速度快
- 适合快速原型

**劣势**：
- **不是真正的"Deep"**：只搜索一轮
- 无法基于初步发现再深挖
- Context 容易溢出（所有内容一次性塞入）
- 没有知识图谱或缺口识别

---

### 1.2 LangGraph Research Agent

**项目定位**：LangChain 官方的 research assistant 示例

**核心架构**：

```text
State Graph（状态机）:

   START
     ↓
[research_plan_node]
  - 生成初始计划
  - state.plan = [query1, query2, ...]
     ↓
[researcher_node]  ← ─ ─ ─ ─ ┐
  - 执行当前 query            │
  - 收集信息                  │
  - state.sources += [...]    │
     ↓                        │
[should_continue]             │
  - 检查 plan 是否完成        │
     ↓                        │
  (if plan not empty) ─ ─ ─ ─ ┘
  (if plan empty)
     ↓
[write_report_node]
  - 生成最终报告
     ↓
   END
```

**关键设计决策**：

1. **状态机驱动**
   ```python
   class ResearchState(TypedDict):
       plan: List[str]           # 待执行的查询列表
       sources: List[Document]   # 已收集的资料
       current_query: str        # 当前正在执行的查询
       report: str              # 最终报告
   ```

2. **固定计划执行**
   - plan 在开始时生成
   - 按顺序执行，不动态调整
   - **仍然没有迭代深化**

3. **工具集**
   - Tavily search
   - LangChain retrievers
   - 支持 RAG（可选）

**优势**：
- 状态可持久化（checkpoint）
- 支持人工介入（human-in-the-loop）
- 可以暂停/恢复

**劣势**：
- 仍然是固定计划，不够"Deep"
- 没有批判性评估（critique）
- 没有主动识别缺口

---

### 1.3 AutoGPT Research Mode

**项目定位**：通用自主 agent，支持研究任务

**核心架构**：

```text
┌─ → [Plan]
│      ↓
│    [Execute Tool] (搜索/爬取/读取)
│      ↓
│    [Critique] 自我评估
│      ↓
│    [Decide] 是否达成目标？
│      ↓
│   (if not) → Replan
│      ↓
└─ ─ ┘ 
   (if yes)
     ↓
  [Output]
```

**关键设计决策**：

1. **Agent Loop with Self-Reflection**
   ```python
   while not goal_achieved:
       action = agent.plan(current_state)
       result = execute_action(action)
       critique = agent.self_critique(result)
       current_state = update_state(result, critique)
   ```

2. **Working Memory**
   - 短期记忆（当前任务的上下文）
   - 长期记忆（向量数据库，Pinecone/Weaviate）

3. **工具集**
   - 通用工具（搜索、文件操作、代码执行）
   - 插件系统

**优势**：
- 有迭代循环
- 有自我评估
- 更接近"Deep Research"

**劣势**：
- 不专注于研究任务
- 容易陷入无限循环
- Token 消耗高

---

## 2. 生产级商业系统分析

### 2.1 Perplexity Deep Research

**公开的技术特点**：

1. **多步推理**
   - 不是单次搜索
   - 基于初步结果生成后续查询

2. **实时搜索**
   - 搜索最新信息（24小时内）
   - 引用来源的时间戳

3. **引用验证**
   - 每个 claim 必须有 source
   - 点击引用可跳转到原文

4. **用户反馈循环**
   - 可以要求"深入某个方向"
   - 可以标记答案质量

**推测架构**：

```text
[Query Analysis]
  - 识别查询意图
  - 分解子问题
    ↓
[Iterative Search Loop]
  - 第1轮：广度搜索
  - 分析结果，识别关键概念
  - 第2-3轮：针对关键概念深度搜索
  - 交叉验证信息
    ↓
[Knowledge Graph Construction]
  - 构建概念关系图
  - 识别信息缺口
    ↓
[Report Generation with Citations]
  - 生成结构化报告
  - 内联引用（[1], [2]）
  - 引用列表
```

---

### 2.2 Elicit (研究助手)

**产品定位**：面向学术研究的 AI 助手

**核心能力**：

1. **文献检索**
   - 搜索学术论文
   - 按相关度和引用量排序

2. **论文分析**
   - 提取关键发现
   - 对比多篇论文的结论

3. **证据强度评估**
   - 标注研究方法（RCT, 观察性研究）
   - 样本量、p-value

4. **知识综合**
   - 生成 literature review
   - 识别研究缺口

**架构特点**：

- 专门的学术数据源（Semantic Scholar, PubMed）
- 结构化信息提取（不只是文本）
- 元数据驱动（作者、期刊、引用数）

---

### 2.3 Consensus (AI 研究引擎)

**产品定位**：基于科学论文的问答系统

**核心能力**：

1. **Yes/No 问题回答**
   - "咖啡是否致癌？"
   - 基于多篇论文统计答案分布

2. **证据聚合**
   ```text
   68% 的论文支持
   22% 的论文反对
   10% 的论文结论不明确
   ```

3. **共识度可视化**
   - 展示不同研究的结论分布
   - 高亮争议点

**架构特点**：

- 预处理论文库（不是实时搜索）
- 结构化提取（方法、结论、样本量）
- 统计聚合而非单一答案

---

## 3. 业界共同模式总结

### 模式 1：单轮广度 vs 多轮迭代

| 模式 | 代表项目 | 适用场景 |
|------|---------|---------|
| **单轮广度** | GPT Researcher | 快速概览、时间敏感任务 |
| **多轮迭代** | AutoGPT, Perplexity | 复杂研究、需要深度 |

**结论**：真正的"Deep Research"需要多轮迭代。

---

### 模式 2：固定计划 vs 动态调整

| 模式 | 代表项目 | 优劣 |
|------|---------|-----|
| **固定计划** | GPT Researcher, LangGraph | 实现简单，但不够灵活 |
| **动态调整** | AutoGPT | 更智能，但容易失控 |

**结论**：需要在固定和动态之间找平衡。

**最佳实践**：
```text
初始计划（固定） + 有限次数的 Replan（动态）

例如：
- 第1轮：执行初始计划（5个查询）
- 评估：识别缺口
- 第2轮：针对缺口执行补充查询（3个查询）
- 最多 2-3 轮，避免无限循环
```

---

### 模式 3：Context 管理策略

**GPT Researcher 方式（简单但有风险）**：
```python
context = "\n\n".join([source.content for source in all_sources])
# 问题：容易超出 token 限制
```

**生产级方式（LangChain/LlamaIndex）**：
```python
# 1. 先做 relevance ranking
ranked_sources = rank_by_relevance(sources, query)

# 2. Token-aware chunking
context = build_context_with_budget(
    sources=ranked_sources,
    max_tokens=10000,
    strategy="most_relevant_first"
)
```

**结论**：需要显式的 Context Budget 管理。

---

### 模式 4：工具选择

| 任务类型 | 工具选择 | 原因 |
|---------|---------|-----|
| 通用网页搜索 | Tavily, SerpAPI | API 稳定、结果质量好 |
| 学术研究 | Semantic Scholar, arXiv | 专业数据源 |
| 实时信息 | Twitter API, News API | 时效性 |
| 文档处理 | LlamaIndex | RAG 能力 |
| 网页抓取 | Playwright, Firecrawl | 处理 JS 渲染 |

**结论**：不要重新造轮子，直接用现有 API。

---

### 模式 5：引用和事实验证

**三层验证机制**（生产级系统的共同实践）：

```text
1. Source Attribution（来源归属）
   - 每个 claim 必须记录来源
   - source_id + excerpt

2. Citation Validation（引用验证）
   - 检查引用是否真实存在
   - 防止 LLM 编造引用

3. Fact Cross-verification（事实交叉验证）
   - 同一个 claim 是否有多个来源支持
   - 来源之间是否存在矛盾
```

**实现方式**（LangChain 的做法）：
```python
# 强制 LLM 输出结构化引用
class AnswerWithCitations(BaseModel):
    answer: str
    citations: List[Citation]

class Citation(BaseModel):
    claim: str
    source_id: str
    quote: str  # 原文引用
    page: Optional[int]
```

---

## 4. 针对你的架构的具体建议

### 问题 1：你的架构是线性流水线

**当前设计**：
```text
Planner → Researcher → Reviewer → Writer
```

**问题**：
- 这和 GPT Researcher 一样，只有单轮
- 与生产级系统的多轮迭代不符

**建议修改为**：
```text
┌─→ [Plan/Replan]
│      ↓
│   [Search & Extract]
│      ↓
│   [Analyze & Critique]
│      ├─ 信息是否充分？
│      ├─ 是否有缺口？
│      └─ 是否需要深挖？
│      ↓
│   [Decide]
│      ├─ 继续研究 → ┐
│      └─ 生成报告   ↓
└─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ┘
         ↓
     [Write Report]
```

---

### 问题 2：缺少 Working Memory

**业界最佳实践**（AutoGPT, LangGraph）：

```python
class ResearchState:
    # 计划
    initial_plan: List[Query]
    current_query: Optional[Query]
    
    # 知识积累
    sources: List[Source]
    extracted_facts: List[Fact]
    knowledge_graph: Dict[str, List[str]]
    
    # 缺口追踪
    open_questions: List[str]
    confidence_gaps: List[Gap]
    
    # 迭代控制
    iteration: int
    max_iterations: int = 3
    
    def should_continue(self) -> bool:
        return (
            self.iteration < self.max_iterations and
            (len(self.open_questions) > 0 or 
             len(self.confidence_gaps) > 0)
        )
```

**建议**：增加 `ResearchState` 模块，作为所有 agent 的共享内存。

---

### 问题 3：Evidence Layer 设计不清楚

**参考 LangChain 的实现**：

```python
# 1. Source Store
class SourceStore:
    def save_source(self, url: str, content: str) -> str:
        """保存原始来源，返回 source_id"""
        source_id = generate_id(url, content)
        self.db.save(source_id, {
            "url": url,
            "content": content,
            "fetched_at": now(),
            "content_hash": hash(content)
        })
        return source_id

# 2. Citation Ledger
class CitationLedger:
    def bind_citation(
        self, 
        claim: str, 
        source_id: str, 
        excerpt: str
    ):
        """绑定 claim 和 source"""
        self.db.save({
            "claim": claim,
            "source_id": source_id,
            "excerpt": excerpt,
            "timestamp": now()
        })
    
    def verify_citation(
        self, 
        claim: str, 
        source_id: str
    ) -> bool:
        """验证引用是否真实"""
        source = self.source_store.get(source_id)
        return claim in source.content or 
               fuzzy_match(claim, source.content)
```

**建议**：Evidence Layer 应该有明确的 API 和数据模型。

---

### 问题 4：Context Engineering 缺少策略

**参考 LlamaIndex 的做法**：

```python
class ContextBuilder:
    def build(
        self, 
        query: str,
        sources: List[Source],
        max_tokens: int = 10000
    ) -> str:
        # 1. 计算每个 source 的相关度
        scored_sources = [
            (source, relevance_score(query, source))
            for source in sources
        ]
        
        # 2. 按相关度排序
        scored_sources.sort(key=lambda x: x[1], reverse=True)
        
        # 3. Token-aware selection
        context_parts = []
        token_count = 0
        
        for source, score in scored_sources:
            source_tokens = count_tokens(source.content)
            if token_count + source_tokens <= max_tokens:
                context_parts.append(source.content)
                token_count += source_tokens
            else:
                break
        
        return "\n\n---\n\n".join(context_parts)
```

**建议**：Context 模块应该有明确的 budget 管理和优先级策略。

---

## 5. 推荐的最终架构

基于以上分析，推荐架构：

```text
┌──────────────────────────────────────────┐
│  Research State（Working Memory）         │
│  - 计划、知识、缺口、迭代计数             │
└──────────────────────────────────────────┘
              ↓
        [Initialize]
         生成初始计划
              ↓
    ┌─→ [Research Loop]
    │      ↓
    │   [Execute Queries]
    │    - 并行搜索（Tavily/SerpAPI）
    │    - 抓取网页（Playwright）
    │    - 提取信息
    │      ↓
    │   [Update State]
    │    - 保存 sources
    │    - 提取 facts
    │    - 更新 knowledge graph
    │      ↓
    │   [Critique]
    │    - 识别缺口
    │    - 发现矛盾
    │    - 评估完整性
    │      ↓
    │   [Decide]
    │    - 是否需要继续？
    │    - 生成新的查询
    │      ↓
    │   [Replan]（如果需要）
    │    - 更新 plan
    │    - iteration++
    │      ↓
    └─ ─ (if should_continue())
         (else)
              ↓
        [Synthesize]
         综合所有发现
              ↓
        [Write Report]
         生成带引用的报告
              ↓
      [Verify Citations]
         验证所有引用
              ↓
        Final Report
```

---

## 6. 模块优先级调整建议

**当前的 Module 0-10 顺序**：
```text
Module 1: OpenAI Agents SDK 基座
Module 2: Prompt Engineering
Module 3: Tool Calling
Module 4: LlamaIndex RAG
Module 5: Evidence & Citation
Module 6: Context Engineering
...
```

**建议调整为**：

```text
Module 1: Research State & Working Memory
  - 核心数据结构
  - 状态管理
  - 这是区别于简单 chatbot 的关键

Module 2: Search & Extraction
  - 集成 Tavily/SerpAPI
  - 网页抓取
  - 信息提取

Module 3: Critique & Gap Detection
  - 如何识别缺口
  - 如何评估完整性
  - 这是"Deep"的核心

Module 4: Research Loop
  - 迭代逻辑
  - Replan 策略
  - 终止条件

Module 5: Context Engineering
  - Token budget 管理
  - Relevance ranking

Module 6: Evidence & Citation
  - Source store
  - Citation validation

Module 7: Report Generation
  - Synthesis
  - Structured output

Module 8: OpenAI Agents SDK Integration
  - 把上面的逻辑包装成 agent

Module 9: LlamaIndex RAG（可选）
  - 如果需要处理本地文档库

Module 10: Safety, Eval, Observability
```

---

## 7. 关键指标（如何衡量"Deep"）

生产级系统的评测指标：

| 指标 | 定义 | 目标值 |
|-----|------|--------|
| **Search Depth** | 平均迭代轮数 | 2-3 轮 |
| **Source Diversity** | 来源数量 | ≥10 个独立来源 |
| **Citation Coverage** | 有引用的 claim 占比 | ≥90% |
| **Gap Detection Rate** | 识别出的缺口数量 | ≥3 个/任务 |
| **Fact Verification Rate** | 交叉验证的事实占比 | ≥70% |
| **Context Utilization** | 使用的 token / 总 token | 60-80% |
| **Time to Complete** | 完成时间 | <5 分钟 |
| **Cost per Research** | Token 费用 | <$0.50 |

---

## 8. 总结

### 你的架构的核心问题

1. ❌ **线性流水线**，不是迭代循环
2. ❌ **没有 Working Memory**，各 agent 独立工作
3. ❌ **没有 Critique**，无法主动识别缺口
4. ❌ **没有 Replan**，计划是静态的

### 业界生产系统的共同特点

1. ✅ **多轮迭代**（2-3 轮，有限次数）
2. ✅ **共享状态**（Working Memory / Research State）
3. ✅ **批判性评估**（Critique / Gap Detection）
4. ✅ **动态调整**（有限的 Replan）
5. ✅ **引用验证**（三层验证机制）
6. ✅ **Context Budget 管理**（显式的 token 控制）

### 下一步

建议你先暂停 Module 1 的实现，重新设计架构，否则后面会推倒重来。

我可以帮你：
1. 重写 architecture.md
2. 调整 Module 顺序
3. 设计 Research State 的数据结构
4. 编写新的 ADR

你想从哪个开始？
