///|
/// Native CLI entry: maps Output to stdout/stderr/exit-code.
/// All logic lives in src/cli so it stays testable without spawning
/// processes. File access for `replay` lives only in this native adapter
/// and uses moonbitlang/core/async/fs; other targets compile the sync entry
/// and report that replay needs the native file reader.

///|
fn collect_args(all : Array[String]) -> Array[String] {
  let args : Array[String] = []
  // Drop the program name (argv[0]) when present.
  let start = if all.length() > 0 { 1 } else { 0 }
  for i in start..<all.length() {
    args.push(all[i])
  }
  args
}

///|
fn emit(out : @cli.Output) -> Unit {
  if out.stdout() != "" {
    println(out.stdout())
  }
  if out.stderr() != "" {
    eprintln(out.stderr())
  }
  if out.exit_code() != 0 {
    @env.exit(out.exit_code())
  }
}

///|
#cfg(target="native")
async fn main {
  let args = collect_args(@env.args())
  let out = if args.length() > 0 && args[0] == "replay" {
    match @cli.replay_file_path(args) {
      None => @cli.run(args)
      Some(path) => {
        let lines = @fs.read_lines(path) catch {
          _ => {
            emit(@cli.run_replay_missing_file(args))
            return
          }
        }
        @cli.run_replay_lines(args, lines)
      }
    }
  } else {
    @cli.run(args)
  }
  emit(out)
}

///|
#cfg(not(target="native"))
fn main {
  let args = collect_args(@env.args())
  emit(@cli.run(args))
}
