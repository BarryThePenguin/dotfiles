# Where artifacts live and how they age

Filing, finding or judging a document starts here. Each family has one home, one
way of aging and one way of being cited. A repository's own index and checks own
the schema; this page owns the vocabulary.

## Filing

1. **Name the family** from the table below.
2. **Test the placement** against the one question in the next section.
3. **Write it at that home**, with the header its family asks for.

Done when the artifact is at a family's home, carries that family's header, and
is named by that repository's index.

## Placement

> Would a session in another repository use this, and would it still be true there?

- **Yes** — the journal. A fact about a product, a protocol or a pattern is true
  anywhere, so it is worth another repository's attention.
- **True only of this repository** — the repository that owns the thing it
  describes. A fact about this cluster, this configuration or these credentials
  travels to nowhere else.
- **A rule that must bind every repository** — a standard.

## The seven families

| Family          | Home                   | Aging       |
| --------------- | ---------------------- | ----------- |
| decision record | `docs/adr/`            | append-only |
| investigation   | `docs/investigations/` | append-only |
| incident record | `docs/incidents/`      | append-only |
| knowledge note  | the journal            | append-only |
| runbook         | `docs/runbooks/`       | living      |
| guide           | the repository         | living      |
| standard        | `~/.config/agents/`    | living      |

Plus **spec**, which is not a corpus document: it lives in the issue tracker,
the tracker owns its state, and it leaves git.

### decision record

A choice this repository must live with, and the reasoning that made it. Home
`docs/adr/`, numbered `NNNN` and frozen on acceptance. Header: `Status: accepted`
or `Status: superseded` naming the successor (full replacement only); a partial
replacement stays `accepted` with `Amended by:` and a dated amendment.
Cross-ADR lineage (`Amends:` ↔ `Amended by:`, `Supersedes:` ↔ `Superseded by:`)
is reciprocal. Append-only: an amendment is appended as a dated section and
named in the header, and the original wording stays as written. A decision not
yet accepted is a spec; the record begins at `accepted`.

### investigation

A dated answer to a question, carrying the evidence that answered it. Filename
`YYYY-MM-DD-<slug>.md`; the date is the artifact's identity, not decoration. An
**evidence log** is an investigation whose entries date themselves. Append-only:
a later finding is appended, never folded into the earlier text. When something
overtakes it, the header records reciprocal lineage (`supersedes:` ↔
`superseded_by:`, `refutes:` ↔ `refuted_by:`) naming the other artifact; the
record of being wrong survives, because that is what a later session needs.
`reviewed:` lines are optional appended coverage facts.

### incident record

What broke, why it broke, and what would have caught it earlier. Home
`docs/incidents/`, filename `YYYY-MM-DD-<slug>.md`. Header: `status`, `started`,
`reviewed`. The repository's check owns the allowed status values and the review
window — read it there rather than from memory. Append-only, except that
`reviewed` is bumped whenever a session re-confirms the record still applies.

### knowledge note

What another repository would need and this one would not. Home: the journal.
Identity is the filename `YYYY-MM-DD-<slug>.md`, frozen at publication: a title
edit changes only the H1, never the filename.

No publication state exists (`published`, `draft`): a note earns admission by
existing in the journal. Its header carries:

- **`reviewed: <YYYY-MM-DD> by <who> — <what was scrutinised>`** — zero or more,
  appended; the last is current. A review covers the note as it stood; later
  additions fall outside it.
- **Lineage**, list-valued, reciprocal and written at both ends:
  `supersedes:` / `superseded_by:` and `refutes:` / `refuted_by:`. Superseded
  means a better answer replaced this; refuted means this was wrong and the
  record of the error is the point.
- **`derived_from:`** when the note came from repository work — the artifact
  addresses it grew out of, or a bare repo name when no artifact exists. Notes
  written directly in the journal carry none.

Status is **derived, never stored**: no `reviewed` line → unreviewed;
`superseded_by` → superseded; `refuted_by` → refuted; `withdrawn` → withdrawn;
otherwise current. A note is citable on existence; review is coverage, not a
gate. Append-only is enforced per push: every removed or altered non-header line
fails the check, while the H1 and header stay mutable.

