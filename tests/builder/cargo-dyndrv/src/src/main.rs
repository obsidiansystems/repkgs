fn main() {
    println!("test-cargo-dyndrv {} {}", env!("CARGO_PKG_VERSION"), greet::word());
}
