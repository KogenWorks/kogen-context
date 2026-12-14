pub(super) fn observe(table: &[u8], wanted: &[u8]) -> String {
    match lookup(table, wanted) {
        None => "unreadable".into(),
        Some(None) => "absent".into(),
        Some(Some(Value::Deleted)) => "deleted".into(),
        Some(Some(Value::Id(id))) => format!("id {id}"),
        Some(Some(Value::Symbolic(target))) => {
            format!("symbolic {:?}", String::from_utf8(target).unwrap())
        }
    }
}
