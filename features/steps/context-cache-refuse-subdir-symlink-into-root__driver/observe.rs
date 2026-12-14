fn main() {
    let mut args = std::env::args_os().skip(1);
    let dir = PathBuf::from(args.next().unwrap());
    let root = PathBuf::from(args.next().unwrap());
    println!("{}", if Cache::at(&dir, &root).is_some() { "Some" } else { "None" });
}
