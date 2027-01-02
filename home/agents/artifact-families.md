# Where artifacts live and how they age

Filing, finding or judging a document starts here. Each family has one home,
one way of aging and one way of being linked. This page is a convention;
repositories own their own checks.

## Filing

1. **Name the family** from the table below.
2. **Test the placement** against the question in the next section.
3. **Write it at that home**, with the header its family asks for.

Done when the artifact is at a family's home, carries its family's header, and
is named by that repository's index.

## Placement

> Would a session in another repository use this, and would it still be true
> there?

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

## Governed headers

Decision records, investigations and knowledge notes share one body-visible
header style: an H1 title followed by a contiguous block of `**Key:** value`
lines. (A blank line between the H1 and the block is fine.) The governed keys
are:

- `**Status:** accepted` or `**Status:** superseded` — decision records only;
  an optional parenthesised date may follow, for example `accepted (2026-10-13)`.
- `**Amended:** YYYY-MM-DD` — decision records; repeat once per dated amendment.
- `**Amended by:** [text](sibling.md) (YYYY-MM-DD)` — decision records; the
  optional date is when the amendment landed.
- `**Superseded by:** [text](sibling.md) (YYYY-MM-DD)` — any governed family.
- `**Refuted by:** [text](sibling.md) (YYYY-MM-DD)` — any governed family.
- `**Withdrawn:** YYYY-MM-DD — reason` — any governed family.
- `**Reviewed:** ...` and `**Derived from:** ...` — optional plain metadata;
  their values are not parsed.

A lifecycle pointer is single-sided: the affected (older) artifact carries it,
and the replacement or amending artifact carries no reverse key. There are no
`Supersedes`, `Refutes` or `Amends` keys, and adding a pointer never requires
editing another artifact. A pointer links a sibling artifact in the same family
with an ordinary relative Markdown link; its date, when present, is optional.
Headers (and the H1) stay mutable even though bodies are append-only.

### decision record

A choice this repository must live with, and the reasoning that made it. Home
`docs/adr/`, numbered `NNNN` and frozen on acceptance. Header: a governed header
with `**Status:** accepted` or `**Status:** superseded` (an optional date may
follow either). A partial replacement stays `accepted` with `**Amended:**` lines
naming the dates and `**Amended by:**` pointing at the amending record; full
replacement is `superseded` with `**Superseded by:**` naming the successor.
Append-only: an amendment is appended as a dated section and named in the
header, and the original wording stays as written. A decision not yet accepted
is a spec; the record begins at `accepted`.

### investigation

A dated answer to a question, carrying the evidence that answered it. Filename
`YYYY-MM-DD-<slug>.md`; the date is the artifact's identity, not decoration. An
**evidence log** is an investigation whose entries date themselves. Header:
optional governed header lines; there are no required keys. Append-only: a
later finding is appended, never folded into the earlier text. When something
overtakes it, the investigation carries `**Superseded by:**` or
`**Refuted by:**` pointing at the artifact that overtook it, or
`**Withdrawn:**` with a date and reason; the record of being wrong survives,
because that is what a later session needs. `**Reviewed:**` lines are optional
plain metadata.

### knowledge note

What another repository would need and this one would not. Home: the journal.
Identity is the filename `YYYY-MM-DD-<slug>.md`, frozen at publication: a title
edit changes only the H1, never the filename.

No publication state exists (`published`, `draft`): a note earns admission by
existing in the journal. Its header uses the same body-visible governed header
as decision records and investigations: optional `**Reviewed:**` and
`**Derived from:**` metadata, and a single-sided `**Superseded by:**`,
`**Refuted by:**` or `**Withdrawn:**` pointer when the note is overtaken. Notes
written directly in the journal carry no `Derived from` line; a note that grew
out of repository work may name what it came from in plain metadata.

The H1 may carry an optional `[SUPERSEDED]`, `[REFUTED]` or `[WITHDRAWN]`
prefix for search legibility. It is optional and need not match the header;
the header is the record. Append-only: every body line stays; the H1 and header
stay mutable.

### incident record

What broke, why it broke, and what would have caught it earlier. Home
`docs/incidents/`, filename `YYYY-MM-DD-<slug>.md`. Header: YAML frontmatter
with `status`, `started` and `reviewed`; the repository's check owns the allowed
status values and the review window — read it there rather than from memory.
Append-only, except that `reviewed` may be updated when a session re-confirms
the record still applies.

### runbook

A procedure for operating something. Home `docs/runbooks/`. Header: a
blockquote verification record (`Verification:`, `Basis:`, `Applies to:`) with
the values the repository's check enforces. Living: edited in place and obliged
to be current. A runbook whose steps cannot be checked says so — an honest
`UNVERIFIED` beats a stale claim that reads current.

### guide

How a system works, or how to work with it, in this repository. Home: the
repository's `docs/`. Living. No required header; the claims that can go stale
carry whatever evidence class its repository asks for.

### standard

A rule that must bind every repository. Home `~/.config/agents/`. Living, and
reached one pointer line at a time — a standard nothing points at is not
binding anything.

### spec

A design not yet decided. Home: the issue tracker. The tracker owns its state,
and its lifecycle ends by becoming a decision record, a guide, or nothing.

## Aging

Two rules, and one constant:

- **Append-only** — the body never rewrites what it already said. New facts are
  appended. The header and H1 are always mutable and carry the lifecycle facts.
- **Living** — the body is edited in place, and the artifact owes its reader
  currency, with the header carrying the evidence that it is current.
- **The header is always mutable** — status, `Reviewed`, amendments, lifecycle
  pointers and `Withdrawn` lines are edited to stay true, whatever the body
  rule.

## Deletion and withdrawal

**Append-only families are permanent.** A decision record, investigation,
incident record or knowledge note is never deleted or renamed — including a
file carrying only header lines. Retirement is a header fact:
`**Withdrawn:** <YYYY-MM-DD> — <reason>` retires an artifact with no successor
(obsolete, out of scope or filed in error). The reason is non-empty, any
session may add it, and the header stays mutable and correctable.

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
linking it there. A stub left at the old path and a copy taken for the second
reader fail identically — nothing keeps either one true. Promotion happens when
the second consumer appears, not in anticipation of one.

## What is not an artifact

Handoffs, session dumps and scratch work live outside every repository
(`$TMPDIR`), passed to the next session and linked by nothing. A handoff worth
keeping is a guide or an investigation that has not been written yet.

Skills, `AGENTS.md` and the other installed instruction surfaces are
instruction, not corpus: `writing-for-agents` governs how they are written, and
`vendor.toml` and dotfiles govern where they are installed.

Within this vocabulary there is no third option. An artifact is one of the
seven, or it is a spec in the tracker, or it is not an artifact.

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

## Identity and links

Identity is each family's frozen on-disk id — never a title, never derived from
git history. The filename date is the authored date.

Links are ordinary Markdown links. Same-repository references are relative
Markdown links; cross-project references are ordinary Markdown links to the
canonical Forgejo URL. There is no special citation address syntax, and no
wikilinks.

**Address stability.** Supersession never moves or renames anything: the
predecessor keeps its address and its single-sided pointer, so old links still
resolve to it; there are no redirect stubs or old-to-new index. Promotion moves
the artifact and rewrites inbound links at that time. Renaming a repository,
guide or runbook changes its address; nothing rewrites it automatically.
