//! Read-only reference lookup using Git's reftable encoding. Reflog and
//! object-index blocks are not needed to resolve HEAD.

use std::fs;
use std::path::{Component, Path};

use super::MAX_REF_HOPS;

enum Value {
    Deleted,
    Id(String),
    Symbolic(Vec<u8>),
}

struct Stack(Vec<Vec<u8>>);

impl Stack {
    fn open(dir: &Path) -> Option<Self> {
        // A compactor may remove a table between reading tables.list and
        // opening it. Retry the snapshot, never use an incomplete stack.
        for _ in 0..3 {
            let list = fs::read_to_string(dir.join("tables.list")).ok()?;
            let names: Vec<_> = list
                .lines()
                .map(str::trim)
                .filter(|name| !name.is_empty())
                .collect();
            if names.iter().any(|name| {
                name.contains(['/', '\\'])
                    || !matches!(
                        Path::new(name).components().next(),
                        Some(Component::Normal(_))
                    )
            }) {
                return None;
            }
            let tables: Result<Vec<_>, _> =
                names.iter().map(|name| fs::read(dir.join(name))).collect();
            if let Ok(tables) = tables {
                return Some(Self(tables));
            }
        }
        None
    }

    fn lookup(&self, name: &[u8]) -> Option<Option<Value>> {
        for table in self.0.iter().rev() {
            if let Some(value) = lookup(table, name)? {
                return Some(Some(value));
            }
        }
        Some(None)
    }
}

pub(super) fn head(git_dir: &Path, common: &Path) -> Option<String> {
    let shared = Stack::open(&common.join("reftable"))?;
    let local = if git_dir != common {
        Some(Stack::open(&git_dir.join("reftable"))?)
    } else {
        None
    };
    let mut name = b"HEAD".to_vec();
    for _ in 0..=MAX_REF_HOPS {
        // HEAD and other per-worktree refs belong to the worktree stack.
        let private = !name.starts_with(b"refs/")
            || name.starts_with(b"refs/bisect/")
            || name.starts_with(b"refs/worktree/")
            || name.starts_with(b"refs/rewritten/");
        let stack = if private {
            local.as_ref().unwrap_or(&shared)
        } else {
            &shared
        };
        match stack.lookup(&name)?? {
            Value::Deleted => return None,
            Value::Id(id) => return Some(id),
            Value::Symbolic(target) => name = target,
        }
    }
    None
}

fn number(bytes: &[u8]) -> Option<usize> {
    bytes
        .iter()
        .try_fold(0usize, |n, b| n.checked_mul(256)?.checked_add(*b as usize))
}

fn take<'a>(input: &mut &'a [u8], len: usize) -> Option<&'a [u8]> {
    let value = input.get(..len)?;
    *input = &input[len..];
    Some(value)
}

fn varint(input: &mut &[u8]) -> Option<u64> {
    let mut byte = take(input, 1)?[0];
    let mut value = (byte & 0x7f) as u64;
    while byte & 0x80 != 0 {
        byte = take(input, 1)?[0];
        value = value
            .checked_add(1)?
            .checked_mul(128)?
            .checked_add((byte & 0x7f) as u64)?;
    }
    Some(value)
}

