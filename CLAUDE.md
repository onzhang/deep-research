# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Deep Research Agent v2 is a production-grade research agent built from scratch using **LangGraph + OpenAI + LlamaIndex**. The project emphasizes learning through modular construction—each module includes code, tests, learning notes, and documentation.

**Key Architecture Decision**: Originally planned with OpenAI Agents SDK, the project switched to LangGraph after architecture research (see `docs/decisions/0003-tech-stack-migration.md`). LangGraph's StateGraph provides native support for iterative loops, conditional branching, and state persistence—critical for research workflows.

## Core Architecture

### 6-Layer Architecture

```
Layer 1: Entry (CLI/API) → commands, HTTP endpoints
Layer 2: Runtime → session management, lifecycle, events
Layer 3: Orchestration (LangGraph StateGraph) → workflow definition
Layer 4: Agents → 6 agents implementing research logic
Layer 5: Tools → web_search, fetch_url, retrieve_corpus (with policies)
Layer 6: Infrastructure → Evidence, RAG, Safety
```

**Dependency rule**: Top-down only. Lower layers never depend on upper layers. Same-layer modules communicate through interfaces.

### StateGraph Workflow

The research flow is an iterative loop, not a linear pipeline:

```
Planner → Researcher ⇄ Critic → Writer ⇄ Reviewer → Publisher
          (research loop)      (revision loop)
```

- **Planner**: Decomposes query into sub-questions
- **Researcher**: Parallel execution with `asyncio.gather`
- **Critic**: Evaluates quality (Reflection pattern); insufficient → loop back
- **Writer**: Generates report draft
- **Reviewer**: Quality gate; needs revision → loop back
- **Publisher**: Final formatting

### Agent Interface Contract

All agents must follow this signature:

```python
def agent_function(state: ResearchState) -> dict:
    """
    Input: Complete ResearchState (read-only)
    Output: Fields to update (merged into state)
    
    Prohibited:
    - Mutating input state
    - Calling other agents directly
    - Using global state
    """
```

Agents communicate only through StateGraph, never directly.

### ResearchState Structure

The shared state passed through the entire graph:

```python
class ResearchState(TypedDict):
    original_query: str
    sub_questions: List[str]
    findings: Annotated[List[Finding], operator.add]  # accumulate
    sources: Annotated[List[Source], operator.add]
    iterations: int
    max_iterations: int
    status: str  # "planning" | "researching" | "critiquing" | ...
    critique_feedback: str
    draft_report: str
```

## Development Commands

### Environment Setup

```bash
# Create virtual environment
python3.10 -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate

# Install dependencies
pip install -e ".[dev]"

# Configure environment
cp .env.example .env
# Edit .env to add OPENAI_API_KEY
```

### Testing

```bash
# Run all tests
pytest

# Run specific module
pytest tests/test_planner.py

# Run with verbose output
pytest -v

# Run with coverage
pytest --cov=src/deep_research_v2
```

### Code Quality

```bash
# Check code style
ruff check src/

# Format code
ruff format src/

# Check specific file
ruff check src/deep_research_v2/agents/planner.py
```

### Running Research

```bash
# CLI mode
deep-research-v2 "What are the latest trends in AI agents?"

# Python API
python -c "
from deep_research_v2 import ResearchOrchestrator
orchestrator = ResearchOrchestrator()
report = orchestrator.run('Your question here')
print(report)
"
```

## Module Boundaries

Detailed boundaries defined in `docs/decisions/0002-module-boundaries.md`. Key principles:

### What Each Layer Should NOT Do

**Agents**:
- ✗ Call other agents directly
- ✗ Manipulate StateGraph
- ✗ Use global state

**Tools**:
- ✗ Depend on agents
- ✗ Contain business logic
- Must be constrained by Tool Policy

**Graph (StateGraph)**:
- ✗ Implement agent logic (only reference)
- ✗ Depend on Runtime
- Only defines workflow structure

**Safety/Evidence/RAG**:
- ✗ Depend on agents or graph
- Provide horizontal capabilities

