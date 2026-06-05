# ADR 0002: 模块边界定义

## 状态
已接受 (2026-06-05)

## 背景
在重构为 LangGraph 架构后，需要明确定义每个模块的职责边界、依赖关系和接口契约，避免循环依赖和职责不清。

## 决策

### 1. 分层架构

```text
┌─────────────────────────────────────────────────┐
│ Layer 1: 接入层 (CLI / API)                     │  用户交互
├─────────────────────────────────────────────────┤
│ Layer 2: 运行时 (Runtime)                       │  会话管理、事件
├─────────────────────────────────────────────────┤
│ Layer 3: 编排层 (Graph)                         │  StateGraph 定义
├─────────────────────────────────────────────────┤
│ Layer 4: Agent 层 (Agents)                      │  业务逻辑
├─────────────────────────────────────────────────┤
│ Layer 5: 工具层 (Tools)                         │  外部调用
├─────────────────────────────────────────────────┤
│ Layer 6: 基础设施 (Evidence / RAG / Safety)    │  横向能力
└─────────────────────────────────────────────────┘
```

**依赖规则**：
- 上层可以依赖下层（单向依赖）
- 同层模块通过接口通信（避免直接依赖）
- 下层不能依赖上层（反向依赖禁止）

---

## 2. 模块详细定义

### Layer 1: 接入层

#### `cli.py`
**职责**：
- 解析命令行参数
- 调用 Runtime Orchestrator
- 输出结果到终端

**对外接口**：
```python
def main(query: str, config: Optional[dict] = None) -> str:
    """CLI 入口函数"""
```

**依赖**：
- `runtime.orchestrator.ResearchOrchestrator`

**不允许**：
- 直接调用 Agent
- 直接操作 State
- 包含业务逻辑

---

#### `api/server.py`
**职责**：
- FastAPI 路由定义
- 请求验证
- 异步调用 Runtime
- 返回 JSON 响应
"
**对外接口**：
```python
@app.post("/research")
async def create_research(request: ResearchRequest) -> ResearchResponse:
    """REST API 端点""
```

**依赖**：
- `runtime.orchestrator.ResearchOrchestrator`
- `runtime.session.SessionManager`

**不允许**：
- 直接构建 StateGraph
- 直接调用 LLM

---

### Layer 2: 运行时

#### `runtime/orchestrator.py`
**职责**：
- 总调度器，协调整个研究流程
- 初始化 StateGraph
- 管理执行生命周期（启动/取消/超时）

**对外接口**：
```python
class ResearchOrchestrator:
    def run(self, query: str, config: dict) -> Report:
        """同步执行研究任务"""
    
    async def run_async(self, query: str, config: dict) -> Report:
        """异步执行研究任务"""
    
    def cancel(self, session_id: str):
        """取消正在执行的任务"""
```

**依赖**：
- `graph.builder.build_research_graph()`
- `runtime.session.SessionManager`
- `runtime.events.EventEmitter`

**不允许**：
- 实现具体的 Agent 逻辑
- 直接调用工具

---

#### `runtime/session.py`
**职责**：
- Session 生命周期管理
- Session ID 生成
- Session 元数据存储

**对外接口**：
```python
class SessionManager:
    def create_session(self, user_id: str, query: str) -> Session
    def get_session(self, session_id: str) -> Optional[Session]
    def close_session(self, session_id: str)
```

**依赖**：
- 无（最底层）

---

#### `runtime/events.py`
**职责**：
- 事件发布/订阅
- 流式输出支持
- 进度通知

**对外接口**：
```python
class EventEmitter:
    def emit(self, event: Event)
    def subscribe(self, event_type: str, handler: Callable)
```

**依赖**：
- 无

---

#### `runtime/persistence.py`
**职责**：
- 持久化 LangGraph checkpoint
- 状态恢复
- 增量执行支持

