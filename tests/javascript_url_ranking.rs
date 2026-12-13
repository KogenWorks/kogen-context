use std::fs;
use std::io::Write;
use std::process::{Command, Stdio};

#[test]
fn single_quoted_urls_rank_source_calls_above_tests() {
    let root = std::env::temp_dir().join(format!("kogen-context-js-urls-{}", std::process::id()));
    fs::create_dir_all(&root).unwrap();
    for extension in ["js", "mjs", "cjs", "jsx", "ts", "mts", "cts", "tsx"] {
        fs::write(root.join(format!("app.test.{extension}")), "render();\n").unwrap();
        fs::write(
            root.join(format!("main.{extension}")),
            "const url = 'https://example.test'; render();\n",
        )
        .unwrap();
        let request = r#"{"version":1,"root":".","operation":"search","literal":"render","order":"ranked","limits":{"max_matches":1}}"#;
        let mut child = Command::new(env!("CARGO_BIN_EXE_kogen-context"))
            .current_dir(&root)
            .arg("request")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
            .unwrap();
        child
            .stdin
            .take()
            .unwrap()
            .write_all(request.as_bytes())
            .unwrap();
        let output = child.wait_with_output().unwrap();
        assert!(output.status.success());
        let packet = String::from_utf8(output.stdout).unwrap();
        assert!(
            packet.contains(&format!("\"path\":\"main.{extension}\"")),
            "{packet}"
        );
        fs::remove_file(root.join(format!("app.test.{extension}"))).unwrap();
        fs::remove_file(root.join(format!("main.{extension}"))).unwrap();
    }
    fs::remove_dir(root).unwrap();
}
