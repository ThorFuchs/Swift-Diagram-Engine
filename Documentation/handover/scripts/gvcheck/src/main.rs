mod render;
mod validate;
fn main() {
    if std::env::args().nth(1).as_deref() == Some("-") {
        use std::io::Read;
        let mut src = String::new(); std::io::stdin().read_to_string(&mut src).unwrap();
        let engine = std::env::args().nth(2).unwrap_or("dot".into());
        let idx = render::ENGINES.iter().rposition(|e| *e == engine).unwrap_or(0) as u32;
        let opts = render::Options { engine: idx, maximum_length: 1<<22, limits: validate::Limits { maximum_nodes: 5000, maximum_edges: 10000 }, maximum_dimension: 16384.0 };
        match render::render(&src, &opts) { Ok(o) => { print!("{}", o.svg); } Err(f) => { eprint!("{}", f.message); std::process::exit(1); } }
        return;
    }
    let mut fails = 0; let mut n = 0;
    let outdir = std::env::var("OUT").ok();
    for arg in std::env::args().skip(1) {
        n += 1;
        let (path, eng) = match arg.split_once('@') { Some((p, e)) => (p.to_string(), e.to_string()), None => (arg.clone(), "dot".to_string()) };
        let idx = render::ENGINES.iter().rposition(|e| *e == eng).expect("engine") as u32;
        let src = std::fs::read_to_string(&path).unwrap();
        let opts = render::Options { engine: idx, maximum_length: 1<<20, limits: validate::Limits { maximum_nodes: 5000, maximum_edges: 10000 }, maximum_dimension: 16384.0 };
        match render::render(&src, &opts) {
            Ok(o) => { println!("ok {path} {:.0}x{:.0} warnings: {}", o.width, o.height, o.warnings.replace('\n', " | "));
                if let Some(d) = &outdir { let name = std::path::Path::new(&path).file_stem().unwrap().to_string_lossy().to_string(); std::fs::write(format!("{d}/{name}.svg"), o.svg).unwrap(); } }
            Err(f) => { fails += 1; println!("FAIL {path}: {:?} {} at {}:{}", f.status, f.message, f.line, f.column); }
        }
    }
    println!("{}/{} passed", n - fails, n);
}
