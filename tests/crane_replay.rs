use std::process::Command;

#[test]
fn invalid_binary_diagnostic_preserves_backslashes() {
    let root = std::env::current_dir().unwrap();
    let output = Command::new("sh")
        .arg(root.join("scripts/crane-replay.sh"))
        .arg(r"missing\name")
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(1));
    assert_eq!(
        output.stderr,
        format!(
            "crane-replay.sh: {}/missing\\name is not an executable file\n",
            root.display()
        )
        .as_bytes()
    );
}
