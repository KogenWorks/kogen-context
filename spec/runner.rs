use std::collections::{BTreeMap, HashMap};
use std::fs;
use std::io::Write;
use std::os::unix::fs::{MetadataExt, PermissionsExt, symlink};
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Output, Stdio};
use std::time::{Duration, SystemTime};

const AGED_SECONDS: u64 = 1_577_836_800;
const STALE_SECONDS: u64 = 1_577_836_800;
const TRUST_WINDOW_NS: i128 = 2_030_000_000;
const MAGIC: &[u8; 8] = b"KOGENCTX";
const RETENTION_SECS: u64 = 7 * 24 * 60 * 60;

const GIT_FIXTURE: [(&str, &str); 4] = [
    ("README.md", "Call render to draw.\n"),
    ("src/list.go", "package view\n\nfunc list() { render() }\n"),
    (
        "src/other.go",
        "package view\n\nfunc other() int { return 0 }\n",
    ),
    (
        "src/view.go",
        "package view\n\nfunc render() int { return 1 }\n",
    ),
];

#[derive(Debug, PartialEq)]
enum JsonVal {
    Null,
    Bool(bool),
    Number(String),
    String(String),
    Array(Vec<JsonVal>),
    Object(Vec<(String, JsonVal)>),
}

impl JsonVal {
    fn get(&self, key: &str) -> Option<&JsonVal> {
        match self {
            JsonVal::Object(entries) => entries.iter().find(|(k, _)| k == key).map(|(_, v)| v),
            _ => None,
        }
    }

    fn as_str(&self) -> Option<&str> {
        match self {
            JsonVal::String(s) => Some(s),
            _ => None,
        }
    }

    fn as_bool(&self) -> Option<bool> {
        match self {
            JsonVal::Bool(b) => Some(*b),
            _ => None,
        }
    }

    fn as_i64(&self) -> Option<i64> {
        match self {
            JsonVal::Number(n) => n.parse().ok(),
            _ => None,
        }
    }

    fn as_array(&self) -> Option<&[JsonVal]> {
        match self {
            JsonVal::Array(a) => Some(a),
            _ => None,
        }
    }
}

struct JsonParser<'a> {
    bytes: &'a [u8],
    pos: usize,
}

fn parse_json(text: &str) -> Result<JsonVal, String> {
    let mut p = JsonParser {
        bytes: text.as_bytes(),
        pos: 0,
    };
    let val = p.value()?;
    p.ws();
    if p.pos != p.bytes.len() {
        return Err(format!("trailing json bytes at {}", p.pos));
    }
    Ok(val)
}

impl JsonParser<'_> {
    fn ws(&mut self) {
        while matches!(self.bytes.get(self.pos), Some(b' ' | b'\t' | b'\n' | b'\r')) {
            self.pos += 1;
        }
    }

    fn expect(&mut self, b: u8) -> Result<(), String> {
        if self.bytes.get(self.pos) == Some(&b) {
            self.pos += 1;
            Ok(())
        } else {
            Err(format!("expected {} at {}", b as char, self.pos))
        }
    }

    fn word(&mut self, w: &str, v: JsonVal) -> Result<JsonVal, String> {
        if self.bytes[self.pos..].starts_with(w.as_bytes()) {
            self.pos += w.len();
            Ok(v)
        } else {
            Err(format!("expected {w} at {}", self.pos))
        }
    }

    fn value(&mut self) -> Result<JsonVal, String> {
        self.ws();
        match self.bytes.get(self.pos) {
            Some(b'{') => {
                self.pos += 1;
                let mut entries = Vec::new();
                self.ws();
                if self.bytes.get(self.pos) == Some(&b'}') {
                    self.pos += 1;
                    return Ok(JsonVal::Object(entries));
                }
                loop {
                    self.ws();
                    let k = self.string()?;
                    self.ws();
                    self.expect(b':')?;
                    let v = self.value()?;
                    entries.push((k, v));
                    self.ws();
                    match self.bytes.get(self.pos) {
                        Some(b',') => self.pos += 1,
                        Some(b'}') => {
                            self.pos += 1;
                            return Ok(JsonVal::Object(entries));
                        }
                        _ => return Err(format!("bad object at {}", self.pos)),
                    }
                }
            }
            Some(b'[') => {
                self.pos += 1;
                let mut items = Vec::new();
                self.ws();
                if self.bytes.get(self.pos) == Some(&b']') {
                    self.pos += 1;
                    return Ok(JsonVal::Array(items));
                }
                loop {
                    items.push(self.value()?);
                    self.ws();
                    match self.bytes.get(self.pos) {
                        Some(b',') => self.pos += 1,
                        Some(b']') => {
                            self.pos += 1;
                            return Ok(JsonVal::Array(items));
                        }
                        _ => return Err(format!("bad array at {}", self.pos)),
                    }
                }
            }
            Some(b'"') => self.string().map(JsonVal::String),
            Some(b't') => self.word("true", JsonVal::Bool(true)),
            Some(b'f') => self.word("false", JsonVal::Bool(false)),
            Some(b'n') => self.word("null", JsonVal::Null),
            Some(b'-' | b'0'..=b'9') => {
                let start = self.pos;
                while matches!(
                    self.bytes.get(self.pos),
                    Some(b'-' | b'+' | b'.' | b'e' | b'E' | b'0'..=b'9')
                ) {
                    self.pos += 1;
                }
                let s = std::str::from_utf8(&self.bytes[start..self.pos]).unwrap();
                Ok(JsonVal::Number(s.to_owned()))
            }
            _ => Err(format!("unexpected byte at {}", self.pos)),
        }
    }

    fn hex4(&mut self) -> Result<u32, String> {
        let digits = self.bytes.get(self.pos..self.pos + 4).ok_or("short \\u")?;
        self.pos += 4;
        digits.iter().try_fold(0, |acc, &d| {
            (d as char)
                .to_digit(16)
                .map(|n| acc * 16 + n)
                .ok_or_else(|| "bad \\u".to_owned())
        })
    }

    fn string(&mut self) -> Result<String, String> {
        self.expect(b'"')?;
        let mut out = Vec::new();
        loop {
            let b = *self.bytes.get(self.pos).ok_or("unterminated string")?;
            self.pos += 1;
            match b {
                b'"' => return String::from_utf8(out).map_err(|e| e.to_string()),
                b'\\' => {
                    let e = *self.bytes.get(self.pos).ok_or("unterminated escape")?;
                    self.pos += 1;
                    let c = match e {
                        b'"' => '"',
                        b'\\' => '\\',
                        b'/' => '/',
                        b'b' => '\u{8}',
                        b'f' => '\u{c}',
                        b'n' => '\n',
                        b'r' => '\r',
                        b't' => '\t',
                        b'u' => {
                            let code = self.hex4()?;
                            char::from_u32(code).ok_or("bad unicode")?
                        }
                        _ => return Err("bad escape".to_owned()),
                    };
                    let mut buf = [0u8; 4];
                    out.extend_from_slice(c.encode_utf8(&mut buf).as_bytes());
                }
                _ => out.push(b),
            }
        }
    }
}

struct Step {
    keyword: String,
    line: usize,
    text: String,
    doc: Option<String>,
}

struct Scenario {
    file: String,
    name: String,
    line: usize,
    steps: Vec<Step>,
}