**对外接口**：
```python
class StatePersistence:
    def save_checkpoint(self, session_id: str, state: ResearchState)
    def load_checkpoint(self, session_id: str) -> Optional[ResearchState]
```

**依赖**：
- `graph.state.ResearchState`

---

### Layer 3: 编排层

#### `graph/state.py`
**职责**：
- 定义 `ResearchState` TypedDict
- 定义状态字段的合并策略（operator.add）

**对外接口**：
```python
class ResearchState(TypedDict):
    original_query: str
    sub_questions: List[str]
    findings: Annotated[List[Finding], operator.add]
    sources: Annotated[List[Source], operator.add]
    iterations: int
    max_iterations: int
    status: ResearchStatus
    critique_feedback: str
    draft_report: str
```

**依赖**：
- 无（纯数据定义）

**不允许**：
- 包含业务逻辑
- 依赖 Agent

---

#### `graph/builder.py`
**职责**：
- 构建 StateGraph
- 定义节点和边
- 注册条件边

**对外接口**：
```python
def build_research_graph() -> StateGraph:
    """构建研究 StateGraph"""
```

**依赖**：
- `graph.state.ResearchState`
- `graph.conditions.*`
- `agents.*`（作为节点函数）

**不允许**：
- 实现 Agent 逻辑（只引用）
- 直接调用工具

---

#### `graph/conditions.py`
**职责**：
- 实现 StateGraph 的条件边逻辑
- 决策研究是否继续、报告是否通过等

**对外接口**：
```python
def should_continue_research(state: ResearchState) -> str:
    """返回 'continue' | 'critique'"""

def evaluate_critique(state: ResearchState) -> str:
    """返回 'sufficient' | 'insufficient'"""

def evaluate_review(state: ResearchState) -> str:
    """返回 'approved' | 'revise'"""
```

**依赖**：
- `graph.state.ResearchState`

**不允许**：
- 调用 LLM（纯逻辑判断）
- 修改 State（只读）

---

#### `graph/checkpoints.py`
**职责**：
- LangGraph checkpoint 配置
- 持久化后端接入（SQLite/Postgres）

**对外接口**：
```python
def get_checkpoint_saver(config: dict) -> BaseCheckpointSaver:
    """返回 checkpoint saver 实例"""
```

**依赖**：
- LangGraph checkpoint API

---

### Layer 4: Agent 层

**通用原则**：
- 每个 Agent 是一个纯函数：`(ResearchState) -> dict`
- 返回的 dict 会被合并到 State 中
- Agent 之间不直接调用（通过 StateGraph 编排）

---

#### `agents/planner.py`
**职责**：
- 将用户问题分解为子问题
- 生成研究计划

**对外接口**：
```python
def plan_research(state: ResearchState) -> dict:
    """
    输入：original_query
    输出：{"sub_questions": [...], "status": "researching"}
    """
```

**依赖**：
- `prompts.planner.PLANNER_PROMPT`
- OpenAI API（通过 `openai` 库）

**不允许**：
- 调用其他 Agent
- 直接调用工具（Planner 不需要工具）

---

#### `agents/researcher.py`
**职责**：
- 并行执行子问题研究
- 调用工具收集信息

**对外接口**：
```python
async def conduct_research(state: ResearchState) -> dict:
    """
    输入：sub_questions, current_findings
    输出：{"findings": [...], "sources": [...], "iterations": n+1}
    """
```

**依赖**：
- `tools.web_search.search()`
- `tools.fetch_url.fetch()`
- `tools.retrieve_corpus.retrieve()`
- `prompts.researcher.RESEARCHER_PROMPT`

**不允许**：
- 修改 sub_questions
- 直接写报告

---

#### `agents/critic.py`
**职责**：
- 评估研究质量（Reflection Pattern）
- 决定是否需要继续研究

**对外接口**：
```python
def critique_findings(state: ResearchState) -> dict:
    """
    输入：findings, sources, original_query
    输出：{"critique_feedback": str, "critique_decision": "sufficient" | "insufficient"}
    """
```

