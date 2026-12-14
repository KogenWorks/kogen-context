#![allow(dead_code)]

#[path = "../../../src/index/git.rs"]
mod git;

fn main() {
    let git_dir = std::env::args_os().nth(1).unwrap();
    match git::read_head(std::path::Path::new(&git_dir)) {
        Some(id) => println!("{id}"),
        None => println!("unresolved"),
    }
}
