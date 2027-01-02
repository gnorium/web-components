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
      let rawKey = stringSubstring(parameter, from: 0, to: keyEnd)
      let decodedKey = decodeQueryKey(rawKey)
      if stringEquals(decodedKey, keyName) {
        if found { continue }
        parameters.append("\(keyName)=\(page)")
        found = true
      } else {
        var shouldStrip = false
        for strip in stripParams where !stringIsEmpty(strip) {
          if stringEquals(decodedKey, strip) {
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

  /// Resolves the navigation URL for a typed page submission. Uses `baseURL`
  /// when provided and non-empty instead of `currentURL` so pagers mounted on
  /// sub-routes target the same canonical destination as their prev/next links.
  /// When `canonicalPage` matches `page`, removes `param` (and `stripParams`)
  /// so the canonical page lands without a redundant query parameter.
  public static func resolvingPage(
    _ page: String,
    baseURL: String?,
    currentURL: String,
    param: String = "page",
    stripParams: [String] = [],
    fragment: String? = nil,
    canonicalPage: String? = nil
  ) -> String {
    let targetBase: String
    if let baseURL, !stringIsEmpty(baseURL) {
      targetBase = baseURL
    } else {
      targetBase = currentURL
    }
    if let canonicalPage, !stringIsEmpty(canonicalPage), stringEquals(page, canonicalPage) {
      return strippingPage(from: targetBase, param: param, stripParams: stripParams, fragment: fragment)
    }
    return settingPage(page, in: targetBase, param: param, stripParams: stripParams, fragment: fragment)
  }

  private static func strippingPage(
    from url: String,
    param: String,
    stripParams: [String],
    fragment: String?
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
      return "\(address)\(resolvedFragment)"
    }
    let path = stringSubstring(address, from: 0, to: queryStart)
    let query = stringSubstring(address, from: queryStart + 1)
    let rawParameters = stringIsEmpty(query) ? [] : stringSplit(query, separator: "&")
    var kept: [String] = []
    for parameter in rawParameters {
      let keyEnd = stringIndexOf(parameter, "=") ?? parameter.utf8.count
      let rawKey = stringSubstring(parameter, from: 0, to: keyEnd)
      let decodedKey = decodeQueryKey(rawKey)
      if stringEquals(decodedKey, keyName) { continue }
      var shouldStrip = false
      for strip in stripParams where !stringIsEmpty(strip) {
        if stringEquals(decodedKey, strip) {
          shouldStrip = true
          break
        }
      }
      if !shouldStrip {
        kept.append(parameter)
      }
    }
    if kept.isEmpty {
      return "\(path)\(resolvedFragment)"
    }
    return "\(path)?\(stringJoin(kept, separator: "&"))\(resolvedFragment)"
  }

  /// Decodes a `application/x-www-form-urlencoded` query parameter name
  /// (`%XX` and `+` → space) for key comparison while unrelated pairs retain
  /// their original raw spelling (pure Swift, WASM-safe).
  private static func decodeQueryKey(_ raw: String) -> String {
    let bytes = Array(raw.utf8)
    var out: [UInt8] = []
    out.reserveCapacity(bytes.count)
    func hexNibble(_ byte: UInt8) -> UInt8? {
      if byte >= 48 && byte <= 57 { return byte - 48 }
      if byte >= 65 && byte <= 70 { return byte - 55 }
      if byte >= 97 && byte <= 102 { return byte - 87 }
      return nil
    }
    var i = 0
    while i < bytes.count {
      let b = bytes[i]
      if b == 43 {  // '+'
        out.append(32)  // ' '
        i += 1
      } else if b == 37, i + 2 < bytes.count,
        let hi = hexNibble(bytes[i + 1]),
        let lo = hexNibble(bytes[i + 2])
      {
        out.append((hi << 4) | lo)
        i += 3
      } else {
        out.append(b)
        i += 1
      }
    }
    return String(decoding: out, as: UTF8.self)
  }
}
