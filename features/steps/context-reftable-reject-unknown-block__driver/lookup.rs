#![allow(dead_code)]

const MAX_REF_HOPS: usize = 5;

mod reftable;

fn main() {
    let mut args = std::env::args_os().skip(1);
    let mode = args.next().unwrap();
    let path = args.next().unwrap();
    let name = args.next().unwrap();
    println!(
        "{}",
        reftable::observe(
            mode.to_str().unwrap(),
            std::path::Path::new(&path),
            name.as_encoded_bytes(),
        )
    );
}