fn parse_feature(file: &str, text: &str) -> Vec<Scenario> {
    let lines: Vec<&str> = text.lines().collect();
    let mut i = 0;
    let mut saw_feature = false;
    let mut scenarios = Vec::new();
    let mut current: Option<Scenario> = None;

    while i < lines.len() {
        let raw = lines[i];
        let trimmed = raw.trim();
        let line_no = i + 1;
        i += 1;
        if trimmed.is_empty() || trimmed.starts_with('#') || trimmed.starts_with('@') {
            continue;
        }
        if trimmed.starts_with("Feature:") {
            saw_feature = true;
            continue;
        }
        if let Some(name) = trimmed.strip_prefix("Scenario:") {
            if let Some(sc) = current.take() {
                scenarios.push(sc);
            }
            current = Some(Scenario {
                file: file.to_owned(),
                name: name.trim().to_owned(),
                line: line_no,
                steps: Vec::new(),
            });
            continue;
        }
        if let Some(sc) = current.as_mut() {
            let mut matched = None;
            for kw in ["Given ", "When ", "Then ", "And ", "But "] {
                if let Some(rest) = trimmed.strip_prefix(kw) {
                    matched = Some((kw.trim().to_owned(), rest.trim().to_owned()));
                    break;
                }
            }
            if let Some((keyword, step_text)) = matched {
                let mut doc = None;
                if i < lines.len() && lines[i].trim() == "\"\"\"" {
                    let indent = lines[i].len() - lines[i].trim_start().len();
                    i += 1;
                    let mut body = Vec::new();
                    let mut closed = false;
                    while i < lines.len() {
                        if lines[i].trim() == "\"\"\"" {
                            closed = true;
                            i += 1;
                            break;
                        }
                        let stripped = if lines[i].len() >= indent
                            && lines[i][..indent].chars().all(|c| c == ' ')
                        {
                            &lines[i][indent..]
                        } else {
                            lines[i]
                        };
                        body.push(stripped);
                        i += 1;
                    }
                    assert!(closed, "{file}:{line_no}: unterminated docstring");
                    doc = Some(body.join("\n"));
                }
                sc.steps.push(Step {
                    keyword,
                    line: line_no,
                    text: step_text,
                    doc,
                });
                continue;
            }
            panic!("{file}:{line_no}: unexpected line inside scenario: {raw}");
        }
        if !saw_feature {
            panic!("{file}:{line_no}: unexpected line before Feature: {raw}");
        }
    }
    if let Some(sc) = current.take() {
        scenarios.push(sc);
    }
    assert!(saw_feature, "{file}: missing Feature header");
    assert!(!scenarios.is_empty(), "{file}: contains no scenarios");
    for sc in &scenarios {
        assert!(
            sc.steps.iter().any(|s| s.keyword == "Then"),
            "{}:{}: scenario {:?} has no Then step",
            sc.file,
            sc.line,
            sc.name
        );
    }
    scenarios
}

fn read_package_version(root: &Path) -> String {
    let text = fs::read_to_string(root.join("Cargo.toml")).expect("read Cargo.toml");
    let mut in_package = false;
    for raw in text.lines() {
        let line = raw.trim();
        if line.starts_with('[') {
            in_package = line == "[package]";
            continue;
        }
        if in_package {
            if let Some(rest) = line.strip_prefix("version") {
                let rest = rest.trim_start();
                if let Some(rest) = rest.strip_prefix('=') {
                    let val = rest.trim();
                    if let Some(v) = val.strip_prefix('"').and_then(|s| s.strip_suffix('"')) {
                        assert!(!v.is_empty(), "empty version in Cargo.toml");
                        return v.to_owned();
                    }
                }
            }
        }
    }
    panic!("missing [package] version in Cargo.toml");
}

fn json_escape(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            _ => out.push(c),
        }
    }
    out.push('"');
    out
}

fn fnv1a(bytes: &[u8]) -> String {
    let mut hash: u64 = 0xcbf2_9ce4_8422_2325;
    for &b in bytes {
        hash = (hash ^ u64::from(b)).wrapping_mul(0x0000_0100_0000_01b3);
    }
    format!("{hash:016x}")
}

fn now_ns() -> i128 {
    SystemTime::now()
        .duration_since(SystemTime::UNIX_EPOCH)
        .unwrap()
        .as_nanos() as i128
}

fn ctime_ns(path: &Path) -> i128 {
    let meta = fs::symlink_metadata(path).unwrap();
    i128::from(meta.ctime()) * 1_000_000_000 + i128::from(meta.ctime_nsec())
}

fn set_mtime(path: &Path, secs: u64) {
    let time = SystemTime::UNIX_EPOCH + Duration::from_secs(secs);
    fs::File::options()
        .write(true)
        .open(path)
        .unwrap()
        .set_modified(time)
        .unwrap();
}

fn set_symlink_mtime(path: &Path) {
    let status = Command::new("touch")
        .args(["-h", "-t", "202001010000"])
        .arg(path)
        .env("TZ", "UTC")
        .status()
        .expect("run touch -h");
    assert!(status.success(), "touch -h failed on {path:?}");
    let age = SystemTime::now()
        .duration_since(
            fs::symlink_metadata(path)
                .unwrap()
                .modified()
                .expect("symlink mtime"),
        )
        .unwrap();
    assert!(
        age > Duration::from_secs(RETENTION_SECS),
        "symlink mtime was not backdated: {path:?}"
    );
}

