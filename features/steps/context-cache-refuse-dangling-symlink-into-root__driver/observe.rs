fn main() {
    let mut args = std::env::args_os().skip(1);
    let dir = PathBuf::from(args.next().unwrap());
    let root = PathBuf::from(args.next().unwrap());
    match Cache::at(&dir, &root) {
        None => println!("None"),
        Some(cache) => println!("Some\n{}", cache.dir.display()),
    }
}