// Outer None means an unreadable table; inner None means the key is absent.
// A deletion is a value so that an older table cannot resurrect the ref.
fn lookup(table: &[u8], wanted: &[u8]) -> Option<Option<Value>> {
    if table.get(..4)? != b"REFT" {
        return None;
    }
    let (header, hash) = match *table.get(4)? {
        1 => (24, 20),
        2 => match table.get(24..28)? {
            b"sha1" => (28, 20),
            b"s256" => (28, 32),
            _ => return None,
        },
        _ => return None,
    };
    let alignment = number(table.get(5..8)?)?;
    let min_update_index = u64::from_be_bytes(table.get(8..16)?.try_into().ok()?);
    let max_update_index = u64::from_be_bytes(table.get(16..24)?.try_into().ok()?);
    if min_update_index > max_update_index {
        return None;
    }
    // The footer repeats the header and contains section offsets and CRC32.
    let footer = table.len().checked_sub(header + 44)?;
    if table.get(footer..footer + header)? != table.get(..header)? {
        return None;
    }
    let empty_block = (|| {
        let mut base = 0usize;
        let mut pos = header;
        while pos < footer && *table.get(pos)? == b'r' {
            let len = number(table.get(pos + 1..pos + 4)?)?;
            let end = base.checked_add(len)?;
            if end > footer || end < pos + 6 {
                return None;
            }
            let restarts = number(table.get(end - 2..end)?)?;
            let records_end = end.checked_sub(restarts.checked_mul(3)?.checked_add(2)?)?;
            let records = table.get(pos + 4..records_end)?;
            if records.is_empty() {
                return Some(true);
            }
            if alignment != 0
                && end % alignment != 0
                && end < footer
                && table.get(end) == Some(&b'r')
            {
                return None;
            }
            base = if alignment != 0 && table.get(end) == Some(&0) {
                let base = end.checked_add(alignment - 1)? / alignment * alignment;
                if base > footer || table[end..base].iter().any(|byte| *byte != 0) {
                    return None;
                }
                base
            } else {
                end
            };
            pos = base;
        }
        Some(false)
    })();
    if empty_block == Some(true) {
        return None;
    }
    let mut base = 0usize;
    let mut pos = header;
    while pos < footer && *table.get(pos)? == b'r' {
        let len = number(table.get(pos + 1..pos + 4)?)?;
        let end = base.checked_add(len)?;
        if end > footer || end < pos + 6 {
            return None;
        }
        let restarts = number(table.get(end - 2..end)?)?;
        let records_end = end.checked_sub(restarts.checked_mul(3)?.checked_add(2)?)?;
        let mut records = table.get(pos + 4..records_end)?;
        let mut previous = None;
        for bytes in table.get(records_end..end - 2)?.as_chunks::<3>().0 {
            let offset = number(bytes)?;
            if !(pos - base + 4..records_end - base).contains(&offset)
                || previous.is_some_and(|prev| offset <= prev)
            {
                return None;
            }
            previous = Some(offset);
        }
        let mut name = Vec::new();
        while !records.is_empty() {
            let prefix = usize::try_from(varint(&mut records)?).ok()?;
            let suffix_type = usize::try_from(varint(&mut records)?).ok()?;
            let suffix = take(&mut records, suffix_type >> 3)?;
            if prefix > name.len() {
                return None;
            }
            name.truncate(prefix);
            name.extend_from_slice(suffix);
            if name.is_empty() {
                return None;
            }
            let update_delta = varint(&mut records)?;
            if min_update_index.checked_add(update_delta)? > max_update_index {
                return None;
            }
            let value = match suffix_type & 7 {
                0 => Value::Deleted,
                kind @ (1 | 2) => {
                    let id = take(&mut records, hash)?;
                    let text = id.iter().map(|b| format!("{b:02x}")).collect();
                    if kind == 2 {
                        take(&mut records, hash)?;
                    }
                    Value::Id(text)
                }
                3 => {
                    let len = usize::try_from(varint(&mut records)?).ok()?;
                    if len == 0 {
                        return None;
                    }
                    Value::Symbolic(take(&mut records, len)?.to_vec())
                }
                _ => return None,
            };
            if name == wanted {
                return Some(Some(value));
            }
            if name.as_slice() > wanted {
                return Some(None);
            }
        }
        // First block lengths include the file header; later lengths do not.
        // Padding is optional on the last ref block, so stop if the next
        // section begins immediately, otherwise honor the declared alignment.
        if alignment != 0 && end % alignment != 0 && end < footer && table.get(end) == Some(&b'r') {
            return None;
        }
        base = if alignment != 0 && table.get(end) == Some(&0) {
            let base = end.checked_add(alignment - 1)? / alignment * alignment;
            if base > footer || table[end..base].iter().any(|byte| *byte != 0) {
                return None;
            }
            base
        } else {
            end
        };
        pos = base;
    }
    if pos < footer && !matches!(table.get(pos)?, b'i' | b'o' | b'g') {
        return None;
    }
    Some(None)
}

#[cfg(test)]
mod tests {
    use super::{Value, lookup};

    fn aligned_table(padding: &[u8], second: bool) -> Vec<u8> {
        let mut table = vec![0; 24];
        table[..4].copy_from_slice(b"REFT");
        table[4] = 1;
        table[7] = 64;
        table.extend_from_slice(&[b'r', 0, 0, 60, 0, 33, b'H', b'E', b'A', b'D', 0]);
        table.extend_from_slice(&[0x11; 20]);
        table.extend_from_slice(&[0, 0, 28, 0, 1]);
        table.extend_from_slice(padding);
        if second {
            table.extend_from_slice(&[b'r', 0, 0, 44, 0, 97]);
            table.extend_from_slice(b"refs/heads/z");
            table.push(0);
            table.extend_from_slice(&[0x22; 20]);
            table.extend_from_slice(&[0, 0, 4, 0, 1]);
            table.extend_from_slice(&[0; 20]);
        }
        table.extend_from_within(..24);
        table.extend_from_slice(&[0; 44]);
        table
    }

