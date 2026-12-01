import QtQuick 2.9
import QtQuick.Controls 2.2
import QtQuick.Window 2.2

import ShortcutOverlay 1.0
import ConnectionQuality 1.0
import StreamingPreferences 1.0

/*
 * 串流中按 Ctrl+Alt+Shift+H 唤出的快捷键帮助悬浮窗。
 * 独立置顶窗口，串流时主窗口隐藏也不受影响；可拖动，再按一次 H 关闭。
 * 串流结束时随会话自动隐藏，避免窗口残留桌面。
 */
Window {
    id: helpWindow

    // WindowDoesNotAcceptFocus：不抢键盘焦点，避免串流中点击/拖动后游戏按键失灵
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    // 与 StreamingPreferences 里 OVERLAY_POS_UNSET 保持一致
    readonly property int posUnset: -100000

    readonly property real screenAvailWidth: ConnectionQuality.streamWidth > 0
                                             ? ConnectionQuality.streamWidth
                                             : Screen.desktopAvailableWidth
    readonly property real screenAvailHeight: ConnectionQuality.streamHeight > 0
                                              ? ConnectionQuality.streamHeight
                                              : Screen.desktopAvailableHeight

    // 尺寸跟随串流画面（留 16px），非串流时回退到当前屏幕
    width: {
        var avail = screenAvailWidth
        return avail > 16 ? Math.min(460, avail - 16) : 460
    }
    // 高度贴合内容：原来固定 640，实际内容约 490，底部一大块空面板白白挡住画面
    height: {
        var avail = screenAvailHeight
        var want = titleBar.height + contentColumn.implicitHeight + 20
        return avail > 16 ? Math.min(want, avail - 16) : want
    }

    // 上次拖动的偏移（相对串流画面左上角）；未拖动过时居中显示
    property real helpOffsetX: StreamingPreferences.shortcutHelpPosX
    property real helpOffsetY: StreamingPreferences.shortcutHelpPosY
    readonly property bool hasCustomPos: helpOffsetX > posUnset && helpOffsetY > posUnset

    readonly property real maxOffsetX: Math.max(0, screenAvailWidth - width)
    readonly property real maxOffsetY: Math.max(0, screenAvailHeight - height)

    // 位置：居中于串流画面（全局坐标，跟随串流窗口所在显示器），拖动后按记录的偏移摆放
    x: ConnectionQuality.streamX + (hasCustomPos
                                    ? Math.max(0, Math.min(helpOffsetX, maxOffsetX))
                                    : Math.max(0, (screenAvailWidth - width) / 2))
    y: ConnectionQuality.streamY + (hasCustomPos
                                    ? Math.max(0, Math.min(helpOffsetY, maxOffsetY))
                                    : Math.max(0, (screenAvailHeight - height) / 2))

    visible: ConnectionQuality.active && ShortcutOverlay.visible

    function moveToOffset(offsetX, offsetY) {
        helpOffsetX = Math.max(0, Math.min(offsetX, maxOffsetX))
        helpOffsetY = Math.max(0, Math.min(offsetY, maxOffsetY))
    }

    function commitPosition() {
        if (!hasCustomPos) {
            return
        }
        StreamingPreferences.shortcutHelpPosX = Math.round(helpOffsetX)
        StreamingPreferences.shortcutHelpPosY = Math.round(helpOffsetY)
        StreamingPreferences.save()
    }

    function resetPosition() {
        helpOffsetX = posUnset
        helpOffsetY = posUnset
        StreamingPreferences.shortcutHelpPosX = posUnset
        StreamingPreferences.shortcutHelpPosY = posUnset
        StreamingPreferences.save()
    }

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: "#e622262d"
        border.color: "#555b66"
        border.width: 1
    }

    // 标题栏（可拖动）
    Rectangle {
        id: titleBar
        width: parent.width
        height: 40
        color: "#333943"
        radius: 10

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 10
            color: parent.color
        }

        Label {
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: qsTr("串流快捷键")
            color: "#ffffff"
            font.pixelSize: 15
            font.bold: true
        }

        Label {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: "Ctrl+Alt+Shift+H"
            color: "#80cbc4"
            font.pixelSize: 12
        }

        // 按住标题栏拖动；位置在松手后写入偏好，下次打开沿用。双击标题栏恢复居中
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            property point pressGlobal
            property real startOffsetX: 0
            property real startOffsetY: 0

            onPressed: {
                pressGlobal = mapToGlobal(mouse.x, mouse.y)
                startOffsetX = helpWindow.hasCustomPos
                               ? helpWindow.helpOffsetX
                               : helpWindow.x - ConnectionQuality.streamX
                startOffsetY = helpWindow.hasCustomPos
                               ? helpWindow.helpOffsetY
                               : helpWindow.y - ConnectionQuality.streamY
            }

            onPositionChanged: {
                if (!pressed) {
                    return
                }
                var global = mapToGlobal(mouse.x, mouse.y)
                helpWindow.moveToOffset(startOffsetX + (global.x - pressGlobal.x),
                                        startOffsetY + (global.y - pressGlobal.y))
            }

            onReleased: helpWindow.commitPosition()

            onDoubleClicked: helpWindow.resetPosition()
        }
    }

    Column {
        id: contentColumn
        anchors.top: titleBar.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 0
        spacing: 4

        Label {
            anchors.left: parent.left
            anchors.leftMargin: 16
            text: qsTr("键盘（串流中）")
            color: "#b0bec5"
            font.pixelSize: 12
            font.bold: true
        }

        Repeater {
            model: [
                { keys: "Ctrl+Alt+Shift+Q", desc: qsTr("断开会话") },
                { keys: "Ctrl+Alt+Shift+Z", desc: qsTr("释放 / 捕获输入") },
                { keys: "Ctrl+Alt+Shift+X", desc: qsTr("切换全屏") },
                { keys: "Ctrl+Alt+Shift+S", desc: qsTr("显示 / 隐藏性能统计") },
                { keys: "Ctrl+Alt+Shift+M", desc: qsTr("切换鼠标模式") },
                { keys: "Ctrl+Alt+Shift+C", desc: qsTr("显示鼠标指针（远程桌面）") },
                { keys: "Ctrl+Alt+Shift+D", desc: qsTr("最小化窗口") },
                { keys: "Ctrl+Alt+Shift+V", desc: qsTr("粘贴剪贴板文本到主机") },
                { keys: "Ctrl+Alt+Shift+L", desc: qsTr("切换指针区域锁定") },
                { keys: "Ctrl+Alt+Shift+E", desc: qsTr("断开并退出 Moonlight") },
                { keys: "Ctrl+Alt+Shift+K", desc: qsTr("切换系统按键捕获") },
                { keys: "Ctrl+Alt+Shift+H", desc: qsTr("显示 / 隐藏本帮助") },
                { keys: "Ctrl+Alt+Shift+B", desc: qsTr("显示 / 隐藏连接质量横条") },
                { keys: "Ctrl+Alt+Shift+[", desc: qsTr("缩小连接质量横条") },
                { keys: "Ctrl+Alt+Shift+]", desc: qsTr("放大连接质量横条") },
                { keys: "Ctrl+Alt+Shift+-", desc: qsTr("降低横条背景透明度") },
                { keys: "Ctrl+Alt+Shift+=", desc: qsTr("提高横条背景透明度") }
            ]
            delegate: Row {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.right: parent.right
                anchors.rightMargin: 16
                spacing: 10
                Label {
                    width: 150
                    text: modelData.keys
                    color: "#80cbc4"
                    font.pixelSize: 12
                }
                Label {
                    text: modelData.desc
                    color: "#e0e0e0"
                    font.pixelSize: 12
                }
            }
        }

        Rectangle {
            width: parent.width - 32
            anchors.horizontalCenter: parent.horizontalCenter
            height: 1
            color: "#455a64"
        }

        Label {
            anchors.left: parent.left
            anchors.leftMargin: 16
            text: qsTr("手柄")
            color: "#b0bec5"
            font.pixelSize: 12
            font.bold: true
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 16
            spacing: 10
            Label {
                width: 150
                text: "Start+Select+L1+R1"
                color: "#ffb74d"
                font.pixelSize: 11
            }
            Label {
                text: qsTr("断开会话")
                color: "#e0e0e0"
                font.pixelSize: 12
            }
        }
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 16
            spacing: 10
            Label {
                width: 150
                text: "Select+L1+R1+X"
                color: "#ffb74d"
                font.pixelSize: 11
            }
            Label {
                text: qsTr("显示 / 隐藏性能统计")
                color: "#e0e0e0"
                font.pixelSize: 12
            }
        }

        Label {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.topMargin: 6
            text: qsTr("拖动标题栏可移动，位置会自动记住")
            color: "#90a4ae"
            font.pixelSize: 11
            font.italic: true
        }

        Label {
            anchors.left: parent.left
            anchors.leftMargin: 16
            text: qsTr("横条：拖动移动，双击切换详情 / 简约")
            color: "#90a4ae"
            font.pixelSize: 11
            font.italic: true
        }

        Label {
            anchors.left: parent.left
            anchors.leftMargin: 16
            text: qsTr("再次按 Ctrl+Alt+Shift+H 关闭 · 拖动前先按 Ctrl+Alt+Shift+Z 释放鼠标")
            color: "#90a4ae"
            font.pixelSize: 11
            font.italic: true
        }
    }
}
