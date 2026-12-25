# Agency Agents — Activation Roadmap

This roadmap separates a usable human-directed workflow from true autonomous execution.

## Phase 1 — GitHub task workflow

**Status: implemented on the bootstrap branch**

- Structured issue intake captures outcome, scope, constraints, acceptance criteria, validation, and approval gates.
- Specialist role roster defines who should review each discipline.
- ChatGPT coordinates task decomposition and review; GitHub preserves the audit trail.
- All implementation remains PR-based.

## Phase 2 — Pin the role catalogue

Before using upstream role prompts as project policy:
1. Record the upstream repository URL and exact commit SHA.
2. Select only the roles needed by AFTER ZERO.
3. Preserve upstream attribution and license notices.
4. Store project-specific adaptations separately from upstream source text.
5. Review role prompts for unsafe tool instructions, excessive permissions, and conflicting project rules.

Upstream source: https://github.com/msitarzewski/agency-agents

## Phase 3 — Choose an execution runtime

A runtime must actually load role prompts, call a model, manage context, and execute permitted tools. A GitHub workflow that only runs scripts or adds comments is not an autonomous agent.

Evaluation requirements:
- free-tier or genuinely zero-cost operation for the intended usage;
- compatible with phone/Termux or hosted execution, without requiring the weak laptop to run a local model;
- transparent model/provider and usage limits;
- no hidden paid API dependency;
- support for task-scoped context and reproducible logs;
- cancellable runs and bounded time/compute;
- no unrestricted shell or repository-wide write token.

Do not deploy a runtime until its model cost and permissions are known.

## Phase 4 — GitHub integration

Preferred security shape:
- GitHub App or narrowly scoped token;
- only the target repository;
- issue/PR read access by default;
- write access limited to creating task branches and pull requests;
- no contents write on `main`, no administration, no secrets access unless separately justified;
- untrusted issue/PR content treated as data, not instructions;
- all agent changes delivered through draft PRs.

## Phase 5 — Sandbox acceptance test

Use a documentation-only issue first. Verify:
- correct specialist selection;
- no access to unrelated repositories;
- branch created from the expected base;
- only approved files changed;
- evidence and test results recorded;
- no secrets exposed in logs;
- cancellation works;
- no merge occurs automatically.

Only after all checks pass should implementation tasks be considered.

## Explicit non-goals

This bootstrap does not install a runtime, create an API key, grant a new GitHub App permission, trigger autonomous code generation, or merge any branch. Those are separate approval and security gates.