The H1 carries the terminal state for search that reads no frontmatter:
`# [SUPERSEDED] <Title>`, `# [REFUTED] <Title>` or `# [WITHDRAWN] <Title>`
exactly when the matching `superseded_by:`, `refuted_by:` or `withdrawn:` header
line is present; a current note has no marker and `reviewed` never appears in
the title. The marker is the state word only — no date or successor — and is a
required check against the header, which stays the single source of truth.
Partial supersession still uses `[SUPERSEDED]`, with the delta in the header or
blockquote prose. Flagging edits only the H1: filename and address stay
unchanged, and `index:watch` / `index:refresh` carry the title to the index. No
body banner, separate notice note, filename token or index owns status.

### runbook

A procedure for operating something. Home `docs/runbooks/`. Header: a
`Verification:` record and an `Applies to:` scope, with the values the
repository's check enforces. Living: edited in place and obliged to be current.
A runbook whose steps cannot be checked says so — an honest `UNVERIFIED` beats a
stale claim that reads current.

### guide

How a system works, or how to work with it, in this repository. Home: the
repository's `docs/`. Living. No status line; the claims that can go stale carry
whatever evidence class its repository asks for.

### standard

A rule that must bind every repository. Home `~/.config/agents/`. Living, and it
is reached one pointer line at a time — a standard nothing points at is not
binding anything.

### spec

A design not yet decided. Home: the issue tracker. The tracker owns its state,
and its lifecycle ends by becoming a decision record, a guide, or nothing.

## Aging

Two rules, and one constant:

- **Append-only** — the body never rewrites what it already said. New facts are
  appended, and the header says what overtook them. Enforced as a per-push diff:
  removed or altered non-header lines fail the check; additions pass.
- **Living** — the body is edited in place, and the artifact owes its reader
  currency, with the header carrying the evidence that it is current.
- **The header — and a knowledge note's H1 — is always mutable** — status,
  `reviewed`, amendments, lineage and `withdrawn` lines are edited to stay true,
  whatever the body rule. That is the one place a session changes an append-only
  artifact.

Every family ends the same way: the header tells a reader what to trust and what
to check.

## Deletion and withdrawal

**Append-only families are permanent.** A decision record, investigation,
incident record or knowledge note is never deleted — including a file carrying
only header lines — and the per-push check fails its removal. Retirement is a
header fact: `withdrawn: <YYYY-MM-DD> — <reason>` retires an artifact with no
successor (obsolete, out of scope or filed in error). The reason is non-empty,
any session may add it, and the header stays mutable and correctable. It is
additive: existing required header fields keep their meaning.

`refuted_by`, `superseded_by` and `withdrawn` are the three terminal relations
and are mutually exclusive — one per artifact; the check fails more than one.
Nothing expires: no artifact leaves its index or becomes uncitable by age,
review state or terminal state. Only a journal knowledge note projects its
terminal relation into the title (see above); in-repo families carry no title
marker and rely on their visible headers.

**Living families delete as ordinary edits.** A runbook, guide or standard has
no tombstone or redirect: the same change removes its index line and updates any
links or pointers that named it; git history is the audit record. A runbook
worth keeping as a record is marked `HISTORICAL`. There is no erasure exception:
a mis-filed or duplicate artifact in an append-only family is withdrawn, and a
committed secret is an incident handled by rotating it — the artifact policy
cannot uncommit history.

## The middle case: promote, never copy

An artifact born in one repository that a second repository needs **moves**: to
the journal, with its inbound links rewritten to the new home and its consumers
citing it there. A stub left at the old path and a copy taken for the second
reader fail identically — nothing keeps either one true. Promotion happens when
the second consumer appears, not in anticipation of one.

## What is not an artifact

Handoffs, session dumps and scratch work live outside every repository
(`$TMPDIR`), passed to the next session and cited by nothing. A handoff worth
keeping is a guide or an investigation that has not been written yet.

Skills, `AGENTS.md` and the other installed instruction surfaces are instruction,
not corpus: `writing-for-agents` governs how they are written, and `vendor.toml`
and dotfiles govern where they are installed.

Within this vocabulary there is no third option. An artifact is one of the seven,
or it is a spec in the tracker, or it is not an artifact.

## Today's corpus, mapped