### Prohibited Dependencies

```
✗ Agent → Agent
✗ Agent → StateGraph
✗ Tool → Agent
✗ Graph → Runtime
✗ Anything → CLI/API
```

## Key Design Patterns

### 1. Agentic RAG (tools/retrieve_corpus.py)

Not traditional "embed → retrieve → generate". Instead:

1. **Query Planning**: Decompose complex queries
2. **Parallel Retrieval**: Multiple sub-queries
3. **Self-Correction**: Evaluate sufficiency, refine if needed

### 2. Reflection Loop (agents/critic.py)

Generate → Critique → Refine cycle. The Critic agent evaluates:
- Source sufficiency
- Information completeness
- Viewpoint balance
- Timeliness

Returns `sufficient` or `insufficient`. If insufficient, StateGraph routes back to Researcher.

### 3. Tool Policy (tools/policy.py)

Security constraints enforced before tool execution:

```python
TOOL_POLICIES = {
    "web_search": {
        "rate_limit": "20/min",
        "max_results": 10,
        "timeout": 30
    },
    "fetch_url": {
        "allowed_schemes": ["http", "https"],
        "blocked_ips": ["127.0.0.0/8"],  # SSRF protection
        "max_size_mb": 5
    }
}
```

## Documentation Structure

- `architecture.md`: Complete architecture v2.0
- `docs/decisions/`: ADRs (Architecture Decision Records)
  - `0000-isolated-workspace.md`: Project isolation
  - `0001-framework-selection.md`: Initial framework choice (superseded)
  - `0002-module-boundaries.md`: Detailed module contracts
  - `0003-tech-stack-migration.md`: OpenAI Agents SDK → LangGraph
- `docs/learning/`: Learning notes for each module
- `docs/research/`: Architecture research reports

## Current Status

**Module 0 Complete** ✅ (Architecture design and boundaries)

**Next: Module 1** (ResearchState + StateGraph implementation)

All modules follow this delivery pattern:
- Code implementation
- Unit tests
- Learning notes in `docs/learning/`
- Running examples

## Technology Stack

| Component | Library | Purpose |
|-----------|---------|---------|
| Orchestration | LangGraph >=0.2.0 | StateGraph, loops, persistence |
| LLM | OpenAI >=1.0.0 | GPT-4o, GPT-4o-mini |
| RAG | LlamaIndex >=0.12.0 | Agentic RAG, indexing |
| LangChain Core | langchain-core >=0.3.0 | Base types (Document, Message) |
| OpenAI Integration | langchain-openai >=0.2.0 | ChatOpenAI wrapper |

## Important Constraints

### What NOT to Build

From `architecture.md` section 8:

```
✗ Vector database (LlamaIndex optional, not mandatory)
✗ Real-time streaming (batch first, streaming in v2.1)
✗ Multi-tenancy (single-user priority)
✗ Complex agent hierarchy (flat 6-agent team)
```

### Principles

From project root docs:

```
从 0 开始            - No legacy code migration
逐层可学习          - Every module has learning notes
生产级质量          - Tests, security, observability
模块边界清晰        - Single responsibility, clear interfaces
证据可追溯          - Every claim has source binding
```

## Testing Strategy

Each layer has isolated test scope (see `docs/decisions/0002-module-boundaries.md` section 6):

- **Agent tests**: Mock tools, test business logic
- **Tool tests**: Mock external APIs, test policy enforcement
- **Graph tests**: Mock agent functions, test routing
- **Runtime tests**: Mock Graph, test lifecycle
- **Integration tests**: End-to-end in `evals/`

## Reference Materials

- `docs/research/agent-architecture-research.md`: 10-task architecture research (2026-06-05)
- External references:
  - [GPT-Researcher](https://github.com/assafelovic/gpt-researcher)
  - [Anthropic: Building Effective Agents](https://www.anthropic.com/engineering/building-effective-agents)
  - [LangGraph Documentation](https://docs.langchain.com/oss/python/langgraph/)