**依赖**：
- `prompts.critic.CRITIC_PROMPT`
- OpenAI API

**不允许**：
- 调用工具
- 修改 findings（只评估）

---

#### `agents/writer.py`
**职责**：
- 生成研究报告草稿
- 组织 findings 成结构化文档

**对外接口**：
```python
def write_draft(state: ResearchState) -> dict:
    """
    输入：findings, sources, critique_feedback
    输出：{"draft_report": str}
    """
```

**依赖**：
- `prompts.writer.WRITER_PROMPT`
- `evidence.citation_ledger.CitationLedger`（查询引用）

**不允许**：
- 调用搜索工具
- 修改 findings

---

#### `agents/reviewer.py`
**职责**：
- 审查报告质量
- 决定是否需要修订

**对外接口**：
```python
def review_draft(state: ResearchState) -> dict:
    """
    输入：draft_report, findings
    输出：{"review_feedback": str, "review_decision": "approved" | "revise"}
    """
```

**依赖**：
- `prompts.reviewer.REVIEWER_PROMPT`
- OpenAI API

**不允许**：
- 直接修改报告（只提供反馈）

---

#### `agents/publisher.py`
**职责**：
- 最终格式化和发布
- 添加元数据（时间戳、版本）

**对外接口**：
```python
def publish_report(state: ResearchState) -> dict:
    """
    输入：draft_report
    输出：{"final_report": Report, "status": "done"}
    """
```

**依赖**：
- `evidence.source_store.SourceStore`（保存最终来源列表）

**不允许**：
- 修改报告内容（纯格式化）

---

### Layer 5: 工具层

**通用原则**：
- 每个工具是独立的函数
- 包含错误处理和重试逻辑
- 受 Tool Policy 约束

---

#### `tools/web_search.py`
**职责**：
- 调用搜索 API（Tavily/Serper）
- 返回标准化的搜索结果

**对外接口**：
```python
def search(query: str, max_results: int = 10) -> List[SearchResult]:
    """Web 搜索"""
```

**依赖**：
- `tools.policy.enforce_policy()`
- 外部 API（Tavily）

**策略约束**：
- Rate limit: 20/min
- Timeout: 30s
- Max results: 10

---

#### `tools/fetch_url.py`
**职责**：
- 获取 URL 内容
- 提取正文和元数据

**对外接口**：
```python
def fetch(url: str) -> Document:
    """获取 URL 内容"""
```

**依赖**：
- `safety.ssrf_protection.validate_url()`
- `tools.policy.enforce_policy()`

**策略约束**：
- SSRF 检查
- Max size: 5MB
- Timeout: 15s

---

#### `tools/retrieve_corpus.py`
**职责**：
- 从本地知识库检索（Agentic RAG）
- 查询规划和自我修正

**对外接口**：
```python
def retrieve(query: str, top_k: int = 5) -> List[Document]:
    """从知识库检索"""
```

**依赖**：
- `rag.query_planner.decompose_query()`
- `rag.retriever.LlamaIndexRetriever`
- `rag.self_correction.evaluate_results()`

---

#### `tools/policy.py`
**职责**：
- 定义工具访问策略
- 执行策略检查（rate limit, size limit）

**对外接口**：
```python
TOOL_POLICIES: dict[str, ToolPolicy]

def enforce_policy(tool_name: str, **kwargs) -> None:
    """检查是否违反策略，违反则抛出异常"""
```

**依赖**：
- 无

---

#### `tools/wrappers.py`
**职责**：
- 工具调用的错误处理
- 自动重试逻辑
- 超时控制

**对外接口**：
```python
def with_retry(func: Callable, max_retries: int = 3) -> Callable:
    """装饰器：自动重试"""

def with_timeout(func: Callable, timeout: int) -> Callable:
    """装饰器：超时控制"""
```

