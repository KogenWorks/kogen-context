#![allow(dead_code)]

const MAX_REF_HOPS: usize = 5;

mod reftable {
    include!("reftable-body.rs");

    pub(super) fn observe(table: &[u8], name: &[u8]) -> String {
        match lookup(table, name) {
            None => "unreadable".into(),
            Some(None) => "absent".into(),
            Some(Some(Value::Id(id))) => format!("id {id}"),
            Some(Some(Value::Deleted | Value::Symbolic(_))) => panic!("expected a direct ref"),
        }
    }
}

fn main() {
    use std::io::Read;
    let name = std::env::args_os().nth(1).unwrap();
    let mut table = Vec::new();
    std::io::stdin().read_to_end(&mut table).unwrap();
    println!("{}", reftable::observe(&table, name.as_encoded_bytes()));
}
