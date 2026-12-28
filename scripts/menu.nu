def menu-items []: nothing -> table {
    let groups = {
        "Check and Build": [check build]
        "Apply and Update": [switch update]
    }
    let tasks = try {
        mise tasks ls --json | from json | where name != default | select name description
    } catch {|err|
        error make --unspanned $"Cannot list tasks: ($err.msg)"
    }
    let known = $groups | values | flatten
    let other = $tasks.name | where $it not-in $known
    $groups
    | insert Other $other
    | items {|group, names|
        $names | each {|name|
            $tasks | where name == $name | insert group $group
        } | flatten
    }
    | flatten
}

def render-menu [tasks: table, selected: int]: nothing -> string {
    let accent = ansi {fg: "#7AA2F7" attr: b}
    let reset = ansi reset
    let name_width = ($tasks.name | str length | math max) + 2
    mut rows = [$"($accent)[ Home Manager ]($reset)  Select a task"]
    mut group = ""
    for task in ($tasks | enumerate) {
        let item = $task.item
        if $item.group != $group {
            $group = $item.group
            $rows ++= ["" $"  ($accent)($group)($reset)"]
        }
        let active = $task.index == $selected
        let marker = if $active { "> " } else { "  " }
        let label = $item.name | fill --width $name_width
        let line = $"  ($marker)($label)($item.description)"
        $rows ++= [
            (if $active { $"($accent)($line)($reset)" } else { $line })
        ]
    }
    if $selected >= 0 {
        $rows ++= [
            ""
            "  Up/Down or k/j  Move    /  Search    Enter  Run    Esc or q  Quit"
        ]
    }
    let menu = $rows | str join (char nl)
    if $selected < 0 or ($env.NO_COLOR? | is-not-empty) {
        $menu | ansi strip
    } else {
        $menu
    }
}

def search-task [tasks: table] {
    $tasks | input list --fuzzy --no-separator --display name "Select a task"
}

def select-task [tasks: table]: nothing -> oneof<record, nothing> {
    let count = $tasks | length
    mut selected = 0
    loop {
        let menu = render-menu $tasks $selected
        let rows = $menu | ansi strip | lines
        let height = ($rows | length) - 1
        let size = term size
        # Use the search list if the menu would wrap.
        if $size.rows <= $height or ($rows | any {|line| ($line | str stats).unicode-width >= $size.columns }) {
            return (search-task $tasks)
        }
        print --no-newline $menu
        let key = input listen --types [key resize]
        print --no-newline $"\r(ansi --escape $'($height)A')(ansi clear_screen_from_cursor_to_end)"
        if $key.type == resize { continue }
        match $key.code {
            "up" | "k" => { $selected = ($selected - 1) mod $count }
            "down" | "j" => { $selected = ($selected + 1) mod $count }
            "enter" => { return ($tasks | get $selected) }
            "/" => { return (search-task $tasks) }
            "esc" | "q" => { return }
            "c" if ($key.modifiers | is-not-empty) => { return }
        }
    }
}

def main []: nothing -> nothing {
    let tasks = menu-items
    if ($tasks | is-empty) { return }
    if not (is-terminal --stdin) or not (is-terminal --stdout) or $env.TERM? == dumb {
        print (render-menu $tasks (-1))
        return
    }

    let task = select-task $tasks
    if $task != null { exec mise run $task.name }
}