    fn indexed_table(min: u64, max: u64, delta: &[u8]) -> Vec<u8> {
        let mut table = aligned_table(&[], false);
        table[8..16].copy_from_slice(&min.to_be_bytes());
        table[16..24].copy_from_slice(&max.to_be_bytes());
        table.splice(34..35, delta.iter().copied());
        table[27] = (59 + delta.len()) as u8;
        let footer = table.len() - 68;
        let header = table[..24].to_vec();
        table[footer..footer + 24].copy_from_slice(&header);
        table
    }

    #[test]
    fn lookup_rejects_empty_ref_blocks() {
        let mut table = vec![0; 24];
        table[..4].copy_from_slice(b"REFT");
        table[4] = 1;
        table.extend_from_slice(&[b'r', 0, 0, 30, 0, 0]);
        table.extend_from_within(..24);
        table.extend_from_slice(&[0; 44]);
        assert!(lookup(&table, b"HEAD").is_none());

        let mut table = aligned_table(&[0; 4], false);
        table.splice(64..64, [b'r', 0, 0, 6, 0, 0]);
        for name in [&b"HEAD"[..], &b"AAA"[..], &b"refs/heads/z"[..]] {
            assert!(lookup(&table, name).is_none(), "name {name:?}");
        }
    }

    #[test]
    fn lookup_accepts_table_without_ref_blocks() {
        let mut table = vec![0; 24];
        table[..4].copy_from_slice(b"REFT");
        table[4] = 1;
        table.extend_from_within(..24);
        table.extend_from_slice(&[0; 44]);
        assert!(matches!(lookup(&table, b"HEAD"), Some(None)));
    }

    #[test]
    fn lookup_validates_restart_offsets() {
        for offset in [10u32, 27, 55, 999, 65564] {
            let mut table = aligned_table(&[], false);
            table[55..58].copy_from_slice(&offset.to_be_bytes()[1..]);
            assert!(lookup(&table, b"HEAD").is_none(), "offset {offset}");
        }
        for offset in [28u32, 54] {
            let mut table = aligned_table(&[], false);
            table[55..58].copy_from_slice(&offset.to_be_bytes()[1..]);
            assert!(
                matches!(lookup(&table, b"HEAD"), Some(Some(Value::Id(id))) if id == "1111111111111111111111111111111111111111")
            );
        }
        for offsets in [[28, 28], [29, 28]] {
            let mut table = aligned_table(&[], false);
            table.splice(55..58, [0, 0, offsets[0], 0, 0, offsets[1]]);
            table[27] = 63;
            table[62] = 2;
            assert!(lookup(&table, b"HEAD").is_none());
        }
    }

    #[test]
    fn lookup_accepts_multiple_and_zero_restarts() {
        for offsets in [&[28, 54][..], &[][..]] {
            let mut table = aligned_table(&[], false);
            let mut bytes = Vec::new();
            for offset in offsets {
                bytes.extend_from_slice(&[0, 0, *offset]);
            }
            table.splice(55..60, bytes.into_iter().chain([0, offsets.len() as u8]));
            table[27] = (57 + offsets.len() * 3) as u8;
            assert!(
                matches!(lookup(&table, b"HEAD"), Some(Some(Value::Id(id))) if id == "1111111111111111111111111111111111111111")
            );
        }
        for offsets in [&[4, 38][..], &[][..]] {
            let mut table = aligned_table(&[0; 4], true);
            let mut bytes = Vec::new();
            for offset in offsets {
                bytes.extend_from_slice(&[0, 0, *offset]);
            }
            table.splice(103..108, bytes.into_iter().chain([0, offsets.len() as u8]));
            table[67] = (41 + offsets.len() * 3) as u8;
            assert!(
                matches!(lookup(&table, b"refs/heads/z"), Some(Some(Value::Id(id))) if id == "2222222222222222222222222222222222222222")
            );
        }
    }

    #[test]
    fn lookup_validates_update_indices() {
        assert!(lookup(&indexed_table(256, 255, &[0]), b"HEAD").is_none());
        let above = indexed_table(255, 257, &[3]);
        assert!(lookup(&above, b"HEAD").is_none());
        assert!(lookup(&above, b"refs/heads/z").is_none());
        assert!(lookup(&indexed_table(u64::MAX - 1, u64::MAX, &[2]), b"HEAD").is_none());
        for delta in [0, 1, 2] {
            assert!(
                matches!(lookup(&indexed_table(255, 257, &[delta]), b"HEAD"), Some(Some(Value::Id(id))) if id == "1111111111111111111111111111111111111111")
            );
        }
        assert!(
            matches!(lookup(&indexed_table(u64::MAX - 1, u64::MAX, &[1]), b"HEAD"), Some(Some(Value::Id(id))) if id == "1111111111111111111111111111111111111111")
        );
        assert!(
            matches!(lookup(&indexed_table(1, 4_294_967_298, &[142, 254, 254, 255, 0]), b"HEAD"), Some(Some(Value::Id(id))) if id == "1111111111111111111111111111111111111111")
        );
    }

