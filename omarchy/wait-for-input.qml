// Exits at the first key press or mouse movement after a second without any.
import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
  IdleMonitor {
    property bool armed: false
    timeout: 1
    respectInhibitors: false
    onIsIdleChanged: {
      if (isIdle) armed = true
      else if (armed) Qt.quit()
    }
  }
}
