use framework "AppKit"
use scripting additions

on run argv
  if (count of argv) is not 1 then error "Expected one Apple menu action."
  set menuAction to item 1 of argv

  if menuAction is "about" then
    do shell script "/usr/bin/open '/System/Library/CoreServices/Applications/About This Mac.app'"
  else if menuAction is "settings" then
    do shell script "/usr/bin/open -a 'System Settings'"
  else if menuAction is "lock" then
    -- Control-Command-Q locks the session; display sleep alone does not.
    tell application "System Events" to keystroke "q" using {control down, command down}
  else if menuAction is "sleep" then
    do shell script "/usr/bin/pmset sleepnow"
  else if menuAction is "restart" then
    if confirmPowerAction("Restart", "restart") then tell application "System Events" to restart
  else if menuAction is "shutdown" then
    if confirmPowerAction("Shut Down", "shut down") then tell application "System Events" to shut down
  else
    error "Unknown Apple menu action."
  end if
end run

on confirmPowerAction(actionTitle, actionVerb)
  set dialogApp to current application's NSApplication's sharedApplication()
  dialogApp's setActivationPolicy:(current application's NSApplicationActivationPolicyAccessory)

  set prompt to current application's NSAlert's alloc()'s init()
  prompt's setAlertStyle:(current application's NSAlertStyleWarning)
  prompt's setMessageText:actionTitle
  prompt's setInformativeText:("Are you sure you want to " & actionVerb & " this Mac? Save your work before continuing.")
  set actionButton to prompt's addButtonWithTitle:actionTitle
  set cancelButton to prompt's addButtonWithTitle:"Cancel"
  actionButton's setKeyEquivalent:""
  cancelButton's setKeyEquivalent:(character id 27)
  cancelButton's setKeyEquivalentModifierMask:0

  -- Use a regular Space-local window instead of a system-wide Standard Additions dialog.
  set dialogWindow to prompt's |window|()
  dialogWindow's setCollectionBehavior:(current application's NSWindowCollectionBehaviorFullScreenAuxiliary)
  dialogApp's activateIgnoringOtherApps:true
  return (prompt's runModal()) is (current application's NSAlertFirstButtonReturn)
end confirmPowerAction
