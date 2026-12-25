import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class ClientSearchAndFocusStateTests: XCTestCase {
  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var found: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        found.append(contentsOf: descendants(of: childElement))
      }
    }
    return found
  }

  // MARK: - A07: DropdownRemoteSearchState

  func testDropdownRemoteSearchSynchronouslyInvalidatesAndRejectsStaleResults() {
    var state = DropdownRemoteSearchState()
    XCTAssertTrue(state.canSelectOwnOption(liveQuery: ""))
    XCTAssertFalse(state.canSelectOwnOption(liveQuery: "ham"))

    let seqA = state.begin(query: "alpha")
    XCTAssertFalse(state.canSelectOwnOption(liveQuery: ""))
    XCTAssertFalse(state.matchesRemoteResults("alpha"))
    XCTAssertFalse(state.canSelectRemoteResult(liveQuery: "alpha", optionQuery: "alpha", optionSequence: seqA))

    XCTAssertTrue(state.accept(query: "alpha", sequence: seqA, liveQuery: "alpha"))
    XCTAssertTrue(state.matchesRemoteResults("alpha"))
    XCTAssertTrue(state.canSelectRemoteResult(liveQuery: "alpha", optionQuery: "alpha", optionSequence: seqA))
    XCTAssertFalse(state.canSelectRemoteResult(liveQuery: "alpha", optionQuery: "beta", optionSequence: seqA))
    XCTAssertFalse(state.canSelectRemoteResult(liveQuery: "alpha", optionQuery: "alpha", optionSequence: seqA - 1))

    // Editing alpha -> beta immediately invalidates alpha options before debounce/fetch.
    let seqB = state.begin(query: "beta")
    XCTAssertNotEqual(seqA, seqB)
    XCTAssertFalse(state.matchesRemoteResults("alpha"))
    XCTAssertFalse(state.matchesRemoteResults("beta"))
    XCTAssertFalse(state.canSelectRemoteResult(liveQuery: "beta", optionQuery: "alpha", optionSequence: seqA))
    XCTAssertFalse(state.canSelectRemoteResult(liveQuery: "alpha", optionQuery: "alpha", optionSequence: seqA))

    // Late alpha response cannot overwrite beta.
    XCTAssertFalse(state.accept(query: "alpha", sequence: seqA, liveQuery: "beta"))

    // Failed beta fetch leaves zero selectable remote options.
    XCTAssertTrue(state.fail(sequence: seqB))
    XCTAssertFalse(state.matchesRemoteResults("beta"))
    XCTAssertFalse(state.canSelectRemoteResult(liveQuery: "beta", optionQuery: "beta", optionSequence: seqB))
    XCTAssertFalse(state.canSelectOwnOption(liveQuery: "beta"))

    // Clearing the query returns to own options.
    _ = state.begin(query: "")
    XCTAssertTrue(state.canSelectOwnOption(liveQuery: ""))
  }

  // MARK: - A07: TypeaheadSearchState generation & click validation

  func testTypeaheadSearchRejectsOldGenerationEvenWhenQueryReturnsToOriginalText() {
    var state = TypeaheadSearchState()
    state.onInput("ham")
    let gen1 = state.inputGeneration
    XCTAssertTrue(state.acceptMenuUpdate(originatingQuery: "ham", liveQuery: "ham", itemCount: 2, originatingGeneration: gen1))
    XCTAssertTrue(state.canSelect(index: 0, liveQuery: "ham", itemCount: 2, itemQuery: "ham", itemGeneration: gen1))

    // User edits "ham" -> "hamlet" -> back to "ham" before gen1 completes or while gen1 item is clicked.
    state.onInput("hamlet")
    state.onInput("ham")
    let gen3 = state.inputGeneration
    XCTAssertNotEqual(gen1, gen3)

    // Old gen1 results are rejected on update and on click even though query string matches "ham".
    XCTAssertFalse(state.canSelect(index: 0, liveQuery: "ham", itemCount: 2, itemQuery: "ham", itemGeneration: gen1))
    XCTAssertFalse(state.acceptMenuUpdate(originatingQuery: "ham", liveQuery: "ham", itemCount: 2, originatingGeneration: gen1))

    // Fresh gen3 results are accepted and selectable.
    XCTAssertTrue(state.acceptMenuUpdate(originatingQuery: "ham", liveQuery: "ham", itemCount: 2, originatingGeneration: gen3))
    XCTAssertTrue(state.canSelect(index: 1, liveQuery: "ham", itemCount: 2, itemQuery: "ham", itemGeneration: gen3))
    XCTAssertFalse(state.canSelect(index: 1, liveQuery: "ham", itemCount: 2, itemQuery: "hamlet", itemGeneration: gen3))
  }

  // MARK: - A08: SearchBarState synchronous invalidation & dismissal

  func testSearchBarInvalidatesInFlightOnInputAndDismissal() {
    var state = SearchBarState()
    let debounceA = state.onInput("alpha")
    let fetchA = state.beginFetch(liveQuery: "alpha", expectedSequence: debounceA)
    XCTAssertNotNil(fetchA)

    // Typing "beta" synchronously invalidates in-flight "alpha" BEFORE beta's debounce fires.
    let debounceB = state.onInput("beta")
    XCTAssertFalse(state.isOpen)
    XCTAssertFalse(state.acceptResponse(query: "alpha", sequence: fetchA!, liveQuery: "beta", isConnected: true, resultCount: 3))
    XCTAssertFalse(state.isOpen)

    // Dismissing via Escape or outside click cancels pending debounce and blocks reopening.
    _ = state.dismiss()
    XCTAssertNil(state.beginFetch(liveQuery: "beta", expectedSequence: debounceB))
    XCTAssertFalse(state.wantOpen)
    XCTAssertFalse(state.isOpen)

    // New query succeeds when connected and open intent holds.
    let debounceC = state.onInput("gamma")
    let fetchC = state.beginFetch(liveQuery: "gamma", expectedSequence: debounceC)
    XCTAssertNotNil(fetchC)
    XCTAssertFalse(state.acceptResponse(query: "gamma", sequence: fetchC!, liveQuery: "gamma", isConnected: false, resultCount: 2))
    XCTAssertTrue(state.acceptResponse(query: "gamma", sequence: fetchC!, liveQuery: "gamma", isConnected: true, resultCount: 2))
    XCTAssertTrue(state.isOpen)
    XCTAssertTrue(state.matchesResults("gamma"))

    // Dismissing then refocusing with the same query can reopen only matching results.
    _ = state.dismiss()
    XCTAssertFalse(state.isOpen)
    XCTAssertFalse(state.reopenIfMatching(liveQuery: "other", resultCount: 2))
    XCTAssertTrue(state.reopenIfMatching(liveQuery: "gamma", resultCount: 2))
    XCTAssertTrue(state.isOpen)
  }

  // MARK: - A18: SearchMenuQuery quoted query handling

  func testSearchMenuQueryPreservesLiteralQuotesForLiveMatchAndEncodesTransport() {
    let quoted = "\"hamlet\""
    XCTAssertTrue(SearchMenuQuery.matchesLive(originatingQuery: quoted, liveQuery: quoted))
    XCTAssertFalse(SearchMenuQuery.matchesLive(originatingQuery: "hamlet", liveQuery: quoted))
    XCTAssertEqual(SearchMenuQuery.encodeForTransport(quoted), "%22hamlet%22")
    XCTAssertEqual(SearchMenuQuery.encodeForTransport("to be"), "to%20be")
  }

  private func renderElement(_ build: () -> DOM.Node) throws -> DOM.Element {
    var node: DOM.Node?
    _ = HTMLGlobalStyle.collecting { node = build() }
    return try XCTUnwrap(node as? DOM.Element)
  }

  // MARK: - A11: String-backed enum switch rendering parity

  func testEnumSwitchViewsRenderExpectedAttributes() throws {
    let submitBtn = try renderElement { ButtonView(label: "Save", type: .submit).build() }
    XCTAssertEqual(attribute("type", in: submitBtn), "submit")
    let resetBtn = try renderElement { ButtonView(label: "Reset", type: .reset).build() }
    XCTAssertEqual(attribute("type", in: resetBtn), "reset")

    let errInput = try renderElement { TextInputView(id: "ti", name: "ti", status: .error).build() }
    XCTAssertEqual(attribute("data-status", in: errInput), "error")
    XCTAssertTrue((attribute("class", in: errInput) ?? "").contains("text-input-error"))

    let errArea = try renderElement { TextAreaView(id: "ta", name: "ta", status: .error).build() }
    XCTAssertEqual(attribute("data-status", in: errArea), "error")
    XCTAssertTrue((attribute("class", in: errArea) ?? "").contains("text-area-error"))

    let errRadio = try renderElement {
      RadioView(id: "r1", name: "r", value: "v", status: .error) { "Option" }.build()
    }
    XCTAssertEqual(attribute("data-status", in: errRadio), "error")

    let largeChip = try renderElement { InfoChipView(chipColor: .green, size: .large) { "Done" }.build() }
    XCTAssertTrue((attribute("class", in: largeChip) ?? "").contains("info-chip-large"))
    let mediumChip = try renderElement { InfoChipView(chipColor: .gray, size: .medium) { "Note" }.build() }
    XCTAssertFalse((attribute("class", in: mediumChip) ?? "").contains("info-chip-large"))
    XCTAssertFalse(descendants(of: largeChip).isEmpty)
  }
}
