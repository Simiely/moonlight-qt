import QtQuick 2.9
import QtQuick.Controls 2.2
import QtQuick.Window 2.2

import ConnectionQuality 1.0
import StreamingPreferences 1.0

/*
 * 连接质量横条，两种显示模式（双击切换，模式会记住）：
 *
 *   详情（默认）        简约
 *   1920×1080 HEVC     延迟 12 ms  丢包 0.1%  12.4 Mbps  60 fps
 *   12.4 Mbps 60 fps
 *   延迟 12 ms 丢包 0.1% 解码 3.2 ms
 *
 * - 位置：默认串流画面顶部居中；按住即可拖动，位置写入 StreamingPreferences，下次串流沿用
 * - Ctrl+Alt+Shift+B 显隐；[ / ] 缩放；- / = 调背景透明度
 * - 串流中鼠标默认被游戏捕获，需先按 Ctrl+Alt+Shift+Z 释放鼠标才能拖动
 */
Window {
    id: qualityWindow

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

    // 内容自然宽度。文本每秒都在变，直接拿它当窗口宽度会让顶层窗口每秒 resize 一次，
    // 表现为横条左右抖动、位置重算。这里按 16px 量化并留 24px 滞回，
    // 只有明显变宽/变窄时才真正改窗口尺寸。
    readonly property real contentWidth: contentColumn.implicitWidth > 0
                                         ? contentColumn.implicitWidth + 20
                                         : 0
    property real baseWidth: 260
    readonly property real baseHeight: contentColumn.implicitHeight + 12

    onContentWidthChanged: {
        if (contentWidth <= 0) {
            return
        }
        if (baseWidth <= 0 || contentWidth > baseWidth || contentWidth < baseWidth - 24) {
            baseWidth = Math.max(96, Math.ceil(contentWidth / 16) * 16)
        }
    }

    // 缩放上限按可用宽度收敛，避免小屏放大后溢出
    readonly property real uiScale: {
        var maxScale = (screenAvailWidth > 0 && baseWidth > 0) ? (screenAvailWidth / baseWidth) : 1.6
        return Math.max(0.6, Math.min(ConnectionQuality.uiScale, Math.min(1.6, maxScale)))
    }

    // 上次拖动的偏移（相对串流画面左上角）；未拖动过时用默认位置
    property real barOffsetX: StreamingPreferences.qualityBarPosX
    property real barOffsetY: StreamingPreferences.qualityBarPosY
    readonly property bool hasCustomPos: barOffsetX > posUnset && barOffsetY > posUnset

    readonly property real maxOffsetX: Math.max(0, screenAvailWidth - width)
    readonly property real maxOffsetY: Math.max(0, screenAvailHeight - height)

    // 显示模式：true = 详情（两行七项），false = 简约（单行四项）；双击切换并记住
    property bool detailed: !StreamingPreferences.qualityBarSimple

    width: Math.min(baseWidth, screenAvailWidth > 40 ? screenAvailWidth - 16 : baseWidth) * uiScale
    height: baseHeight * uiScale

    x: ConnectionQuality.streamX + (hasCustomPos
                                    ? Math.max(0, Math.min(barOffsetX, maxOffsetX))
                                    : Math.max(0, (screenAvailWidth - width) / 2))
    y: ConnectionQuality.streamY + (hasCustomPos
                                    ? Math.max(0, Math.min(barOffsetY, maxOffsetY))
                                    : 8)

    visible: ConnectionQuality.active && ConnectionQuality.barEnabled && ConnectionQuality.streamVisible

    function moveToOffset(offsetX, offsetY) {
        barOffsetX = Math.max(0, Math.min(offsetX, maxOffsetX))
        barOffsetY = Math.max(0, Math.min(offsetY, maxOffsetY))
    }

    function commitPosition() {
        if (!hasCustomPos) {
            return
        }
        StreamingPreferences.qualityBarPosX = Math.round(barOffsetX)
        StreamingPreferences.qualityBarPosY = Math.round(barOffsetY)
        StreamingPreferences.save()
    }

    function toggleMode() {
        detailed = !detailed
        StreamingPreferences.qualityBarSimple = !detailed
        StreamingPreferences.save()
    }

    Connections {
        target: ConnectionQuality
        function onActiveChanged() {
            if (ConnectionQuality.active) {
                ConnectionQuality.setBarVisible(StreamingPreferences.showConnectionQualityWindow)
            }
        }
    }

    // 串流中改设置也要立刻生效，不必等下次串流
    Connections {
        target: StreamingPreferences
        function onShowConnectionQualityWindowChanged() {
            if (ConnectionQuality.active) {
                ConnectionQuality.setBarVisible(StreamingPreferences.showConnectionQualityWindow)
            }
        }
    }

    // ---- 各项文本（函数形式，两种模式共用，避免文案漂移） ----
    function resText() {
        return ConnectionQuality.width > 0
               ? ConnectionQuality.width + "×" + ConnectionQuality.height
               : "—"
    }

    function codecText() {
        return ConnectionQuality.codec.length > 0 ? ConnectionQuality.codec : "—"
    }

    function bitrateText() {
        return ConnectionQuality.bitrateMbps.toFixed(1) + " Mbps"
    }

    function fpsText() {
        return ConnectionQuality.fps.toFixed(0) + " fps"
    }

    function rttText() {
        return qsTr("延迟") + " " + ConnectionQuality.rttMs + " ms"
    }

    function lossText() {
        return qsTr("丢包") + " " + ConnectionQuality.networkLossPercent.toFixed(1) + "%"
    }

    function decodeText() {
        return qsTr("解码") + " " + ConnectionQuality.decodeTimeMs.toFixed(1) + " ms"
    }

    // 延迟/丢包配色：低=绿，中=黄，高=红
    function rttColor(ms) {
        if (ms <= 0) return "#9e9e9e"
        if (ms < 30) return "#66d98a"
        if (ms < 60) return "#e6c34d"
        return "#e05a5a"
    }

    function lossColor(pct) {
        if (pct < 0.5) return "#66d98a"
        if (pct < 2.0) return "#e6c34d"
        return "#e05a5a"
    }

    function decodeColor(ms) {
        if (ms <= 0) return "#9e9e9e"
        if (ms < 16) return "#dcdcdc"
        return "#e05a5a"
    }

    Item {
        id: content
        // 跟随窗口实际尺寸（窄屏被裁剪时内容不再溢出到窗口外）
        width: qualityWindow.width / Math.max(0.1, qualityWindow.uiScale)
        height: qualityWindow.height / Math.max(0.1, qualityWindow.uiScale)
        scale: qualityWindow.uiScale
        transformOrigin: Item.TopLeft

        // 纯黑底，透明度由快捷键调节
        Rectangle {
            anchors.fill: parent
            radius: 5
            color: "#000000"
            opacity: ConnectionQuality.barOpacity
        }

        // 文字亮度随背景透明度提升，保证低透明度时仍可读
        Column {
            id: contentColumn
            anchors.centerIn: parent
            spacing: 1
            opacity: Math.max(0.65, ConnectionQuality.barOpacity)

            // ---- 详情模式：第一行，画面与编码信息 ----
            Row {
                visible: qualityWindow.detailed
                spacing: 12

                Label {
                    text: resText()
                    color: "#e8e8e8"
                    font.pixelSize: 12
                }

                Label {
                    text: codecText()
                    color: "#80cbc4"
                    font.pixelSize: 12
                }

                Label {
                    text: bitrateText()
                    color: "#dcdcdc"
                    font.pixelSize: 12
                }

                Label {
                    text: fpsText()
                    color: "#dcdcdc"
                    font.pixelSize: 12
                }
            }

            // ---- 详情模式：第二行，画质指标 ----
            Row {
                visible: qualityWindow.detailed
                spacing: 12

                Label {
                    text: rttText()
                    color: rttColor(ConnectionQuality.rttMs)
                    font.pixelSize: 11
                    font.bold: true
                }

                Label {
                    text: lossText()
                    color: lossColor(ConnectionQuality.networkLossPercent)
                    font.pixelSize: 11
                    font.bold: true
                }

                Label {
                    text: decodeText()
                    color: decodeColor(ConnectionQuality.decodeTimeMs)
                    font.pixelSize: 11
                }
            }

            // ---- 简约模式：单行四项 ----
            Row {
                visible: !qualityWindow.detailed
                spacing: 12

                Label {
                    text: rttText()
                    color: rttColor(ConnectionQuality.rttMs)
                    font.pixelSize: 12
                    font.bold: true
                }

                Label {
                    text: lossText()
                    color: lossColor(ConnectionQuality.networkLossPercent)
                    font.pixelSize: 12
                    font.bold: true
                }

                Label {
                    text: bitrateText()
                    color: "#dcdcdc"
                    font.pixelSize: 12
                }

                Label {
                    text: fpsText()
                    color: "#dcdcdc"
                    font.pixelSize: 12
                }
            }
        }
    }

    // 单击按下即可拖动；双击切换详情/简约。
    // 串流中鼠标被游戏捕获时收不到事件，先按 Ctrl+Alt+Shift+Z 释放
    MouseArea {
        id: dragArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        property point pressGlobal
        property real startOffsetX: 0
        property real startOffsetY: 0

        onPressed: {
            pressGlobal = mapToGlobal(mouse.x, mouse.y)
            startOffsetX = qualityWindow.hasCustomPos
                           ? qualityWindow.barOffsetX
                           : qualityWindow.x - ConnectionQuality.streamX
            startOffsetY = qualityWindow.hasCustomPos
                           ? qualityWindow.barOffsetY
                           : qualityWindow.y - ConnectionQuality.streamY
        }

        onPositionChanged: {
            if (!pressed) {
                return
            }
            var global = mapToGlobal(mouse.x, mouse.y)
            qualityWindow.moveToOffset(startOffsetX + (global.x - pressGlobal.x),
                                       startOffsetY + (global.y - pressGlobal.y))
        }

        onReleased: qualityWindow.commitPosition()

        onDoubleClicked: qualityWindow.toggleMode()
    }
}
