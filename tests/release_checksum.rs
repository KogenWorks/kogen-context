use std::process::Command;

#[test]
fn checksum_of_filename_with_backslash() {
    let output = Command::new("sh")
        .args([
            "-c",
            r#"set -e
            d=$(mktemp -d)
            trap 'rm -rf "$d"' EXIT
            printf abc > "$d/with\backslash"
            . scripts/release-lib.sh
            sha256_of "$d/with\backslash""#,
        ])
        .output()
        .unwrap();
    assert!(output.status.success());
    assert_eq!(
        output.stdout,
        b"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad\n"
    );
}
