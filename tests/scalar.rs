use cranelift_codegen::{isa, settings};
use cranelift_module::{DataDescription, Linkage, Module, default_libcall_names};
use cranelift_object::{ObjectBuilder, ObjectModule};
use std::{fs, process::Command};

#[test]
fn exported_integer_is_defined_in_read_only_constant_data() {
    let isa = isa::lookup_by_name("aarch64-apple-darwin")
        .unwrap()
        .finish(settings::Flags::new(settings::builder()))
        .unwrap();
    let builder = ObjectBuilder::new(isa, "integer", default_libcall_names()).unwrap();
    let mut module = ObjectModule::new(builder);
    let symbol = module.declare_data("answer", Linkage::Export, false, false).unwrap();
    let mut data = DataDescription::new();
    data.set_used(true);
    data.set_align(4);
    data.define(0x12345678_u32.to_le_bytes().into());
    module.define_data(symbol, &data).unwrap();

    let path = std::env::temp_dir().join(format!("cranelift-integer-{}.o", std::process::id()));
    fs::write(&path, module.finish().emit().unwrap()).unwrap();
    let result = Command::new("python3")
        .arg("replay/inspect.py").arg(&path).output().unwrap();
    fs::remove_file(path).unwrap();
    assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
    println!("{}", String::from_utf8_lossy(&result.stdout));
}

