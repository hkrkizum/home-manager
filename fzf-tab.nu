# A NUL-delimited list keeps paths containing whitespace on a single fzf row.
def fzf-pick [items: list<string>, query: string] {
    let result = (
        $items | str join (char nul) | ^fzf --read0 --print0 --no-multi --layout=reverse --query $query | complete
    )
    if $result.exit_code == 0 {
        $result.stdout | str replace -r '\x00$' ''
    }
}
def fzf-path [word: string, directories: bool] {
    let path = (
        $word | str trim --char '"' | str trim --char "'" | str trim --char '`'
    )
    let parent = ($path | str replace -r '[^/]*$' '')
    let root = (if $parent == '' { '.' } else {
        $parent | path expand
    })
    if not ($root | path exists) { return }
    let types = (if $directories { [--follow, --type, directory] } else { [] })
    let names = (^fd --base-directory $root --max-depth 1 --hidden --no-ignore --print0 --strip-cwd-prefix ...$types | split row (char nul) | compact --empty)
    let name = (fzf-pick $names ($path | str substring ($parent | str length)..))
    if $name != null {
        let value = $parent + $name
        # Quoted tildes do not expand in external commands.
        $value | str replace -r '^~/' ($nu.home-dir + '/') | to nuon
    }
}
def fzf-tab [] {
    let line = (commandline)
    let pos = (commandline get-cursor)
    let left = ($line | str substring -g 0..<$pos)
    let byte = ($left | str length)
    # Mark even an empty argument so Nu gives us its byte span and command context.
    let tokens = (ast ($left + 'x' + ($line | str substring -g $pos..)) --flatten)
    let token = ($tokens | where { $in.span.start <= $byte and $byte < $in.span.end } | get -o 0)
    if $token == null { return }
    let start = $token.span.start
    let word = ($left | str substring $start..)
    let heads = [shape_internalcall, shape_external]
    let head = (
        $tokens | where { $in.shape in $heads and $in.span.start <= $start } | last 1 | get -o 0
    )
    let value = if $start == $head.span?.start? and $word !~ '/' {
        let dirs = ($env.PATH | where { path exists })
        let executables = (^fd --follow --max-depth 1 --type executable --format '{/}' . ...$dirs | lines)
        fzf-pick (scope commands | get name | append (scope aliases | get name) | append $executables | uniq) $word
    } else if $head.content? == 'mise' or ($head.shape? == 'shape_external' and $word !~ '[/`"\x27]') {
        let candidates = ($left | commandline complete)
        let trigger = $env.FZF_COMPLETION_TRIGGER? | default '**'
        if ($trigger | is-not-empty) and ($word | str ends-with $trigger) {
            # The official external completer already opened fzf for this trigger.
            if ($candidates | is-not-empty) { $candidates | each { to nuon } | str join ' ' }
        } else if ($candidates | is-empty) {
            fzf-path $word false
        } else {
            fzf-pick $candidates $word
        }
    } else if ($word | str starts-with '-') and $head.shape? == 'shape_internalcall' {
        let signature = (scope commands | where { $in.name == $head.content } | get -o 0.signatures | default {} | values | get -o 0)
        let flags = ($signature | default [] | where { $in.parameter_type in [named switch] } | get -o parameter_name | each { '--' + $in })
        fzf-pick ($flags | append '--help') $word
    } else {
        fzf-path $word ($head.content? == 'cd')
    }
    if $value != null {
        let before = ($line | str substring 0..<$start) + $value
        commandline edit --replace ($before + ($line | str substring ($token.span.end - 1)..))
        commandline set-cursor ($before | str length -g)
    }
}
$env.config.keybindings ++= [
    {
        name: fzf_tab
        modifier: none
        keycode: tab
        mode: [emacs, vi_insert]
        event: {send: executehostcommand, cmd: 'fzf-tab'}
    }
]
