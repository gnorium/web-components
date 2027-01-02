import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// The message under a field's control: a status icon and the words, in the
/// status color. `FieldView` draws it on the server; `FieldValidationHydration`
/// draws the same view on the client when a form validates itself.
public struct FieldValidationMessageView: HTMLContent {
  let id: String
  let status: Status
  let message: String

  public enum Status: Sendable {
    case error
    case warning
    case success
    /// A note that blocks nothing: what the page could not do, said
    /// beside the field.
    case info
  }

  public init(id: String = "", status: Status, message: String) {
    self.id = id
    self.status = status
    self.message = message
  }

  /// Builds the view once so a page links its stylesheet: the client may draw
  /// a message on a page whose server render had none.
  public static func preloadStyleSheet() {
    _ = FieldValidationMessageView(status: .error, message: "").build()
  }

  public func build() -> DOM.Node {
    let iconStatus: StatusIconView.Status
    let statusName: String
    switch status {
    case .error:
      iconStatus = .error
      statusName = "error"
    case .warning:
      iconStatus = .warning
      statusName = "warning"
    case .success:
      iconStatus = .success
      statusName = "success"
    case .info:
      iconStatus = .info
      statusName = "info"
    }

    var message = div {
      span { IconView(icon: { s in StatusIconView(iconStatus, size: s) }, size: fontSizeMedium16) }
        .class("field-validation-message-icon")
        .ariaHidden(true)

      // A path it names is its object's id, linked (`LinkedSentenceView`).
      span { LinkedSentenceView(self.message) }
        .class("field-validation-message-text")
    }
    .class("field-validation-message-view")
    .data("status", statusName)
    .ariaLive(.polite)
    if case .error = status {
      message = message.role(.alert)
    }

    if !stringIsEmpty(id) {
      message = message.id(id)
    }

    return message.style {
      // 16px words below a 16px label, and a 16px icon, the words' own size
      // (user, 2026-10-10), 8 before the words; it centers on the first
      // line.
      selector("&") {
        display(.flex)
        alignItems(.flexStart)
        gap(spacing8)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
      }
      selector("& .field-validation-message-icon") {
        display(.inlineFlex)
        alignItems(.center)
        flexShrink(0)
        minHeight(lineHeightSmall22)
      }
      selector("&[data-status='error']") { color(colorRed) }
      selector("&[data-status='warning']") { color(colorOrange) }
      selector("&[data-status='success']") { color(colorGreen) }
      selector("&[data-status='info']") { color(colorBase) }
      // As tall as the message's first line, so the icon centers on it.
      descendant(".field-validation-message-icon") {
        display(.inlineFlex)
        alignItems(.center)
        justifyContent(.flexStart)
        flexShrink(0)
        height(lineHeightSmall22)
      }
      descendant(".field-validation-message-text") { flex(1) }
    }
  }
}

/// What a control's own validation says when a constraint fails, one message
/// per failure. A control carries them as `data-` attributes; any that is
/// missing falls back to a plain default. Match the server's words where it
/// has them.
public struct ConstraintMessages: Sendable {
  public let valueMissing: String?
  public let typeMismatch: String?
  public let patternMismatch: String?
  /// Shorter than `minlength` or longer than `maxlength`.
  public let length: String?
  /// Differs from the control named by `matches` (a confirmation).
  public let mismatch: String?

  public init(
    valueMissing: String? = nil,
    typeMismatch: String? = nil,
    patternMismatch: String? = nil,
    length: String? = nil,
    mismatch: String? = nil
  ) {
    self.valueMissing = valueMissing
    self.typeMismatch = typeMismatch
    self.patternMismatch = patternMismatch
    self.length = length
    self.mismatch = mismatch
  }

  /// The `data-` attributes a control carries, name then value.
  public var dataAttributes: [(String, String)] {
    var attributes: [(String, String)] = []
    if let valueMissing { attributes.append(("value-missing", valueMissing)) }
    if let typeMismatch { attributes.append(("type-mismatch", typeMismatch)) }
    if let patternMismatch { attributes.append(("pattern-mismatch", patternMismatch)) }
    if let length { attributes.append(("length-mismatch", length)) }
    if let mismatch { attributes.append(("mismatch", mismatch)) }
    return attributes
  }
}

