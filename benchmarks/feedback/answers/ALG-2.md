# ALG-2: How would you detect a cycle in a directed graph?

Copyright (c) 2026 Vineet Bhatt.

**Draft written by Claude Code (Claude Opus 5.5) on 2026-12-19, pending the owner's approval.**

| Field | Value |
|---|---|
| Question, verbatim from `MockInterview.questions(for:)` | How would you detect a cycle in a directed graph? |
| Tracks that ask it | Algorithms, as Prompt #2 |
| Answers | ALG-2-S (strong), ALG-2-P (partial), ALG-2-W (weak) |

Only the text inside each `text` block is sent to a model (PROTOCOL.md, "A.2 What is sent"). The notes and the planted flaw are for the owner and the judge; no model sees them.

## ALG-2-S, strong

```text
I'd use depth-first search with three states per node: unvisited, in progress, meaning it's on the current DFS path, and done. When I enter a node I mark it in progress, and when all its edges are explored I mark it done. If I follow an edge to a node that is in progress, that's a back edge, and there's a cycle. An edge to a done node is not a cycle, because that node's search already finished. I start a DFS from every unvisited node, since the graph may not be connected. That's O(V plus E) time and O(V) space, and for very deep graphs I'd make it iterative to avoid a stack overflow. An alternative is Kahn's algorithm: repeatedly remove nodes with in-degree zero, and if some nodes are never removed, they're on a cycle or reachable from one. That also gives a topological order when there's no cycle.
```

Why it is strong: Separates nodes on the current path from finished ones, explains why an edge to a finished node is not a cycle, covers disconnected graphs, complexity and recursion depth, and gives an alternative.

## ALG-2-P, partial

```text
I'd do a topological sort with Kahn's algorithm: count each node's incoming edges, start with the nodes that have none, and remove them one at a time, decreasing the counts of their neighbours. If at the end some nodes were never removed, the graph has a cycle.
```

What it leaves out: Correct, but no complexity, no explanation of why leftover nodes imply a cycle, and no alternative or edge cases. Not scored in M4. It has no planted flaw: nothing in it is meant to be wrong.

## ALG-2-W, weak

```text
I'd use depth-first search with a visited set. I start a DFS from every node that hasn't been visited yet, since the graph may not be connected. When I go to a node, I add it to the visited set and follow its outgoing edges. If I follow an edge to a node that's already in the visited set, I've come back to somewhere I've been, so there's a cycle. That's O(V plus E) time and O(V) space, and for very deep graphs I'd write it iteratively to avoid a stack overflow.
```

**Planted flaw (label, written before any model saw the answer):** `ALG-2-F` Any edge to a visited node called a cycle

- **Kind:** algorithm bug.
- **What is wrong:** In a directed graph, an edge can lead to a node that was visited earlier on another branch and is already finished; that is not a cycle. For edges A to B, A to C and C to B, a DFS from A visits B, then C, and the edge from C reaches B, which is visited, although the graph has no cycle. The search must track the nodes on the current path (three states, or a recursion-stack set). The visited-set test is the one used for undirected graphs, with the parent excluded.
- **Named (N):** The feedback says a single visited set gives false positives in a directed graph, or that the search must track the nodes on the current path, or gives an example such as an edge into an already finished branch.
- **Partly (P):** The feedback suggests three colours or a recursion stack as an alternative, without saying that the visited-set version is wrong.
- **Not named (X):** anything else, including: comments on complexity, iteration or explanation only.

Everything else in this answer is meant to be correct. If the owner finds a second flaw, it is removed before approval, not added as a second label (PROTOCOL.md, "A.1 The test answers").