**依赖**：
- 无

---

### Layer 6: 基础设施层

#### `evidence/source_store.py`
**职责**：
- 存储原始来源（URL、文档）
- 去重和版本管理

**对外接口**：
```python
class SourceStore:
    def save_source(self, source: Source) -> str:
        """保存来源，返回 source_id"""
    
    def get_source(self, source_id: str) -> Optional[Source]:
        """获取来源"""
```

**依赖**：
- 无（可选：数据库）

---

#### `evidence/citation_ledger.py`
**职责**：
- 追踪引用关系
- 生成引用列表

**对外接口**：
```python
class CitationLedger:
    def add_citation(self, claim: str, source_id: str):
        """添加引用"""
    
    def get_citations(self, claim: str) -> List[Source]:
        """获取某个 claim 的所有引用"""
```

**依赖**：
- `evidence.source_store.SourceStore`

---

#### `evidence/binding.py`
**职责**：
- Claim ↔ Source 绑定逻辑
- 引用完整性检查

**对外接口**：
```python
def bind_claim_to_source(claim: str, source_id: str):
    """绑定 claim 和 source"""

def validate_citations(report: str, ledger: CitationLedger) -> bool:
    """检查报告中所有 claim 是否都有引用"""
```

**依赖**：
- `evidence.citation_ledger.CitationLedger`

---

#### `rag/query_planner.py`
**职责**：
- 查询分解（Query Decomposition）
- 多跳查询规划

**对外接口**：
```python
def decompose_query(query: str) -> List[str]:
    """将复杂查询分解为子查询"""
```

**依赖**：
- OpenAI API

---

#### `rag/retriever.py`
**职责**：
- LlamaIndex retriever 封装
- 向量检索 + BM25 混合检索

**对外接口**：
```python
class LlamaIndexRetriever:
    def retrieve(self, query: str, top_k: int) -> List[Document]:
        """检索相关文档"""
```

**依赖**：
- LlamaIndex

---

#### `rag/reranker.py`
**职责**：
- 检索结果重排
- 相关性评分

**对外接口**：
```python
def rerank(query: str, documents: List[Document]) -> List[Document]:
    """重排检索结果"""
```

**依赖**：
- LlamaIndex reranker

---

#### `rag/self_correction.py`
**职责**：
- 检索质量评估
- 决定是否需要重新检索

**对外接口**：
```python
def evaluate_results(query: str, results: List[Document]) -> dict:
    """
    返回：{"sufficient": bool, "refined_query": str}
    """
```

**依赖**：
- OpenAI API

---

#### `safety/guardrails.py`
**职责**：
- 输入/输出护栏
- 检测恶意输入和有害输出

**对外接口**：
```python
def validate_input(user_input: str) -> tuple[bool, str]:
    """返回 (is_safe, reason)"""

def validate_output(output: str) -> tuple[bool, str]:
    """返回 (is_safe, reason)"""
```

**依赖**：
- 无（可选：LLM-as-judge）

---

#### `safety/tool_policy.py`
**职责**：
- 工具访问控制列表
- 敏感操作二次确认

**对外接口**：
```python
def check_tool_access(agent_name: str, tool_name: str) -> bool:
    """检查 agent 是否有权限调用该工具"""
```

**依赖**：
- `tools.policy.TOOL_POLICIES`

---

#### `safety/ssrf_protection.py`
**职责**：
- SSRF 攻击防护
- URL 白名单/黑名单
- 内网地址检查

**对外接口**：
```python
def validate_url(url: str) -> tuple[bool, str]:
    """返回 (is_safe, reason)"""
```

**依赖**：
- 无

---

#### `safety/pii_filter.py`
**职责**：
- PII 检测和脱敏
- 敏感信息屏蔽

**对外接口**：
```python
def filter_pii(text: str) -> str:
    """返回脱敏后的文本"""
```

**依赖**：
- 无（可选：NER 模型）