    #[test]
    fn lookup_stops_before_later_invalid_record() {
        let mut table = aligned_table(&[0; 4], true);
        table[82] = 1;
        assert!(
            matches!(lookup(&table, b"HEAD"), Some(Some(Value::Id(id))) if id == "1111111111111111111111111111111111111111")
        );
        assert!(matches!(lookup(&table, b"AAA"), Some(None)));
        assert!(lookup(&table, b"refs/heads/z").is_none());
    }

    #[test]
    fn lookup_rejects_empty_name() {
        let mut table = vec![0; 24];
        table[..4].copy_from_slice(b"REFT");
        table[4] = 1;
        table.extend_from_slice(&[b'r', 0, 0, 33, 0, 0, 0, 0, 0]);
        table.extend_from_within(..24);
        table.extend_from_slice(&[0; 44]);
        assert!(lookup(&table, b"HEAD").is_none());
    }

    #[test]
    fn lookup_rejects_empty_symbolic_target() {
        let mut table = vec![0; 24];
        table[..4].copy_from_slice(b"REFT");
        table[4] = 1;
        table.extend_from_slice(&[b'r', 0, 0, 38, 0, 35, b'H', b'E', b'A', b'D', 0, 0, 0, 0]);
        table.extend_from_within(..24);
        table.extend_from_slice(&[0; 44]);
        assert!(lookup(&table, b"HEAD").is_none());
        assert!(lookup(&table, b"refs/heads/z").is_none());
    }

    #[test]
    fn lookup_rejects_unaligned_second_ref_block() {
        assert!(lookup(&aligned_table(&[], true), b"refs/heads/z").is_none());
    }

    #[test]
    fn lookup_accepts_unpadded_end_of_ref_section() {
        for ending in [&b""[..], &b"i"[..], &b"o"[..], &b"g"[..]] {
            let table = aligned_table(ending, false);
            assert!(matches!(lookup(&table, b"refs/heads/z"), Some(None)));
            assert!(
                matches!(lookup(&table, b"HEAD"), Some(Some(Value::Id(id))) if id == "1111111111111111111111111111111111111111")
            );
        }
    }

    #[test]
    fn lookup_rejects_invalid_aligned_padding() {
        for padding in [&[0, 0, 0][..], &[0, 0, 0x58, 0][..]] {
            assert!(lookup(&aligned_table(padding, false), b"refs/heads/z").is_none());
        }
    }

    #[test]
    fn lookup_accepts_zero_aligned_padding() {
        let table = aligned_table(&[0; 4], false);
        assert!(matches!(lookup(&table, b"refs/heads/z"), Some(None)));
        let table = aligned_table(&[0; 4], true);
        assert!(
            matches!(lookup(&table, b"refs/heads/z"), Some(Some(Value::Id(id))) if id == "2222222222222222222222222222222222222222")
        );
        assert!(matches!(lookup(&table, b"refs/heads/zz"), Some(None)));
    }

    #[test]
    fn lookup_rejects_unknown_block_after_refs() {
        let mut table = vec![0; 24];
        table[..4].copy_from_slice(b"REFT");
        table[4] = 1;
        table.extend_from_slice(&[b'r', 0, 0, 37, 0, 32, b'H', b'E', b'A', b'D', 0, 0, 0]);
        table.push(b'X');
        table.extend_from_within(..24);
        table.extend_from_slice(&[0; 44]);
        assert!(lookup(&table, b"refs/heads/z").is_none());
    }

    #[test]
    fn lookup_rejects_mismatched_footer_headers() {
        for (version, header) in [(1, 24), (2, 28)] {
            let mut table = vec![0; header * 2 + 44];
            table[..4].copy_from_slice(b"REFT");
            table[4] = version;
            if version == 2 {
                table[24..28].copy_from_slice(b"s256");
            }
            let (leading, footer) = table.split_at_mut(header);
            footer[..header].copy_from_slice(leading);
            assert!(matches!(lookup(&table, b"HEAD"), Some(None)));
            table[8..16].copy_from_slice(&256u64.to_be_bytes());
            table[16..24].copy_from_slice(&255u64.to_be_bytes());
            let (leading, footer) = table.split_at_mut(header);
            footer[..header].copy_from_slice(leading);
            assert!(lookup(&table, b"HEAD").is_none());
            table[8..24].fill(0);
            let (leading, footer) = table.split_at_mut(header);
            footer[..header].copy_from_slice(leading);
            for i in 0..header {
                table[header + i] ^= 1;
                assert!(
                    lookup(&table, b"HEAD").is_none(),
                    "version {version}, byte {i}"
                );
                table[header + i] ^= 1;
            }
        }
    }
}
