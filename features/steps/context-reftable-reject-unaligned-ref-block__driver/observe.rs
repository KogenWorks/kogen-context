pub(super) fn observe(table: &[u8], name: &[u8]) -> String {
    match lookup(table, name) {
        None => "unreadable".into(),
        Some(None) => "absent".into(),
        Some(Some(Value::Id(id))) => format!("id {id}"),
        Some(Some(_)) => panic!("expected a direct ref record"),
    }
}
