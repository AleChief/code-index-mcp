mkdir p; printf 'static A: L = L::new(|| inStatic());\nfn m() { assert_eq!(inAssert(), 1); println!("{}", inPrint(1)); }\n' > p/a.rs
idx p; for n in inStatic inAssert inPrint; do echo "$n: $(callers p $n)"; done
