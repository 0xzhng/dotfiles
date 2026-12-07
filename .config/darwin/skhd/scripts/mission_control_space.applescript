on run argv
    set barX to item 1 of argv as real
    set barY to item 2 of argv as real
    set expectedCount to item 3 of argv as integer
    tell application "System Events" to tell process "Dock"
        if exists group "Mission Control" then error "Close Mission Control and retry."
    end tell
    do shell script "/usr/bin/open -a 'Mission Control'"
    try
        tell application "System Events" to tell process "Dock"
            repeat 20 times
                if exists group "Mission Control" then exit repeat
                delay 0.05
            end repeat
            repeat with screenGroup in groups of group "Mission Control"
                set bar to group "Spaces Bar" of screenGroup
                if position of bar is {barX, barY} then
                    if (count buttons of list 1 of bar) is not expectedCount then error "Spaces changed; retry."
                    if description of button 1 of bar is not "add desktop" then error "Could not find Add Desktop."
                    perform action "AXPress" of button 1 of bar
                    exit repeat
                end if
            end repeat
        end tell
    on error messageText number errorNumber
        do shell script "/usr/bin/open -a 'Mission Control'"
        error messageText number errorNumber
    end try
    do shell script "/usr/bin/open -a 'Mission Control'"
end run
