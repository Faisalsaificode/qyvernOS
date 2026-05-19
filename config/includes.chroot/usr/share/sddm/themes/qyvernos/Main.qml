import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import SddmComponents 2.0

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#0a0e14"

    property color accent:     "#ff9e3b"
    property color accentSoft: "#ffb564"
    property color obsidian:   "#0a0e14"
    property color text:       "#e6e6e6"
    property color textDim:    "#b6b6b6"

    // --- Background image -------------------------------------------------
    Image {
        id: bg
        anchors.fill: parent
        source: config.background ? config.background
                                  : "/usr/share/backgrounds/qyvernos/obsidian-ember.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    // --- Glass login card -------------------------------------------------
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 460
        height: 480
        radius: 18
        color: "#cc0a0e14"          // rgba(10,14,20,0.80)
        border.color: "#80ff9e3b"
        border.width: 2

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 36
            spacing: 18

            Image {
                Layout.alignment: Qt.AlignHCenter
                source: "/usr/share/icons/qyvernos/qyvernos-logo-256.png"
                sourceSize.width: 128
                sourceSize.height: 128
                Layout.preferredWidth: 128
                Layout.preferredHeight: 128
                fillMode: Image.PreserveAspectFit
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "qyvernOS"
                color: accent
                font.pixelSize: 32
                font.bold: true
                font.family: "JetBrains Mono"
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "OBSIDIAN  EMBER"
                color: accentSoft
                font.pixelSize: 11
                font.letterSpacing: 4
                font.family: "JetBrains Mono"
            }

            Item { Layout.preferredHeight: 4 }

            // Username dropdown
            ComboBox {
                id: userCombo
                Layout.fillWidth: true
                model: userModel
                textRole: "name"
                currentIndex: userModel.lastIndex
                font.family: "JetBrains Mono"
                font.pixelSize: 14
                background: Rectangle {
                    color: "#a60a0e14"
                    border.color: accent
                    border.width: 1
                    radius: 8
                }
                contentItem: Text {
                    leftPadding: 12
                    text: userCombo.displayText
                    color: text
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }

            // Password field
            TextField {
                id: pwField
                Layout.fillWidth: true
                echoMode: TextInput.Password
                placeholderText: "Password"
                color: text
                placeholderTextColor: textDim
                font.family: "JetBrains Mono"
                font.pixelSize: 14
                background: Rectangle {
                    color: "#a60a0e14"
                    border.color: accent
                    border.width: 1
                    radius: 8
                }
                Keys.onReturnPressed: signIn()
                Keys.onEnterPressed:  signIn()
            }

            Text {
                id: errText
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                color: "#e85c5c"
                font.pixelSize: 12
                font.family: "JetBrains Mono"
                visible: text.length > 0
            }

            // Sign-in button
            Button {
                id: signInBtn
                Layout.fillWidth: true
                text: "Sign In"
                font.family: "JetBrains Mono"
                font.pixelSize: 14
                font.bold: true
                onClicked: signIn()

                background: Rectangle {
                    color: signInBtn.hovered ? accentSoft : accent
                    radius: 8
                }
                contentItem: Text {
                    text: signInBtn.text
                    color: obsidian
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font: signInBtn.font
                }
            }
        }
    }

    // --- Clock (bottom-left) ----------------------------------------------
    Column {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 32
        spacing: 4

        Text {
            id: clk
            color: accent
            font.pixelSize: 44
            font.bold: true
            font.family: "JetBrains Mono"
        }
        Text {
            id: dt
            color: textDim
            font.pixelSize: 14
            font.family: "JetBrains Mono"
        }

        Timer {
            interval: 1000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                var d = new Date()
                clk.text = Qt.formatDateTime(d, "hh:mm")
                dt.text  = Qt.formatDateTime(d, "dddd, MMMM d, yyyy")
            }
        }
    }

    // --- Session selector (bottom-right) ----------------------------------
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 32
        spacing: 12

        Text {
            text: "Session:"
            color: root.textDim
            font.family: "JetBrains Mono"
            font.pixelSize: 12
            anchors.verticalCenter: parent.verticalCenter
        }
        ComboBox {
            id: sessionCombo
            width: 200
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex
            font.family: "JetBrains Mono"
            font.pixelSize: 12
            background: Rectangle {
                color: "#a60a0e14"
                border.color: root.accent
                border.width: 1
                radius: 6
            }
            contentItem: Text {
                leftPadding: 8
                text: sessionCombo.displayText
                color: root.text
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    // --- Sign-in handler --------------------------------------------------
    function signIn() {
        errText.text = ""
        sddm.login(userCombo.currentText, pwField.text, sessionCombo.currentIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            errText.text = "Authentication failed"
            pwField.text = ""
            pwField.focus = true
        }
        function onLoginSucceeded() { }
    }

    Component.onCompleted: pwField.focus = true
}
