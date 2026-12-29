import QtQuick.Controls

StackView {
    pushEnter: EntranceTransition {}
    pushExit: EntranceTransition { entering: false }
    popEnter: EntranceTransition {}
    popExit: EntranceTransition { entering: false }
    replaceEnter: EntranceTransition {}
    replaceExit: EntranceTransition { entering: false }
}
