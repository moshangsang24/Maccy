import Defaults
import SwiftUI

struct FooterView: View {
  @Bindable var footer: Footer

  @Environment(AppState.self) private var appState
  @Environment(ModifierFlags.self) private var modifierFlags
  @Default(.showFooter) private var showFooter
  @State private var showClear = true
  @State private var showClearAll = false

  var clearAllModifiersPressed: Bool {
    let clearModifiers = footer.items[0].shortcuts.first?.modifierFlags ?? []
    let clearAllModifiers = footer.items[1].shortcuts.first?.modifierFlags ?? []
    return !modifierFlags.flags.isEmpty
      && !modifierFlags.flags.isSubset(of: clearModifiers)
      && modifierFlags.flags.isSubset(of: clearAllModifiers)
  }

  private var visible: Bool { showFooter || appState.navigator.isMultiSelectInProgress }

  var body: some View {
    VStack(spacing: 0) {
      Divider()
        .padding(.horizontal, Popup.horizontalSeparatorPadding)
        .padding(.bottom, Popup.verticalSeparatorPadding)

      if appState.navigator.isMultiSelectInProgress {
        HStack {
          Button("Copy in sequence ↩") { appState.copySelectionInSequence() }
          Button("Copy as lines ⇧↩") { appState.copySelectionAsLines() }
            .disabled(!appState.navigator.selection.items.allSatisfy { $0.hasPlainText || $0.hasRichText })
        }
        .controlSize(.small)
        .padding(.vertical, Popup.verticalPadding)
      } else {
        standardActions
      }
    }
    .invisible(!visible)
    .frame(maxHeight: visible ? nil : 0)
    .padding(.bottom, visible ? Popup.verticalPadding : 0)
    .onChange(of: appState.navigator.isMultiSelectInProgress) { appState.popup.needsResize = true }
    .readHeight(appState, into: \.popup.footerHeight)
  }

  @ViewBuilder
  private var standardActions: some View {
    ZStack {
      FooterItemView(item: footer.items[0])
        .invisible(!showClear)
      FooterItemView(item: footer.items[1])
        .invisible(!showClearAll)
    }
    .onChange(of: modifierFlags.flags) {
      if clearAllModifiersPressed {
        showClear = false
        showClearAll = true
        footer.items[0].isVisible = false
        footer.items[1].isVisible = true
        if appState.footer.selectedItem == footer.items[0] {
          appState.navigator.select(footerItem: footer.items[1])
        }
      } else {
        showClear = true
        showClearAll = false
        footer.items[0].isVisible = true
        footer.items[1].isVisible = false
        if appState.footer.selectedItem == footer.items[1] {
          appState.navigator.select(footerItem: footer.items[0])
        }
      }
    }

    ForEach(footer.items.suffix(from: 2)) { item in
      FooterItemView(item: item)
    }
  }
}
