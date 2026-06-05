# Deep Research Agent v2

> 基于 LangGraph + OpenAI 构建的生产级深度研究 Agent

---

## 技术栈

```text
LangGraph
  StateGraph、状态管理、循环控制、持久化、条件路由

OpenAI API
  GPT-4o/GPT-4o-mini、function calling、streaming

LlamaIndex
  Agentic RAG、文档索引、查询规划、检索优化

项目自有模块
  6-Agent 团队、Reflection 循环、Evidence Layer、Tool Policy、Eval
```

**技术栈变更说明**：基于 2026-06-05 架构调研，从 OpenAI Agents SDK 切换到 LangGraph，原因详见 `architecture.md` 第 2.1 节。

---

## 架构模式

```text
Coordinator-Worker      - Planner 分解任务，Researchers 并行执行
Reflection Loop         - Critic 评估质量，不足则重新研究
Evaluator-Optimizer     - Writer 生成草稿，Reviewer 审查修订
Agentic RAG             - 查询规划 + 检索评估 + 自我修正
```

核心设计参考：
- Anthropic "Building Effective Agents"
- GPT-Researcher 开源实现
- LangGraph StateGraph 模式

---

## 学习路线（重构后）

v2 的目标是构建一个**逐层可学习**的生产级系统：

```text
Module 0: 项目地图和架构设计 ✅
Module 1: ResearchState 和 StateGraph 基座
Module 2: Planner + Researcher 核心循环
Module 3: Tool Layer + Tool Policy
Module 4: Agentic RAG (LlamaIndex)
Module 5: Reflection (Critic Agent)
Module 6: Writer + Reviewer
Module 7: Evidence & Citation Layer
Module 8: Safety (Guardrails + SSRF)
Module 9: Eval 和质量度量
Module 10: Runtime 和 Persistence
Module 11: API 和 CLI
```

每完成一个模块，同时交付：
```text
✓ 代码实现
✓ 单元测试
✓ 学习笔记（docs/learning/）
✓ 运行示例
```

---

## 模块边界

详细的模块职责和依赖关系见 `docs/decisions/0002-module-boundaries.md`。

### 核心分层

```text
Layer 1: 接入层（CLI / API）
  ↓ 调用
Layer 2: 运行时（Runtime Orchestrator）
  ↓ 调用
Layer 3: 编排层（LangGraph StateGraph）
  ↓ 调用
Layer 4: Agent 层（6 个 Agent）
  ↓ 调用
Layer 5: 工具层（Tools + Policy）
  ↓ 调用
Layer 6: 基础设施（Evidence / RAG / Safety）
```

### 依赖原则

```text
✓ 上层可以依赖下层
✗ 下层不能依赖上层
✗ 同层之间避免循环依赖
✓ 通过接口/协议解耦
```

---

## 快速开始

### 1. 环境设置

```bash
# 创建虚拟环境
python3.10 -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate

# 安装依赖
pip install -e ".[dev]"

# 配置环境变量
cp .env.example .env
# 编辑 .env，填入 OPENAI_API_KEY
```

### 2. 运行测试

```bash
# 运行所有测试
pytest

# 运行特定模块测试
pytest tests/test_planner.py

# 代码检查
ruff check src/
ruff format src/
```

### 3. 运行研究任务

```bash
# CLI 方式
deep-research-v2 "What are the latest trends in AI agents?"

# Python 方式
from deep_research_v2 import ResearchOrchestrator

orchestrator = ResearchOrchestrator()
report = orchestrator.run("What are the latest trends in AI agents?")
print(report)
```

---

## 当前状态

**Module 0 已完成** ✅
- 架构设计文档（architecture.md）
- 模块边界定义（docs/decisions/0002-module-boundaries.md）
- 目录结构初始化
- 技术栈选型和 ADR

**下一步：Module 1**
- 实现 `ResearchState` 数据结构
- 构建基础 StateGraph
- 编写 Planner Agent 原型
- 完成第一个端到端测试

---

## 参考资源

### 架构调研
- [Agent 架构调研报告](docs/research/agent-architecture-research.md)
- [搜索任务清单](docs/research/search-tasks.md)

### 学习笔记
- [00-项目地图](docs/learning/00-project-map.md)

### 架构决策记录
- [ADR 0000: 独立工作区](docs/decisions/0000-isolated-workspace.md)
- [ADR 0001: 框架选择](docs/decisions/0001-framework-selection.md)
- [ADR 0002: 模块边界](docs/decisions/0002-module-boundaries.md)

### 外部参考
- [GPT-Researcher](https://github.com/assafelovic/gpt-researcher)
- [LangGraph Documentation](https://docs.langchain.com/oss/python/langgraph/)
- [Anthropic: Building Effective Agents](https://www.anthropic.com/engineering/building-effective-agents)

---

## 项目原则

```text
从 0 开始              - 不迁移旧项目代码
逐层可学习            - 每个模块都有配套学习笔记
生产级质量            - 测试、安全、可观测性
模块边界清晰          - 单一职责、接口明确
证据可追溯            - 每个 claim 都有 source
```

---

## 许可证

MIT