fn run_git(dir: &Path, home: &Path, args: &[&str]) -> String {
    let out = Command::new("git")
        .args([
            "-c",
            "core.autocrlf=false",
            "-c",
            "commit.gpgsign=false",
            "-c",
            "init.defaultBranch=main",
        ])
        .args(args)
        .current_dir(dir)
        .env_clear()
        .env("PATH", std::env::var_os("PATH").unwrap())
        .env("HOME", home)
        .env("GIT_CONFIG_NOSYSTEM", "1")
        .env("GIT_CONFIG_GLOBAL", "/dev/null")
        .env("GIT_AUTHOR_NAME", "Spec")
        .env("GIT_AUTHOR_EMAIL", "spec@example.invalid")
        .env("GIT_AUTHOR_DATE", "2020-01-01T00:00:00Z")
        .env("GIT_COMMITTER_NAME", "Spec")
        .env("GIT_COMMITTER_EMAIL", "spec@example.invalid")
        .env("GIT_COMMITTER_DATE", "2020-01-01T00:00:00Z")
        .output()
        .unwrap();
    assert!(
        out.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    String::from_utf8(out.stdout).unwrap()
}

fn init_git_checkout(checkout: &Path, home: &Path) -> i128 {
    for (rel, content) in GIT_FIXTURE {
        let p = checkout.join(rel);
        fs::create_dir_all(p.parent().unwrap()).unwrap();
        fs::write(&p, content).unwrap();
        set_mtime(&p, AGED_SECONDS);
    }
    run_git(checkout, home, &["init", "-q"]);
    run_git(checkout, home, &["add", "-A"]);
    run_git(checkout, home, &["commit", "-q", "-m", "initial"]);
    let mut max_ctime = 0i128;
    for (rel, _) in GIT_FIXTURE {
        let p = checkout.join(rel);
        set_mtime(&p, AGED_SECONDS);
        max_ctime = max_ctime.max(ctime_ns(&p));
    }
    max_ctime
}

fn assert_valid_index_file(path: &Path, expected_kind: u32, ctx: &str) {
    let bytes = fs::read(path).unwrap_or_else(|e| panic!("{ctx}: missing {path:?}: {e}"));
    assert!(
        bytes.len() >= 28,
        "{ctx}: truncated header in {path:?} ({} bytes)",
        bytes.len()
    );
    assert_eq!(&bytes[0..8], MAGIC, "{ctx}: bad magic in {path:?}");
    let version = u32::from_le_bytes(bytes[8..12].try_into().unwrap());
    let kind = u32::from_le_bytes(bytes[12..16].try_into().unwrap());
    let total_len = u64::from_le_bytes(bytes[16..24].try_into().unwrap());
    let key_len = u32::from_le_bytes(bytes[24..28].try_into().unwrap()) as usize;
    assert_eq!(version, 1, "{ctx}: bad version in {path:?}");
    assert_eq!(kind, expected_kind, "{ctx}: bad kind in {path:?}");
    assert_eq!(
        total_len,
        bytes.len() as u64,
        "{ctx}: length mismatch in {path:?} (header {total_len}, actual {})",
        bytes.len()
    );
    assert!(
        28 + key_len <= bytes.len(),
        "{ctx}: key exceeds length in {path:?}"
    );
}

fn patch_snapshot_stat(tree_path: &Path, rel: &str, meta: &fs::Metadata, ctx: &str) {
    let mut bytes =
        fs::read(tree_path).unwrap_or_else(|e| panic!("{ctx}: read {tree_path:?}: {e}"));
    assert_valid_index_file(tree_path, 2, ctx);
    let key_len = u32::from_le_bytes(bytes[24..28].try_into().unwrap()) as usize;
    let mut pos = 28 + key_len;
    assert!(
        pos + 24 <= bytes.len(),
        "{ctx}: short snapshot fixed section"
    );
    let racy = u32::from_le_bytes(bytes[pos + 12..pos + 16].try_into().unwrap());
    assert_eq!(racy, 0, "{ctx}: expected non-racy snapshot for warm reuse");
    let count = u32::from_le_bytes(bytes[pos + 20..pos + 24].try_into().unwrap()) as usize;
    pos += 24;
    let mut patched = false;
    for _ in 0..count {
        let plen = u32::from_le_bytes(bytes[pos..pos + 4].try_into().unwrap()) as usize;
        pos += 4;
        let path = std::str::from_utf8(&bytes[pos..pos + plen]).unwrap();
        pos += plen;
        pos += 4;
        let stat_off = pos;
        pos += 56;
        assert!(pos <= bytes.len(), "{ctx}: corrupt snapshot entry");
        if path == rel {
            bytes[stat_off..stat_off + 8].copy_from_slice(&meta.dev().to_le_bytes());
            bytes[stat_off + 8..stat_off + 16].copy_from_slice(&meta.ino().to_le_bytes());
            bytes[stat_off + 16..stat_off + 24].copy_from_slice(&meta.size().to_le_bytes());
            bytes[stat_off + 24..stat_off + 32].copy_from_slice(&meta.mtime().to_le_bytes());
            bytes[stat_off + 32..stat_off + 40].copy_from_slice(&meta.mtime_nsec().to_le_bytes());
            bytes[stat_off + 40..stat_off + 48].copy_from_slice(&meta.ctime().to_le_bytes());
            bytes[stat_off + 48..stat_off + 56].copy_from_slice(&meta.ctime_nsec().to_le_bytes());
            patched = true;
        }
    }
    assert_eq!(pos, bytes.len(), "{ctx}: trailing snapshot bytes");
    assert!(patched, "{ctx}: snapshot missing trusted entry {rel:?}");
    fs::write(tree_path, bytes).unwrap();
}

fn tree_digest(root: &Path) -> BTreeMap<PathBuf, Vec<u8>> {
    let mut map = BTreeMap::new();
    fn walk(dir: &Path, base: &Path, map: &mut BTreeMap<PathBuf, Vec<u8>>) {
        let mut entries: Vec<_> = fs::read_dir(dir).unwrap().flatten().collect();
        entries.sort_by_key(|e| e.file_name());
        for entry in entries {
            let p = entry.path();
            let rel = p.strip_prefix(base).unwrap().to_owned();
            let meta = fs::symlink_metadata(&p).unwrap();
            if meta.is_dir() {
                map.insert(rel, b"<dir>".to_vec());
                walk(&p, base, map);
            } else if meta.is_symlink() {
                let target = fs::read_link(&p).unwrap();
                map.insert(rel, format!("<link:{}>", target.display()).into_bytes());
            } else {
                map.insert(rel, fs::read(&p).unwrap());
            }
        }
    }
    if root.exists() {
        walk(root, root, &mut map);
    }
    map
}

fn cache_snapshot(root: &Path) -> BTreeMap<PathBuf, String> {
    let mut state = BTreeMap::new();
    fn walk(p: &Path, base: &Path, state: &mut BTreeMap<PathBuf, String>) {
        let meta = fs::symlink_metadata(p).unwrap();
        let rel = p.strip_prefix(base).unwrap().to_owned();
        let data = if meta.is_file() {
            format!("{:?}", fs::read(p).unwrap())
        } else {
            String::new()
        };
        state.insert(
            rel,
            format!(
                "{:o}:{}:{}:{}.{}:{}.{}:{data}",
                meta.mode(),
                meta.ino(),
                meta.size(),
                meta.mtime(),
                meta.mtime_nsec(),
                meta.ctime(),
                meta.ctime_nsec()
            ),
        );
        if meta.is_dir() {
            for entry in fs::read_dir(p).unwrap().flatten() {
                walk(&entry.path(), base, state);
            }
        }
    }
    if root.exists() {
        walk(root, root, &mut state);
    }
    state
}

fn copy_without_git(from: &Path, to: &Path) {
    fs::create_dir_all(to).unwrap();
    for entry in fs::read_dir(from).unwrap().flatten() {
        if entry.file_name() == ".git" {
            continue;
        }
        let target = to.join(entry.file_name());
        if entry.file_type().unwrap().is_dir() {
            copy_without_git(&entry.path(), &target);
        } else {
            fs::copy(entry.path(), target).unwrap();
        }
    }
}

fn list_files_rel(dir: &Path) -> Vec<String> {
    let mut out = Vec::new();
    fn walk(d: &Path, base: &Path, out: &mut Vec<String>) {
        for entry in fs::read_dir(d).unwrap().flatten() {
            let p = entry.path();
            if entry.file_type().unwrap().is_dir() {
                walk(&p, base, out);
            } else {
                out.push(p.strip_prefix(base).unwrap().to_str().unwrap().to_owned());
            }
        }
    }
    if dir.exists() {
        walk(dir, dir, &mut out);
    }
    out.sort();
    out
}

fn unescape_step_text(s: &str) -> String {
    s.replace("\\n", "\n")
}

struct World {
    bin: PathBuf,
    pkg_version: String,
    dir: PathBuf,
    checkout: PathBuf,
    home: PathBuf,
    cache: PathBuf,
    last: Option<Output>,
    saved_checkout: Option<BTreeMap<PathBuf, Vec<u8>>>,
    saved_cache: Option<BTreeMap<PathBuf, String>>,
    commits: HashMap<String, String>,
    stale_commit: Option<PathBuf>,
    stale_tree: Option<PathBuf>,
    stale_link: Option<PathBuf>,
    unwritable_dir: Option<PathBuf>,
    plain_counter: usize,
}

impl World {
    fn new(
        bin: PathBuf,
        pkg_version: String,
        base: &Path,
        id: usize,
        prebuilt_git: Option<PathBuf>,
    ) -> Self {
        let dir = base.join(format!("sc-{id}"));
        fs::create_dir_all(&dir).unwrap();
        let home = dir.join("home");
        let cache = dir.join("cache");
        fs::create_dir_all(&home).unwrap();
        let checkout = match prebuilt_git {
            Some(p) => p,
            None => dir.join("checkout"),
        };
        World {
            bin,
            pkg_version,
            dir,
            checkout,
            home,
            cache,
            last: None,
            saved_checkout: None,
            saved_cache: None,
            commits: HashMap::new(),
            stale_commit: None,
            stale_tree: None,
            stale_link: None,
            unwritable_dir: None,
            plain_counter: 0,
        }
    }

    fn run_cli(
        &mut self,
        args: &[&str],
        stdin_data: Option<&[u8]>,
        cache_override: Option<&Path>,
        empty_path: bool,
    ) {
        let mut cmd = Command::new(&self.bin);
        cmd.args(args)
            .env("XDG_CACHE_HOME", cache_override.unwrap_or(&self.cache))
            .env("HOME", &self.home)
            .stdout(Stdio::piped())
            .stderr(Stdio::piped());
        if empty_path {
            let empty = self.dir.join("empty-path");
            fs::create_dir_all(&empty).unwrap();
            cmd.env("PATH", empty);
        }
        if stdin_data.is_some() {
            cmd.stdin(Stdio::piped());
        } else {
            cmd.stdin(Stdio::null());
        }
        let mut child = cmd.spawn().unwrap();
        if let Some(bytes) = stdin_data {
            child.stdin.take().unwrap().write_all(bytes).unwrap();
        }
        self.last = Some(child.wait_with_output().unwrap());
    }

    fn last_output(&self) -> &Output {
        self.last.as_ref().expect("no command has been run")
    }

    fn stdout_str(&self) -> &str {
        std::str::from_utf8(&self.last_output().stdout).expect("stdout is not UTF-8")
    }

    fn stderr_str(&self) -> &str {
        std::str::from_utf8(&self.last_output().stderr).expect("stderr is not UTF-8")
    }

    fn packet(&self) -> JsonVal {
        let raw = self.stdout_str();
        assert!(
            raw.ends_with('\n'),
            "stdout missing trailing newline: {raw:?}"
        );
        assert_eq!(
            raw.lines().count(),
            1,
            "packet must be one compact line: {raw:?}"
        );
        parse_json(raw).expect("stdout is not valid JSON")
    }

    fn stderr_json(&self) -> JsonVal {
        parse_json(self.stderr_str()).expect("stderr is not valid JSON")
    }

    fn head(&self) -> String {
        run_git(&self.checkout, &self.home, &["rev-parse", "HEAD"])
            .trim()
            .to_owned()
    }

    fn commit_cache_rel(&self, commit: &str) -> String {
        format!("kogen-context/index-v1/commits/{commit}")
    }

    fn tree_cache_rel(&self, commit: &str) -> String {
        let canonical = fs::canonicalize(&self.checkout).unwrap();
        format!(
            "kogen-context/index-v1/trees/{commit}-{}",
            fnv1a(canonical.to_str().unwrap().as_bytes())
        )
    }

    fn plain_scan_bytes(&mut self, literal: &str) -> Vec<u8> {
        self.plain_counter += 1;
        let plain_base = self.dir.join(format!("plain-{}", self.plain_counter));
        let plain_root = plain_base.join("checkout");
        copy_without_git(&self.checkout, &plain_root);
        let unused_cache = plain_base.join("unused-cache");
        let unused_home = plain_base.join("unused-home");
        let req = format!(
            "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"order\":\"path\"}}\n",
            json_escape(plain_root.to_str().unwrap()),
            json_escape(literal)
        );
        let mut child = Command::new(&self.bin)
            .arg("request")
            .env("XDG_CACHE_HOME", &unused_cache)
            .env("HOME", &unused_home)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .unwrap();
        child
            .stdin
            .take()
            .unwrap()
            .write_all(req.as_bytes())
            .unwrap();
        let out = child.wait_with_output().unwrap();
        assert_eq!(out.status.code(), Some(0));
        assert!(out.stderr.is_empty());
        assert!(!unused_cache.exists());
        fs::remove_dir_all(&plain_base).unwrap();
        out.stdout
    }

    fn execute(&mut self, step: &Step, ctx: &str) {
        let text = step.text.as_str();
        if text == "a fresh checkout" {
            fs::create_dir_all(&self.checkout).unwrap();
            return;
        }
        if text == "a Git checkout with committed files" {
            if !self.checkout.join(".git").exists() {
                init_git_checkout(&self.checkout, &self.home);
            }
            self.saved_checkout = Some(tree_digest(&self.checkout));
            return;
        }
        if let Some(rest) = text.strip_prefix("the checkout has file \"") {
            let (rel, _) = rest.split_once("\" with content:").expect(ctx);
            let p = self.checkout.join(rel);
            fs::create_dir_all(p.parent().unwrap()).unwrap();
            let mut body = step.doc.clone().expect(ctx);
            body.push('\n');
            fs::write(p, body).unwrap();
            return;
        }
        if let Some(rest) = text.strip_prefix("the checkout has binary file \"") {
            let (rel, tail) = rest.split_once("\" containing \"").expect(ctx);
            let needle = tail.strip_suffix('"').expect(ctx);
            let p = self.checkout.join(rel);
            fs::create_dir_all(p.parent().unwrap()).unwrap();
            let mut bytes = vec![0xffu8, 0xfe, 0x00];
            bytes.extend_from_slice(needle.as_bytes());
            bytes.push(b'\n');
            fs::write(p, bytes).unwrap();
            return;
        }
        if let Some(rest) = text.strip_prefix("an outside file \"") {
            let (rel, tail) = rest.split_once("\" with content \"").expect(ctx);
            let body = tail.strip_suffix('"').expect(ctx);
            let p = self.dir.join(rel);
            fs::write(p, format!("{body}\n")).unwrap();
            return;
        }
        if let Some(rest) = text.strip_prefix("the checkout has a symlink \"") {
            let (link_rel, tail) = rest
                .split_once("\" pointing to outside file \"")
                .expect(ctx);
            let target_rel = tail.strip_suffix('"').expect(ctx);
            let link_path = self.checkout.join(link_rel);
            fs::create_dir_all(link_path.parent().unwrap()).unwrap();
            symlink(self.dir.join(target_rel), link_path).unwrap();
            return;
        }
        if text == "the cache contains a stale commit file, a stale tree file, and a stale symlink"
        {
            let commits_dir = self.cache.join("kogen-context/index-v1/commits");
            let trees_dir = self.cache.join("kogen-context/index-v1/trees");
            fs::create_dir_all(&commits_dir).unwrap();
            fs::create_dir_all(&trees_dir).unwrap();
            let sc = commits_dir.join("0000000000000000000000000000000000000000");
            let st = trees_dir.join("0000000000000000000000000000000000000000-0000000000000000");
            let sl = commits_dir.join("stale-link");
            let target = self.dir.join("link-target.txt");
            fs::write(&target, "keep\n").unwrap();
            fs::write(&sc, "old-commit").unwrap();
            fs::write(&st, "old-tree").unwrap();
            set_mtime(&sc, STALE_SECONDS);
            set_mtime(&st, STALE_SECONDS);
            set_mtime(&target, STALE_SECONDS);
            symlink(&target, &sl).unwrap();
            set_symlink_mtime(&sl);
            self.stale_commit = Some(sc);
            self.stale_tree = Some(st);
            self.stale_link = Some(sl);
            return;
        }
        if let Some(rest) = text.strip_prefix("I run kogen-context with arguments \"") {
            let arg_line = rest.strip_suffix('"').expect(ctx);
            let args: Vec<&str> = arg_line.split_whitespace().collect();
            self.run_cli(&args, None, None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I send request input ") {
            let payload = if let Some(s) = rest.strip_prefix('"').and_then(|x| x.strip_suffix('"'))
            {
                s
            } else if let Some(s) = rest.strip_prefix('\'').and_then(|x| x.strip_suffix('\'')) {
                s
            } else {
                panic!("{ctx}: bad request literal")
            };
            self.run_cli(&["request"], Some(payload.as_bytes()), None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I send an oversized request with sentinel \"") {
            let sentinel = rest.strip_suffix('"').expect(ctx);
            let prefix = format!(
                "{{\"version\":1,\"root\":\"contract/examples/checkout\",\"operation\":\"search\",\"literal\":{}}}",
                json_escape(sentinel)
            );
            let mut payload = prefix.into_bytes();
            payload.resize(1024 * 1024 + 1, b' ');
            self.run_cli(&["request"], Some(&payload), None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I send a search request for \"") {
            if let Some((literal, order_rest)) = rest.split_once("\" in order \"") {
                let order = order_rest.strip_suffix('"').expect(ctx);
                self.saved_checkout = Some(tree_digest(&self.checkout));
                let req = format!(
                    "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"order\":{}}}",
                    json_escape(self.checkout.to_str().unwrap()),
                    json_escape(literal),
                    json_escape(order)
                );
                self.run_cli(&["request"], Some(req.as_bytes()), None, false);
                return;
            }
            if let Some((literal, limits_rest)) = rest.split_once("\" with max_matches ") {
                let (mm, mlc) = limits_rest.split_once(" and max_line_chars ").expect(ctx);
                self.saved_checkout = Some(tree_digest(&self.checkout));
                let req = format!(
                    "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"limits\":{{\"max_matches\":{},\"max_line_chars\":{}}}}}",
                    json_escape(self.checkout.to_str().unwrap()),
                    json_escape(literal),
                    mm,
                    mlc
                );
                self.run_cli(&["request"], Some(req.as_bytes()), None, false);
                return;
            }
            if let Some(literal) = rest.strip_suffix("\" against a missing root") {
                let missing = self.dir.join("does-not-exist");
                let req = format!(
                    "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{}}}",
                    json_escape(missing.to_str().unwrap()),
                    json_escape(literal)
                );
                self.run_cli(&["request"], Some(req.as_bytes()), None, false);
                return;
            }
        }
        if let Some(rest) = text.strip_prefix("I send a ranked search request for \"") {
            let (literal, mm) = rest.split_once("\" with max_matches ").expect(ctx);
            self.saved_checkout = Some(tree_digest(&self.checkout));
            let req = format!(
                "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"order\":\"ranked\",\"limits\":{{\"max_matches\":{}}}}}",
                json_escape(self.checkout.to_str().unwrap()),
                json_escape(literal),
                mm
            );
            self.run_cli(&["request"], Some(req.as_bytes()), None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I send a read request for \"") {
            let (path, tail) = rest.split_once("\" lines ").expect(ctx);
            let (range_part, limits_part) = tail.split_once(" with max_lines ").expect(ctx);
            let (start, end) = range_part.split_once(" to ").expect(ctx);
            let (max_lines, max_chars) = limits_part.split_once(" and max_line_chars ").expect(ctx);
            self.saved_checkout = Some(tree_digest(&self.checkout));
            let req = format!(
                "{{\"version\":1,\"root\":{},\"operation\":\"read\",\"path\":{},\"start\":{},\"end\":{},\"limits\":{{\"max_lines\":{},\"max_line_chars\":{}}}}}",
                json_escape(self.checkout.to_str().unwrap()),
                json_escape(path),
                start,
                end,
                max_lines,
                max_chars
            );
            self.run_cli(&["request"], Some(req.as_bytes()), None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I run unversioned search on the checkout for \"") {
            let literal = rest.strip_suffix('"').expect(ctx);
            let root = self.checkout.to_str().unwrap().to_owned();
            self.run_cli(&["search", &root, literal], None, None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I run unversioned read on the checkout for \"") {
            let (path, tail) = rest.split_once("\" lines ").expect(ctx);
            let (start, end) = tail.split_once(" to ").expect(ctx);
            let root = self.checkout.to_str().unwrap().to_owned();
            self.run_cli(&["read", &root, path, start, end], None, None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I run an indexed search for \"") {
            if let Some(literal) = rest.strip_suffix("\" with git unavailable") {
                let req = format!(
                    "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"order\":\"path\"}}",
                    json_escape(self.checkout.to_str().unwrap()),
                    json_escape(literal)
                );
                self.run_cli(&["request"], Some(req.as_bytes()), None, true);
                return;
            }
            let literal = rest.strip_suffix('"').expect(ctx);
            let req = format!(
                "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"order\":\"path\"}}",
                json_escape(self.checkout.to_str().unwrap()),
                json_escape(literal)
            );
            self.run_cli(&["request"], Some(req.as_bytes()), None, false);
            return;
        }
        if let Some(rest) = text.strip_prefix("I run a search for \"") {
            if let Some(literal) =
                rest.strip_suffix("\" with cache directed inside the checkout via symlink")
            {
                let alias = self.dir.join("cache-alias");
                symlink(&self.checkout, &alias).unwrap();
                let req = format!(
                    "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"order\":\"path\"}}",
                    json_escape(self.checkout.to_str().unwrap()),
                    json_escape(literal)
                );
                self.run_cli(&["request"], Some(req.as_bytes()), Some(&alias), false);
                return;
            }
            if let Some(literal) = rest.strip_suffix("\" with an unwritable cache") {
                let ro = self.dir.join("ro-cache");
                fs::create_dir_all(&ro).unwrap();
                fs::set_permissions(&ro, fs::Permissions::from_mode(0o500)).unwrap();
                self.unwritable_dir = Some(ro.clone());
                let req = format!(
                    "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":{},\"order\":\"path\"}}",
                    json_escape(self.checkout.to_str().unwrap()),
                    json_escape(literal)
                );
                self.run_cli(&["request"], Some(req.as_bytes()), Some(&ro), false);
                return;
            }
        }
        if text == "I snapshot the cache state" {
            self.saved_cache = Some(cache_snapshot(&self.cache));
            return;
        }
        if let Some(rest) = text.strip_prefix("I edit \"") {
            let (rel, tail) = rest.split_once("\" to \"").expect(ctx);
            let content = unescape_step_text(tail.strip_suffix('"').expect(ctx));
            fs::write(self.checkout.join(rel), format!("{content}\n")).unwrap();
            return;
        }
        if let Some(rest) = text.strip_prefix("I add file \"") {
            let (rel, tail) = rest.split_once("\" with content \"").expect(ctx);
            let content = unescape_step_text(tail.strip_suffix('"').expect(ctx));
            let p = self.checkout.join(rel);
            fs::create_dir_all(p.parent().unwrap()).unwrap();
            fs::write(p, content).unwrap();
            return;
        }
        if let Some(rest) = text.strip_prefix("I delete file \"") {
            let rel = rest.strip_suffix('"').expect(ctx);
            fs::remove_file(self.checkout.join(rel)).unwrap();
            return;
        }
        if let Some(rest) = text.strip_prefix("I remember HEAD as commit \"") {
            let label = rest.strip_suffix('"').expect(ctx);
            let head = self.head();
            self.commits.insert(label.to_owned(), head);
            return;
        }
        if text == "I commit all changes in the Git checkout" {
            run_git(&self.checkout, &self.home, &["add", "-A"]);
            run_git(
                &self.checkout,
                &self.home,
                &["commit", "-q", "-m", "update"],
            );
            return;
        }
        if text == "I truncate the HEAD commit index and tree snapshot by 1 byte" {
            let head = self.head();
            let cp = self.cache.join(self.commit_cache_rel(&head));
            let tp = self.cache.join(self.tree_cache_rel(&head));
            for p in [cp, tp] {
                let bytes = fs::read(&p).unwrap();
                assert!(!bytes.is_empty());
                fs::write(&p, &bytes[..bytes.len() - 1]).unwrap();
            }
            return;
        }
        if let Some(rest) = text.strip_prefix("the command exits with status ") {
            let want: i32 = rest.parse().expect(ctx);
            assert_eq!(
                self.last_output().status.code(),
                Some(want),
                "{ctx}: stdout={:?} stderr={:?}",
                self.stdout_str(),
                self.stderr_str()
            );
            return;
        }
        if text == "stdout is empty" {
            assert!(
                self.last_output().stdout.is_empty(),
                "{ctx}: got stdout {:?}",
                self.stdout_str()
            );
            return;
        }
        if text == "stderr is empty" {
            assert!(
                self.last_output().stderr.is_empty(),
                "{ctx}: got stderr {:?}",
                self.stderr_str()
            );
            return;
        }
        if text == "stdout equals the current package development version line" {
            let want = format!("kogen-context {} (development build)", self.pkg_version);
            assert_eq!(self.stdout_str().trim_end_matches('\n'), want, "{ctx}");
            return;
        }
        if let Some(rest) = text.strip_prefix("stdout equals \"") {
            let want = rest.strip_suffix('"').expect(ctx);
            assert_eq!(self.stdout_str().trim_end_matches('\n'), want, "{ctx}");
            return;
        }
        if let Some(rest) = text.strip_prefix("stdout contains ") {
            let want = if let Some(s) = rest.strip_prefix('"').and_then(|x| x.strip_suffix('"')) {
                s
            } else if let Some(s) = rest.strip_prefix('\'').and_then(|x| x.strip_suffix('\'')) {
                s
            } else {
                panic!("{ctx}: bad quote")
            };
            assert!(
                self.stdout_str().contains(want),
                "{ctx}: stdout {:?} missing {want:?}",
                self.stdout_str()
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("stdout does not contain \"") {
            let forbidden = rest.strip_suffix('"').expect(ctx);
            assert!(
                !self.stdout_str().contains(forbidden),
                "{ctx}: stdout leaked {forbidden:?}"
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("stderr error code is \"") {
            let want = rest.strip_suffix('"').expect(ctx);
            let err = self.stderr_json();
            let got = err
                .get("error")
                .and_then(|e| e.get("code"))
                .and_then(JsonVal::as_str);
            assert_eq!(got, Some(want), "{ctx}: stderr={}", self.stderr_str());
            return;
        }
        if let Some(rest) = text.strip_prefix("stderr error message contains \"") {
            let want = rest.strip_suffix('"').expect(ctx);
            let err = self.stderr_json();
            let got = err
                .get("error")
                .and_then(|e| e.get("message"))
                .and_then(JsonVal::as_str)
                .unwrap_or("");
            assert!(got.contains(want), "{ctx}: message={got:?}");
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet version is ") {
            let want: i64 = rest.parse().expect(ctx);
            let pkt = self.packet();
            assert_eq!(
                pkt.get("version").and_then(JsonVal::as_i64),
                Some(want),
                "{ctx}"
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet error code is \"") {
            let want = rest.strip_suffix('"').expect(ctx);
            let pkt = self.packet();
            let got = pkt
                .get("error")
                .and_then(|e| e.get("code"))
                .and_then(JsonVal::as_str);
            assert_eq!(got, Some(want), "{ctx}: stdout={}", self.stdout_str());
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet error message equals \"") {
            let want = rest.strip_suffix('"').expect(ctx);
            let pkt = self.packet();
            let got = pkt
                .get("error")
                .and_then(|e| e.get("message"))
                .and_then(JsonVal::as_str);
            assert_eq!(got, Some(want), "{ctx}");
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet error message contains \"") {
            let want = rest.strip_suffix('"').expect(ctx);
            let pkt = self.packet();
            let got = pkt
                .get("error")
                .and_then(|e| e.get("message"))
                .and_then(JsonVal::as_str)
                .unwrap_or("");
            assert!(got.contains(want), "{ctx}: message={got:?}");
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet error message does not contain \"") {
            let forbidden = rest.strip_suffix('"').expect(ctx);
            let pkt = self.packet();
            let got = pkt
                .get("error")
                .and_then(|e| e.get("message"))
                .and_then(JsonVal::as_str)
                .unwrap_or("");
            assert!(
                !got.contains(forbidden),
                "{ctx}: message leaked {forbidden:?}"
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet matches are exactly \"") {
            let want_raw = rest.strip_suffix('"').expect(ctx);
            let want: Vec<&str> = if want_raw.is_empty() {
                Vec::new()
            } else {
                want_raw.split(',').collect()
            };
            let pkt = self.packet();
            let got: Vec<String> = pkt
                .get("matches")
                .and_then(JsonVal::as_array)
                .expect(ctx)
                .iter()
                .map(|m| {
                    format!(
                        "{}:{}",
                        m.get("path").and_then(JsonVal::as_str).unwrap(),
                        m.get("line").and_then(JsonVal::as_i64).unwrap()
                    )
                })
                .collect();
            assert_eq!(got, want, "{ctx}: stdout={}", self.stdout_str());
            return;
        }
        if let Some(rest) = text.strip_prefix("the first match text equals \"") {
            let want = rest.strip_suffix('"').expect(ctx);
            let pkt = self.packet();
            let got = pkt
                .get("matches")
                .and_then(JsonVal::as_array)
                .and_then(|a| a.first())
                .and_then(|m| m.get("text"))
                .and_then(JsonVal::as_str);
            assert_eq!(got, Some(want), "{ctx}");
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet truncated flag is ") {
            let want = match rest {
                "true" => true,
                "false" => false,
                _ => panic!("{ctx}: invalid bool"),
            };
            let pkt = self.packet();
            assert_eq!(
                pkt.get("truncated").and_then(JsonVal::as_bool),
                Some(want),
                "{ctx}"
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet reports search limits max_matches ") {
            let (mm, mlc) = rest.split_once(" and max_line_chars ").expect(ctx);
            let pkt = self.packet();
            let limits = pkt.get("limits").expect(ctx);
            assert_eq!(
                limits.get("max_matches").and_then(JsonVal::as_i64),
                Some(mm.parse().unwrap()),
                "{ctx}"
            );
            assert_eq!(
                limits.get("max_line_chars").and_then(JsonVal::as_i64),
                Some(mlc.parse().unwrap()),
                "{ctx}"
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("the read packet reports path \"") {
            let (path, tail) = rest.split_once("\" start ").expect(ctx);
            let (start, tail) = tail.split_once(" end ").expect(ctx);
            let (end, total) = tail.split_once(" total_lines ").expect(ctx);
            let pkt = self.packet();
            assert_eq!(
                pkt.get("path").and_then(JsonVal::as_str),
                Some(path),
                "{ctx}"
            );
            assert_eq!(
                pkt.get("start").and_then(JsonVal::as_i64),
                Some(start.parse().unwrap()),
                "{ctx}"
            );
            assert_eq!(
                pkt.get("end").and_then(JsonVal::as_i64),
                Some(end.parse().unwrap()),
                "{ctx}"
            );
            assert_eq!(
                pkt.get("total_lines").and_then(JsonVal::as_i64),
                Some(total.parse().unwrap()),
                "{ctx}"
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("the read packet lines are exactly \"") {
            let want_raw = rest.strip_suffix('"').expect(ctx);
            let want: Vec<&str> = want_raw.split(',').collect();
            let pkt = self.packet();
            let got: Vec<String> = pkt
                .get("lines")
                .and_then(JsonVal::as_array)
                .expect(ctx)
                .iter()
                .map(|l| {
                    format!(
                        "{}:{}",
                        l.get("line").and_then(JsonVal::as_i64).unwrap(),
                        l.get("text").and_then(JsonVal::as_str).unwrap()
                    )
                })
                .collect();
            assert_eq!(got, want, "{ctx}");
            return;
        }
        if let Some(rest) = text.strip_prefix("the packet reports read limits max_lines ") {
            let (ml, mlc) = rest.split_once(" and max_line_chars ").expect(ctx);
            let pkt = self.packet();
            let limits = pkt.get("limits").expect(ctx);
            assert_eq!(
                limits.get("max_lines").and_then(JsonVal::as_i64),
                Some(ml.parse().unwrap()),
                "{ctx}"
            );
            assert_eq!(
                limits.get("max_line_chars").and_then(JsonVal::as_i64),
                Some(mlc.parse().unwrap()),
                "{ctx}"
            );
            return;
        }
        if text == "the checkout contents are unchanged"
            || text == "the Git checkout including .git is unchanged"
        {
            let before = self.saved_checkout.as_ref().expect(ctx);
            let after = tree_digest(&self.checkout);
            assert_eq!(&after, before, "{ctx}: checkout modified");
            return;
        }
        if let Some(rest) = text
            .strip_prefix("the search output is byte-identical to a plain unindexed scan for \"")
        {
            let literal = rest.strip_suffix('"').expect(ctx);
            let expected = self.plain_scan_bytes(literal);
            assert_eq!(
                self.last_output().stdout,
                expected,
                "{ctx}: indexed != scan"
            );
            return;
        }
        if text == "the cache holds the commit index and tree snapshot for HEAD" {
            let head = self.head();
            let commit_rel = self.commit_cache_rel(&head);
            let tree_rel = self.tree_cache_rel(&head);
            assert_valid_index_file(&self.cache.join(&commit_rel), 1, ctx);
            assert_valid_index_file(&self.cache.join(&tree_rel), 2, ctx);
            return;
        }
        if text == "the cache state is unchanged" {
            let before = self.saved_cache.as_ref().expect(ctx);
            let after = cache_snapshot(&self.cache);
            assert_eq!(&after, before, "{ctx}: cache changed");
            return;
        }
        if let Some(rest) = text.strip_prefix("warm search without git skips \"") {
            let rel = rest
                .strip_suffix("\" when the cached snapshot trusts its stat")
                .expect(ctx);
            let head = self.head();
            let tree_path = self.cache.join(self.tree_cache_rel(&head));
            let file_path = self.checkout.join(rel);
            fs::write(&file_path, "package view\n\nfunc other() { render() }\n").unwrap();
            let meta = fs::symlink_metadata(&file_path).unwrap();
            patch_snapshot_stat(&tree_path, rel, &meta, ctx);
            let req = format!(
                "{{\"version\":1,\"root\":{},\"operation\":\"search\",\"literal\":\"render\",\"order\":\"path\"}}",
                json_escape(self.checkout.to_str().unwrap())
            );
            self.run_cli(&["request"], Some(req.as_bytes()), None, true);
            assert_eq!(self.last_output().status.code(), Some(0), "{ctx}");
            assert!(self.last_output().stderr.is_empty(), "{ctx}");
            let pkt = self.packet();
            let hit = pkt
                .get("matches")
                .and_then(JsonVal::as_array)
                .expect(ctx)
                .iter()
                .any(|m| m.get("path").and_then(JsonVal::as_str) == Some(rel));
            assert!(
                !hit,
                "{ctx}: warm search without git fell back to scanning {rel}: {}",
                self.stdout_str()
            );
            return;
        }
        if let Some(rest) = text.strip_prefix("the cache holds commit indexes for both \"") {
            let (first, tail) = rest.split_once("\" and \"").expect(ctx);
            let second = tail.strip_suffix('"').expect(ctx);
            let c1 = self.commits.get(first).expect(ctx);
            let c2 = self.commits.get(second).expect(ctx);
            assert_ne!(c1, c2, "{ctx}: commits must differ");
            assert_valid_index_file(&self.cache.join(self.commit_cache_rel(c1)), 1, ctx);
            assert_valid_index_file(&self.cache.join(self.commit_cache_rel(c2)), 1, ctx);
            return;
        }
        if text == "no index files were written inside the checkout" {
            assert!(
                !self.checkout.join("kogen-context").exists(),
                "{ctx}: cache created inside checkout"
            );
            let before = self.saved_checkout.as_ref().expect(ctx);
            assert_eq!(
                &tree_digest(&self.checkout),
                before,
                "{ctx}: checkout mutated"
            );
            return;
        }
        if text == "the cache is empty" {
            assert!(
                list_files_rel(&self.cache).is_empty(),
                "{ctx}: cache not empty: {:?}",
                list_files_rel(&self.cache)
            );
            return;
        }
        if text == "the stale regular index files were pruned" {
            assert!(
                !self.stale_commit.as_ref().unwrap().exists(),
                "{ctx}: stale commit index was not pruned"
            );
            assert!(
                !self.stale_tree.as_ref().unwrap().exists(),
                "{ctx}: stale tree snapshot was not pruned"
            );
            return;
        }
        if text == "the stale symlink is preserved" {
            let link = self.stale_link.as_ref().unwrap();
            assert!(
                fs::symlink_metadata(link)
                    .map(|m| m.file_type().is_symlink())
                    .unwrap_or(false),
                "{ctx}: stale symlink was removed"
            );
            return;
        }
        panic!("{ctx}: unbound step: {text}");
    }
}

impl Drop for World {
    fn drop(&mut self) {
        if let Some(dir) = &self.unwritable_dir {
            let _ = fs::set_permissions(dir, fs::Permissions::from_mode(0o700));
        }
    }
}

struct TempBase(PathBuf);

impl TempBase {
    fn new() -> Self {
        let base = fs::canonicalize(std::env::temp_dir())
            .unwrap()
            .join(format!("kogen-context-spec-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        fs::create_dir_all(&base).unwrap();
        TempBase(base)
    }
}

impl Drop for TempBase {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn run_one_scenario(
    bin: &Path,
    pkg_version: &str,
    base: &Path,
    idx: usize,
    sc: &Scenario,
    prebuilt: Option<PathBuf>,
) -> Result<(), String> {
    let result = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let mut world = World::new(
            bin.to_path_buf(),
            pkg_version.to_owned(),
            base,
            idx,
            prebuilt,
        );
        for step in &sc.steps {
            let ctx = format!("{}:{} ({})", sc.file, step.line, sc.name);
            world.execute(step, &ctx);
        }
    }));
    match result {
        Ok(()) => Ok(()),
        Err(payload) => {
            let msg = if let Some(s) = payload.downcast_ref::<String>() {
                s.clone()
            } else if let Some(s) = payload.downcast_ref::<&str>() {
                (*s).to_owned()
            } else {
                format!("{}:{} ({}): panicked", sc.file, sc.line, sc.name)
            };
            Err(msg)
        }
    }
}

fn run_all() -> Result<(), Vec<String>> {
    let root = PathBuf::from(
        std::env::var_os("KOGEN_SPEC_ROOT")
            .unwrap_or_else(|| std::env::current_dir().unwrap().into_os_string()),
    );
    let target_dir = match std::env::var_os("KOGEN_SPEC_TARGET_DIR") {
        Some(v) => PathBuf::from(v),
        None => match std::env::var_os("CARGO_TARGET_DIR") {
            Some(v) => {
                let p = PathBuf::from(v);
                if p.is_absolute() { p } else { root.join(p) }
            }
            None => root.join("target"),
        },
    };
    let pkg_version = read_package_version(&root);
    let feature_dir = root.join("spec/features");
    let mut files: Vec<PathBuf> = fs::read_dir(&feature_dir)
        .unwrap()
        .map(|e| e.unwrap().path())
        .filter(|p| p.extension().and_then(|e| e.to_str()) == Some("feature"))
        .collect();
    files.sort();
    assert!(!files.is_empty(), "spec/features has no .feature files");

    let mut all_scenarios = Vec::new();
    for path in &files {
        let label = format!(
            "spec/features/{}",
            path.file_name().unwrap().to_str().unwrap()
        );
        let text = fs::read_to_string(path).unwrap();
        all_scenarios.extend(parse_feature(&label, &text));
    }

    let base = TempBase::new();
    let aged_indices: Vec<usize> = all_scenarios
        .iter()
        .enumerate()
        .filter(|(_, sc)| {
            sc.steps
                .iter()
                .any(|s| s.text == "I snapshot the cache state")
        })
        .map(|(i, _)| i)
        .collect();

    let build_root = root.clone();
    let build_handle = std::thread::spawn(move || {
        Command::new("cargo")
            .args(["build", "--locked", "--offline", "--bin", "kogen-context"])
            .current_dir(&build_root)
            .output()
            .expect("spawn cargo build")
    });

    let mut aged_dirs: HashMap<usize, PathBuf> = HashMap::new();
    let mut max_ctime = 0i128;
    if !aged_indices.is_empty() {
        let git_home = base.0.join("aged-git-home");
        fs::create_dir_all(&git_home).unwrap();
        let results: Vec<(usize, PathBuf, i128)> = std::thread::scope(|s| {
            let handles: Vec<_> = aged_indices
                .iter()
                .map(|&idx| {
                    let checkout = base.0.join(format!("aged-git-{idx}"));
                    let home = git_home.clone();
                    s.spawn(move || {
                        let c = init_git_checkout(&checkout, &home);
                        (idx, checkout, c)
                    })
                })
                .collect();
            handles.into_iter().map(|h| h.join().unwrap()).collect()
        });
        for (idx, checkout, c) in results {
            aged_dirs.insert(idx, checkout);
            max_ctime = max_ctime.max(c);
        }
    }

    let build_out = build_handle.join().unwrap();
    if !build_out.status.success() {
        return Err(vec![format!(
            "cargo build failed:\n{}",
            String::from_utf8_lossy(&build_out.stderr)
        )]);
    }
    let bin = target_dir.join("debug/kogen-context");
    if !bin.is_file() {
        return Err(vec![format!("built binary missing at {bin:?}")]);
    }

    let mut failures = Vec::new();
    let non_aged_results: Vec<Result<(), String>> = std::thread::scope(|s| {
        let handles: Vec<_> = all_scenarios
            .iter()
            .enumerate()
            .filter(|(idx, _)| !aged_dirs.contains_key(idx))
            .map(|(idx, sc)| {
                let bin_ref = &bin;
                let ver_ref = pkg_version.as_str();
                let base_ref = &base.0;
                s.spawn(move || run_one_scenario(bin_ref, ver_ref, base_ref, idx, sc, None))
            })
            .collect();
        handles.into_iter().map(|h| h.join().unwrap()).collect()
    });
    for res in non_aged_results {
        if let Err(e) = res {
            failures.push(e);
        }
    }

    if !aged_dirs.is_empty() {
        let target_ns = max_ctime + TRUST_WINDOW_NS;
        loop {
            let now = now_ns();
            if now >= target_ns {
                break;
            }
            std::thread::sleep(Duration::from_nanos((target_ns - now) as u64));
        }
        let aged_results: Vec<Result<(), String>> = std::thread::scope(|s| {
            let handles: Vec<_> = aged_indices
                .iter()
                .map(|&idx| {
                    let sc = &all_scenarios[idx];
                    let prebuilt = aged_dirs.remove(&idx);
                    let bin_ref = &bin;
                    let ver_ref = pkg_version.as_str();
                    let base_ref = &base.0;
                    s.spawn(move || run_one_scenario(bin_ref, ver_ref, base_ref, idx, sc, prebuilt))
                })
                .collect();
            handles.into_iter().map(|h| h.join().unwrap()).collect()
        });
        for res in aged_results {
            if let Err(e) = res {
                failures.push(e);
            }
        }
    }

    if failures.is_empty() {
        Ok(())
    } else {
        Err(failures)
    }
}

fn main() -> ExitCode {
    match run_all() {
        Ok(()) => ExitCode::SUCCESS,
        Err(failures) => {
            for msg in failures {
                eprintln!("{msg}");
            }
            ExitCode::FAILURE
        }
    }
}
