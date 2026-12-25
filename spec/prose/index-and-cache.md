# Search index and cache lifecycle

A search whose root lies inside a Git checkout may maintain a per-user index of the HEAD commit outside the checkout to skip reading unchanged files that cannot contain the literal.

## Equivalence and safety

- Indexing affects speed only: every search packet and unversioned `search` output is byte-identical to scanning a plain copy of the working tree without `.git` and with no cache.
- The inspected checkout, including `.git`, is never written.
- Cache directory selection uses `$XDG_CACHE_HOME/kogen-context` when `XDG_CACHE_HOME` is absolute, else `~/Library/Caches/kogen-context` (macOS) or `~/.cache/kogen-context` (elsewhere) under an absolute `HOME`.
- If the cache directory or its `index-v1` subdirectories resolve to the checkout top directory or anywhere inside it (directly or through symlinks), indexing is disabled and nothing is created, published, or pruned there.

## Cache layout and lifecycle

- `index-v1/commits/<commit>` stores the commit's regular-file blobs and distinct byte trigrams.
- `index-v1/trees/<commit>-<fnv1a64(canonical root)>` stores the tree snapshot of files whose bytes matched the commit and whose `mtime` and `ctime` were older than the 2-second racy window when snapshotted.
- **Cold build**: the first search with `git` available and a writable cache builds and atomically publishes the commit index and tree snapshot.
- **Warm reuse**: subsequent searches at the same HEAD reuse the existing cache without rewriting cache files and succeed without `git` on `PATH`.
- **Working-tree overlay**: edited, added, and deleted working-tree files are reflected immediately on the next search without rewriting the cache.
- **Revision move**: advancing HEAD to a new commit returns the new revision's matches and creates the new commit's index files alongside previous commits.
- **Corruption repair**: truncated or malformed commit index and tree snapshot files are rejected and transparently rebuilt on the next search.
- **Fallback**: an unwritable cache or missing `git` on a cold search falls back cleanly to a full scan and returns the exact expected packet without writing the cache.
- **Pruning**: a search that writes cache files prunes regular files in `index-v1/commits` and `index-v1/trees` older than 7 days, preserving the active commit index, active tree snapshot, and any symlinks.

Scenarios: `features/index-and-cache.feature`.
