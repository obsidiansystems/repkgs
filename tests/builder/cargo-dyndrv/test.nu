use checks.nu *
let r = (^$"($env.pkg)/bin/test-cargo-dyndrv" | complete)
assert "runs" ($r.exit_code == 0)
# from the library, whose build script wrote it into OUT_DIR
assert "greet's build script ran" ($r.stdout | str contains "greet")
done
