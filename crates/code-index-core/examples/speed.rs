// Storage-level timing of grep_code, grep_text and grep_body on a ready index.
// speed <index.db> <label> <iterations> <tools: ctb> <case=regex[|glob[|language]]>...
use code_index_core::storage::{GrepBodyOptions, Storage};
use std::hash::{Hash, Hasher};
use std::time::Instant;

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let storage = Storage::open_file_readonly(std::path::Path::new(&args[1])).unwrap();
    let (label, iterations, tools) = (&args[2], args[3].parse::<usize>().unwrap(), &args[4]);
    for case in &args[5..] {
        let (name, rest) = case.split_once('=').unwrap();
        let mut parts = rest.split('|');
        let regex = parts.next().unwrap();
        let glob = parts.next().filter(|s| !s.is_empty());
        let language = parts.next().filter(|s| !s.is_empty());
        for tool in tools.chars() {
            let mut times = Vec::new();
            let mut digest = 0u64;
            let mut size = 0usize;
            for _ in 0..iterations {
                let start = Instant::now();
                let text = match tool {
                    'c' => {
                        let r = storage.grep_code_filtered(regex, glob, language, 30, 0, 1 << 20);
                        format!("{:?}", r.unwrap())
                    }
                    't' => {
                        let r = storage.grep_text_filtered(regex, glob, language, 30, 0, 1 << 20);
                        format!("{:?}", r.unwrap())
                    }
                    _ => {
                        let r = storage.grep_body_with_options(GrepBodyOptions {
                            pattern: None,
                            regex_pattern: Some(regex),
                            language,
                            path_glob: glob,
                            limit: 30,
                            offset: 0,
                            context_lines: 0,
                            max_total_bytes: 1 << 20,
                        });
                        format!("{:?}", r.unwrap())
                    }
                };
                times.push(start.elapsed().as_secs_f64() * 1e3);
                let mut hasher = std::collections::hash_map::DefaultHasher::new();
                text.hash(&mut hasher);
                digest = hasher.finish();
                size = text.len();
            }
            times.sort_by(f64::total_cmp);
            println!(
                "RES\t{label}\t{name}\t{tool}\t{:.3}\t{:.3}\t{digest:x}\t{size}",
                times[0],
                times[times.len() / 2]
            );
        }
    }
}