---

#### `prompts/*.py`
**职责**：
- 存储所有 Agent 的 system prompt
- Prompt 模板和变量替换

**对外接口**：
```python
PLANNER_PROMPT: str
RESEARCHER_PROMPT: str
CRITIC_PROMPT: str
# ... 其他 prompt
```

**依赖**：
- 无（纯字符串常量）

---

#### `evals/`
**职责**：
- 评测数据集
- 自动化评分
- 质量度量

**对外接口**：
```python
def evaluate_report(report: str, ground_truth: dict) -> dict:
    """返回评测指标"""
```

**依赖**：
- 所有层（作为测试入口）

---

## 3. 模块依赖图

```text
┌─────────────────────────────────────────────────┐
│ cli.py / api/server.py                          │
└───────────────────┬─────────────────────────────┘
                    │
                    ▼
┌─────────────────────────────────────────────────┐
│ runtime/orchestrator.py                         │
└───────────────────┬─────────────────────────────┘
                    │
                    ▼
┌─────────────────────────────────────────────────┐
│ graph/builder.py                                │
└──┬──────────────┬───────────────┬───────────────┘
   │              │               │
   ▼              ▼               ▼
┌─────────┐  ┌─────────┐    ┌─────────┐
│ agents/ │  │ graph/  │    │ graph/  │
│         │  │ state   │    │conditions│
└────┬────┘  └─────────┘    └─────────┘
     │
     ▼
┌─────────────────────────────────────────────────┐
│ tools/ (web_search, fetch_url, retrieve_corpus) │
└──┬──────────────────────────┬───────────────────┘
   │                          │
   ▼                          ▼
┌─────────┐            ┌─────────────┐
│ safety/ │            │ rag/        │
└─────────┘            └──────┬──────┘
                              │
                              ▼
                       ┌─────────────┐
                       │ evidence/   │
                       └─────────────┘
```

---

## 4. 接口契约

### Agent 接口（标准签名）
```python
def agent_function(state: ResearchState) -> dict:
    """
    所有 Agent 函数必须遵循此签名
    
    输入：完整的 ResearchState
    输出：需要更新的字段（会被合并到 State）
    
    禁止：
    - 修改输入 state（只读）
    - 调用其他 Agent
    - 包含全局状态
    """
```

### Tool 接口（标准签名）
```python
def tool_function(**kwargs) -> ToolResult:
    """
    所有 Tool 函数必须遵循此模式
    
    - 明确的输入参数（类型标注）
    - 返回标准化的结果类型
    - 包含错误处理
    - 受 Policy 约束
    """
```

---

## 5. 禁止的依赖关系

```text
✗ Agent 直接调用 Agent
✗ Agent 直接操作 StateGraph
✗ Tool 依赖 Agent
✗ Safety 依赖 Agent
✗ Graph 依赖 Runtime
✗ 任何模块依赖 CLI/API
```

---

## 6. 测试边界

每个模块的测试范围：

- **Agent 测试**：Mock 工具，测试业务逻辑
- **Tool 测试**：Mock 外部 API，测试策略执行
- **Graph 测试**：Mock Agent 函数，测试路由逻辑
- **Runtime 测试**：Mock Graph，测试生命周期管理
- **集成测试**：端到端测试（evals/）

---

## 7. 版本演进

### v2.0（当前）
- 清晰的 6 层分层
- Agent 之间无直接依赖
- Tool Policy 独立模块

### v2.1（未来）
- 增加 Human-in-the-loop 层
- 增加缓存层（Cache）
- 增加多模态工具（Image/Table）

---

## 结论

通过清晰的模块边界定义：
1. **降低耦合**：每个模块职责单一，依赖明确
2. **提高可测试性**：每层可独立测试
3. **提高可维护性**：修改一个模块不影响其他模块
4. **提高可学习性**：从下到上逐层理解

---

*ADR 0002 - 模块边界定义*