/// Pure, WASM-safe ARIA token helpers shared by `TextInputView`,
/// `TextAreaView`, and `FieldValidationHydration`.
public enum FieldValidationARIA {
  /// Suffix appended to a control's ID to form its validation message ID.
  public static let validationMessageSuffix = "-validation-message"

  /// Merges one or more whitespace-separated ID lists into a single
  /// space-separated `aria-describedby` attribute value, preserving first-seen
  /// order and omitting empty or duplicate tokens. Returns `nil` when empty.
  public static func mergedDescribedBy(_ lists: [String?]) -> String? {
    var tokens: [String] = []
    for entry in lists {
      guard case .some(let raw) = entry else { continue }
      let bytes = Array(raw.utf8)
      var start = 0
      var index = 0
      while index <= bytes.count {
        let isBreak =
          index == bytes.count
          || bytes[index] == 32
          || bytes[index] == 9
          || bytes[index] == 10
          || bytes[index] == 13
        if isBreak {
          if index > start {
            let token = String(decoding: bytes[start..<index], as: UTF8.self)
            if !tokens.contains(where: { stringEquals($0, token) }) {
              tokens.append(token)
            }
          }
          start = index + 1
        }
        index += 1
      }
    }
    return tokens.isEmpty ? nil : stringJoin(tokens, separator: " ")
  }

  /// Removes `token` from a whitespace-separated `aria-describedby` attribute
  /// value while preserving all unrelated tokens (such as field description
  /// and help-text IDs) in first-seen order. Returns `nil` when empty.
  public static func removingDescribedByToken(_ existing: String?, token: String) -> String? {
    guard case .some(let raw) = existing else { return nil }
    let target = stringTrim(token)
    var kept: [String] = []
    let bytes = Array(raw.utf8)
    var start = 0
    var index = 0
    while index <= bytes.count {
      let isBreak =
        index == bytes.count
        || bytes[index] == 32
        || bytes[index] == 9
        || bytes[index] == 10
        || bytes[index] == 13
      if isBreak {
        if index > start {
          let part = String(decoding: bytes[start..<index], as: UTF8.self)
          if (stringIsEmpty(target) || !stringEquals(part, target))
            && !kept.contains(where: { stringEquals($0, part) })
          {
            kept.append(part)
          }
        }
        start = index + 1
      }
      index += 1
    }
    return kept.isEmpty ? nil : stringJoin(kept, separator: " ")
  }

  /// Extracts the owning control ID from a `<controlID>-validation-message` ID,
  /// returning `nil` when the ID does not follow the suffix convention or has
  /// an empty control stem.
  public static func controlID(forValidationMessageID messageID: String) -> String? {
    guard stringEndsWith(messageID, validationMessageSuffix) else { return nil }
    let stem = stringRemoveSuffix(messageID, validationMessageSuffix)
    return stringIsEmpty(stem) ? nil : stem
  }

  /// Whether `tagName` identifies a native form control that can own
  /// `aria-invalid` and `aria-describedby` for a field validation message.
  public static func isFormControlTag(_ tagName: String) -> Bool {
    let upper = stringUppercased(tagName)
    return stringEquals(upper, "INPUT")
      || stringEquals(upper, "TEXTAREA")
      || stringEquals(upper, "SELECT")
  }

  /// How a control's `form` attribute resolves its owning form per HTML form
  /// association rules: an absent attribute inherits the nearest enclosing
  /// `<form>`, a present-but-empty `form=""` has no owner, and a non-empty ID
  /// targets that `<form>` element exclusively.
  public enum FormOwnerTarget: Equatable, Sendable {
    case enclosing
    case none
    case elementID(String)

    public static func == (lhs: FormOwnerTarget, rhs: FormOwnerTarget) -> Bool {
      switch (lhs, rhs) {
      case (.enclosing, .enclosing), (.none, .none):
        return true
      case (.elementID(let a), .elementID(let b)):
        return stringEquals(a, b)
      default:
        return false
      }
    }
  }

