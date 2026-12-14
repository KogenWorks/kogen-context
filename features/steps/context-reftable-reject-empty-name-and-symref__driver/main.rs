#![allow(dead_code)]

const MAX_REF_HOPS: usize = 5;
mod reftable;

fn main() {
    let mut args = std::env::args_os().skip(1);
    let table = std::fs::read(args.next().unwrap()).unwrap();
    let wanted = args.next().unwrap();
    println!("{}", reftable::observe(&table, wanted.as_encoded_bytes()));
}
