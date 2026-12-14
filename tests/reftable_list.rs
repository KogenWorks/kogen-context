#[allow(dead_code)]
#[path = "../src/index/git.rs"]
mod git;

use std::fs;
use std::path::PathBuf;
use std::process::Command;

struct Fixture(PathBuf);

impl Drop for Fixture {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

#[test]
fn read_head_normalizes_reftable_list_and_requires_every_table() {
    let fixture =
        Fixture(std::env::temp_dir().join(format!("reftable-list-{}", std::process::id())));
    fs::create_dir(&fixture.0).unwrap();
    let git = |args: &[&str]| {
        let out = Command::new("git")
            .args([
                "-c",
                "user.name=k",
                "-c",
                "user.email=k@example.invalid",
                "-c",
                "commit.gpgsign=false",
            ])
            .args(args)
            .current_dir(&fixture.0)
            .env("GIT_CONFIG_NOSYSTEM", "1")
            .env("GIT_CONFIG_GLOBAL", "/dev/null")
            .output()
            .unwrap();
        assert!(
            out.status.success(),
            "{}",
            String::from_utf8_lossy(&out.stderr)
        );
        String::from_utf8(out.stdout).unwrap().trim().to_owned()
    };
    git(&["init", "-q", "--ref-format=reftable"]);
    git(&["config", "reftable.geometricFactor", "1"]);
    git(&["commit", "-q", "--allow-empty", "-m", "one"]);
    git(&["commit", "-q", "--allow-empty", "-m", "two"]);
    let expected = git(&["rev-parse", "HEAD"]);
    let git_dir = fixture.0.join(".git");
    let dir = git_dir.join("reftable");
    let list = dir.join("tables.list");
    let original = fs::read_to_string(&list).unwrap();
    let names: Vec<_> = original.lines().collect();
    assert!(names.len() >= 2);
    assert_eq!(git::read_head(&git_dir), Some(expected.clone()));
    for content in [
        format!("{original}\n"),
        names.join("\n\n \t \n") + "\n",
        names
            .iter()
            .map(|name| format!(" \t{name} \t\r\n"))
            .collect(),
    ] {
        fs::write(&list, content).unwrap();
        assert_eq!(git::read_head(&git_dir), Some(expected.clone()));
    }
    fs::create_dir(dir.join("unreadable")).unwrap();
    for name in ["missing", "unreadable"] {
        fs::write(&list, format!("{original}{name}\n")).unwrap();
        assert_eq!(git::read_head(&git_dir), None, "{name}");
    }

    fs::write(&list, &original).unwrap();
    git(&["pack-refs", "--all"]);
    let packed = fs::read_to_string(&list).unwrap();
    assert_eq!(git::read_head(&git_dir), Some(expected.clone()));
    let table = dir.join(packed.trim());
    fs::create_dir(dir.join("sub")).unwrap();
    let outside = git_dir.join("outside.ref");
    let nested = dir.join("sub/table.ref");
    fs::copy(&table, &outside).unwrap();
    fs::copy(&table, &nested).unwrap();
    for name in ["../outside.ref", "sub/table.ref", outside.to_str().unwrap()] {
        fs::write(&list, format!("{packed}{name}\n")).unwrap();
        assert_eq!(git::read_head(&git_dir), None, "{name}");
    }
}
