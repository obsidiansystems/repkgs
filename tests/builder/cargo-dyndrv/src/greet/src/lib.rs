pub fn word() -> &'static str {
    include!(concat!(env!("OUT_DIR"), "/word.rs"))
}