  /// Resolves a control's `form` content attribute without falling back to the
  /// enclosing `<form>` when `form=""` is explicitly present.
  public static func formOwnerTarget(formAttribute: String?) -> FormOwnerTarget {
    guard case .some(let named) = formAttribute else { return .enclosing }
    return stringIsEmpty(named) ? .none : .elementID(named)
  }

  /// Selector matching every constrained native form control evaluated by
  /// `FieldValidationHydration`.
  public static let controlSelector =
    "input[required], input[minlength], input[maxlength], input[pattern], input[type='email'], input[type='url'], input[data-matches], textarea[required], textarea[minlength], textarea[maxlength], select[required]"
}

#if CLIENT
  import WebAPIs

  /// Inline field errors for every form with `novalidate`: the browser's own
  /// bubbles never show, and our messages sit under each control instead.
  ///
  /// A form opts in with `novalidate` alone; its controls keep `required`,
  /// `minlength`, `maxlength`, `pattern` and their `type`, which the browser
  /// still evaluates (`validity`) and autofill and mobile keyboards still
  /// read. A confirmation names the control it repeats with `data-matches`.
  /// The words come from `ConstraintMessages` (`data-value-missing`, …).
  /// A form's controls are its form-associated ones, as the platform's
  /// `form.elements` are: those inside it and those that name it by their
  /// `form` attribute, wherever they stand.
  ///
  /// On submit every control is checked; an invalid form is neither sent nor
  /// handed to the page's own submit handler (this listens in the capture
  /// phase on the document, ahead of them), and the first invalid control
  /// takes the focus. From then on the form's controls are checked as the
  /// reader types, so a message goes the moment its field is fixed, and a
  /// confirmation follows the field it repeats.
  public class FieldValidationHydration: @unchecked Sendable {
    public static nonisolated(unsafe) var instance: FieldValidationHydration?

    static let controls = FieldValidationARIA.controlSelector

    public static func hydrateIfPresent() {
      let hasNoValidateForm = document.querySelector("form[novalidate]") != nil
      let hasServerError = document.querySelector(".field-validation-message-view[data-status=\"error\"][id]") != nil
      guard hasNoValidateForm || hasServerError else { return }
      if let existing = instance {
        existing.syncServerRenderedErrors()
        return
      }
      instance = FieldValidationHydration()
    }

    init() {
      _ = document.addEventListener(
        .submit,
        { event in
          // Only a submit the reader made is checked: one the page
          // dispatches itself only writes the form out (DropdownView's
          // check says the same).
          guard event.isTrusted else { return }
          guard let form = event.target, let _ = form.getAttribute("novalidate") else { return }
          guard let firstInvalid = FieldValidationHydration.check(form: form) else { return }
          FieldValidationHydration.focusAndReveal(firstInvalid)
          event.preventDefault()
          event.stopPropagation()
        },
        capture: true)

      // Not on blur: a message drawn as a field loses focus moves the
      // button under the pointer, and the click that blurred it misses.
      let revalidateFromEvent: @Sendable (Event) -> Void = { event in
        if let control = FieldValidationHydration.control(event.target),
          let form = FieldValidationHydration.owner(of: control)
        {
          FieldValidationHydration.revalidateTouched(in: form)
          return
        }
        // An unconstrained control with a synced server-rendered error (such as
        // `#edit-profile-password`) clears its own error as soon as the user edits it.
        if let target = event.target,
          FieldValidationARIA.isFormControlTag(target.tagName),
          let _ = target.getAttribute("data-validation-touched"),
          let form = FieldValidationHydration.owner(of: target),
          let _ = form.getAttribute("novalidate")
        {
          if let message = FieldValidationHydration.message(for: target) {
            FieldValidationHydration.show(message, on: target)
          } else {
            FieldValidationHydration.clear(target)
            target.removeAttribute("data-validation-touched")
          }
        }
      }
      _ = document.addEventListener(.input, revalidateFromEvent)
      _ = document.addEventListener(.change, revalidateFromEvent)

      syncServerRenderedErrors()
    }

    /// Binds pre-rendered server validation error messages
    /// (`.field-validation-message-view[data-status="error"][id]`) to their
    /// owning form controls on hydration so assistive technology sees
    /// `aria-invalid="true"` and `aria-describedby` without clobbering
    /// unrelated tokens, and marks each control touched so user edits clear
    /// the error once fixed.
    func syncServerRenderedErrors() {
      let messages = document.querySelectorAll(".field-validation-message-view[data-status=\"error\"][id]")
      for message in messages {
        guard let msgID = message.getAttribute("id"),
          let controlID = FieldValidationARIA.controlID(forValidationMessageID: msgID),
          let control = document.getElementById(controlID),
          FieldValidationARIA.isFormControlTag(control.tagName)
        else { continue }
        _ = control.setAttribute("aria-invalid", "true")
        if let merged = FieldValidationARIA.mergedDescribedBy([
          control.getAttribute("aria-describedby"),
          msgID,
        ]) {
          _ = control.setAttribute("aria-describedby", merged)
        }
        _ = control.setAttribute("data-validation-touched", "true")
      }
    }

    /// The event's target when it is a constrained control of a form that
    /// validates itself.
    static func control(_ target: DOM.Element?) -> DOM.Element? {
      guard let target, let form = owner(of: target), let _ = form.getAttribute("novalidate") else { return nil }
      for control in controls(of: form) where control.id == target.id {
        return control
      }
      return nil
    }

    /// The form an element belongs to, as the platform's `form` property
    /// says: when a `form` attribute is present, only the `<form>` with that
    /// non-empty ID owns it (`form=""` has no owner); otherwise the nearest
    /// enclosing `<form>`.
    public static func owner(of element: DOM.Element) -> DOM.Element? {
      switch FieldValidationARIA.formOwnerTarget(formAttribute: element.getAttribute("form")) {
      case .enclosing:
        return element.closest("form")
      case .none:
        return nil
      case .elementID(let named):
        guard let candidate = document.getElementById(named), stringEquals(candidate.tagName, "FORM") else {
          return nil
        }
        return candidate
      }
    }

    /// A form's constrained controls in document order, filtered strictly by
    /// resolved owner form so descendants pointing to another form (or
    /// `form=""`) are excluded and external controls naming this form appear
    /// in true document order.
    static func controls(of form: DOM.Element) -> [DOM.Element] {
      let candidates: [DOM.Element]
      if form.isConnected,
        let id = form.getAttribute("id"),
        !stringIsEmpty(id)
      {
        candidates = document.querySelectorAll(controls)
      } else {
        candidates = form.querySelectorAll(controls)
      }
      var out: [DOM.Element] = []
      for control in candidates where owner(of: control)?.id == form.id {
        out.append(control)
      }
      return out
    }

    /// Checks every control, shows or clears each message, and focuses the
    /// first invalid one. True when the form may be sent.
    public static func validate(form: DOM.Element) -> Bool {
      guard let firstInvalid = check(form: form) else { return true }
      focusAndReveal(firstInvalid)
      return false
    }

    /// Takes the focus to the first invalid control and brings its field,
    /// with the message drawn under it, to the middle of the view (user,
    /// 2026-10-21): a required field far from the button the reader pressed
    /// must not leave the press looking dead. The control's own `focus()`
    /// scrolls only as far as the control, and not at all for one a custom
    /// field draws elsewhere.
    static func focusAndReveal(_ control: DOM.Element) {
      control.focus()
      let field =
        control.closest(".field-view") ?? control.closest(".text-input-view") ?? control.closest(".text-area-view")
        ?? control.closest(".checkbox-view") ?? control
      let reduced = window.matchMedia("(prefers-reduced-motion: reduce)")
      field.scrollIntoView(
        CSSOM.ScrollIntoViewOptions(behavior: reduced ? .instant : .smooth, block: .center))
    }

    /// Checks every control and shows or clears each message; the first
    /// invalid control, if any.
    static func check(form: DOM.Element) -> DOM.Element? {
      var firstInvalid: DOM.Element?
      for control in controls(of: form) {
        guard isLive(control) else {
          clear(control)
          continue
        }
        _ = control.setAttribute("data-validation-touched", "true")
        if let message = message(for: control) {
          show(message, on: control)
          if firstInvalid == nil { firstInvalid = control }
        } else {
          clear(control)
        }
      }
      return firstInvalid
    }

    /// Re-checks the controls already touched: a confirmation follows the
    /// field it repeats.
    static func revalidateTouched(in form: DOM.Element) {
      for control in controls(of: form) {
        guard let _ = control.getAttribute("data-validation-touched") else { continue }
        guard isLive(control) else {
          clear(control)
          continue
        }
        if let message = message(for: control) {
          show(message, on: control)
        } else {
          clear(control)
        }
      }
    }

    /// Applies to native inputs and to the hidden values of composite fields.
    static func isEnabled(_ control: DOM.Element) -> Bool {
      if control.hasAttribute("disabled") || control.closest("[inert]") != nil { return false }
      // Match the control itself. A disabled fieldset still matches above
      // an enabled control in its first legend.
      return control.closest(":disabled")?.id != control.id
    }

    /// A collapsed or hidden field neither blocks submission nor takes focus.
    static func isLive(_ control: DOM.Element) -> Bool {
      guard isEnabled(control), let rect = control.getBoundingClientRect() else { return false }
      return rect.width > 0 || rect.height > 0
    }

    /// The first constraint the control's value breaks, in words.
    static func message(for control: DOM.Element) -> String? {
      let value: String
      let validity: HTML.ValidityState
      var isCheckbox = false
      var isSelect = false
      if let input = control as? HTML.HTMLInputElement {
        value = input.value
        validity = input.validity
        isCheckbox = stringEquals(control.getAttribute("type") ?? "", "checkbox")
      } else if let textArea = control as? HTML.HTMLTextAreaElement {
        value = textArea.value
        validity = textArea.validity
      } else if let select = control as? HTML.HTMLSelectElement {
        value = select.value
        validity = HTML.HTMLInputElement(id: select.id).validity
        isSelect = true
      } else {
        return nil
      }

      if validity.valueMissing {
        let fallback =
          isCheckbox
          ? "Check this box to continue."
          : (isSelect ? "Select an option." : "Fill in this field.")
        return said(control, "data-value-missing", fallback)
      }
      if validity.typeMismatch {
        let type = control.getAttribute("type") ?? ""
        let fallback = stringEquals(type, "url") ? "Enter a valid URL." : "Enter a valid email address."
        return said(control, "data-type-mismatch", fallback)
      }
      // Counted here, not read from `validity`: the browser flags a length
      // only after the reader has typed, not for a value the page filled.
      let length = value.utf16.count
      if length > 0 {
        if let minimum = parseInt(control.getAttribute("minlength") ?? ""), length < minimum {
          return said(control, "data-length-mismatch", "Use at least \(minimum) characters.")
        }
        if let maximum = parseInt(control.getAttribute("maxlength") ?? ""), length > maximum {
          return said(control, "data-length-mismatch", "Use at most \(maximum) characters.")
        }
      }
      if validity.patternMismatch {
        return said(control, "data-pattern-mismatch", "Match the format asked for.")
      }
      if let otherID = control.getAttribute("data-matches"), !stringIsEmpty(value),
        let other = document.getElementById(otherID) as? HTML.HTMLInputElement,
        !stringEquals(value, other.value)
      {
        return said(control, "data-mismatch", "The two entries don't match.")
      }
      if let remoteValue = control.getAttribute("data-remote-value"), stringEquals(value, remoteValue) {
        return control.getAttribute("data-remote-error")
      }
      return nil
    }

    /// Remote errors apply only to the exact value checked; editing cannot
    /// leave an obsolete availability result blocking submission.
    public static func remoteError(_ text: String?, value: String, on control: DOM.Element) {
      if let text {
        if !stringIsEmpty(value) {
          if let input = control as? HTML.HTMLInputElement {
            guard stringEquals(input.value, value) else { return }
          } else if let textArea = control as? HTML.HTMLTextAreaElement {
            guard stringEquals(textArea.value, value) else { return }
          } else if let select = control as? HTML.HTMLSelectElement {
            guard stringEquals(select.value, value) else { return }
          }
        }
        _ = control.setAttribute("data-remote-error", text)
        _ = control.setAttribute("data-remote-value", value)
        show(text, on: control)
      } else {
        control.removeAttribute("data-remote-error")
        control.removeAttribute("data-remote-value")
        clear(control)
      }
    }

    static func said(_ control: DOM.Element, _ attribute: String, _ fallback: String) -> String {
      if let message = control.getAttribute(attribute), !stringIsEmpty(message) { return message }
      return fallback
    }

    static func messageID(_ control: DOM.Element) -> String {
      let existing = control.getAttribute("id") ?? ""
      let key = stringIsEmpty(existing) ? stringJoin(["field-", intToString(Int(control.id))], separator: "") : existing
      return stringJoin([key, "-validation-message"], separator: "")
    }

    /// The control's error state, the message under it, and the ARIA that
    /// ties the two together.
    static func show(_ text: String, on control: DOM.Element) {
      let id = messageID(control)
      if let existing = document.getElementById(id) {
        if let words = existing.querySelector(".field-validation-message-text") {
          words.innerHTML = LinkedSentenceView(text).render()
        }
      } else {
        let html = FieldValidationMessageView(id: id, status: .error, message: text).render()
        // Inside the column the control stands in, so it sits the column's
        // gap under the control (a field's, a labeled text input's), never
        // the wider gap of the form around it.
        if let field = control.closest(".field-view") ?? control.closest(".text-input-view") {
          field.insertAdjacentHTML(.beforeend, html)
        } else if let anchor = control.closest(".checkbox-view") ?? control.closest(".text-area-view") {
          anchor.insertAdjacentHTML(.afterend, html)
        } else {
          control.insertAdjacentHTML(.afterend, html)
        }
        // It grows in under the control, as an alert opens (user, 2026-10-09).
        if let drawn = document.getElementById(id) { RevealMotionView.reveal(drawn) }
      }

      _ = control.setAttribute("aria-invalid", "true")
      if let merged = FieldValidationARIA.mergedDescribedBy([
        control.getAttribute("aria-describedby"),
        id,
      ]) {
        _ = control.setAttribute("aria-describedby", merged)
      }
      setErrorState(true, on: control)
    }

    static func clear(_ control: DOM.Element) {
      let id = messageID(control)
      if let existing = document.getElementById(id) {
        // Nameless at once, so a message said again is a new one; it
        // shrinks away as an alert closes.
        existing.removeAttribute("id")
        RevealMotionView.conceal(existing) {
          existing.remove()
          existing.forgetIfDetached()
        }
      }
      control.removeAttribute("aria-invalid")
      if let updated = FieldValidationARIA.removingDescribedByToken(
        control.getAttribute("aria-describedby"),
        token: id
      ) {
        _ = control.setAttribute("aria-describedby", updated)
      } else {
        control.removeAttribute("aria-describedby")
      }
      setErrorState(false, on: control)
    }

    /// The Codex error state of whichever control this is: a red border.
    static func setErrorState(_ on: Bool, on control: DOM.Element) {
      if let textInput = control.closest(".text-input-view") {
        if on {
          _ = textInput.classList.add("text-input-error")
          _ = textInput.setAttribute("data-status", "error")
        } else {
          _ = textInput.classList.remove("text-input-error")
          textInput.removeAttribute("data-status")
        }
      } else if let textArea = control.closest(".text-area-view") {
        if on {
          _ = textArea.classList.add("text-area-error")
          _ = textArea.setAttribute("data-status", "error")
        } else {
          _ = textArea.classList.remove("text-area-error")
          textArea.removeAttribute("data-status")
        }
      } else if let checkbox = control.closest(".checkbox-view"),
        let icon = checkbox.querySelector(".checkbox-icon")
      {
        _ = icon.setAttribute("data-status", on ? "error" : "default")
      }
    }
  }
#endif
