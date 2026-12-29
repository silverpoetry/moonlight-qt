import QtQuick.Controls

ComboBox {
    popup.enter: FadeTransition {}
    popup.exit: FadeTransition { entering: false }
}
