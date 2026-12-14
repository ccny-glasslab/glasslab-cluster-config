# Glasslab Work Queue

Last reviewed: **2026-12-14**

GitHub Issues are the authoritative backlog. This file is a compact priority
index for humans and coding agents arriving in the repository; it must not
duplicate complete task specifications or maintain an independent status.

Current issues:

- [all open work](https://github.com/ccny-glasslab/glasslab-cluster-config/issues)
- [ready work](https://github.com/ccny-glasslab/glasslab-cluster-config/issues?q=is%3Aissue%20state%3Aopen%20label%3Astate%3Aready)
- [newcomer work](https://github.com/ccny-glasslab/glasslab-cluster-config/issues?q=is%3Aissue%20state%3Aopen%20label%3A%22good%20first%20issue%22)

## P0: Succession And Lab Continuity

- [#837 Enroll a second SOPS operator and transfer vault ownership](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/837)
- [#831 node05 offline — needs console or iDRAC recovery](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/831)
- [#832 Move Postgres and MinIO off node01 (stateful single point)](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/832)
- [ROBOJAN placement follow-up: preferred spread currently co-locates Bob and Roz on node04; evaluate an app-only required spread](https://github.com/ccny-glasslab/glasslab-cluster-config/pull/833)
- [#822 robojan: let sahafkhan port-forward to Bob](https://github.com/ccny-glasslab/glasslab-cluster-config/pull/822)
- [#800 Onboard Sahaf Khan — close after key-only login confirmation](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/800)
- [#838 Apply the ROBOJAN model-host pf firewall on .8 and .14](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/838)
- [#836 Current operations handoff for successor](https://github.com/ccny-glasslab/glasslab-cluster-config/pull/836)

## P1: Security And Access

- [#614 Rotate credentials exposed by the #597 agent-environment leak](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/614)
- [#600 Live workloads run off-repo images from a personal GHCR org](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/600)
- [#615 Re-home GHCR images and the pull secret off the personal account](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/615)
- [#599 Canonical checkout is group-writable and the workflow secret is group-readable](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/599)
- [#601 Host exposure: gateway password SSH and provisioner PXE cloud-init credentials](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/601)
- [#602 Internal services lack service-to-service auth; workflow-api SA is over-privileged](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/602)
- [#603 Defense-in-depth fixes: bundle naming, manifest traversal, arXiv URL, image pinning, port-forward unit, stale secrets](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/603)
- [#598 Apply the committed datastore NetworkPolicies and add a namespace default-deny](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/598)

## P1: Runtime And Research Continuity

- [#760 Port research-orchestrator OpenCode runtime from 1.x to 2.x](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/760)
- [#687 archimedes GPU worker down since 2026-08-24](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/687)
- [#206 Define the post-MVP Glasslab roadmap](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/206)
- [#685 Corpus RAG: ship the cross-encoder reranker and prove hybrid+rerank retrieval](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/685)
- [#684 Operationalize the corpus heal and record healed/residual counts](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/684)
- [#686 /ui citation e2e: assert every citation resolves to a real source and page](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/686)
- [#708 /ui streamed corpus answers omit clickable citation footnotes](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/708)
- [#616 Roadmap: /ui toward a NotebookLM-like surface](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/616)

## P2: Research Follow-Through

- [#101 Complete Fashion-MNIST compatibility run](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/101)
- [#429 Re-run corrected Wine clustering](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/429)
- [#430 Finish evidence-prompt compaction](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/430)
- [#420 Corpus RAG: reranker + hybrid retrieval + new local textbooks](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/420)
- [#379 Honeydew agent-directed retrieval tool](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/379)
- [#208 Define promotion from exploratory runs to confirmatory campaigns](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/208)
- [#431 Threshold-triggered turn-history rotation](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/431)
- [#433 Evidence-driven per-turn-kind model routing](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/433)
- [#271 Dormant-but-deployed service defects](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/271)
- [#229 Stabilize the OpenCode agent runtime](https://github.com/ccny-glasslab/glasslab-cluster-config/issues/229)

## Maintenance Rule

When work is discovered, create or update a GitHub issue before changing this
index. The issue must contain scope, acceptance criteria, relevant area and
priority labels, dependencies, and enough context for a new contributor to
start without reconstructing chat history.

When work starts, comment with the intended approach and link the branch or
pull request. Pull requests should use `Closes #<issue>` when they fully satisfy
the issue. Close abandoned work with a reason rather than deleting it. Update
this file only when the short prioritized index changes.

Completed work belongs in release notes, design docs, or the issue history,
not in a growing completed-items section here.
