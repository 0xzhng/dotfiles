on run argv
  tell application "System Events"
    if exists process "AltServer" then
      tell process "AltServer"
        -- AXExtrasMenuBar is the status area, not the app's File/Edit/etc. menu bar.
        set statusBar to value of attribute "AXExtrasMenuBar"
        if statusBar is not missing value then
          if exists menu bar item 1 of statusBar then
            if argv is {"click"} then click menu bar item 1 of statusBar
            return
          end if
        end if
      end tell
    end if
  end tell
  error "AltServer's status item is unavailable."
end run
