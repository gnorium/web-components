import EmbeddedSwiftUtilities

/// Updates the page query parameter, optionally stripping superseded query
/// parameters and replacing the fragment, while retaining the spelling and
/// order of every remaining parameter. Shared by server tests and WASM.
public enum PaginationURL {
  public static func settingPage(
    _ page: String,
    in url: String,
    param: String = "page",
    stripParams: [String] = [],
    fragment: String? = nil
  ) -> String {
    let keyName = stringIsEmpty(param) ? "page" : param
    let fragmentStart = stringIndexOf(url, "#") ?? url.utf8.count
    let existingFragment = stringSubstring(url, from: fragmentStart)
    let resolvedFragment: String
    if let fragment, !stringIsEmpty(fragment) {
      let normalized = stringRemovePrefix(fragment, "#")
      resolvedFragment = stringIsEmpty(normalized) ? existingFragment : "#\(normalized)"
    } else {
      resolvedFragment = existingFragment
    }
    let address = stringSubstring(url, from: 0, to: fragmentStart)
    guard let queryStart = stringIndexOf(address, "?") else {
      return "\(address)?\(keyName)=\(page)\(resolvedFragment)"
    }
    let path = stringSubstring(address, from: 0, to: queryStart)
    let query = stringSubstring(address, from: queryStart + 1)
    var found = false
    let rawParameters = stringIsEmpty(query) ? [] : stringSplit(query, separator: "&")
    var parameters: [String] = []
    for parameter in rawParameters {
      let keyEnd = stringIndexOf(parameter, "=") ?? parameter.utf8.count
      let key = stringSubstring(parameter, from: 0, to: keyEnd)
      if stringEquals(key, keyName) {
        if found { continue }
        parameters.append("\(keyName)=\(page)")
        found = true
      } else {
        var shouldStrip = false
        for strip in stripParams where !stringIsEmpty(strip) {
          if stringEquals(key, strip) {
            shouldStrip = true
            break
          }
        }
        if !shouldStrip {
          parameters.append(parameter)
        }
      }
    }
    if !found { parameters.append("\(keyName)=\(page)") }
    return "\(path)?\(stringJoin(parameters, separator: "&"))\(resolvedFragment)"
  }
}
