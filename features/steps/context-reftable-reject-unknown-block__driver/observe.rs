pub fn observe(mode: &str, path: &Path, name: &[u8]) -> String {
    let result = match mode {
        "table" => lookup(&fs::read(path).unwrap(), name),
        "stack" => Stack::open(path).expect("open fixture stack").lookup(name),
        _ => panic!("unknown observation mode"),
    };
    match result {
        None => "unreadable".into(),
        Some(None) => "absent".into(),
        Some(Some(Value::Id(id))) => format!("id {id}"),
        Some(Some(Value::Deleted)) => "deleted".into(),
        Some(Some(Value::Symbolic(target))) => {
            format!("symbolic {}", String::from_utf8_lossy(&target))
        }
    }
}