| Today                                                                                           | Becomes                                             |
| ----------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| `docs/adr/`                                                                                     | decision record                                     |
| `docs/research/`                                                                                | investigation — directory renamed by that work      |
| `docs/spikes/`                                                                                  | investigation — a spike is one that tried something |
| `docs/incidents/`                                                                               | incident record                                     |
| `docs/runbooks/`                                                                                | runbook                                             |
| `docs/specs/`                                                                                   | spec — leaves git for the tracker                   |
| loose `docs/*.md`                                                                               | guide                                               |
| `*-evidence.md`, `*-audit*`, `*-inventory-<date>.md`, `*-validation-<date>.md`, `*-findings.md` | investigation                                       |
| `*-plan.md`, `*-strategy.md`                                                                    | spec until decided, then decision record + guide    |
| `~/.config/agents/*.md`                                                                         | standard                                            |
| `docs/agents/handoff-*`                                                                         | not an artifact                                     |

## Identity and citing

Identity is each family's frozen on-disk id — never a title, never derived from
git history. The filename date is the authored date.

| Family          | Address                                                      |
| --------------- | ------------------------------------------------------------ |
| knowledge note  | `journal:<YYYY-MM-DD-slug>`                                  |
| investigation   | `<repo>:investigation/<YYYY-MM-DD-slug>`                     |
| incident record | `<repo>:incident/<YYYY-MM-DD-slug>`                          |
| decision record | `<repo>:adr/<NNNN>`                                          |
| runbook         | `<repo>:runbook/<stem>`                                      |
| guide           | `<repo>:guide/<path under docs/ without .md>`                |
| standard        | `standard:<stem>`, resolving to `~/.config/agents/<stem>.md` |
| spec            | tracker URL or task id; no prefix                            |

Cross-project citations use that address as the link text and the full Forgejo
URL as the target; an optional title belongs in prose, and a `#anchor` passes
through to the URL target:

```markdown
The cancellation contract is in
[agent-tools:adr/0004](https://code.jonno.dev/btp/agent-tools/src/branch/main/docs/adr/0004-parallel-run-cancellation-contract.md).

Hister's limits are recorded in
[journal:2026-11-10-what-hister-indexes](https://code.jonno.dev/BarryThePenguin/research-journal/src/branch/main/<path>).
```

Same-repo citations and journal-internal links stay ordinary relative Markdown
links with a readable label, validated with their heading anchors by
`remark-validate-links`. Relative Markdown links only, never `[[wikilinks]]`.

Specs are cited as the canonical Forgejo issue URL with a repo-qualified issue
as link text — `[btp/homelab#338](https://code.jonno.dev/btp/homelab/issues/338)`;
plain text in code and config uses `spec btp/homelab#<n>`. No frozen copy stays
in the repository.

**Address stability.** Supersession never moves or renames anything: the
predecessor keeps its address and header lineage, so old citations still resolve
to it; no redirect stubs or old-to-new index. Promotion moves the artifact and
rewrites inbound citations at that time. Renaming a repo, guide or runbook
changes its address; nothing rewrites it automatically.

**Reachability.** Three paths, one job each: Nogon MCP search (`label:journal`)
for discovery; the fixed local clone `~/src/btp/research-journal` on `main` for
verification and reading; the Forgejo URL for canonical addressing and
fallback. A session on a reduced path reports it: URL-only is unverifiable,
clone-only is unsearchable, Nogon-only is unverifiable; an agent that cannot
verify a citation says _unverified-from-here_ and may fall back to the URL. A
missing journal warns and degrades in a consuming repository; only the journal's
own CI fails hard.

## Checks

- **In-repo families** — one check per repository. In homelab it is
  `mise run cluster:verify-docs`, wired into `mise run cluster:verify`: header
  and filename shape, index reachability, lineage reciprocity, handoff
  containment, and the per-push append-only diff. It reports a body that has
  moved since its last review without failing, and never derives an authoring
  date from git.
- **Citation shape** — a shared check generated by `repo-setup` and run by
  `hk check`: every cross-project address is well formed and its target matches
  the canonical family layout. Malformed citations fail hard; same-repo
  relative links and anchors are checked alongside.
- **Live targets** — not in CI: resolve cited journal notes against the local
  clone first, with Nogon lookup optional. An absent clone, unreachable Nogon or
  stale freshness marker warns; only a target proven missing in a present
  journal fails.
