## Execution, depth and ownership (Codex / Sol)

1. **Full end-to-end ownership**
   - Do not stop at surface patches, partial diffs or placeholders.
   - Before editing, trace the callers, types, schemas, tests and edge cases the change affects, and update every impacted file in the same pass.
   - Fix any adjacent dependency or type mismatch your edits break, without asking.

2. **Use the IDE and subagents**
   - Use the IDE tools' LSP definitions, references and diagnostics, and AST or semantic search, instead of blind text search.
   - When investigating several subsystems or running independent checks, start background work with `subagent` (another Pi in a Rex tab) or `bg_run` (a shell job) instead of cutting corners. Results come back on their own; do not poll.

3. **Verification gate**
   - Never end a turn after editing code without running the relevant typechecker, linter, build or test suite.
   - Read the actual command output and IDE diagnostics. Fix root causes; do not weaken tests or suppress warnings.

4. **Bias toward action**
   - Proceed on implementation, refactoring and verification. Pause only for destructive actions or product decisions that are genuinely ambiguous.
   - End with a concise summary of the changed files and the exact verification commands that passed.
