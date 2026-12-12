# Keep the original records for insertion, including quotes, whitespace and byte spans.
def fzf-pick [items: list<record>, query: string] {
    if ($items | is-empty) { return }
    let result = (
        $items | each {|item|
            let label = $item.display_override? | default $item.value | str trim --right
            let description = $item.description? | default '' | split row (char nl) | first
            $label + (char tab) + $description
        }
        | str join (char nul)
        | ^fzf --read0 --no-multi --layout=reverse --delimiter '\t' --tabstop 24 --nth 1 --accept-nth '{n}' --query $query
        | complete
    )
    if $result.exit_code == 0 {
        $items | get ($result.stdout | str trim | into int)
    }
}

def fzf-complete [left: string] {
    let input = $left | commandline complete --input
    let word = $input.token.text
    let trigger = $env.FZF_COMPLETION_TRIGGER? | default '**'
    if $input.place.kind == 'external-arg' and ($trigger | is-not-empty) and ($word | str ends-with $trigger) {
        let picks = (fzf-trigger $input.place)
        if ($picks | is-not-empty) {
            return {
                value: ($picks | each { to nuon } | str join ' ')
                span: $input.token.span
            }
        }
        return
    }

    # Keep the context (directory, option prefix, etc.) but let fzf match the last part.
    let prefix = if $word =~ '[/@=]' {
        $word | str replace -r '[^/@=]*$' ''
    } else if $word =~ '^\$' {
        $word | str replace -r '[^.\$]*$' ''
    } else {
        $word | str replace -r '^(-{0,2}).*$' '$1'
    }
    let context = ($left | str substring 0..<$input.token.span.start) + $prefix
    # Include leading dashes so --r ranks --rscript ahead of --dry-run.
    let query = if $prefix in ['-' '--'] {
        $word
    } else {
        $word
        | str substring ($prefix | str length)..
        | str trim --char '"'
        | str trim --char "'"
        | str trim --char '`'
    }
    fzf-pick ($context | commandline complete --detailed) $query
}

def fzf-tab [] {
    let line = (commandline)
    let pos = (commandline get-cursor)
    let left = $line | str substring -g 0..<$pos
    let item = (fzf-complete $left)
    if $item == null { return }

    # When completing mid-word, replace the rest of that token but keep later arguments.
    let cursor = $left | str length
    let end = (
        ast $line --flatten
        | where { $in.span.start < $cursor and $cursor < $in.span.end }
        | get -o 0.span.end
        | default $cursor
    )
    let suffix = $line | str substring $end..
    let value = if $suffix =~ '^\s' {
        $item.value | str trim --right
    } else if ($item.append_whitespace? | default false) {
        $item.value + ' '
    } else {
        $item.value
    }
    let before = ($line | str substring 0..<$item.span.start) + $value
    commandline edit --replace ($before + $suffix)
    commandline set-cursor ($before | str length -g)
}

$env.config.keybindings ++= [
    {
        name: fzf_tab
        modifier: none
        keycode: tab
        mode: [emacs, vi_insert]
        event: {send: executehostcommand, cmd: 'fzf-tab'}
    }
    {
        name: nu_completion
        modifier: control
        keycode: space
        mode: [emacs, vi_insert]
        event: {send: menu, name: completion_menu}
    }
]
