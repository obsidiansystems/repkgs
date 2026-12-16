//! Writes a minimal Windows Installer database with the `msi` crate, reads it back and prints
//! its summary, tables and properties: `msi-hello <file.msi>`.

use msi::{Column, Insert, Package, PackageType, Select};
use std::{
    env,
    fs::{File, OpenOptions},
    io,
    process::ExitCode,
};

fn create(path: &str) -> io::Result<()> {
    let mut package = Package::create(
        PackageType::Installer,
        OpenOptions::new()
            .read(true)
            .write(true)
            .create(true)
            .truncate(true)
            .open(path)?,
    )?;
    package
        .summary_info_mut()
        .set_title("msi-hello".to_string());
    package.summary_info_mut().set_author("repkgs".to_string());
    package.create_table(
        "Property",
        vec![
            Column::build("Property").primary_key().id_string(72),
            Column::build("Value").text_string(0),
        ],
    )?;
    package.insert_rows(
        Insert::into("Property")
            .row(vec!["ProductName".into(), "msi-hello".into()])
            .row(vec!["ProductVersion".into(), "0.1.0".into()])
            .row(vec!["Manufacturer".into(), "repkgs".into()]),
    )?;
    package.flush()
}

fn list(path: &str) -> io::Result<Vec<String>> {
    let mut package = Package::open(File::open(path)?)?;
    let mut out = vec![format!(
        "title: {}",
        package.summary_info().title().unwrap_or("")
    )];
    out.extend(package.tables().map(|t| format!("table: {}", t.name())));
    for row in package.select_rows(Select::table("Property"))? {
        out.push(format!(
            "{} = {}",
            row[0].as_str().unwrap_or(""),
            row[1].as_str().unwrap_or("")
        ));
    }
    Ok(out)
}

fn main() -> ExitCode {
    let Some(path) = env::args().nth(1) else {
        eprintln!("usage: msi-hello <file.msi>");
        return ExitCode::FAILURE;
    };
    match create(&path).and_then(|()| list(&path)) {
        Ok(lines) => {
            lines.iter().for_each(|l| println!("{l}"));
            ExitCode::SUCCESS
        }
        Err(e) => {
            eprintln!("msi-hello: {e}");
            ExitCode::FAILURE
        }
    }
}

#[test]
fn round_trip() {
    let path = env::temp_dir().join(format!("msi-hello-{}.msi", std::process::id()));
    let path = path.to_str().unwrap();
    create(path).unwrap();
    let lines = list(path).unwrap();
    std::fs::remove_file(path).unwrap();
    assert!(lines.contains(&"title: msi-hello".to_string()));
    assert!(lines.contains(&"ProductName = msi-hello".to_string()));
}
